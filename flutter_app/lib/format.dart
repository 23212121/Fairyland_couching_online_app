const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatWhen(dynamic value) {
  if (value == null) return '';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  final local = parsed.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.day} ${_months[local.month - 1]} ${local.year}, $hour:$minute $suffix';
}

String money(dynamic value) {
  if (value is num) {
    return 'INR ${value.toStringAsFixed(value is int || value == value.roundToDouble() ? 0 : 2)}';
  }
  return 'INR $value';
}

String roleLabel(String? role) {
  switch (role) {
    case 'SUPER_ADMIN':
      return 'Super Admin';
    case 'ADMIN':
      return 'Admin';
    case 'TEACHER':
      return 'Teacher';
    default:
      return 'Student';
  }
}

bool isAdmin(String? role) => role == 'SUPER_ADMIN' || role == 'ADMIN';

List<Map<String, dynamic>> menuTree(List<Map<String, dynamic>> menus) {
  final byParent = <String, List<Map<String, dynamic>>>{};
  for (final item in menus) {
    final parent = item['parentId']?.toString() ?? '';
    byParent.putIfAbsent(parent, () => []).add(item);
  }
  for (final rows in byParent.values) {
    rows.sort((a, b) => (a['name'] ?? '').toString().toLowerCase().compareTo((b['name'] ?? '').toString().toLowerCase()));
  }
  final ordered = <Map<String, dynamic>>[];
  void walk(String parentId) {
    for (final item in byParent[parentId] ?? const <Map<String, dynamic>>[]) {
      ordered.add(item);
      walk(item['id'].toString());
    }
  }
  walk('');
  return ordered;
}

String accessLabel(String? access) {
  switch (access) {
    case 'ACTIVE':
      return 'Open';
    case 'NOT_STARTED':
      return 'Starts later';
    case 'ENDED':
      return 'Ended';
    case 'NOT_ENROLLED':
      return 'Not purchased';
    case 'NOT_ASSIGNED':
      return 'Not assigned';
    default:
      return access ?? '';
  }
}
