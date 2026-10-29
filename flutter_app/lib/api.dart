import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'picked_video_file.dart';
import 'session.dart';

Map<String, dynamic> asMap(dynamic data) => Map<String, dynamic>.from(data as Map);

List<Map<String, dynamic>> asList(dynamic data) {
  return (data as List).map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

String errorText(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['message'] is String) return data['message'] as String;
    if (error.type == DioExceptionType.connectionError || error.type == DioExceptionType.connectionTimeout) {
      return 'Cannot reach the server. Check the server address.';
    }
    if (error.type == DioExceptionType.sendTimeout || error.type == DioExceptionType.receiveTimeout) {
      return 'Upload timed out. Try a smaller file or a faster connection.';
    }
    if (error.response?.statusCode == 504) {
      return 'Upload timed out at the gateway. Try a smaller video or wait and retry.';
    }
    if (error.response?.statusCode == 403) {
      return 'You are not allowed to upload. Sign in as a teacher or administrator.';
    }
    if (error.response?.statusCode == 502) {
      return 'Storage rejected the upload. Check S3 bucket settings in infra/.env on the server.';
    }
    if (error.response?.statusCode == 400) {
      return data is Map && data['message'] is String ? data['message'] as String : 'The server rejected this file.';
    }
    if (error.response?.statusCode == 500) {
      return 'Server error (500). Restart academic-service if you recently updated the app.';
    }
  }
  return 'Something went wrong';
}

