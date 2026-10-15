import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    String? folderId,
    List<int>? bytes,
    String? filename,
    String? description,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
    void Function(int sent, int total)? onProgress,
  }) async {
    final MultipartFile file = bytes != null
        ? MultipartFile.fromBytes(bytes, filename: filename ?? 'file')
        : await MultipartFile.fromFile(path, filename: filename ?? _name(path));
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
      options: Options(sendTimeout: const Duration(minutes: 20), receiveTimeout: const Duration(minutes: 20)),
    );
    return asMap(response.data);
  }

  Future<List<Map<String, dynamic>>> videos() async => asList((await dio.get('/api/materials/videos')).data);

  Future<List<Map<String, dynamic>>> menus({String? parentId}) async {
    return asList((await dio.get('/api/menus', queryParameters: {if (parentId != null) 'parentId': parentId})).data);
  }

  Future<List<Map<String, dynamic>>> menuOptions() async => asList((await dio.get('/api/menus/options')).data);

  Future<List<Map<String, dynamic>>> syllabus() async => asList((await dio.get('/api/menus/syllabus')).data);

  Future<Map<String, dynamic>> menu(String id) async => asMap((await dio.get('/api/menus/$id')).data);

  Future<List<Map<String, dynamic>>> menuActivity(String id) async => asList((await dio.get('/api/menus/$id/activity')).data);

  Future<void> deleteMenu(String id) async => dio.delete('/api/menus/$id');

  Future<Map<String, dynamic>> createMenu({
    String? parentId,
    required String name,
    String? description,
    String? className,
    required bool showDescription,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
  }) async {
    MultipartFile? image;
    if (imageBytes != null) {
      image = MultipartFile.fromBytes(imageBytes, filename: imageName ?? 'cover.jpg');
    } else if (imagePath != null && imagePath.isNotEmpty) {
      image = await MultipartFile.fromFile(imagePath, filename: imageName ?? _name(imagePath));
    }
    final response = await dio.post('/api/menus', data: FormData.fromMap({
      'name': name,
      'showDescription': showDescription,
      if (description != null && description.isNotEmpty) 'description': description,
      if (className != null && className.isNotEmpty) 'className': className,
      if (parentId != null) 'parentId': parentId,
      if (image != null) 'image': image,
    }));
    return asMap(response.data);
  }

  Future<Map<String, dynamic>> uploadMenuFile(
    String menuId,
    String title,
    String path, {
    List<int>? bytes,
    String? filename,
    String? description,
    String? imagePath,
    List<int>? imageBytes,
    String? imageName,
  }) async {
    final MultipartFile file = bytes != null
        ? MultipartFile.fromBytes(bytes, filename: filename ?? 'file')
        : await MultipartFile.fromFile(path, filename: filename ?? _name(path));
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
      options: Options(sendTimeout: const Duration(minutes: 20), receiveTimeout: const Duration(minutes: 20)),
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

  Future<void> uploadRecording(String subjectId, String title, String path) async {
    await dio.post('/api/recordings', data: FormData.fromMap({
      'subjectId': subjectId,
      'title': title,
      'file': await MultipartFile.fromFile(path, filename: _name(path)),
    }));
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

  Future<Map<String, dynamic>?> studentClass(String id) async {
    final data = (await dio.get('/api/school/students/$id/class')).data;
    if (data == null || data == '') return null;
    return asMap(data);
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

  Future<Map<String, dynamic>> hrmClockIn() async => asMap((await dio.post('/api/school/hrm/attendance/in')).data);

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
