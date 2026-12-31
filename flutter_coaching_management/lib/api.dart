import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'format.dart';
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
    if (error.response?.statusCode == 401) {
      return 'Session expired. Sign in again — you can retry the upload to resume if the session is still open.';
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
        final refreshed = await refreshAccessToken();
        if (!refreshed || session.accessToken == null) {
          handler.next(error);
          return;
        }
        final request = error.requestOptions;
        request.extra['retried'] = true;
        request.headers['Authorization'] = 'Bearer ${session.accessToken}';
        handler.resolve(await dio.fetch(request));
      },
    ));
  }

  final Session session;
  late final Dio dio;
  Future<bool>? _refreshInFlight;

  /// Single-flight refresh (identity rotates refresh tokens; concurrent refresh calls cause 401).
  Future<bool> refreshAccessToken() async {
    final refresh = session.refreshToken;
    if (refresh == null || refresh.isEmpty) return false;
    final inFlight = _refreshInFlight;
    if (inFlight != null) return inFlight;
    final job = _performTokenRefresh(refresh);
    _refreshInFlight = job;
    try {
      return await job;
    } finally {
      if (identical(_refreshInFlight, job)) {
        _refreshInFlight = null;
      }
    }
  }

  Future<bool> _performTokenRefresh(String refreshToken) async {
    try {
      final fresh = Dio(BaseOptions(
        baseUrl: session.apiBase,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
      ));
      final response = await fresh.post('/api/auth/refresh', data: {'refreshToken': refreshToken});
      await session.applyAuth(asMap(response.data));
      return true;
    } catch (_) {
      if (session.refreshToken == refreshToken) {
        await session.clear();
      }
      return session.accessToken != null;
    }
  }

  Future<void> login(String email, String password) async {
    final response = await dio.post('/api/auth/login', data: {
      'email': email,
      'identifier': email,
      'password': password,
    });
    await session.applyAuth(asMap(response.data));
  }

  Future<void> loginStudent(String identifier, String password) async {
    final response = await dio.post('/api/auth/student/login', data: {
      'identifier': identifier,
      'mobile': identifier,
      'email': identifier.contains('@') ? identifier : null,
      'password': password,
    });
    await session.applyAuth(asMap(response.data));
  }

  Future<void> registerCoachingStudent({
    required String fullName,
    required String mobile,
    required String password,
  }) async {
    await dio.post('/api/auth/student/register', data: {
      'fullName': fullName,
      'mobile': mobile,
      'password': password,
    });
  }

  Future<Map<String, dynamic>> sendLoginOtp(String identifier, {String? channel}) async {
    return asMap((await dio.post('/api/auth/send-otp', data: {
      'identifier': identifier,
      if (channel != null) 'channel': channel,
    })).data);
  }

  Future<void> verifyLoginOtp(String identifier, String otp, {String? channel}) async {
    final response = await dio.post('/api/auth/verify-otp', data: {
      'identifier': identifier,
      'otp': otp,
      if (channel != null) 'channel': channel,
    });
    await session.applyAuth(asMap(response.data));
  }

  Future<void> checkLoginOtp(String identifier, String otp, {String? channel}) async {
    await dio.post('/api/auth/check-otp', data: {
      'identifier': identifier,
      'otp': otp,
      if (channel != null) 'channel': channel,
    });
  }

  Future<void> resetPassword(String email, String newPassword) async {
    await dio.post('/api/auth/reset-password', data: {'email': email, 'newPassword': newPassword});
  }

  Future<void> resetPasswordWithOtp({
    required String identifier,
    required String otp,
    required String newPassword,
    String? channel,
  }) async {
    await dio.post('/api/auth/reset-password-otp', data: {
      'identifier': identifier,
      'otp': otp,
      'newPassword': newPassword,
      if (channel != null) 'channel': channel,
    });
  }

  /// Keeps JWT valid during long multipart uploads (call before upload API steps).
  Future<void> refreshAuthForLongRunning() async {
    await refreshAccessToken();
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

  Future<List<Map<String, dynamic>>> courseManagementList() async =>
      asList((await dio.get('/api/courses/management')).data);

  Future<Map<String, dynamic>> courseOverview(String courseId) async =>
      asMap((await dio.get('/api/courses/$courseId/overview')).data);

  Future<Map<String, dynamic>> courseStatistics(String courseId) async =>
      asMap((await dio.get('/api/courses/$courseId/statistics')).data);

  Future<List<Map<String, dynamic>>> courseAssignedTeachers(String courseId) async =>
      asList((await dio.get('/api/courses/$courseId/teachers')).data);

  Future<List<Map<String, dynamic>>> courseManagementStudents(String courseId) async =>
      asList((await dio.get('/api/courses/$courseId/students')).data);

  Future<List<Map<String, dynamic>>> courseChapters(String courseId) async =>
      asList((await dio.get('/api/courses/$courseId/chapters')).data);

  Future<List<Map<String, dynamic>>> chapterVideos(String chapterId) async =>
      asList((await dio.get('/api/chapters/$chapterId/videos')).data);

  Future<List<Map<String, dynamic>>> myCourses() async => asList((await dio.get('/api/me/courses')).data);

  Future<Map<String, dynamic>> courseLibrary() async => asMap((await dio.get('/api/me/course-library')).data);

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

  Future<Map<String, dynamic>> catalogStats() async => asMap((await dio.get('/api/catalog/stats')).data);

  Future<List<Map<String, dynamic>>> catalogSubjects() async => asList((await dio.get('/api/catalog/subjects')).data);

  Future<Map<String, dynamic>> createCatalogSubject(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/catalog/subjects', data: body)).data);
  }

  Future<Map<String, dynamic>> updateCatalogSubject(String id, Map<String, dynamic> body) async {
    return asMap((await dio.put('/api/catalog/subjects/$id', data: body)).data);
  }

  Future<List<Map<String, dynamic>>> catalogExplore({String? subjectId, String? q}) async {
    return asList((await dio.get('/api/catalog/explore', queryParameters: {
      if (subjectId != null) 'subjectId': subjectId,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
    })).data);
  }

  Future<List<Map<String, dynamic>>> catalogMyLearning() async => asList((await dio.get('/api/catalog/my-learning')).data);

  Future<Map<String, dynamic>> liveClassScheduleOptions() async =>
      asMap((await dio.get('/api/catalog/live-class-options')).data);

  Future<Map<String, dynamic>> catalogCourse(String id) async => asMap((await dio.get('/api/catalog/courses/$id')).data);

  Future<Map<String, dynamic>> createCatalogCourse(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/catalog/courses', data: body)).data);
  }

  Future<void> approveCatalogCourse(String id, {bool approve = true}) async {
    await dio.post('/api/catalog/courses/$id/approve', queryParameters: {'approve': approve});
  }

  Future<List<Map<String, dynamic>>> catalogCourseSubjects(String courseId) async =>
      asList((await dio.get('/api/catalog/courses/$courseId/subjects')).data);

  Future<Map<String, dynamic>> addCatalogCourseSubject(String courseId, Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/catalog/courses/$courseId/subjects', data: body)).data);
  }

  Future<List<Map<String, dynamic>>> managedCourseSubjects() async =>
      asList((await dio.get('/api/catalog/course-subjects')).data);

  Future<Map<String, dynamic>> managedCourseSubject(String id) async =>
      asMap((await dio.get('/api/catalog/course-subjects/$id')).data);

  Future<Map<String, dynamic>> updateCatalogCourseSubject(String id, Map<String, dynamic> body) async {
    return asMap((await dio.put('/api/catalog/course-subjects/$id', data: body)).data);
  }

  Future<Map<String, dynamic>> uploadCatalogCourseSubjectImage(
    String id, {
    required List<int> bytes,
    required String filename,
  }) async {
    return asMap((await dio.post(
      '/api/catalog/course-subjects/$id/image',
      data: FormData.fromMap({'image': MultipartFile.fromBytes(bytes, filename: filename)}),
    )).data);
  }

  Future<Map<String, dynamic>> addCatalogChapter(
    String courseId,
    String title, {
    String? description,
    String? subjectId,
  }) async {
    return asMap((await dio.post('/api/catalog/courses/$courseId/chapters', data: {
      'title': title,
      if (description != null) 'description': description,
      if (subjectId != null) 'subjectId': subjectId,
    })).data);
  }

  Future<Map<String, dynamic>> updateCatalogChapter(String id, String title, {String? description}) async {
    return asMap((await dio.put('/api/catalog/chapters/$id', data: {
      'title': title,
      if (description != null) 'description': description,
    })).data);
  }

  Future<void> deleteCatalogChapter(String id) async {
    await dio.delete('/api/catalog/chapters/$id');
  }

  Future<Map<String, dynamic>> addCatalogLesson(String courseId, Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/catalog/courses/$courseId/lessons', data: body)).data);
  }

  Future<void> bulkCatalogLessons(String courseId, List<Map<String, dynamic>> lessons) async {
    await dio.post('/api/catalog/courses/$courseId/lessons/bulk', data: {'lessons': lessons});
  }

  Future<Map<String, dynamic>> uploadCatalogLesson(
    String courseId, {
    String? chapterId,
    required String title,
    String? description,
    String? thumbnailUrl,
    bool preview = false,
    bool publish = true,
    required List<int> bytes,
    required String filename,
    List<int>? thumbnailBytes,
    String? thumbnailFilename,
  }) async {
    return asMap((await dio.post(
      '/api/catalog/courses/$courseId/lessons/upload',
      data: FormData.fromMap({
        if (chapterId != null) 'chapterId': chapterId,
        'title': title,
        if (description != null) 'description': description,
        if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) 'thumbnailUrl': thumbnailUrl,
        'preview': preview,
        'publish': publish,
        'file': MultipartFile.fromBytes(bytes, filename: filename),
        if (thumbnailBytes != null && thumbnailFilename != null)
          'thumbnail': MultipartFile.fromBytes(thumbnailBytes, filename: thumbnailFilename),
      }),
      options: Options(sendTimeout: const Duration(minutes: 30), receiveTimeout: const Duration(minutes: 30)),
    )).data);
  }

  Future<Map<String, dynamic>> updateCatalogLesson(String id, Map<String, dynamic> body) async {
    return asMap((await dio.put('/api/catalog/lessons/$id', data: body)).data);
  }

  Future<void> deleteCatalogLesson(String id) async {
    await dio.delete('/api/catalog/lessons/$id');
  }

  Future<Map<String, dynamic>> catalogPlay(String lessonId) async => asMap((await dio.get('/api/catalog/lessons/$lessonId/play')).data);

  Future<void> catalogProgress(String lessonId, {int? positionSeconds, bool? completed}) async {
    await dio.post('/api/catalog/lessons/$lessonId/progress', data: {
      if (positionSeconds != null) 'positionSeconds': positionSeconds,
      if (completed != null) 'completed': completed,
    });
  }

  Future<List<Map<String, dynamic>>> catalogPurchases({String? courseId}) async {
    return asList((await dio.get('/api/catalog/purchases', queryParameters: {
      if (courseId != null) 'courseId': courseId,
    })).data);
  }

  Future<Map<String, dynamic>> coachingHome() async => asMap((await dio.get('/api/portal/home')).data);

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

  Future<Set<String>> reservedStudyMenuNames() async {
    final names = <String>{};
    void add(dynamic value) {
      final name = value?.toString().trim().toLowerCase() ?? '';
      if (name.isNotEmpty) names.add(name);
    }

    Future<void> collect(Future<List<Map<String, dynamic>>> Function() load, List<String> keys) async {
      try {
        for (final row in await load()) {
          for (final key in keys) {
            add(row[key]);
          }
        }
      } catch (_) {}
    }

    await collect(courses, const ['title', 'name', 'subjectName', 'batchName']);
    await collect(myCourses, const ['title', 'name', 'subjectName', 'batchName']);
    await collect(courseManagementList, const ['title', 'name', 'subjectName', 'batchName']);
    await collect(() => classCatalogClasses(includeArchived: true), const ['name', 'displayName']);
    await collect(myClassCatalogBatches, const ['name', 'displayName', 'className', 'sectionName']);
    await collect(classCatalogAllSubjects, const ['subjectName', 'title', 'name']);
    return names;
  }

  Future<List<Map<String, dynamic>>> coachingStudyMenus() async {
    final reserved = await reservedStudyMenuNames();
    return menusForStudyPicker(await menuOptions(), reservedNames: reserved);
  }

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

  Future<Map<String, dynamic>> initiateVideoUpload({
    required String fileName,
    required int fileSize,
    required String contentType,
    String? menuId,
    bool contentLibrary = false,
    String? title,
    String? description,
    String? catalogSubjectId,
    String? catalogCourseId,
    String? catalogChapterId,
    bool? preview,
    bool? publish,
  }) async {
    return asMap((await dio.post('/api/videos/upload/initiate', data: {
      'fileName': fileName,
      'fileSize': fileSize,
      'contentType': contentType,
      if (menuId != null) 'menuId': menuId,
      if (contentLibrary) 'contentLibrary': true,
      if (title != null) 'title': title,
      if (description != null) 'description': description,
      if (catalogSubjectId != null) 'catalogSubjectId': catalogSubjectId,
      if (catalogCourseId != null) 'catalogCourseId': catalogCourseId,
      if (catalogChapterId != null) 'catalogChapterId': catalogChapterId,
      if (preview != null) 'preview': preview,
      if (publish != null) 'publish': publish,
    })).data);
  }

  Future<void> uploadCatalogLessonThumbnail(String lessonId, {required List<int> bytes, required String filename}) async {
    await dio.post(
      '/api/catalog/lessons/$lessonId/thumbnail',
      data: FormData.fromMap({
        'thumbnail': MultipartFile.fromBytes(bytes, filename: filename),
      }),
      options: Options(sendTimeout: const Duration(minutes: 5), receiveTimeout: const Duration(minutes: 5)),
    );
  }

  Future<List<Map<String, dynamic>>> lmsContentLibrary({String? status}) async {
    final response = await dio.get('/api/lms/content-library', queryParameters: {
      if (status != null) 'status': status,
    });
    return asList(response.data);
  }

  Future<Map<String, dynamic>> lmsUpdateContentLibrary(String id, Map<String, dynamic> body) async {
    return asMap((await dio.patch('/api/lms/content-library/$id', data: body)).data);
  }

  Future<Map<String, dynamic>> lmsContentPlayUrl(String id) async {
    return asMap((await dio.get('/api/lms/content-library/$id/play-url')).data);
  }

  Future<List<Map<String, dynamic>>> lmsPlans() async {
    return asList((await dio.get('/api/lms/plans')).data);
  }

  Future<Map<String, dynamic>> lmsCreatePlan(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/lms/plans', data: body)).data);
  }

  Future<Map<String, dynamic>> lmsPlanDetail(String id) async {
    return asMap((await dio.get('/api/lms/plans/$id')).data);
  }

  Future<Map<String, dynamic>> lmsReplacePlanItems(String id, List<Map<String, dynamic>> items) async {
    return asMap((await dio.put('/api/lms/plans/$id/items', data: {'items': items})).data);
  }

  Future<Map<String, dynamic>> lmsPublishPlan(String id) async {
    return asMap((await dio.post('/api/lms/plans/$id/publish')).data);
  }

  Future<List<Map<String, dynamic>>> lmsAssignments() async {
    return asList((await dio.get('/api/lms/assignments')).data);
  }

  Future<Map<String, dynamic>> lmsCreateAssignment(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/lms/assignments', data: body)).data);
  }

  Future<Map<String, dynamic>> lmsPublishAssignment(String id) async {
    return asMap((await dio.post('/api/lms/assignments/$id/publish')).data);
  }

  Future<List<Map<String, dynamic>>> coachingAssignments() async {
    return asList((await dio.get('/api/coaching/assignments')).data);
  }

  Future<Map<String, dynamic>> coachingAssignmentHome() async {
    return asMap((await dio.get('/api/coaching/assignments/home')).data);
  }

  Future<Map<String, dynamic>> coachingAssignment(String id) async {
    return asMap((await dio.get('/api/coaching/assignments/$id')).data);
  }

  Future<Map<String, dynamic>> createCoachingAssignment(Map<String, dynamic> body) async {
    return asMap((await dio.post('/api/coaching/assignments', data: body)).data);
  }

  Future<Map<String, dynamic>> createCoachingAssignmentWithQuestionPdf({
    required Map<String, dynamic> fields,
    required List<int> pdfBytes,
    required String pdfFileName,
    List<int>? thumbnailBytes,
    String? thumbnailFileName,
  }) async {
    final form = FormData.fromMap({
      for (final entry in fields.entries)
        if (entry.value != null) entry.key: entry.value.toString(),
      'questionPdf': MultipartFile.fromBytes(pdfBytes, filename: pdfFileName),
      if (thumbnailBytes != null && thumbnailBytes.isNotEmpty && thumbnailFileName != null)
        'thumbnail': MultipartFile.fromBytes(thumbnailBytes, filename: thumbnailFileName),
    });
    return asMap((await dio.post('/api/coaching/assignments', data: form)).data);
  }

  Future<Map<String, dynamic>> submitCoachingAssignment(String id, String answerText) async {
    return asMap((await dio.post('/api/coaching/assignments/$id/submit', data: {'answerText': answerText})).data);
  }

  Future<Map<String, dynamic>> submitCoachingAssignmentPdf({
    required String assignmentId,
    required List<int> pdfBytes,
    required String pdfFileName,
  }) async {
    final form = FormData.fromMap({
      'answerPdf': MultipartFile.fromBytes(pdfBytes, filename: pdfFileName),
    });
    return asMap((await dio.post('/api/coaching/assignments/$assignmentId/submit', data: form)).data);
  }

  Future<Map<String, dynamic>> coachingAssignmentQuestionPdfUrl(String id) async {
    return asMap((await dio.get('/api/coaching/assignments/$id/question-pdf-url')).data);
  }

  Future<Map<String, dynamic>> coachingAssignmentAnswerPdfUrl(String id, {String? studentUserId}) async {
    return asMap((await dio.get(
      '/api/coaching/assignments/$id/answer-pdf-url',
      queryParameters: {if (studentUserId != null) 'studentUserId': studentUserId},
    )).data);
  }

  Future<List<Map<String, dynamic>>> coachingAssignmentSubmissions({String? assignmentId}) async {
    return asList((await dio.get(
      '/api/coaching/assignments/submissions',
      queryParameters: {if (assignmentId != null) 'assignmentId': assignmentId},
    )).data);
  }

  Future<List<Map<String, dynamic>>> coachingAssignmentResults() async {
    return asList((await dio.get('/api/coaching/assignments/results')).data);
  }

  Future<Map<String, dynamic>> gradeCoachingAssignment(
    String assignmentId,
    String studentUserId,
    int marks,
    String feedback,
  ) async {
    return asMap((await dio.post(
      '/api/coaching/assignments/$assignmentId/students/$studentUserId/grade',
      data: {'marks': marks, 'feedback': feedback},
    )).data);
  }

  Future<List<Map<String, dynamic>>> lmsMyLearning() async {
    return asList((await dio.get('/api/lms/my-learning')).data);
  }

  Future<void> lmsUpsertProgress({
    required String contentLibraryId,
    required int positionSeconds,
    required int watchedSeconds,
    required int completionPercent,
    required bool completed,
  }) async {
    await dio.post('/api/lms/progress', data: {
      'contentLibraryId': contentLibraryId,
      'positionSeconds': positionSeconds,
      'watchedSeconds': watchedSeconds,
      'completionPercent': completionPercent,
      'completed': completed,
    });
  }

  Future<Map<String, dynamic>> videoUploadPartUrls(String sessionId, List<int> partNumbers) async {
    return asMap((await dio.post('/api/videos/upload/part-urls', data: {
      'sessionId': sessionId,
      'partNumbers': partNumbers,
    })).data);
  }

  Future<Map<String, dynamic>> videoUploadStatus(String sessionId) async {
    return asMap((await dio.get('/api/videos/upload/$sessionId/status')).data);
  }

  Future<Map<String, dynamic>> resumeVideoUpload(String sessionId, {List<int>? partNumbers}) async {
    return asMap((await dio.post('/api/videos/upload/resume', data: {
      'sessionId': sessionId,
      if (partNumbers != null) 'partNumbers': partNumbers,
    })).data);
  }

  Future<Map<String, dynamic>> completeVideoUpload(String sessionId) async {
    return asMap((await dio.post('/api/videos/upload/complete', data: {'sessionId': sessionId})).data);
  }

  Future<void> abortVideoUpload(String sessionId) async {
    await dio.post('/api/videos/upload/abort', data: {'sessionId': sessionId});
  }

  /// Sends one multipart chunk through the API (Flutter web — avoids browser → MinIO CORS/host issues).
  Future<void> uploadVideoPartProxy(String sessionId, int partNumber, Uint8List chunk) async {
    await dio.put(
      '/api/videos/upload/$sessionId/parts/$partNumber',
      data: chunk,
      options: Options(
        contentType: 'application/octet-stream',
        headers: {Headers.contentLengthHeader: chunk.length},
        sendTimeout: const Duration(minutes: 30),
        receiveTimeout: const Duration(minutes: 5),
      ),
    );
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

  Future<Map<String, dynamic>> createOrder(String courseId, {String? planId}) async {
    return asMap((await dio.post('/api/coaching/payments/create-order', data: {
      'courseId': courseId,
      if (planId != null) 'planId': planId,
    })).data);
  }

  Future<Map<String, dynamic>> coursePricing(String courseId) async {
    return asMap((await dio.get('/api/coaching/courses/$courseId/pricing')).data);
  }

  Future<Map<String, dynamic>> enrollFreeCourse(String courseId) async {
    return asMap((await dio.post('/api/coaching/enrollments/checkout', data: {'courseId': courseId})).data);
  }

  Future<List<Map<String, dynamic>>> myPurchasedCourses() async {
    return asList((await dio.get('/api/coaching/enrollments/my-courses')).data);
  }

  Future<Map<String, dynamic>> createUpiIntent(String courseId, {String? planId}) async {
    return asMap((await dio.post('/api/coaching/payments/upi-intent', data: {
      'courseId': courseId,
      if (planId != null) 'planId': planId,
    })).data);
  }

  Future<Map<String, dynamic>> submitManualPayment({
    required String paymentId,
    required String utrNumber,
    String? receiptFileName,
    String? receiptNotes,
  }) async {
    return asMap((await dio.post('/api/coaching/payments/manual-submit', data: {
      'paymentId': paymentId,
      'utrNumber': utrNumber,
      if (receiptFileName != null) 'receiptFileName': receiptFileName,
      if (receiptNotes != null) 'receiptNotes': receiptNotes,
    })).data);
  }

  Future<Map<String, dynamic>> syncPayment(String paymentId) async {
    return asMap((await dio.post('/api/payments/$paymentId/sync')).data);
  }

  Future<void> cancelPayment(String paymentId) async {
    await dio.post('/api/payments/$paymentId/cancel');
  }

  Future<void> markPaymentFailed(String paymentId, String reason) async {
    await dio.post('/api/payments/$paymentId/failed', data: {'reason': reason});
  }

  Future<void> approvePayment(String paymentId, {String? remarks}) async {
    await dio.post('/api/admin/coaching/payments/$paymentId/approve', data: {'remarks': remarks});
  }

  Future<void> rejectPayment(String paymentId, {String? remarks}) async {
    await dio.post('/api/admin/coaching/payments/$paymentId/reject', data: {'remarks': remarks});
  }

  Future<void> refundPayment(String paymentId, {String? remarks}) async {
    await dio.post('/api/admin/coaching/payments/$paymentId/refund', data: {'remarks': remarks});
  }

  Future<void> verifyPayment(String orderId, String paymentId, String signature) async {
    await dio.post('/api/coaching/payments/verify', data: {'orderId': orderId, 'paymentId': paymentId, 'signature': signature});
  }

  Future<List<Map<String, dynamic>>> payments({required bool mine}) async {
    return asList((await dio.get(mine ? '/api/coaching/payments/my-payments' : '/api/admin/coaching/payments')).data);
  }

  Future<List<Map<String, dynamic>>> classes(String subjectId) async {
    return asList((await dio.get('/api/classes', queryParameters: {'subjectId': subjectId})).data);
  }

  Future<void> scheduleClass(Map<String, dynamic> body) async => dio.post('/api/classes', data: body);

  Future<void> updateLiveClass(String id, Map<String, dynamic> body) async => dio.put('/api/classes/$id', data: body);

  Future<Map<String, dynamic>> liveClassHub() async => asMap((await dio.get('/api/classes/hub')).data);

  Future<Map<String, dynamic>> liveClassCard(String id) async => asMap((await dio.get('/api/classes/$id/card')).data);

  Future<Map<String, dynamic>> startLiveClass(String id) async => asMap((await dio.post('/api/classes/$id/start')).data);

  Future<Map<String, dynamic>> pauseLiveClass(String id) async => asMap((await dio.post('/api/classes/$id/pause')).data);

  Future<Map<String, dynamic>> resumeLiveClass(String id) async => asMap((await dio.post('/api/classes/$id/resume')).data);

  Future<Map<String, dynamic>> endLiveClass(String id) async => asMap((await dio.post('/api/classes/$id/end')).data);

  Future<Map<String, dynamic>> cancelLiveClass(String id) async => asMap((await dio.post('/api/classes/$id/cancel')).data);

  Future<void> leaveLiveClass(String id) async {
    await dio.post('/api/classes/$id/leave');
  }

  Future<Map<String, dynamic>> setLiveClassChat(String id, bool enabled) async =>
      asMap((await dio.patch('/api/classes/$id/chat', queryParameters: {'enabled': enabled})).data);

  Future<List<Map<String, dynamic>>> liveClassMessages(String id) async =>
      asList((await dio.get('/api/classes/$id/messages')).data);

  Future<List<Map<String, dynamic>>> liveClassMyMessages(String id) async =>
      asList((await dio.get('/api/classes/$id/messages/my')).data);

  Future<Map<String, dynamic>> sendLiveClassMessage(String id, String message) async =>
      asMap((await dio.post('/api/classes/$id/messages', data: {'message': message})).data);

  Future<Map<String, dynamic>> replyLiveClassMessage(String id, String messageId, String message) async =>
      asMap((await dio.post('/api/classes/$id/messages/$messageId/reply', data: {'message': message})).data);

  Future<List<Map<String, dynamic>>> liveClassAttendance(String id) async =>
      asList((await dio.get('/api/classes/$id/attendance')).data);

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

  /// Quizzes across enrolled / assigned courses.
  Future<List<Map<String, dynamic>>> allQuizzes() async {
    try {
      final rows = asList((await dio.get('/api/quizzes')).data);
      return rows.map((row) => Map<String, dynamic>.from(row)).toList();
    } catch (_) {}
    final courseRows = session.role == 'STUDENT' || session.role == 'TEACHER'
        ? await myCourses()
        : await courses();
    final found = <Map<String, dynamic>>[];
    for (final row in courseRows) {
      final courseId = row['id']?.toString();
      if (courseId == null) continue;
      try {
        final detail = await course(courseId);
        final subjects = (detail['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map));
        for (final subject in subjects) {
          final subjectId = subject['id']?.toString();
          if (subjectId == null) continue;
          try {
            final quizRows = await quizzes(subjectId);
            for (final quiz in quizRows) {
              found.add({
                ...Map<String, dynamic>.from(quiz),
                'courseTitle': detail['title'] ?? row['title'] ?? quiz['courseTitle'],
                'subjectTitle': subject['title'] ?? quiz['subjectTitle'],
                'subjectId': subjectId,
              });
            }
          } catch (_) {}
        }
      } catch (_) {}
    }
    return found;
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

  Future<List<Map<String, dynamic>>> teacherChatRoster() async => asList((await dio.get('/api/teacher-chat/roster')).data);

  Future<Map<String, dynamic>> teacherChatUnread() async => asMap((await dio.get('/api/teacher-chat/unread')).data);

  Future<List<Map<String, dynamic>>> teacherChatMessages(String withUserId) async {
    return asList((await dio.get('/api/teacher-chat/messages', queryParameters: {'withUserId': withUserId})).data);
  }

  Future<Map<String, dynamic>> sendTeacherChat(String withUserId, String body) async {
    return asMap((await dio.post('/api/teacher-chat/messages', data: {'withUserId': withUserId, 'body': body})).data);
  }

  Future<List<Map<String, dynamic>>> teacherSubjects(String id) async => asList((await dio.get('/api/school/teachers/$id/subjects')).data);

  Future<void> addTeacherSubject(String id, String subjectName, String className) async {
    await dio.post('/api/school/teachers/$id/subjects', data: {'subjectName': subjectName, 'className': className});
  }

  Future<void> deleteTeacherSubject(String id) async => dio.delete('/api/school/subjects/$id');

  Future<List<Map<String, dynamic>>> allClassPeriods() async => asList((await dio.get('/api/school/periods')).data);

  Future<List<Map<String, dynamic>>> classPeriods(String id) async => asList((await dio.get('/api/school/teachers/$id/periods')).data);

  Future<void> addClassPeriod(
    String id,
    String subjectName,
    String className,
    String startTime,
    String endTime, {
    String? sectionName,
    String? days,
    String? room,
  }) async {
    await dio.post('/api/school/teachers/$id/periods', data: {
      'subjectName': subjectName,
      'className': className,
      'startTime': startTime,
      'endTime': endTime,
      if (sectionName != null && sectionName.isNotEmpty) 'sectionName': sectionName,
      if (days != null && days.isNotEmpty) 'days': days,
      if (room != null && room.isNotEmpty) 'room': room,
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

  Future<List<Map<String, dynamic>>> myClassCatalogBatches() async {
    final raw = (await dio.get('/api/school/class-catalog/batches/mine')).data;
    return (raw as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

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

  Future<List<Map<String, dynamic>>> classCatalogSubjectChapters(String subjectId) async =>
      asList((await dio.get('/api/school/class-catalog/subjects/$subjectId/chapters')).data);

  Future<Map<String, dynamic>> patchClassCatalogSubjectTitle(String subjectId, String subjectName) async =>
      asMap((await dio.patch('/api/school/class-catalog/subjects/$subjectId/title', data: {'subjectName': subjectName})).data);

  Future<Map<String, dynamic>> addClassCatalogSubjectChapter(String subjectId, String title) async =>
      asMap((await dio.post('/api/school/class-catalog/subjects/$subjectId/chapters', data: {'title': title})).data);

  Future<Map<String, dynamic>> updateClassCatalogSubjectChapter(String chapterId, String title) async =>
      asMap((await dio.put('/api/school/class-catalog/subject-chapters/$chapterId', data: {'title': title})).data);

  Future<void> deleteClassCatalogSubjectChapter(String chapterId) async {
    await dio.delete('/api/school/class-catalog/subject-chapters/$chapterId');
  }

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

  Future<void> assignStudentCatalogSubjects(String studentUserId, List<String> subjectIds, {String? sectionId}) async {
    await dio.post('/api/school/class-catalog/students/$studentUserId/subjects', data: {
      'subjectIds': subjectIds,
      if (sectionId != null) 'sectionId': sectionId,
    });
  }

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

  Future<Map<String, dynamic>> classCatalogBatchAssignments(String sectionId) async =>
      asMap((await dio.get('/api/school/class-catalog/sections/$sectionId/assignments')).data);

  Future<Map<String, dynamic>> assignClassCatalogBatchMembers(
    String sectionId, {
    required List<String> teacherIds,
    required List<String> studentUserIds,
    List<String>? studentPhones,
  }) async {
    return asMap((await dio.post('/api/school/class-catalog/sections/$sectionId/assign-members', data: {
      'teacherIds': teacherIds,
      'studentUserIds': studentUserIds,
      if (studentPhones != null && studentPhones.isNotEmpty) 'studentPhones': studentPhones,
    })).data);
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

  Future<Map<String, dynamic>> studentProfile(String id) async =>
      asMap((await dio.get('/api/school/students/manage/$id')).data);

  Future<Map<String, dynamic>> studentProfileByUser(String userId) async =>
      asMap((await dio.get('/api/school/students/manage/by-user/$userId')).data);

  Future<Map<String, dynamic>> updateStudentStatus(String id, String status) async =>
      asMap((await dio.put('/api/school/students/manage/$id/status', data: {'status': status})).data);

  Future<void> promoteClassCatalogEnrollment(String enrollmentId, String toClassId, {String? toSectionId}) async {
    await dio.post('/api/school/class-catalog/enrollments/$enrollmentId/promote', data: {
      'toClassId': toClassId,
      if (toSectionId != null) 'toSectionId': toSectionId,
    });
  }

  Future<List<Map<String, dynamic>>> promoteClassCatalogClass(String classId, String toClassId, {String? toSectionId}) async =>
      asList((await dio.post('/api/school/class-catalog/classes/$classId/promote', data: {
        'toClassId': toClassId,
        if (toSectionId != null) 'toSectionId': toSectionId,
      })).data);

  Future<void> withdrawClassCatalogEnrollment(String enrollmentId) async {
    await dio.post('/api/school/class-catalog/enrollments/$enrollmentId/withdraw');
  }

  Future<Map<String, dynamic>> schoolStudentPortal() async =>
      asMap((await dio.get('/api/school/student/portal')).data);

  Future<List<Map<String, dynamic>>> schoolStudentActivities({String? category, String? status}) async =>
      asList((await dio.get('/api/school/student/activities', queryParameters: {
        if (category != null) 'category': category,
        if (status != null) 'status': status,
      })).data);

  Future<List<Map<String, dynamic>>> schoolStudentCalendar() async =>
      asList((await dio.get('/api/school/student/calendar')).data);

  Future<List<Map<String, dynamic>>> schoolStudentNotifications() async =>
      asList((await dio.get('/api/school/student/notifications')).data);

  Future<void> readSchoolStudentNotification(String id) async =>
      dio.post('/api/school/student/notifications/$id/read');

  Future<void> readAllSchoolStudentNotifications() async =>
      dio.post('/api/school/student/notifications/read-all');

  Future<void> archiveSchoolStudentNotification(String id) async =>
      dio.delete('/api/school/student/notifications/$id');

  Future<List<Map<String, dynamic>>> schoolStudentLeave() async =>
      asList((await dio.get('/api/school/student/leave')).data);

  Future<Map<String, dynamic>> applySchoolStudentLeave(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/student/leave', data: body)).data);

  Future<List<Map<String, dynamic>>> schoolHomework() async {
    try {
      return asList((await dio.get('/api/school/ops/homework')).data);
    } on DioException catch (err) {
      final code = err.response?.statusCode;
      if (code == null || code == 404 || code >= 500) return [];
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createSchoolHomework(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/ops/homework', data: body)).data);

  Future<Map<String, dynamic>> submitSchoolHomework(String id, String answerText) async =>
      asMap((await dio.post('/api/school/ops/homework/$id/submit', data: {'answerText': answerText})).data);

  Future<List<Map<String, dynamic>>> schoolHomeworkSubmissions(String id) async =>
      asList((await dio.get('/api/school/ops/homework/$id/submissions')).data);

  Future<void> gradeSchoolHomework(String homeworkId, String studentUserId, int marks, String remarks) async {
    await dio.post('/api/school/ops/homework/$homeworkId/students/$studentUserId/grade', data: {
      'marks': marks,
      'remarks': remarks,
    });
  }

  Future<void> closeSchoolHomework(String id) async => dio.post('/api/school/ops/homework/$id/close');

  Future<List<Map<String, dynamic>>> schoolEvents({String? from, String? to}) async =>
      asList((await dio.get('/api/school/ops/events', queryParameters: {
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      })).data);

  Future<Map<String, dynamic>> createSchoolEvent(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/ops/events', data: body)).data);

  Future<void> deleteSchoolEvent(String id) async => dio.delete('/api/school/ops/events/$id');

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

  Future<Map<String, dynamic>> hrmCampusSite() async => asMap((await dio.get('/api/school/hrm/site')).data);

  Future<Map<String, dynamic>> hrmSaveCampusSite({
    required String schoolName,
    required double latitude,
    required double longitude,
    required int radiusMeters,
  }) async {
    return asMap((await dio.post('/api/school/hrm/site', data: {
      'schoolName': schoolName,
      'latitude': latitude,
      'longitude': longitude,
      'radiusMeters': radiusMeters,
    })).data);
  }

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

  Future<Map<String, dynamic>> hrmClockOut({double? latitude, double? longitude}) async =>
      asMap((await dio.post('/api/school/hrm/attendance/out', data: {
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      })).data);

  Future<void> hrmMarkPresent(String day) async {
    await dio.post('/api/school/hrm/attendance/mark-present', data: {'day': day});
  }

  Future<void> hrmAdjustAttendance({required String day, required String inTime, String? outTime, String? note}) async {
    await dio.post('/api/school/hrm/attendance/adjust', data: {
      'day': day,
      'inTime': inTime,
      if (outTime != null && outTime.isNotEmpty) 'outTime': outTime,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  Future<Map<String, dynamic>> hrmLeave() async => asMap((await dio.get('/api/school/hrm/leave')).data);

  Future<void> requestLeave(
    String leaveType,
    String fromDate,
    String toDate,
    String reason, {
    String duration = 'FULL',
    String contactDetails = '',
    String handoverNotes = '',
  }) async {
    await dio.post('/api/school/hrm/leave', data: {
      'leaveType': leaveType,
      'fromDate': fromDate,
      'toDate': toDate,
      if (reason.isNotEmpty) 'reason': reason,
      'duration': duration,
      if (contactDetails.isNotEmpty) 'contactDetails': contactDetails,
      if (handoverNotes.isNotEmpty) 'handoverNotes': handoverNotes,
    });
  }

  Future<Map<String, dynamic>> hrmAdminOverview() async => asMap((await dio.get('/api/school/hrm/admin/overview')).data);

  Future<Map<String, dynamic>> hrmAdminDaily({String? day}) async =>
      asMap((await dio.get('/api/school/hrm/admin/attendance', queryParameters: {if (day != null) 'day': day})).data);

  Future<Map<String, dynamic>> hrmAdminMonth(int year, int month) async =>
      asMap((await dio.get('/api/school/hrm/admin/attendance/month', queryParameters: {'year': year, 'month': month})).data);

  Future<Map<String, dynamic>> hrmAdminLeaveCalendar(int year, int month) async =>
      asMap((await dio.get('/api/school/hrm/admin/leave-calendar', queryParameters: {'year': year, 'month': month})).data);

  Future<List<Map<String, dynamic>>> hrmAdminCorrections() async =>
      asList((await dio.get('/api/school/hrm/admin/corrections')).data);

  Future<List<Map<String, dynamic>>> hrmMyCorrections() async =>
      asList((await dio.get('/api/school/hrm/attendance/corrections')).data);

  Future<void> hrmRequestCorrection(String day, {String? inTime, String? outTime, String reason = ''}) async {
    await dio.post('/api/school/hrm/attendance/correction', data: {
      'day': day,
      if (inTime != null && inTime.isNotEmpty) 'requestedIn': inTime,
      if (outTime != null && outTime.isNotEmpty) 'requestedOut': outTime,
      if (reason.isNotEmpty) 'reason': reason,
    });
  }

  Future<void> hrmDecideCorrection(String id, String status, String remarks) async {
    await dio.post('/api/school/hrm/admin/corrections/$id/decision', data: {
      'status': status,
      if (remarks.isNotEmpty) 'remarks': remarks,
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

  Future<void> hrmLeaveAdminRevise(String id, String remarks) async {
    await dio.post('/api/school/hrm/leave-admin/$id/revise', data: {'remarks': remarks});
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

  Future<Map<String, dynamic>> assignmentTimetable({String? className, String? teacherId}) async {
    try {
      return asMap((await dio.get('/api/school/assignments/timetable', queryParameters: {
        if (className != null && className.isNotEmpty) 'className': className,
        if (teacherId != null && teacherId.isNotEmpty) 'teacherId': teacherId,
      })).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      try {
        return _timetableFromPeriods(await allClassPeriods(), className: className, teacherId: teacherId);
      } catch (_) {
        throw err;
      }
    }
  }

  Future<Map<String, dynamic>> saveAssignment(Map<String, dynamic> body) async {
    final payload = {
      ...body,
      if (body['startTime'] is String) 'startTime': _padClock(body['startTime'] as String),
      if (body['endTime'] is String) 'endTime': _padClock(body['endTime'] as String),
    };
    try {
      return asMap((await dio.post('/api/school/assignments', data: payload)).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      await addClassPeriod(
        payload['teacherId'].toString(),
        payload['subjectName'] as String,
        payload['className'] as String,
        payload['startTime'] as String,
        payload['endTime'] as String,
        sectionName: payload['sectionName'] as String?,
        days: payload['days'] as String?,
        room: payload['room'] as String?,
      );
      return {'saved': true, 'message': 'Assigned'};
    }
  }

  Future<Map<String, dynamic>> rescheduleAssignment(String id, Map<String, dynamic> body) async {
    final payload = {
      ...body,
      if (body['startTime'] is String) 'startTime': _padClock(body['startTime'] as String),
      if (body['endTime'] is String) 'endTime': _padClock(body['endTime'] as String),
    };
    try {
      return asMap((await dio.post('/api/school/assignments/$id/reschedule', data: payload)).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      throw err;
    }
  }

  Future<void> removeAssignment(String id) async {
    try {
      await dio.delete('/api/school/assignments/$id');
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      await deleteClassPeriod(id);
    }
  }

  Future<List<Map<String, dynamic>>> assignmentHistory(String id) async =>
      asList((await dio.get('/api/school/assignments/$id/history')).data);

  Future<List<Map<String, dynamic>>> availableClasses() async {
    try {
      return asList((await dio.get('/api/school/assignments/available')).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      return _availableFromCatalog();
    }
  }

  Future<Map<String, dynamic>> requestAvailableClass(Map<String, dynamic> body) async =>
      asMap((await dio.post('/api/school/assignments/available/request', data: body)).data);

  Future<List<Map<String, dynamic>>> assignmentRequests() async {
    try {
      return asList((await dio.get('/api/school/assignments/requests')).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      return [];
    }
  }

  Future<Map<String, dynamic>> reviewAssignmentRequest(String id, String decision, {String? note}) async =>
      asMap((await dio.post('/api/school/assignments/requests/$id/review', data: {
        'decision': decision,
        if (note != null) 'note': note,
      })).data);

  Future<Map<String, dynamic>> assignmentSettings() async {
    try {
      return asMap((await dio.get('/api/school/assignments/settings')).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      return {
        'allowSelfAssign': true,
        'requireAdminApproval': true,
        'maxClassesPerTeacher': 8,
        'maxHoursPerDay': 6,
      };
    }
  }

  Future<Map<String, dynamic>> saveAssignmentSettings(Map<String, dynamic> body) async {
    try {
      return asMap((await dio.put('/api/school/assignments/settings', data: body)).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      return {
        'allowSelfAssign': body['allowSelfAssign'] ?? true,
        'requireAdminApproval': body['requireAdminApproval'] ?? true,
        'maxClassesPerTeacher': body['maxClassesPerTeacher'] ?? 8,
        'maxHoursPerDay': body['maxHoursPerDay'] ?? 6,
      };
    }
  }

  Future<List<Map<String, dynamic>>> _availableFromCatalog() async {
    final classes = await classCatalogClasses();
    List<Map<String, dynamic>> periods = [];
    try {
      periods = await allClassPeriods();
    } catch (_) {}
    final covered = <String>{
      for (final row in periods)
        '${row['className']}|${row['sectionName']}|${row['subjectName']}'.toLowerCase(),
    };
    final rows = <Map<String, dynamic>>[];
    for (final grade in classes) {
      final classId = grade['id']?.toString();
      if (classId == null) continue;
      final className = grade['name']?.toString() ?? 'Class';
      List<Map<String, dynamic>> sections = [];
      List<Map<String, dynamic>> subjects = [];
      try {
        sections = await classCatalogSections(classId);
        subjects = await classCatalogSubjects(classId);
      } catch (_) {
        continue;
      }
      for (final subject in subjects) {
        for (final section in sections) {
          final sectionName = section['name']?.toString() ?? '';
          final subjectName = subject['subjectName']?.toString() ?? '';
          if (covered.contains('$className|$sectionName|$subjectName'.toLowerCase()) ||
              covered.contains('$className-$sectionName|$subjectName'.toLowerCase())) {
            continue;
          }
          rows.add({
            'className': className,
            'sectionName': sectionName,
            'subjectName': subjectName,
            'classId': classId,
            'sectionId': section['id'],
            'subjectId': subject['id'],
            'suggestedStart': '09:00',
            'suggestedEnd': '10:00',
            'eligible': true,
          });
        }
      }
    }
    return rows;
  }

  Future<List<Map<String, dynamic>>> classPerformance() async {
    try {
      return asList((await dio.get('/api/school/assignments/performance')).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      return _performanceFromCatalog();
    }
  }

  Future<Map<String, dynamic>> classPerformanceDetail(String studentId, {String? subject}) async {
    try {
      return asMap((await dio.get('/api/school/assignments/performance/$studentId', queryParameters: {
        if (subject != null && subject.isNotEmpty) 'subject': subject,
      })).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err) && err.response?.statusCode != 404) rethrow;
      return _performanceDetailFromNotes(studentId, subject);
    }
  }

  Future<Map<String, dynamic>> updateClassPerformance(Map<String, dynamic> body) async {
    try {
      return asMap((await dio.put('/api/school/assignments/performance', data: body)).data);
    } on DioException catch (err) {
      if (!_assignmentApiDown(err)) rethrow;
      final marks = body['testMarks'] is int ? body['testMarks'] as int : int.tryParse('${body['testMarks'] ?? ''}');
      final max = body['testMax'] is int ? body['testMax'] as int : int.tryParse('${body['testMax'] ?? ''}') ?? 100;
      final band = _bandFromMarks(marks, max);
      final payload = {
        ...body,
        'testMarks': marks,
        'testMax': max,
        'performanceBand': body['performanceBand'] ?? band,
        'homeworkStatus': (body['homeworkStatus']?.toString().isNotEmpty == true) ? body['homeworkStatus'] : 'PENDING',
      };
      try {
        await addPerformance(
          body['studentUserId'].toString(),
          'FL_CLASS_PERF:${jsonEncode(payload)}',
          _ratingFromMarks(marks, max),
        );
      } catch (_) {
        throw err;
      }
      return payload;
    }
  }

  Future<List<Map<String, dynamic>>> _performanceFromCatalog() async {
    var students = <Map<String, dynamic>>[];
    try {
      final page = await studentManagementSearch(size: 100);
      students = [
        for (final item in page['items'] as List? ?? [])
          if (item is Map)
            {
              'userId': item['userId'],
              'fullName': item['fullName'],
              'className': item['className'],
              'section': item['section'],
              'attendancePercent': item['attendancePercent'],
            },
      ];
    } catch (_) {
      try {
        final classes = await classCatalogClasses();
        for (final grade in classes) {
          final classId = grade['id']?.toString();
          if (classId == null) continue;
          try {
            final data = await classCatalogStudentsPage(classId, size: 100);
            for (final item in data['content'] as List? ?? []) {
              if (item is! Map) continue;
              students.add({
                'userId': item['studentUserId'],
                'fullName': item['studentName'],
                'className': item['className'] ?? grade['name'],
                'section': item['sectionName'],
                'attendancePercent': null,
              });
            }
          } catch (_) {}
        }
      } catch (_) {}
    }
    List<Map<String, dynamic>> subjectRows = [];
    try {
      subjectRows = await classCatalogAllSubjects();
    } catch (_) {}
    List<Map<String, dynamic>> periods = [];
    try {
      periods = await allClassPeriods();
    } catch (_) {}
    final rows = <Map<String, dynamic>>[];
    for (final student in students) {
      final userId = student['userId']?.toString();
      final name = student['fullName']?.toString() ?? 'Student';
      final className = student['className']?.toString() ?? '';
      final section = student['section']?.toString() ?? '';
      final attendance = student['attendancePercent'];
      var classSubjects = subjectRows
          .where((row) => (row['className']?.toString() ?? '').toLowerCase() == className.toLowerCase())
          .toList();
      if (classSubjects.isEmpty) {
        classSubjects = periods
            .where((row) =>
                className.isNotEmpty &&
                '${row['className']} ${row['sectionName'] ?? ''}'.toLowerCase().contains(className.toLowerCase()))
            .toList();
      }
      final saved = <String, Map<String, dynamic>>{};
      if (userId != null) {
        try {
          for (final note in await personPerformance(userId)) {
            final parsed = _parseClassPerfNote(note['note']?.toString());
            if (parsed == null) continue;
            saved.putIfAbsent(parsed['subjectName']?.toString() ?? '', () => parsed);
          }
        } catch (_) {}
      }
      if (classSubjects.isEmpty) {
        rows.add(_perfRow(userId, name, className, section, 'General', attendance, saved['General'] ?? saved['']));
        continue;
      }
      final seen = <String>{};
      for (final subject in classSubjects) {
        final subjectName = subject['subjectName']?.toString() ?? 'Subject';
        if (!seen.add(subjectName.toLowerCase())) continue;
        rows.add(_perfRow(userId, name, className, section, subjectName, attendance, saved[subjectName]));
      }
    }
    return rows;
  }

  Future<Map<String, dynamic>> _performanceDetailFromNotes(String studentId, String? subject) async {
    List<Map<String, dynamic>> notes = [];
    try {
      notes = await personPerformance(studentId);
    } catch (_) {}
    Map<String, dynamic>? current;
    final history = <Map<String, dynamic>>[];
    for (final note in notes) {
      final parsed = _parseClassPerfNote(note['note']?.toString());
      if (parsed == null) continue;
      if (subject != null &&
          subject.isNotEmpty &&
          (parsed['subjectName']?.toString() ?? '').toLowerCase() != subject.toLowerCase()) {
        continue;
      }
      current ??= parsed;
      history.add({
        'fieldName': 'update',
        'newValue':
            '${parsed['testMarks'] ?? '—'} · ${parsed['homeworkStatus'] ?? ''} · ${parsed['remarks'] ?? ''}'.trim(),
        'previousValue': null,
        'teacherName': 'Teacher',
        'createdAt': note['createdAt'],
      });
    }
    return {
      'summary': current ?? {},
      'improvementAreas': current?['improvementAreas'],
      'history': history,
    };
  }

  Map<String, dynamic> _perfRow(
    String? userId,
    String name,
    String className,
    String section,
    String subjectName,
    Object? attendance,
    Map<String, dynamic>? saved,
  ) {
    return {
      'id': saved?['id'],
      'studentUserId': userId,
      'studentName': name,
      'className': className,
      'sectionName': saved?['sectionName'] ?? section,
      'subjectName': subjectName,
      'attendancePercent': saved?['attendancePercent'] ?? attendance,
      'testMarks': saved?['testMarks'],
      'testMax': saved?['testMax'] ?? 100,
      'homeworkStatus': saved?['homeworkStatus'] ?? 'PENDING',
      'performanceBand': saved?['performanceBand'] ?? '—',
      'remarks': saved?['remarks'],
      'improvementAreas': saved?['improvementAreas'],
    };
  }

  Map<String, dynamic>? _parseClassPerfNote(String? note) {
    const prefix = 'FL_CLASS_PERF:';
    if (note == null || !note.startsWith(prefix)) return null;
    try {
      return asMap(jsonDecode(note.substring(prefix.length)));
    } catch (_) {
      return null;
    }
  }

  String _bandFromMarks(int? marks, int max) {
    if (marks == null || max <= 0) return '—';
    final pct = (marks * 100 / max).round();
    if (pct >= 90) return 'Excellent';
    if (pct >= 75) return 'Good';
    if (pct >= 50) return 'Average';
    return 'Needs improvement';
  }

  int _ratingFromMarks(int? marks, int max) {
    if (marks == null || max <= 0) return 3;
    final pct = (marks * 100 / max).round();
    if (pct >= 90) return 5;
    if (pct >= 75) return 4;
    if (pct >= 50) return 3;
    if (pct >= 35) return 2;
    return 1;
  }

  String _name(String path) => path.split(Platform.pathSeparator).last;

  bool _assignmentApiDown(DioException err) {
    final code = err.response?.statusCode;
    return code == null || code == 404 || code >= 500;
  }

  String _padClock(String raw) {
    final match = RegExp(r'(\d{1,2})\s*[:.]\s*(\d{2})').firstMatch(raw.trim());
    if (match == null) return raw.trim();
    return '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
  }

  Map<String, dynamic> _timetableFromPeriods(
    List<Map<String, dynamic>> periods, {
    String? className,
    String? teacherId,
  }) {
    var rows = [
      for (final row in periods) Map<String, dynamic>.from(row),
    ];
    if (className != null && className.trim().isNotEmpty) {
      final needle = className.trim().toLowerCase();
      rows = rows
          .where((row) => '${row['className']} ${row['sectionName'] ?? ''}'.toLowerCase().contains(needle))
          .toList();
    }
    if (teacherId != null && teacherId.trim().isNotEmpty) {
      rows = rows.where((row) => row['teacherId']?.toString() == teacherId).toList();
    }
    rows.sort((a, b) => '${a['startTime']}'.compareTo('${b['startTime']}'));
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
    final byStart = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      byStart.putIfAbsent('${row['startTime']}|${row['endTime']}', () => []).add(row);
    }
    final slots = <Map<String, dynamic>>[];
    var index = 1;
    for (final entry in byStart.entries) {
      final times = entry.key.split('|');
      slots.add({
        'label': '$index',
        'startTime': times.first,
        'endTime': times.length > 1 ? times[1] : '',
        'cellsByDay': [
          for (final day in days) _cellForDay(entry.value, day),
        ],
      });
      index += 1;
    }
    return {
      'stats': {
        'totalPeriods': rows.length,
        'totalTeachers': rows.map((row) => row['teacherId']).toSet().length,
        'totalRooms': rows
            .map((row) => row['room'])
            .where((room) => room != null && room.toString().trim().isNotEmpty)
            .toSet()
            .length,
        'substitutionsToday': 0,
        'conflicts': 0,
        'publishedStatus': 'Published',
      },
      'days': days,
      'slots': slots,
      'assignments': rows,
    };
  }

  Map<String, dynamic> _cellForDay(List<Map<String, dynamic>> rows, String day) {
    Map<String, dynamic>? match;
    for (final row in rows) {
      final days = (row['days']?.toString() ?? 'MON,TUE,WED,THU,FRI,SAT').toUpperCase();
      if (days.contains(day)) {
        match = row;
        break;
      }
    }
    if (match == null) return {'kind': 'EMPTY', 'substitution': false};
    return {
      'id': match['id'],
      'subjectName': match['subjectName'],
      'teacherName': match['teacherName'],
      'className': match['className'],
      'sectionName': match['sectionName'],
      'room': match['room'],
      'startTime': match['startTime'],
      'endTime': match['endTime'],
      'kind': 'LECTURE',
      'substitution': false,
    };
  }
}

final apiProvider = Provider<Api>((ref) => Api(ref.read(sessionProvider)));
