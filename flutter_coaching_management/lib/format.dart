const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String formatClockTime(dynamic value) {
  if (value == null || value.toString().isEmpty) return '—';
  final raw = value.toString();
  final parts = raw.split(':');
  if (parts.length < 2) return raw;
  final hour = int.tryParse(parts[0]) ?? 0;
  final minute = int.tryParse(parts[1]) ?? 0;
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${minute.toString().padLeft(2, '0')} $suffix';
}

String formatDayLabel(dynamic value) {
  if (value == null) return '';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  final local = parsed.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}

String formatKekaDate(dynamic value) {
  if (value == null) return '';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  final local = parsed.toLocal();
  return '${weekdays[local.weekday - 1]}, ${local.day} ${_months[local.month - 1]}';
}

String formatMonthChip(DateTime day) => _months[day.month - 1].toUpperCase();

String formatDurationMinutes(int minutes) {
  if (minutes <= 0) return '0h';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (m == 0) return '${h}h';
  return '${h}h ${m}m';
}

String formatHoursMinutes(int minutes) {
  final safe = minutes < 0 ? 0 : minutes;
  return '${safe ~/ 60}h ${safe % 60}m';
}

String leaveTypeLabel(String? type) {
  final raw = (type ?? 'Leave').trim();
  if (raw.isEmpty) return 'Leave';
  switch (raw.toLowerCase()) {
    case 'casual':
      return 'Casual Leave';
    case 'sick':
      return 'Sick Leave';
    case 'earned':
      return 'Earned Leave';
    case 'compensatory':
    case 'comp offs':
    case 'comp off':
      return 'Comp Offs';
    case 'paternity':
      return 'Paternity Leave';
    case 'maternity':
      return 'Maternity Leave';
    default:
      return raw;
  }
}

String formatLeaveLongDate(dynamic value) {
  if (value == null) return '';
  final parsed = DateTime.tryParse(value.toString());
  if (parsed == null) return value.toString();
  final local = parsed.toLocal();
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
  return '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]} ${local.year}';
}

String formatLeaveRange(dynamic fromRaw, dynamic toRaw) {
  final from = DateTime.tryParse(fromRaw?.toString() ?? '');
  if (from == null) return '';
  final to = DateTime.tryParse(toRaw?.toString() ?? '') ?? from;
  final days = to.difference(from).inDays.abs() + 1;
  final dayLabel = days == 1 ? '1 day' : '$days days';
  if (from.year == to.year && from.month == to.month && from.day == to.day) {
    return '${formatLeaveLongDate(from)} ($dayLabel)';
  }
  if (from.year == to.year) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sept', 'Oct', 'Nov', 'Dec'];
    return '${from.day.toString().padLeft(2, '0')} ${months[from.month - 1]} - ${to.day.toString().padLeft(2, '0')} ${months[to.month - 1]} ${to.year} ($dayLabel)';
  }
  return '${formatLeaveLongDate(from)} - ${formatLeaveLongDate(to)} ($dayLabel)';
}

int leaveDayCount(dynamic fromRaw, dynamic toRaw) {
  final from = DateTime.tryParse(fromRaw?.toString() ?? '');
  final to = DateTime.tryParse(toRaw?.toString() ?? '') ?? from;
  if (from == null || to == null) return 0;
  return to.difference(from).inDays.abs() + 1;
}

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

String formatRelative(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return formatWhen(value);
  final local = parsed.toLocal();
  final now = DateTime.now();
  final diff = now.difference(local);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min${diff.inMinutes == 1 ? '' : 's'} ago';
  if (diff.inHours < 24 && now.day == local.day) {
    return '${diff.inHours} hour${diff.inHours == 1 ? '' : 's'} ago';
  }
  final yesterday = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
  if (local.year == yesterday.year && local.month == yesterday.month && local.day == yesterday.day) {
    return 'Yesterday';
  }
  return '${local.day} ${_months[local.month - 1]}';
}

String money(dynamic value) {
  if (value is num) {
    return 'INR ${value.toStringAsFixed(value is int || value == value.roundToDouble() ? 0 : 2)}';
  }
  return 'INR $value';
}

String rupee(dynamic value) {
  final parsed = value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
  final whole = parsed == parsed.roundToDouble();
  final body = whole ? parsed.toStringAsFixed(0) : parsed.toStringAsFixed(2);
  final digits = whole ? parsed.round().toString() : body;
  final withComma = digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]},');
  return '₹$withComma';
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

bool isTeacher(String? role) => role == 'TEACHER';

bool canSchoolDashboard(String? role) => isAdmin(role) || isTeacher(role);

bool isStudent(String? role) => role == 'STUDENT';

bool isSchoolStudent(String? role, [String? studentType]) =>
    role == 'STUDENT' && studentType == 'SCHOOL';

bool isCoachingStudent(String? role, [String? studentType]) =>
    role == 'STUDENT' && studentType != 'SCHOOL';

/// Landing page after sign-in (uses [activePortal] when set: `school` or `coaching`).
String signedInHomePath(String? role, [String? studentType, String? activePortal]) {
  if (activePortal == 'school') {
    if (isSchoolStudent(role, studentType)) return '/school/student';
    return '/school/manage/dashboard';
  }
  if (activePortal == 'coaching' || activePortal == null) return '/home';
  if (isSchoolStudent(role, studentType)) return '/home';
  return '/home';
}

