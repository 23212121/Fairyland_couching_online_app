DateTime? parseLiveInstant(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  return parsed?.toLocal();
}

String liveClassStatus(Map<String, dynamic> item) => (item['status']?.toString() ?? '').toUpperCase();

bool liveClassCancelled(Map<String, dynamic> item) => liveClassStatus(item) == 'CANCELLED';

bool liveClassEnded(Map<String, dynamic> item) => liveClassStatus(item) == 'ENDED';

bool liveClassInWindow(Map<String, dynamic> item, [DateTime? now]) {
  if (liveClassCancelled(item)) return false;
  final start = parseLiveInstant(item['startAt']);
  final end = parseLiveInstant(item['endAt']);
  if (start == null || end == null) return false;
  final clock = now ?? DateTime.now();
  return !clock.isBefore(start) && !clock.isAfter(end);
}

/// Live tiles follow the scheduled start and end time, or an explicit teacher start.
bool liveClassIsLiveNow(Map<String, dynamic> item, [DateTime? now]) {
  if (liveClassEnded(item) || liveClassCancelled(item)) return false;
  final status = liveClassStatus(item);
  if (status == 'LIVE' || status == 'PAUSED') return true;
  return liveClassInWindow(item, now);
}

bool liveClassIsUpcoming(Map<String, dynamic> item, [DateTime? now]) {
  if (liveClassCancelled(item) || liveClassEnded(item) || liveClassIsLiveNow(item, now)) return false;
  final start = parseLiveInstant(item['startAt']);
  if (start == null) return liveClassStatus(item) == 'SCHEDULED' || liveClassStatus(item).isEmpty;
  return (now ?? DateTime.now()).isBefore(start);
}

bool liveClassIsCompleted(Map<String, dynamic> item, [DateTime? now]) {
  if (liveClassCancelled(item) || liveClassIsLiveNow(item, now)) return false;
  if (liveClassEnded(item)) return true;
  final end = parseLiveInstant(item['endAt']);
  return end != null && (now ?? DateTime.now()).isAfter(end);
}
