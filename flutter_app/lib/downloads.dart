import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SavedClass {
  SavedClass({required this.recordingId, required this.title, required this.filePath, required this.savedAt});

  final String recordingId;
  final String title;
  final String filePath;
  final String savedAt;

  Map<String, dynamic> toJson() => {
        'recordingId': recordingId,
        'title': title,
        'filePath': filePath,
        'savedAt': savedAt,
      };

  static SavedClass fromJson(Map<String, dynamic> json) => SavedClass(
        recordingId: json['recordingId'] as String,
        title: json['title'] as String? ?? 'Class',
        filePath: json['filePath'] as String,
        savedAt: json['savedAt'] as String? ?? '',
      );
}

class DownloadLibrary {
  static const _key = 'downloaded_classes';

  static Future<List<SavedClass>> all() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((item) => SavedClass.fromJson(Map<String, dynamic>.from(item as Map)))
        .where((item) => File(item.filePath).existsSync())
        .toList();
  }

  static Future<File> targetFile(String fileName) async {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory('${dir.path}/classes');
    if (!folder.existsSync()) folder.createSync(recursive: true);
    final safe = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return File('${folder.path}/${DateTime.now().millisecondsSinceEpoch}_$safe');
  }

  static Future<void> remember(SavedClass item) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await all();
    current.removeWhere((existing) => existing.recordingId == item.recordingId);
    current.insert(0, item);
    await prefs.setString(_key, jsonEncode(current.map((entry) => entry.toJson()).toList()));
  }

  static Future<void> forget(String recordingId) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await all();
    for (final item in current.where((entry) => entry.recordingId == recordingId)) {
      final file = File(item.filePath);
      if (file.existsSync()) file.deleteSync();
    }
    current.removeWhere((entry) => entry.recordingId == recordingId);
    await prefs.setString(_key, jsonEncode(current.map((entry) => entry.toJson()).toList()));
  }
}
