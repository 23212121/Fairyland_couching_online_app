import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'session_activity.dart';

class Session extends ChangeNotifier {
  Session() {
    bootstrap();
  }

  static const idleLimit = Duration(minutes: 15);
  static const _storage = FlutterSecureStorage();
  static const _webKeys = [
    'access',
    'refresh',
    'userId',
    'name',
    'email',
    'role',
    'studentType',
    'publicId',
    'last_activity_ms',
  ];

  String apiBase = kIsWeb || defaultTargetPlatform == TargetPlatform.iOS
      ? 'http://localhost:9080'
      : 'http://10.0.2.2:9080';
  String? accessToken;
  String? refreshToken;
  String? userId;
  String? fullName;
  String? email;
  String? role;
  String? studentType;
  String? publicId;
  /// [AppPortal.school] or [AppPortal.coaching] — which UI the user signed into.
  String? activePortal;
  bool ready = false;
  DateTime? lastActivity;
  DateTime? _lastActivityPersist;

  bool get signedIn => accessToken != null && role != null;

  bool get idleExpired {
    if (!signedIn || VideoPlayback.isPlaying) return false;
    final last = lastActivity;
    if (last == null) return false;
    return DateTime.now().difference(last) >= idleLimit;
  }

  void markReady() {
    if (ready) return;
    ready = true;
    notifyListeners();
  }

  Future<void> bootstrap() async {
    try {
      await _load().timeout(const Duration(seconds: 4));
    } catch (_) {
      // Stay signed out rather than hanging on the splash screen.
    } finally {
      ready = true;
      notifyListeners();
    }
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    apiBase = prefs.getString('api_base') ?? apiBase;
    activePortal = prefs.getString('active_portal');
    if (kIsWeb) {
      accessToken = _nonEmpty(prefs.getString('access'));
      refreshToken = _nonEmpty(prefs.getString('refresh'));
      userId = _nonEmpty(prefs.getString('userId'));
      fullName = _nonEmpty(prefs.getString('name'));
      email = _nonEmpty(prefs.getString('email'));
      role = _nonEmpty(prefs.getString('role'));
      studentType = _nonEmpty(prefs.getString('studentType'));
      publicId = _nonEmpty(prefs.getString('publicId'));
      final lastMs = prefs.getInt('last_activity_ms');
      lastActivity = lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs);
    } else {
      accessToken = await _read('access');
      refreshToken = await _read('refresh');
      userId = await _read('userId');
      fullName = await _read('name');
      email = await _read('email');
      role = await _read('role');
      studentType = await _read('studentType');
      publicId = await _read('publicId');
      final lastMs = prefs.getInt('last_activity_ms');
      lastActivity = lastMs == null ? null : DateTime.fromMillisecondsSinceEpoch(lastMs);
    }
    if (signedIn && idleExpired) {
      await clear();
    } else if (signedIn) {
      await touchActivity();
    }
  }

  String? _nonEmpty(String? value) {
    if (value == null || value.isEmpty) return null;
    return value;
  }

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return null;
    }
  }

  Future<void> setActivePortal(String portal) async {
    activePortal = portal;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 3));
      await prefs.setString('active_portal', portal);
    } catch (_) {}
  }

  Future<void> setApiBase(String value) async {
    apiBase = value.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base', apiBase);
    notifyListeners();
  }

  Future<void> applyAuth(Map<String, dynamic> data) async {
    final access = data['accessToken']?.toString();
    final refresh = data['refreshToken']?.toString();
    final roleValue = data['role']?.toString();
    if (access == null || refresh == null || roleValue == null) {
      throw StateError('Login response missing token or role');
    }
    accessToken = access;
    refreshToken = refresh;
    userId = data['userId']?.toString();
    fullName = data['fullName']?.toString();
    email = data['email']?.toString();
    role = roleValue;
    studentType = data['studentType']?.toString();
    publicId = data['publicId']?.toString();
    notifyListeners();
    try {
      await _persistTokens().timeout(const Duration(seconds: 4));
      await touchActivity(forcePersist: true);
    } catch (_) {}
  }

  Future<void> touchActivity({bool forcePersist = false}) async {
    if (!signedIn) return;
    lastActivity = DateTime.now();
    await persistActivity(force: forcePersist);
  }

  Future<void> persistActivity({bool force = false}) async {
    if (!signedIn || lastActivity == null) return;
    final lastPersist = _lastActivityPersist;
    if (!force && lastPersist != null && lastActivity!.difference(lastPersist) < const Duration(seconds: 10)) {
      return;
    }
    _lastActivityPersist = lastActivity;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('last_activity_ms', lastActivity!.millisecondsSinceEpoch);
    } catch (_) {}
  }

  Future<void> _persistTokens() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('access', accessToken ?? '');
      await prefs.setString('refresh', refreshToken ?? '');
      if (userId != null) await prefs.setString('userId', userId!);
      if (fullName != null) await prefs.setString('name', fullName!);
      if (email != null) await prefs.setString('email', email!);
      if (role != null) await prefs.setString('role', role!);
      if (studentType != null) {
        await prefs.setString('studentType', studentType!);
      } else {
        await prefs.remove('studentType');
      }
      if (publicId != null) {
        await prefs.setString('publicId', publicId!);
      } else {
        await prefs.remove('publicId');
      }
      return;
    }
    await _storage.write(key: 'access', value: accessToken);
    await _storage.write(key: 'refresh', value: refreshToken);
    await _storage.write(key: 'userId', value: userId);
    await _storage.write(key: 'name', value: fullName);
    await _storage.write(key: 'email', value: email);
    await _storage.write(key: 'role', value: role);
    if (studentType != null) {
      await _storage.write(key: 'studentType', value: studentType);
    } else {
      await _storage.delete(key: 'studentType');
    }
    if (publicId != null) {
      await _storage.write(key: 'publicId', value: publicId);
    } else {
      await _storage.delete(key: 'publicId');
    }
  }

  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
    userId = null;
    fullName = null;
    email = null;
    role = null;
    studentType = null;
    publicId = null;
    activePortal = null;
    lastActivity = null;
    _lastActivityPersist = null;
    try {
      await _storage.deleteAll();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('active_portal');
      await prefs.remove('last_activity_ms');
      if (kIsWeb) {
        for (final key in _webKeys) {
          await prefs.remove(key);
        }
      }
    } catch (_) {}
    notifyListeners();
  }
}

final sessionProvider = ChangeNotifierProvider<Session>((ref) => Session());