class Api {
  Api(this.session) {
    dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 60),
    ));
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        options.baseUrl = session.apiBase;
        final token = session.accessToken;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) async {
        final canRefresh = error.response?.statusCode == 401 &&
            session.refreshToken != null &&
            error.requestOptions.extra['retried'] != true &&
            !error.requestOptions.path.contains('/api/auth/');
        if (!canRefresh) {
          handler.next(error);
          return;
        }
        try {
          final fresh = Dio(BaseOptions(baseUrl: session.apiBase));
          final response = await fresh.post('/api/auth/refresh', data: {'refreshToken': session.refreshToken});
          await session.applyAuth(asMap(response.data));
          final request = error.requestOptions;
          request.extra['retried'] = true;
          request.headers['Authorization'] = 'Bearer ${session.accessToken}';
          handler.resolve(await dio.fetch(request));
        } catch (_) {
          await session.clear();
          handler.next(error);
        }
      },
    ));
  }

  final Session session;
  late final Dio dio;

  Future<void> login(String email, String password) async {
    final response = await dio.post('/api/auth/login', data: {'email': email, 'password': password});
    await session.applyAuth(asMap(response.data));
  }

  Future<void> resetPassword(String email, String newPassword) async {
    await dio.post('/api/auth/reset-password', data: {'email': email, 'newPassword': newPassword});
  }

  Future<void> logout() async {
    final refresh = session.refreshToken;
    try {
      if (refresh != null) {
        await dio.post('/api/auth/logout', data: {'refreshToken': refresh});
      }
    } catch (_) {}
    await session.clear();
  }

  Future<List<Map<String, dynamic>>> users({String? role}) async {
    final response = await dio.get('/api/users', queryParameters: {if (role != null) 'role': role});
    return asList(response.data);
  }

  Future<Map<String, dynamic>> createUser(Map<String, dynamic> body) async {
    final response = await dio.post('/api/users', data: body);
    return asMap(response.data);
  }

  Future<void> setUserActive(String id, bool active) async {
    await dio.patch('/api/users/$id', data: {'active': active});
  }

  Future<List<Map<String, dynamic>>> courses() async => asList((await dio.get('/api/courses')).data);

  Future<List<Map<String, dynamic>>> myCourses() async => asList((await dio.get('/api/me/courses')).data);

  Future<Map<String, dynamic>> course(String id) async => asMap((await dio.get('/api/courses/$id')).data);

  Future<Map<String, dynamic>> saveCourse(Map<String, dynamic> body, {String? id}) async {
    final response = id == null ? await dio.post('/api/courses', data: body) : await dio.put('/api/courses/$id', data: body);
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> addSubject(String courseId, String title, String description) async {
    final response = await dio.post('/api/courses/$courseId/subjects', data: {'title': title, 'description': description});
    return asMap(response.data);
  }

  Future<void> deleteSubject(String id) async => dio.delete('/api/subjects/$id');

  Future<Map<String, dynamic>> subject(String id) async => asMap((await dio.get('/api/subjects/$id')).data);

  Future<void> assignTeacher(String courseId, String teacherId, {String? subjectId}) async {
    await dio.post('/api/courses/$courseId/teachers', data: {
      'teacherId': teacherId,
      if (subjectId != null) 'subjectId': subjectId,
    });
  }

  Future<Map<String, dynamic>> library(String subjectId, {String? folderId}) async {
    return asMap((await dio.get('/api/subjects/$subjectId/library', queryParameters: {
      if (folderId != null) 'folderId': folderId,
    })).data);
  }

  Future<Map<String, dynamic>> createFolder(String subjectId, String name, {String? parentId}) async {
    return asMap((await dio.post('/api/subjects/$subjectId/folders', data: {
      'name': name,
      if (parentId != null) 'parentId': parentId,
    })).data);
  }

  Future<void> deleteFolder(String subjectId, String folderId) async {
    await dio.delete('/api/subjects/$subjectId/folders/$folderId');
  }

  Future<Map<String, dynamic>> uploadMaterial(
    String subjectId,
    String title,
    String path, {
    PickedVideoFile? picked,
    String? folderId,
    List<int>? bytes,
    String? filename,
    String? description,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile file = picked != null
        ? await _multipartVideo(picked)
        : bytes != null && bytes.isNotEmpty
            ? MultipartFile.fromBytes(bytes, filename: filename ?? 'file')
            : (!kIsWeb && path.isNotEmpty)
                ? await MultipartFile.fromFile(path, filename: filename ?? _name(path))
                : throw DioException(
                    requestOptions: RequestOptions(path: '/upload'),
                    message: 'File data missing on web. Pick the video again.',
                  );
    MultipartFile? image;
    if (imageBytes != null) {
      image = MultipartFile.fromBytes(imageBytes, filename: imageName ?? 'cover.jpg');
    } else if (imagePath != null && imagePath.isNotEmpty) {
      image = await MultipartFile.fromFile(imagePath, filename: imageName ?? _name(imagePath));
    }
    final response = await dio.post(
      '/api/subjects/$subjectId/materials',
      data: FormData.fromMap({
        'title': title,
        'file': file,
        if (description != null && description.isNotEmpty) 'description': description,
        if (folderId != null) 'folderId': folderId,
        if (image != null) 'image': image,
      }),
      onSendProgress: onProgress,
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    );
    return asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> videos() async => asList((await dio.get('/api/materials/videos')).data);

  Future<Map<String, dynamic>> storageStatus() async => asMap((await dio.get('/api/materials/storage-status')).data);

  Future<List<Map<String, dynamic>>> menuVideos() async => asList((await dio.get('/api/menus/videos')).data);

  Future<List<Map<String, dynamic>>> portalVideos() async => asList((await dio.get('/api/portal/videos')).data);

  Future<Map<String, dynamic>> portalUploadMenu() async => asMap((await dio.get('/api/portal/upload-menu')).data);

  Future<Map<String, dynamic>> materialPlayUrl(String id) async => asMap((await dio.get('/api/materials/$id/play-url')).data);

  Future<Map<String, dynamic>> menuFilePlayUrl(String id) async => asMap((await dio.get('/api/menu-files/$id/play-url')).data);

  Future<List<Map<String, dynamic>>> menus({String? parentId, String? className}) async {
    return asList((await dio.get('/api/menus', queryParameters: {
      if (parentId != null) 'parentId': parentId,
      if (className != null && className.isNotEmpty) 'className': className,
    })).data);
  }

  Future<List<Map<String, dynamic>>> menuOptions() async => asList((await dio.get('/api/menus/options')).data);

  Future<List<Map<String, dynamic>>> syllabus() async => asList((await dio.get('/api/menus/syllabus')).data);

  Future<Map<String, dynamic>> menu(String id) async => asMap((await dio.get('/api/menus/$id')).data);

  Future<List<Map<String, dynamic>>> menuActivity(String id) async => asList((await dio.get('/api/menus/$id/activity')).data);

  Future<void> deleteMenu(String id) async => dio.delete('/api/menus/$id');

  Future<Map<String, dynamic>> updateMenu(String id, {String? name, String? description, String? routePath}) async {
    final response = await dio.put('/api/menus/$id', data: {
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (routePath != null) 'routePath': routePath,
    });
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> createMenu({
    String? parentId,
    required String name,
    String? description,
    String? className,
    String? routePath,
    required bool showDescription,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    MultipartFile? image;
    if (imageBytes != null) {
      image = MultipartFile.fromBytes(imageBytes, filename: imageName ?? 'cover.jpg');
    } else if (imagePath != null && imagePath.isNotEmpty) {
      image = await MultipartFile.fromFile(imagePath, filename: imageName ?? _name(imagePath));
    }
    final response = await dio.post(
      '/api/menus',
      data: FormData.fromMap({
        'name': name,
        'showDescription': showDescription,
        if (description != null && description.isNotEmpty) 'description': description,
        if (className != null && className.isNotEmpty) 'className': className,
        if (routePath != null && routePath.isNotEmpty) 'routePath': routePath,
        if (parentId != null) 'parentId': parentId,
        if (image != null) 'image': image,
      }),
      onSendProgress: onProgress,
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    );
    return asMap(response.data);
  }

  Future<Uint8List> _collectStreamBytes(Stream<List<int>> stream) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      builder.add(chunk);
    }
    return builder.toBytes();
  }

  Future<Map<String, dynamic>> uploadMenuVideo(
    String menuId,
    String title,
    PickedVideoFile video, {
    String? description,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile file = await _multipartVideo(video);
    final response = await dio.post(
      '/api/menus/$menuId/files',
      data: FormData.fromMap({
        'title': title,
        'file': file,
        if (description != null && description.isNotEmpty) 'description': description,
      }),
      onSendProgress: onProgress,
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    );
    return asMap(response.data);
  }

  Future<MultipartFile> _multipartVideo(PickedVideoFile video) async {
    if (video.bytes != null && video.bytes!.isNotEmpty) {
      return MultipartFile.fromBytes(video.bytes!, filename: video.name);
    }
    if (video.readStream != null) {
      if (kIsWeb) {
        final bytes = await _collectStreamBytes(video.readStream!);
        if (bytes.isEmpty) {
          throw DioException(
            requestOptions: RequestOptions(path: '/upload'),
            message: 'Could not read the file in the browser. Try a smaller MP4 or refresh and pick again.',
          );
        }
        return MultipartFile.fromBytes(bytes, filename: video.name);
      }
      return MultipartFile.fromStream(() => video.readStream!, video.size, filename: video.name);
    }
    if (!kIsWeb && video.diskPath != null && video.diskPath!.isNotEmpty) {
      return MultipartFile.fromFile(video.diskPath!, filename: video.name);
    }
    throw DioException(
      requestOptions: RequestOptions(path: '/upload'),
      message: 'No video data to upload. On web, use Choose videos (not preview-only pick).',
    );
  }

  Future<Map<String, dynamic>> uploadMenuFile(
    String menuId,
    String title,
    String path, {
    PickedVideoFile? picked,
    List<int>? bytes,
    String? filename,
    String? description,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile file = picked != null
        ? await _multipartVideo(picked)
        : bytes != null && bytes.isNotEmpty
            ? MultipartFile.fromBytes(bytes, filename: filename ?? 'file')
            : (!kIsWeb && path.isNotEmpty)
                ? await MultipartFile.fromFile(path, filename: filename ?? _name(path))
                : throw DioException(
                    requestOptions: RequestOptions(path: '/upload'),
                    message: 'File data missing on web. Pick the file again.',
                  );
    MultipartFile? image;
    if (imageBytes != null) {
      image = MultipartFile.fromBytes(imageBytes, filename: imageName ?? 'cover.jpg');
    } else if (imagePath != null && imagePath.isNotEmpty) {
      image = await MultipartFile.fromFile(imagePath, filename: imageName ?? _name(imagePath));
    }
    final response = await dio.post(
      '/api/menus/$menuId/files',
      data: FormData.fromMap({
        'title': title,
        'file': file,
        if (description != null && description.isNotEmpty) 'description': description,
        if (image != null) 'image': image,
      }),
      onSendProgress: onProgress,
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    );
    return asMap(response.data);
  }

  Future<void> download(String urlPath, String savePath) async {
    await dio.download(
      urlPath,
      savePath,
      options: Options(receiveTimeout: const Duration(minutes: 20)),
    );
  }

  Future<List<Map<String, dynamic>>> announcements() async => asList((await dio.get('/api/announcements')).data);

  Future<void> createAnnouncement(Map<String, dynamic> body) async => dio.post('/api/announcements', data: body);

  Future<void> deleteAnnouncement(String id) async => dio.delete('/api/announcements/$id');

  Future<Map<String, dynamic>> createOrder(String courseId) async {
    return asMap((await dio.post('/api/payments/orders', data: {'courseId': courseId})).data);
  }

  Future<void> verifyPayment(String orderId, String paymentId, String signature) async {
    await dio.post('/api/payments/verify', data: {'orderId': orderId, 'paymentId': paymentId, 'signature': signature});
  }

  Future<List<Map<String, dynamic>>> payments({required bool mine}) async {
    return asList((await dio.get(mine ? '/api/payments/mine' : '/api/payments')).data);
  }

  Future<List<Map<String, dynamic>>> classes(String subjectId) async {
    return asList((await dio.get('/api/classes', queryParameters: {'subjectId': subjectId})).data);
  }

  Future<void> scheduleClass(Map<String, dynamic> body) async => dio.post('/api/classes', data: body);

  Future<Map<String, dynamic>> joinClass(String id) async => asMap((await dio.post('/api/classes/$id/token')).data);

  Future<List<Map<String, dynamic>>> recordings(String subjectId) async {
    return asList((await dio.get('/api/recordings', queryParameters: {'subjectId': subjectId})).data);
  }

  Future<void> uploadRecording(
    String subjectId,
    String title,
    String path, {
    List<int>? bytes,
    String? filename,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile file = bytes != null
        ? MultipartFile.fromBytes(bytes, filename: filename ?? 'recording.mp4')
        : await MultipartFile.fromFile(path, filename: filename ?? _name(path));
    await dio.post(
      '/api/recordings',
      data: FormData.fromMap({
        'subjectId': subjectId,
        'title': title,
        'file': file,
      }),
      onSendProgress: onProgress,
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    );
  }

  Future<List<Map<String, dynamic>>> quizzes(String subjectId) async {
    return asList((await dio.get('/api/quizzes', queryParameters: {'subjectId': subjectId})).data);
  }

  Future<Map<String, dynamic>> quiz(String id) async => asMap((await dio.get('/api/quizzes/$id')).data);

  Future<void> createQuiz(Map<String, dynamic> body) async => dio.post('/api/quizzes', data: body);

  Future<Map<String, dynamic>> startQuiz(String id) async => asMap((await dio.post('/api/quizzes/$id/start')).data);

  Future<Map<String, dynamic>> submitQuiz(String id, List<Map<String, String>> answers) async {
    return asMap((await dio.post('/api/quizzes/$id/submit', data: {'answers': answers})).data);
  }

  Future<List<Map<String, dynamic>>> quizResults(String id) async => asList((await dio.get('/api/quizzes/$id/results')).data);

  Future<List<Map<String, dynamic>>> messages(String courseId) async {
    return asList((await dio.get('/api/chat/$courseId/messages')).data);
  }

  Future<void> sendMessage(String courseId, String body) async {
    await dio.post('/api/chat/$courseId/messages', data: {'body': body});
  }

  Future<List<Map<String, dynamic>>> supportInbox() async => asList((await dio.get('/api/support/inbox')).data);

  Future<List<Map<String, dynamic>>> supportMessages({String? userId, bool direct = false}) async {
    return asList((await dio.get('/api/support/messages', queryParameters: {
      if (userId != null) 'userId': userId,
      if (direct) 'direct': true,
    })).data);
  }

  Future<Map<String, dynamic>> sendSupport(String body, {String? userId, String? ownerName, bool direct = false}) async {
    return asMap((await dio.post('/api/support/messages', data: {
      'body': body,
      if (userId != null) 'userId': userId,
      if (ownerName != null && ownerName.isNotEmpty) 'ownerName': ownerName,
      'direct': direct,
    })).data);
  }

  Future<List<Map<String, dynamic>>> notifications({String? userId}) async {
    return asList((await dio.get('/api/notifications', queryParameters: {if (userId != null) 'userId': userId})).data);
  }

  Future<List<Map<String, dynamic>>> teacherSubjects(String id) async => asList((await dio.get('/api/school/teachers/$id/subjects')).data);

  Future<void> addTeacherSubject(String id, String subjectName, String className) async {
    await dio.post('/api/school/teachers/$id/subjects', data: {'subjectName': subjectName, 'className': className});
  }

  Future<void> deleteTeacherSubject(String id) async => dio.delete('/api/school/subjects/$id');

  Future<List<Map<String, dynamic>>> allClassPeriods() async => asList((await dio.get('/api/school/periods')).data);

  Future<List<Map<String, dynamic>>> classPeriods(String id) async => asList((await dio.get('/api/school/teachers/$id/periods')).data);

  Future<void> addClassPeriod(String id, String subjectName, String className, String startTime, String endTime) async {
    await dio.post('/api/school/teachers/$id/periods', data: {
      'subjectName': subjectName,
      'className': className,
      'startTime': startTime,
      'endTime': endTime,
    });
  }

  Future<void> deleteClassPeriod(String id) async => dio.delete('/api/school/periods/$id');

  Future<List<Map<String, dynamic>>> personAttendance(String id) async => asList((await dio.get('/api/school/people/$id/attendance')).data);

  Future<void> markAttendance(String id, String day, bool present) async {
    await dio.post('/api/school/people/$id/attendance', data: {'day': day, 'present': present});
  }

  Future<List<Map<String, dynamic>>> personPerformance(String id) async => asList((await dio.get('/api/school/people/$id/performance')).data);

  Future<void> addPerformance(String id, String note, int rating) async {
    await dio.post('/api/school/people/$id/performance', data: {'note': note, 'rating': rating});
  }

  Future<List<Map<String, dynamic>>> personSalary(String id) async => asList((await dio.get('/api/school/people/$id/salary')).data);

  Future<void> saveSalary(String id, String month, num amount, bool paid) async {
    await dio.post('/api/school/people/$id/salary', data: {'month': month, 'amount': amount, 'paid': paid});
  }

  Future<List<Map<String, dynamic>>> schoolStudentClasses() async =>
      asList((await dio.get('/api/school/classes')).data);

  Future<Map<String, dynamic>> classCatalogDashboard() async =>
      asMap((await dio.get('/api/school/class-catalog/dashboard')).data);

  Future<List<Map<String, dynamic>>> classCatalogTeachers() async =>
      asList((await dio.get('/api/school/class-catalog/teachers')).data);

  Future<Map<String, dynamic>> classCatalogTeacherRoster({
    String? q,
    String? classId,
    String? sectionId,
    String? subject,
    String? timeSlot,
    String? availability,
    String? assignmentStatus,
    String? tile,
    String sort = 'name',
    String sortDir = 'asc',
    int page = 0,
    int size = 25,
  }) async =>
      asMap((await dio.get('/api/school/class-catalog/teacher-roster', queryParameters: {
        if (q != null && q.isNotEmpty) 'q': q,
        if (classId != null) 'classId': classId,
        if (sectionId != null) 'sectionId': sectionId,
        if (subject != null && subject.isNotEmpty) 'subject': subject,
        if (timeSlot != null && timeSlot.isNotEmpty) 'timeSlot': timeSlot,
        if (availability != null && availability.isNotEmpty) 'availability': availability,
        if (assignmentStatus != null && assignmentStatus.isNotEmpty) 'assignmentStatus': assignmentStatus,
        if (tile != null && tile.isNotEmpty) 'tile': tile,
        'sort': sort,
        'sortDir': sortDir,
        'page': page,
        'size': size,
      })).data);

  Future<Map<String, dynamic>> checkClassCatalogTeacherSchedule({
    required String teacherId,
    required String startTime,
    required String endTime,
    String? excludePeriodId,
  }) async =>
      asMap((await dio.post('/api/school/class-catalog/teacher-roster/check-schedule', data: {
        'teacherId': teacherId,
        'startTime': startTime,
        'endTime': endTime,
        if (excludePeriodId != null) 'excludePeriodId': excludePeriodId,
      })).data);

  Future<List<Map<String, dynamic>>> classCatalogClasses({
    String? academicYear,
    String? search,
    String? status,
    bool includeArchived = false,
  }) async =>
      asList((await dio.get('/api/school/class-catalog/classes', queryParameters: {
        if (academicYear != null && academicYear.isNotEmpty) 'academicYear': academicYear,
        if (search != null && search.isNotEmpty) 'search': search,
        if (status != null && status.isNotEmpty) 'status': status,
        if (includeArchived) 'includeArchived': true,
      })).data);

  Future<Map<String, dynamic>> copyClassCatalogClass(String id, Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/classes/$id/copy', data: body)).data);

  Future<Map<String, dynamic>> classCatalogStudentsPage(
    String classId, {
    String? sectionId,
    String? status,
    String? q,
    int page = 0,
    int size = 25,
  }) async =>
      asMap((await dio.get('/api/school/class-catalog/classes/$classId/students', queryParameters: {
        if (sectionId != null) 'sectionId': sectionId,
        if (status != null && status.isNotEmpty) 'status': status,
        if (q != null && q.isNotEmpty) 'q': q,
        'page': page,
        'size': size,
      })).data);

  Future<Map<String, dynamic>> updateClassCatalogSubject(String subjectId, Map<String, dynamic> body) async =>
      asMap((await dio.put('/api/school/class-catalog/subjects/$subjectId', data: body)).data);

  Future<Map<String, dynamic>> createClassCatalogClass(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/classes', data: body)).data);

  Future<Map<String, dynamic>> updateClassCatalogClass(String id, Map<String, dynamic> body) async =>
      asMap((await dio.put('/api/school/class-catalog/classes/$id', data: body)).data);

  Future<List<Map<String, dynamic>>> classCatalogSections(String classId) async =>
      asList((await dio.get('/api/school/class-catalog/classes/$classId/sections')).data);

  Future<Map<String, dynamic>> createClassCatalogSection(String classId, Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/classes/$classId/sections', data: body)).data);

  Future<Map<String, dynamic>> updateClassCatalogSection(String sectionId, Map<String, dynamic> body) async =>
      asMap((await dio.put('/api/school/class-catalog/sections/$sectionId', data: body)).data);

  Future<List<Map<String, dynamic>>> classCatalogSubjects(String classId) async =>
      asList((await dio.get('/api/school/class-catalog/classes/$classId/subjects')).data);

  Future<Map<String, dynamic>> createClassCatalogSubject(String classId, Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/classes/$classId/subjects', data: body)).data);

  Future<List<Map<String, dynamic>>> classCatalogAllSubjects() async =>
      asList((await dio.get('/api/school/class-catalog/subjects')).data);

  Future<void> deleteClassCatalogSubject(String subjectId) async {
    await dio.delete('/api/school/class-catalog/subjects/$subjectId');
  }

  Future<List<Map<String, dynamic>>> extraClasses({String? classId}) async =>
      asList((await dio.get('/api/school/class-catalog/extra-classes', queryParameters: {
        if (classId != null && classId.isNotEmpty) 'classId': classId,
      })).data);

  Future<Map<String, dynamic>> scheduleExtraClass(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/extra-classes', data: body)).data);

  Future<Map<String, dynamic>> extraClassStatus(String id, String value) async =>
      asMap((await dio.post('/api/school/class-catalog/extra-classes/$id/status', queryParameters: {'value': value})).data);

  Future<Map<String, dynamic>> rescheduleExtraClass(String id, Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/class-catalog/extra-classes/$id/reschedule', data: body)).data);

  Future<Map<String, dynamic>> extraClassAttendance(String id, List<Map<String, dynamic>> marks) async =>
      asMap((await dio.put('/api/school/class-catalog/extra-classes/$id/attendance', data: marks)).data);

  Future<void> assignClassCatalogSubjectTeacher(String sectionId, String subjectId, String teacherId) async {
    await dio.post('/api/school/class-catalog/sections/$sectionId/subject-teachers', data: {
      'subjectId': subjectId,
      'teacherId': teacherId,
    });
  }

  Future<List<Map<String, dynamic>>> classCatalogEnrollments(String sectionId) async =>
      asList((await dio.get('/api/school/class-catalog/sections/$sectionId/enrollments')).data);

  Future<void> enrollClassCatalogStudent(String sectionId, String studentUserId) async {
    await dio.post('/api/school/class-catalog/sections/$sectionId/enrollments', data: {'studentUserId': studentUserId});
  }

  Future<void> transferClassCatalogEnrollment(String enrollmentId, String toSectionId) async {
    await dio.post('/api/school/class-catalog/enrollments/$enrollmentId/transfer', data: {'toSectionId': toSectionId});
  }

  Future<Map<String, dynamic>?> studentClass(String id) async {
    final response = await dio.get('/api/school/students/$id/class');
    if (response.statusCode == 204 || response.data == null || response.data == '') return null;
    return asMap(response.data);
  }

  Future<void> saveStudentClass(String id, String className) async {
    await dio.put('/api/school/students/$id/class', data: {'className': className});
  }

  Future<List<Map<String, dynamic>>> studentFees(String id) async => asList((await dio.get('/api/school/students/$id/fees')).data);

  Future<void> saveStudentFee(String id, String month, num amount, bool paid) async {
    await dio.post('/api/school/students/$id/fees', data: {'month': month, 'amount': amount, 'paid': paid});
  }

  Future<List<Map<String, dynamic>>> teacherOnboarding() async => asList((await dio.get('/api/school/onboarding')).data);

  Future<Map<String, dynamic>> addTeacherOnboarding(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/school/onboarding', data: body)).data);
  }

  Future<Map<String, dynamic>> updateTeacherOnboarding(String id, Map<String, dynamic> body) async {
    return asMap((await dio.put('/api/school/onboarding/$id', data: body)).data);
  }

  Future<Map<String, dynamic>> linkTeacherOnboardingUser(String id, String userId) async {
    return asMap((await dio.put('/api/school/onboarding/$id/user-link', data: {'userId': userId})).data);
  }

  Future<List<Map<String, dynamic>>> studentAdmissions() async => asList((await dio.get('/api/school/admissions')).data);

  Future<Map<String, dynamic>> addStudentAdmission(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/school/admissions', data: body)).data);
  }

  Future<Map<String, dynamic>> registrationOptions() async => asMap((await dio.get('/api/school/registration-options')).data);

  Future<List<Map<String, dynamic>>> registrations() async => asList((await dio.get('/api/school/registrations')).data);

  Future<Map<String, dynamic>> updateRegistration(String id, Map<String, dynamic> body) async {
    return asMap((await dio.put('/api/school/registrations/$id', data: body)).data);
  }

  Future<void> deleteRegistration(String id) async {
    await dio.delete('/api/school/registrations/$id');
  }

  Future<Map<String, dynamic>> registerStudent(Map<String, dynamic> form, {List<int>? photo, String? photoName}) async {
    final data = FormData.fromMap({
      'form': jsonEncode(form),
      if (photo != null) 'photo': MultipartFile.fromBytes(photo, filename: photoName ?? 'photo.jpg'),
    });
    return asMap((await dio.post('/api/school/registrations', data: data)).data);
  }

  Future<Map<String, dynamic>> studentManagementSummary() async =>
      asMap((await dio.get('/api/school/students/manage/summary')).data);

  Future<Map<String, dynamic>> studentManagementFilters() async =>
      asMap((await dio.get('/api/school/students/manage/filters')).data);

  Future<Map<String, dynamic>> studentManagementSearch({
    String? q,
    String? academicSession,
    String? className,
    String? section,
    String? feeStatus,
    String? enrollmentStatus,
    int page = 0,
    int size = 20,
  }) async {
    return asMap((await dio.get('/api/school/students/manage', queryParameters: {
      if (q != null && q.isNotEmpty) 'q': q,
      if (academicSession != null && academicSession.isNotEmpty) 'academicSession': academicSession,
      if (className != null && className.isNotEmpty) 'className': className,
      if (section != null && section.isNotEmpty) 'section': section,
      if (feeStatus != null && feeStatus.isNotEmpty) 'feeStatus': feeStatus,
      if (enrollmentStatus != null && enrollmentStatus.isNotEmpty) 'enrollmentStatus': enrollmentStatus,
      'page': page,
      'size': size,
    })).data);
  }

  Future<Map<String, dynamic>> schoolDashboard({DateTime? date}) async {
    final query = <String, dynamic>{};
    if (date != null) {
      query['date'] = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
    return asMap((await dio.get('/api/school/dashboard', queryParameters: query.isEmpty ? null : query)).data);
  }

  Future<List<Map<String, dynamic>>> menuRights() async => asList((await dio.get('/api/school/rights')).data);

  Future<Map<String, dynamic>> assignMenuRight(String menuKey, int assigned) async {
    return asMap((await dio.put('/api/school/rights/$menuKey', data: {'assigned': assigned})).data);
  }

  Future<void> markRead(String id) async => dio.post('/api/notifications/$id/read');

  Future<List<Map<String, dynamic>>> tests({String? status}) async {
    return asList((await dio.get('/api/tests', queryParameters: {if (status != null) 'status': status})).data);
  }

  Future<Map<String, dynamic>> test(String id) async => asMap((await dio.get('/api/tests/$id')).data);

  Future<Map<String, dynamic>> saveTest(Map<String, dynamic> body, {String? id}) async {
    final response = id == null ? await dio.post('/api/tests', data: body) : await dio.put('/api/tests/$id', data: body);
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> giveTest(String id, String menuId, String className) async {
    return asMap((await dio.post('/api/tests/$id/give', data: {'menuId': menuId, 'className': className})).data);
  }

  Future<Map<String, dynamic>> publishTest(String id) async => asMap((await dio.post('/api/tests/$id/publish')).data);

  Future<Map<String, dynamic>> unpublishTest(String id) async => asMap((await dio.post('/api/tests/$id/unpublish')).data);

  Future<Map<String, dynamic>> closeTest(String id) async => asMap((await dio.post('/api/tests/$id/close')).data);

  Future<Map<String, dynamic>> duplicateTest(String id) async => asMap((await dio.post('/api/tests/$id/duplicate')).data);

  Future<void> deleteTest(String id) async => dio.delete('/api/tests/$id');

  Future<Map<String, dynamic>> startTest(String id) async => asMap((await dio.post('/api/tests/$id/start')).data);

  Future<Map<String, dynamic>> saveTestAnswers(String id, List<Map<String, dynamic>> answers) async {
    return asMap((await dio.put('/api/tests/$id/answers', data: {'answers': answers})).data);
  }

  Future<Map<String, dynamic>> submitTest(String id) async => asMap((await dio.post('/api/tests/$id/submit')).data);

  Future<Map<String, dynamic>> testResult(String id) async => asMap((await dio.get('/api/tests/$id/result')).data);

  Future<Map<String, dynamic>> testAnalytics(String id) async => asMap((await dio.get('/api/tests/$id/analytics')).data);

  Future<Map<String, dynamic>> gradeAnswer(String testId, String answerId, num marks, String comment) async {
    return asMap((await dio.post('/api/tests/$testId/answers/$answerId/grade', data: {'marks': marks, 'comment': comment})).data);
  }

  Future<Map<String, dynamic>> hrmHome() async => asMap((await dio.get('/api/school/hrm')).data);

  Future<Map<String, dynamic>> hrmAttendance() async => asMap((await dio.get('/api/school/hrm/attendance')).data);

  Future<Map<String, dynamic>> hrmAttendanceSite() async =>
      asMap((await dio.get('/api/school/hrm/attendance/site')).data);

  Future<Map<String, dynamic>> hrmWifiHandshake({
    String reportedWifiSsid = '',
    String clientPlatform = 'MOBILE',
  }) async {
    return asMap((await dio.post('/api/school/hrm/attendance/wifi-handshake', data: {
      'reportedWifiSsid': reportedWifiSsid,
      'clientPlatform': clientPlatform,
    })).data);
  }

  Future<Map<String, dynamic>> hrmClockIn({
    double? latitude,
    double? longitude,
    String? wifiHandshakeToken,
    String? reportedWifiSsid,
  }) async {
    return asMap((await dio.post('/api/school/hrm/attendance/in', data: {
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (wifiHandshakeToken != null && wifiHandshakeToken.isNotEmpty) 'wifiHandshakeToken': wifiHandshakeToken,
      if (reportedWifiSsid != null && reportedWifiSsid.isNotEmpty) 'reportedWifiSsid': reportedWifiSsid,
    })).data);
  }

  Future<Map<String, dynamic>> hrmClockOut() async => asMap((await dio.post('/api/school/hrm/attendance/out')).data);

  Future<Map<String, dynamic>> hrmLeave() async => asMap((await dio.get('/api/school/hrm/leave')).data);

  Future<void> requestLeave(String leaveType, String fromDate, String toDate, String reason) async {
    await dio.post('/api/school/hrm/leave', data: {
      'leaveType': leaveType,
      'fromDate': fromDate,
      'toDate': toDate,
      if (reason.isNotEmpty) 'reason': reason,
    });
  }

  Future<void> requestWfh(String fromDate, String toDate, String note, String notifyTo) async {
    await dio.post('/api/school/hrm/wfh', data: {
      'fromDate': fromDate,
      'toDate': toDate,
      if (note.isNotEmpty) 'note': note,
      if (notifyTo.isNotEmpty) 'notifyTo': notifyTo,
    });
  }

  Future<List<Map<String, dynamic>>> hrmHolidays() async => asList((await dio.get('/api/school/hrm/holidays')).data);

  Future<void> addHoliday(String holidayDate, String reason) async {
    await dio.post('/api/school/hrm/holidays', data: {'holidayDate': holidayDate, 'reason': reason});
  }

  Future<void> addHrmPost(String body) async {
    await dio.post('/api/school/hrm/posts', data: {'body': body});
  }

  Future<List<Map<String, dynamic>>> hrmReviews() async => asList((await dio.get('/api/school/hrm/reviews')).data);

  Future<Map<String, dynamic>> hrmObjectives() async => asMap((await dio.get('/api/school/hrm/objectives')).data);

  Future<Map<String, dynamic>> addHrmObjective(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/school/hrm/objectives', data: body)).data);
  }

  Future<void> updateHrmObjectiveProgress(String id, int progressPercent) async {
    await dio.post('/api/school/hrm/objectives/$id/progress', data: {'progressPercent': progressPercent});
  }

  Future<void> addHrmReview(String reviewDate, int rating, String strengths, String improvements, String managerRemarks) async {
    await dio.post('/api/school/hrm/reviews', data: {
      'reviewDate': reviewDate,
      'rating': rating,
      'strengths': strengths,
      'improvements': improvements,
      'managerRemarks': managerRemarks,
    });
  }

  Future<Map<String, dynamic>> hrmInbox() async => asMap((await dio.get('/api/school/hrm/inbox')).data);

  Future<Map<String, dynamic>> hrmApprovals() async => asMap((await dio.get('/api/school/hrm/approvals')).data);

  Future<void> decideLeave(String id, String status, String remarks) async {
    await dio.post('/api/school/hrm/leave/$id/decision', data: {'status': status, if (remarks.isNotEmpty) 'remarks': remarks});
  }

  Future<void> cancelLeave(String id) async {
    await dio.post('/api/school/hrm/leave/$id/cancel');
  }

  Future<Map<String, dynamic>> hrmLeaveAdmin() async => asMap((await dio.get('/api/school/hrm/leave-admin')).data);

  Future<Map<String, dynamic>> hrmLeaveAdminDetail(String id) async =>
      asMap((await dio.get('/api/school/hrm/leave-admin/$id')).data);

  Future<void> hrmLeaveAdminApprove(String id, {String remarks = ''}) async {
    await dio.post('/api/school/hrm/leave-admin/$id/approve', data: {if (remarks.isNotEmpty) 'remarks': remarks});
  }

  Future<void> hrmLeaveAdminPartial(String id, String approvedFrom, String approvedTo, String remarks) async {
    await dio.post('/api/school/hrm/leave-admin/$id/partial', data: {
      'approvedFrom': approvedFrom,
      'approvedTo': approvedTo,
      'remarks': remarks,
    });
  }

  Future<void> hrmLeaveAdminReject(String id, String remarks) async {
    await dio.post('/api/school/hrm/leave-admin/$id/reject', data: {'remarks': remarks});
  }

  Future<void> hrmLeaveAdminCancelApproved(String id, String remarks) async {
    await dio.post('/api/school/hrm/leave-admin/$id/cancel', data: {'remarks': remarks});
  }

  Future<void> hrmLeaveAdminEdit(
    String id, {
    required String fromDate,
    required String toDate,
    String? leaveType,
    String? reason,
    required String remarks,
  }) async {
    await dio.post('/api/school/hrm/leave-admin/$id/edit', data: {
      'fromDate': fromDate,
      'toDate': toDate,
      if (leaveType != null && leaveType.isNotEmpty) 'leaveType': leaveType,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
      'remarks': remarks,
    });
  }

  Future<void> hrmLeaveAdminReopen(String id, String remarks) async {
    await dio.post('/api/school/hrm/leave-admin/$id/reopen', data: {'remarks': remarks});
  }

  Future<Map<String, dynamic>> hrmManage() async => asMap((await dio.get('/api/school/hrm/manage')).data);

  Future<void> saveLeavePolicy(String name, int days) async {
    await dio.post('/api/school/hrm/leave-types', data: {'name': name, 'days': days});
  }

  Future<void> addHrmAnnouncement(String title, String body) async {
    await dio.post('/api/school/hrm/announcements', data: {'title': title, 'body': body});
  }

  Future<void> decideWfh(String id, String status, String remarks) async {
    await dio.post('/api/school/hrm/wfh/$id/decision', data: {'status': status, if (remarks.isNotEmpty) 'remarks': remarks});
  }

  String _name(String path) => path.split(Platform.pathSeparator).last;
}

final apiProvider = Provider<Api>((ref) => Api(ref.read(sessionProvider)));
