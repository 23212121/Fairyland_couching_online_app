import 'package:flutter/foundation.dart';

/// Google Maps link technicians / lab staff can open for search or exact GPS pin.
String mapLinkFromAddress({
  required String address,
  String? city,
  String? state,
  String? pinCode,
}) {
  final parts = <String>[];
  final street = address.trim();
  if (street.isNotEmpty) parts.add(street);
  if (city != null && city.trim().isNotEmpty) parts.add(city.trim());
  if (state != null && state.trim().isNotEmpty) parts.add(state.trim());
  if (pinCode != null && pinCode.trim().isNotEmpty) parts.add(pinCode.trim());
  if (parts.isEmpty) return '';
  final query = Uri.encodeComponent(parts.join(', '));
  return 'https://www.google.com/maps/search/?api=1&query=$query';
}

String mapLinkFromCoordinates(double latitude, double longitude) {
  return 'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude';
}

/// Parses common Google Maps share URLs for lat/lng when present.
({double? lat, double? lng})? coordinatesFromMapLink(String link) {
  final trimmed = link.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;

  final at = RegExp(r'@(-?\d+\.\d+),(-?\d+\.\d+)').firstMatch(trimmed);
  if (at != null) {
    return (lat: double.tryParse(at.group(1)!), lng: double.tryParse(at.group(2)!));
  }

  final q = uri.queryParameters['q'] ?? uri.queryParameters['query'];
  if (q != null) {
    final pair = RegExp(r'^(-?\d+\.\d+)\s*,\s*(-?\d+\.\d+)$').firstMatch(q.trim());
    if (pair != null) {
      return (lat: double.tryParse(pair.group(1)!), lng: double.tryParse(pair.group(2)!));
    }
  }

  if (kDebugMode && trimmed.contains('google.com/maps')) {
    return null;
  }
  return null;
}
