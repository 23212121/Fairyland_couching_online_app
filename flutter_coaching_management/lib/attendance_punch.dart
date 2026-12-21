import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import 'api.dart';
import 'widgets.dart';

class PunchLocation {
  const PunchLocation({required this.latitude, required this.longitude});

  final double latitude;
  final double longitude;
}

/// Reads the employee's current GPS position for clock-in / clock-out.
Future<PunchLocation> readPunchLocation() async {
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
    throw StateError(
      kIsWeb
          ? 'Allow location in your browser so attendance can record where you clocked.'
          : 'Location permission is required to clock in or out.',
    );
  }
  if (!kIsWeb) {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw StateError('Turn on GPS to clock in or out.');
    }
  }
  final pos = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
  );
  return PunchLocation(latitude: pos.latitude, longitude: pos.longitude);
}

Future<T> runWhileLocating<T>(BuildContext context, String message, Future<T> Function() work) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.5)),
            const SizedBox(width: 16),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
  try {
    return await work();
  } finally {
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }
}

/// Clock in or out with GPS. Clock-in falls back to the verification page if school Wi-Fi is required.
Future<void> punchDuty({
  required BuildContext context,
  required Api api,
  required bool clockIn,
  required Future<void> Function() onRefresh,
  String clockInFallbackRoute = '/hrm/clock-in',
}) async {
  try {
    final loc = await runWhileLocating(
      context,
      clockIn ? 'Tracing your location to clock in…' : 'Tracing your location to clock out…',
      readPunchLocation,
    );
    if (!context.mounted) return;
    if (clockIn) {
      String? token;
      try {
        final site = await api.hrmAttendanceSite();
        if (site['wifiVerificationRequired'] == true) {
          final handshake = await api.hrmWifiHandshake(clientPlatform: kIsWeb ? 'WEB' : 'MOBILE');
          if (handshake['verified'] != true) {
            if (!context.mounted) return;
            await context.push(clockInFallbackRoute);
            if (context.mounted) await onRefresh();
            return;
          }
          token = handshake['handshakeToken']?.toString();
        }
      } catch (_) {
        if (!context.mounted) return;
        await context.push(clockInFallbackRoute);
        if (context.mounted) await onRefresh();
        return;
      }
      await api.hrmClockIn(
        latitude: loc.latitude,
        longitude: loc.longitude,
        wifiHandshakeToken: token,
      );
      await onRefresh();
      if (context.mounted) showMessage(context, 'Clocked in. Location saved on today’s attendance.');
      return;
    }
    await api.hrmClockOut(latitude: loc.latitude, longitude: loc.longitude);
    await onRefresh();
    if (context.mounted) showMessage(context, 'Clocked out. You are off duty. Location saved on today’s attendance.');
  } catch (err) {
    if (context.mounted) showMessage(context, errorText(err));
  }
}