String relativeTime(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  if (parsed == null) return '';
  final local = parsed.toLocal();
  final now = DateTime.now();
  final delta = now.difference(local);
  if (delta.inMinutes < 1) return 'Just now';
  if (delta.inMinutes < 60) return '${delta.inMinutes} min ago';
  final sameDay = now.year == local.year && now.month == local.month && now.day == local.day;
  if (sameDay) return '${delta.inHours}h ago';
  final yesterday = now.subtract(const Duration(days: 1));
  if (yesterday.year == local.year && yesterday.month == local.month && yesterday.day == local.day) {
    return 'Yesterday';
  }
  return formatDayLabel(local);
}

String formatLongDate(DateTime day) {
  const weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  return '${weekdays[day.weekday - 1]}, ${day.day} ${_months[day.month - 1]} ${day.year}';
}

/// [progress] is 0.0–1.0 from Dio [onSendProgress].
String uploadProgressLabel(double progress, {String whenEmpty = 'Uploading…'}) {
  if (progress <= 0) return whenEmpty;
  if (progress >= 1) return '100%';
  return '${(progress * 100).round()}%';
}

String formatUploadElapsed(DateTime started) {
  final sec = DateTime.now().difference(started).inSeconds;
  if (sec < 60) return '${sec}s elapsed';
  final m = sec ~/ 60;
  final s = sec % 60;
  if (m < 60) return s == 0 ? '${m}m elapsed' : '${m}m ${s}s elapsed';
  final h = m ~/ 60;
  final rm = m % 60;
  return rm == 0 ? '${h}h elapsed' : '${h}h ${rm}m elapsed';
}

String formatUploadEta(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final m = seconds ~/ 60;
  final s = seconds % 60;
  if (m < 60) return s == 0 ? '${m}m' : '${m}m ${s}s';
  final h = m ~/ 60;
  final rm = m % 60;
  return rm == 0 ? '${h}h' : '${h}h ${rm}m';
}

String formatBytes(num? value) {
  if (value == null || value <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB'];
  var size = value.toDouble();
  var unit = 0;
  while (size >= 1024 && unit < units.length - 1) {
    size /= 1024;
    unit++;
  }
  final digits = unit == 0 ? 0 : (size >= 100 ? 0 : 1);
  return '${size.toStringAsFixed(digits)} ${units[unit]}';
}

String videoQualityLabel({String? fileName, String? contentType, num? sizeBytes}) {
  final parts = <String>[];
  if (contentType != null && contentType.isNotEmpty) parts.add(contentType);
  if (fileName != null && fileName.isNotEmpty) {
    final dot = fileName.lastIndexOf('.');
    if (dot >= 0) parts.add(fileName.substring(dot + 1).toUpperCase());
  }
  if (sizeBytes != null) parts.add(formatBytes(sizeBytes));
  return parts.isEmpty ? 'Video' : parts.join(' · ');
}

const _systemMenuClassTags = {'VIDEO_LIBRARY', 'SCHOOL_NAV'};

String normalizeStudyMenuName(dynamic value) => value?.toString().trim().toLowerCase() ?? '';

const _removedStudyMenuNames = {
  'portal videos',
  'portal vedios',
  'testing purpose',
  'testing porpuse',
};

bool isRemovedStudyMenuName(dynamic name) => _removedStudyMenuNames.contains(normalizeStudyMenuName(name));

bool isReservedStudyMenuName(dynamic name, Set<String> reserved) {
  final normalized = normalizeStudyMenuName(name);
  if (normalized.isEmpty) return false;
  if (isRemovedStudyMenuName(name)) return true;
  if (reserved.contains(normalized)) return true;
  return RegExp(r'^class\s*([1-9]|1[0-2])$').hasMatch(normalized);
}

/// Study menus / sidebar admin tree — hide video-library class folders, school nav roots,
/// and folders named after a course, batch, class, or subject.
List<Map<String, dynamic>> menusForStudyPicker(
  List<Map<String, dynamic>> all, {
  Set<String> reservedNames = const {},
}) {
  final byId = <String, Map<String, dynamic>>{for (final m in all) m['id'].toString(): m};
  bool excluded(String id) {
    var cur = id;
    for (var depth = 0; depth < 12; depth++) {
      final row = byId[cur];
      if (row == null) return false;
      final tag = row['className']?.toString().toUpperCase() ?? '';
      if (_systemMenuClassTags.contains(tag)) return true;
      if (isReservedStudyMenuName(row['name'], reservedNames)) return true;
      final parent = row['parentId']?.toString();
      if (parent == null || parent.isEmpty) return false;
      cur = parent;
    }
    return false;
  }
  return all.where((m) => !excluded(m['id'].toString())).toList();
}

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
      return 'Expired – Renew';
    case 'NOT_ENROLLED':
      return 'Not purchased';
    case 'NOT_ASSIGNED':
      return 'Not assigned';
    default:
      return access ?? '';
  }
}
