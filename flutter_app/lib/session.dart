import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Session extends ChangeNotifier {
  Session() {
    bootstrap();
  }

  static const _storage = FlutterSecureStorage();
  String apiBase = kIsWeb ? 'http://localhost:9080' : 'http://10.0.2.2:9080';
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

  bool get signedIn => accessToken != null && role != null;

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
    // Web: do not restore tokens from browser storage — user must sign in on each visit.
    if (kIsWeb) return;
    accessToken = await _read('access');
    refreshToken = await _read('refresh');
    userId = await _read('userId');
    fullName = await _read('name');
    email = await _read('email');
    role = await _read('role');
    studentType = await _read('studentType');
    publicId = await _read('publicId');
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
    if (kIsWeb) return;
    try {
      await _persistTokens().timeout(const Duration(seconds: 4));
    } catch (_) {
      // Secure storage can hang; keep in-memory session so sign-in still completes.
    }
  }

  Future<void> _persistTokens() async {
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
    try {
      await _storage.deleteAll();
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('active_portal');
    } catch (_) {}
    notifyListeners();
  }
}

final sessionProvider = ChangeNotifierProvider<Session>((ref) => Session());
