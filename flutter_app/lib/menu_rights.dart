import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api.dart';

class MenuRightState extends ChangeNotifier {
  Map<String, int> values = {};
  bool loaded = false;

  bool on(String key) {
    if (key == 'menu_rights') return true;
    if (!loaded) return true;
    return (values[key] ?? 1) == 1;
  }

  Future<void> refresh(Api api) async {
    final rows = await api.menuRights();
    values = {for (final row in rows) row['menuKey'].toString(): (row['assigned'] as num?)?.toInt() ?? 1};
    loaded = true;
    notifyListeners();
  }
}

final menuRightStateProvider = ChangeNotifierProvider<MenuRightState>((ref) => MenuRightState());
