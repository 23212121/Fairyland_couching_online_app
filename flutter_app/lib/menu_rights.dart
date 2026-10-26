import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';

class MenuRightState extends ChangeNotifier {
  Map<String, int> values = {};
  bool loaded = false;

  bool on(String key) {
    if (key == 'menu_rights') return true;
    if (!loaded) return true;
    final assigned = values[key];
    if (assigned != null) return assigned == 1;
    // Legacy rights: old "upload" flag also gates watch/upload video menus.
    if (key == 'watch_videos' || key == 'upload_video') {
      final legacy = values['upload'];
      if (legacy != null) return legacy == 1;
    }
    // New school sub-menus may not be seeded yet; follow School manage.
    if (key.startsWith('school_') && key != 'school_manage') {
      return (values['school_manage'] ?? 1) == 1;
    }
    return true;
  }

  Future<void> refresh(Api api) async {
    final rows = await api.menuRights();
    values = {for (final row in rows) row['menuKey'].toString(): (row['assigned'] as num?)?.toInt() ?? 1};
    loaded = true;
    notifyListeners();
  }
}

final menuRightStateProvider = ChangeNotifierProvider<MenuRightState>((ref) => MenuRightState());
