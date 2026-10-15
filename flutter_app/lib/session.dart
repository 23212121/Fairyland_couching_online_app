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
  bool ready = false;

  bool get signedIn => accessToken != null && role != null;

  Future<void> bootstrap() async {
    final prefs = await SharedPreferences.getInstance();
    apiBase = prefs.getString('api_base') ?? apiBase;
    accessToken = await _storage.read(key: 'access');
    refreshToken = await _storage.read(key: 'refresh');
    userId = await _storage.read(key: 'userId');
    fullName = await _storage.read(key: 'name');
    email = await _storage.read(key: 'email');
    role = await _storage.read(key: 'role');
    ready = true;
    notifyListeners();
  }

  Future<void> setApiBase(String value) async {
    apiBase = value.trim().replaceAll(RegExp(r'/+$'), '');
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('api_base', apiBase);
    notifyListeners();
  }

  Future<void> applyAuth(Map<String, dynamic> data) async {
    accessToken = data['accessToken'] as String;
    refreshToken = data['refreshToken'] as String;
    userId = data['userId'].toString();
    fullName = data['fullName'] as String?;
    email = data['email'] as String?;
    role = data['role'] as String;
    await _storage.write(key: 'access', value: accessToken);
    await _storage.write(key: 'refresh', value: refreshToken);
    await _storage.write(key: 'userId', value: userId);
    await _storage.write(key: 'name', value: fullName);
    await _storage.write(key: 'email', value: email);
    await _storage.write(key: 'role', value: role);
    notifyListeners();
  }

  Future<void> clear() async {
    accessToken = null;
    refreshToken = null;
    userId = null;
    fullName = null;
    email = null;
    role = null;
    await _storage.deleteAll();
    notifyListeners();
  }
}

final sessionProvider = ChangeNotifierProvider<Session>((ref) => Session());
