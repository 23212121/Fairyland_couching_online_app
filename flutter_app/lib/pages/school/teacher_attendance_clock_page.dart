import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:network_info_plus/network_info_plus.dart';

import '../../api.dart';
import '../../attendance_punch.dart';
import '../../geo_utils.dart';
import '../../widgets.dart';
import 'school_theme.dart';

class TeacherAttendanceClockPage extends ConsumerStatefulWidget {
  const TeacherAttendanceClockPage({super.key});

  @override
  ConsumerState<TeacherAttendanceClockPage> createState() => _TeacherAttendanceClockPageState();
}

class _TeacherAttendanceClockPageState extends ConsumerState<TeacherAttendanceClockPage> {
  Map<String, dynamic>? site;
  String? loadError;
  bool loadingSite = true;

  double? userLat;
  double? userLng;
  int? distanceM;
  bool insideArea = false;
  String locationDetail = 'Checking location…';
  bool locationReady = false;

  String? wifiSsid;
  String? wifiDetail = 'Checking network…';
  bool wifiClientOk = false;
  String? handshakeToken;
  bool wifiRequired = false;
  bool campusIpVerification = false;
  String? selectedNetwork;
  bool verifyingWifi = false;

  bool clockedInToday = false;
  bool clockedOutToday = false;
  bool submitting = false;
  Timer? _refreshTimer;

  String get _clientPlatform => kIsWeb ? 'WEB' : 'MOBILE';

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _refreshTimer = Timer.periodic(const Duration(seconds: 12), (_) => _refreshChecks());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await _loadSite();
    await _refreshChecks();
  }

  Future<void> _loadSite() async {
    setState(() {
      loadingSite = true;
      loadError = null;
    });
    try {
      final data = await ref.read(apiProvider).hrmAttendanceSite();
      if (!mounted) return;
      final allowed = _allowedSsidsFrom(data);
      setState(() {
        site = data;
        wifiRequired = data['wifiVerificationRequired'] == true;
        campusIpVerification = data['campusIpVerificationEnabled'] == true;
        clockedInToday = data['clockedInToday'] == true;
        clockedOutToday = data['outTime'] != null && data['outTime'].toString().isNotEmpty;
        selectedNetwork ??= allowed.isNotEmpty ? allowed.first : null;
        loadingSite = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadError = errorText(err);
        loadingSite = false;
      });
    }
  }

  bool get _onDuty => clockedInToday && !clockedOutToday;

  Future<void> _refreshChecks() async {
    if (site == null) return;
    await _refreshLocation();
    if (!_onDuty && !clockedOutToday) await _refreshWifi();
  }

  Future<void> _refreshLocation() async {
    final schoolLat = (site!['latitude'] as num?)?.toDouble();
    final schoolLng = (site!['longitude'] as num?)?.toDouble();
    final radius = (site!['radiusMeters'] as num?)?.toInt() ?? 100;
    if (schoolLat == null || schoolLng == null) return;

    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(() {
          locationReady = false;
          insideArea = false;
          locationDetail = kIsWeb
              ? 'Allow location in your browser to verify you are at school.'
              : 'Location permission is required to verify you are at school.';
        });
        return;
      }

      if (!kIsWeb) {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        if (!serviceEnabled) {
          if (!mounted) return;
          setState(() {
            locationReady = false;
            insideArea = false;
            locationDetail = 'Turn on device location (GPS) to continue.';
          });
          return;
        }
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      final dist = distanceMeters(pos.latitude, pos.longitude, schoolLat, schoolLng).round();
      final inside = dist <= radius;
      if (!mounted) return;
      setState(() {
        userLat = pos.latitude;
        userLng = pos.longitude;
        distanceM = dist;
        insideArea = inside;
        locationReady = true;
        locationDetail = inside
            ? 'Inside the admin campus pin (~$dist m from centre, limit $radius m)'
            : 'Outside the admin campus pin (~$dist m away, limit $radius m). Clock-IN and Clock-OUT work only here.';
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        locationReady = false;
        insideArea = false;
        locationDetail = kIsWeb
            ? 'Could not read browser location: ${errorText(err)}'
            : 'Could not read GPS: ${errorText(err)}';
      });
    }
  }

  Future<void> _refreshWifi() async {
    if (!wifiRequired) {
      setState(() {
        wifiClientOk = true;
        wifiDetail = 'Network verification not required by school policy.';
        handshakeToken = null;
      });
      return;
    }

    if (!kIsWeb) {
      try {
        final info = NetworkInfo();
        final raw = await info.getWifiName();
        final ssid = _normalizeSsid(raw);
        if (ssid != null && ssid.isNotEmpty) {
          final allowed = _allowedSsids();
          final onApproved = allowed.isEmpty || allowed.any((a) => a.toLowerCase() == ssid.toLowerCase());
          if (onApproved) {
            await _runWifiHandshake(ssid, auto: true);
            return;
          }
          setState(() {
            wifiSsid = ssid;
            wifiClientOk = false;
            handshakeToken = null;
            wifiDetail = 'Connected to “$ssid”, which is not an approved school network.';
          });
          return;
        }
      } catch (_) {
        // fall through to manual / campus IP
      }
    }

    if (kIsWeb && campusIpVerification) {
      await _runWifiHandshake('', auto: true);
      if (wifiClientOk) return;
    }

    if (!wifiClientOk) {
      setState(() {
        handshakeToken = null;
        wifiDetail = kIsWeb
            ? 'On web: pick your school Wi-Fi below and tap Verify, or use campus internet if configured.'
            : 'Connect to school Wi-Fi, or pick the network below and tap Verify.';
      });
    }
  }

  Future<void> _runWifiHandshake(String ssid, {required bool auto}) async {
    if (verifyingWifi) return;
    setState(() => verifyingWifi = true);
    try {
      final handshake = await ref.read(apiProvider).hrmWifiHandshake(
            reportedWifiSsid: ssid,
            clientPlatform: _clientPlatform,
          );
      final ok = handshake['verified'] == true;
      if (!mounted) return;
      setState(() {
        verifyingWifi = false;
        wifiClientOk = ok;
        handshakeToken = ok ? handshake['handshakeToken']?.toString() : null;
        if (ok) {
          wifiSsid = ssid.isEmpty ? 'campus-ip' : ssid;
          wifiDetail = ssid.isEmpty
              ? (handshake['message']?.toString() ?? 'Campus network verified')
              : 'Connected and verified ($ssid)';
        } else if (!auto) {
          wifiDetail = handshake['message']?.toString() ?? 'Network verification failed.';
        }
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        verifyingWifi = false;
        if (!auto) {
          wifiClientOk = false;
          handshakeToken = null;
          wifiDetail = 'Network check failed: ${errorText(err)}';
        }
      });
    }
  }

  Future<void> _verifySelectedNetwork() async {
    final ssid = selectedNetwork?.trim() ?? '';
    if (ssid.isEmpty) {
      showMessage(context, 'Choose a school Wi-Fi network');
      return;
    }
    await _runWifiHandshake(ssid, auto: false);
  }

  List<String> _allowedSsids() => _allowedSsidsFrom(site);

  List<String> _allowedSsidsFrom(Map<String, dynamic>? data) {
    final raw = data?['allowedWifiSsids'];
    if (raw is List) {
      return raw.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
    return [];
  }

  String? _normalizeSsid(String? raw) {
    if (raw == null) return null;
    var s = raw.trim();
    if (s.startsWith('"') && s.endsWith('"') && s.length >= 2) {
      s = s.substring(1, s.length - 1);
    }
    if (s == '<unknown ssid>' || s == 'null') return null;
    return s;
  }

  bool get canClockIn {
    if (clockedInToday || clockedOutToday || loadingSite || site == null) return false;
    if (!locationReady || !insideArea || userLat == null || userLng == null) return false;
    if (wifiRequired && !wifiClientOk) return false;
    if (wifiRequired && (handshakeToken == null || handshakeToken!.isEmpty)) return false;
    return true;
  }

  bool get canClockOut {
    if (!_onDuty || submitting || site == null) return false;
    return locationReady && insideArea && userLat != null && userLng != null;
  }

  Future<void> _submitClockIn() async {
    if (!canClockIn || submitting) return;
    setState(() => submitting = true);
    try {
      await ref.read(apiProvider).hrmClockIn(
            latitude: userLat,
            longitude: userLng,
            wifiHandshakeToken: wifiRequired ? handshakeToken : null,
            reportedWifiSsid: wifiSsid,
          );
      if (!mounted) return;
      setState(() {
        clockedInToday = true;
        clockedOutToday = false;
        submitting = false;
      });
      showMessage(context, 'Clocked in. Location saved on today’s attendance.');
      _returnToAttendance();
    } catch (err) {
      if (!mounted) return;
      setState(() => submitting = false);
      showMessage(context, errorText(err));
      await _refreshWifi();
    }
  }

  Future<void> _submitClockOut() async {
    if (!canClockOut || submitting) return;
    setState(() => submitting = true);
    try {
      PunchLocation loc;
      if (userLat != null && userLng != null) {
        loc = PunchLocation(latitude: userLat!, longitude: userLng!);
      } else {
        loc = await readPunchLocation();
      }
      await ref.read(apiProvider).hrmClockOut(latitude: loc.latitude, longitude: loc.longitude);
      if (!mounted) return;
      setState(() {
        submitting = false;
        clockedOutToday = true;
      });
      showMessage(context, 'Clocked out. You are off duty. Location saved on today’s attendance.');
      _returnToAttendance();
    } catch (err) {
      if (!mounted) return;
      setState(() => submitting = false);
      showMessage(context, errorText(err));
    }
  }

  void _returnToAttendance() {
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
      return;
    }
    context.go('${SchoolTheme.managePrefix}/attendance');
  }

  @override
  Widget build(BuildContext context) {
    if (loadingSite && site == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final schoolName = site?['schoolName']?.toString() ?? 'School';
    final disclaimer = site?['verificationDisclaimer']?.toString() ?? '';
    final networks = _allowedSsids();
    final showNetworkPicker = wifiRequired && !wifiClientOk && !clockedInToday && !clockedOutToday;

    return RefreshIndicator(
      onRefresh: () async {
        await _loadSite();
        await _refreshChecks();
      },
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Teacher Attendance',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy),
          ),
          const SizedBox(height: 4),
          Text(schoolName, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: SchoolTheme.teal, fontWeight: FontWeight.w600)),
          if (site != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Admin campus pin ${(site!['latitude'] as num?)?.toStringAsFixed(5) ?? '—'}, ${(site!['longitude'] as num?)?.toStringAsFixed(5) ?? '—'} · ${(site!['radiusMeters'] as num?)?.toInt() ?? 100} m radius',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: SchoolTheme.slate),
              ),
            ),
          if (loadError != null) ...[
            const SizedBox(height: 12),
            Text(loadError!, style: const TextStyle(color: AppColors.error)),
          ],
          const SizedBox(height: 20),
          _StatusCard(
            icon: Icons.location_on_outlined,
            title: 'School location',
            ok: insideArea,
            statusLine: insideArea ? 'Inside permitted area' : 'Outside or locating…',
            detail: locationDetail,
          ),
          const SizedBox(height: 12),
          _StatusCard(
            icon: Icons.wifi,
            title: 'School Wi-Fi',
            ok: !wifiRequired || wifiClientOk,
            statusLine: !wifiRequired
                ? 'Not required'
                : (wifiClientOk ? 'Connected and verified' : 'Not verified yet'),
            detail: wifiDetail ?? 'Checking…',
          ),
          if (showNetworkPicker && networks.isNotEmpty) ...[
            const SizedBox(height: 12),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      kIsWeb ? 'Verify on web' : 'Verify network',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'School Wi-Fi network', border: OutlineInputBorder()),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          isExpanded: true,
                          value: selectedNetwork != null && networks.contains(selectedNetwork) ? selectedNetwork : networks.first,
                          items: [for (final n in networks) DropdownMenuItem(value: n, child: Text(n))],
                          onChanged: (v) => setState(() => selectedNetwork = v),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: verifyingWifi ? null : _verifySelectedNetwork,
                      icon: verifyingWifi
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.verified_user_outlined),
                      label: const Text('Verify school Wi-Fi'),
                    ),
                    if (kIsWeb && campusIpVerification)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'If you are on campus internet, verification may succeed automatically when your public IP matches the school list.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: SchoolTheme.slate),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: canClockIn && !submitting ? _submitClockIn : null,
            icon: submitting
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.login),
            label: Text(clockedOutToday ? 'Duty complete today' : (clockedInToday ? 'Already clocked in today' : 'Clock in')),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: SchoolTheme.emerald,
              disabledBackgroundColor: SchoolTheme.slate.withValues(alpha: 0.35),
            ),
          ),
          if (_onDuty) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: canClockOut && !submitting ? _submitClockOut : null,
              icon: const Icon(Icons.logout),
              label: const Text('Clock out'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            clockedOutToday
                ? 'You are off duty. Clock-in and clock-out are on Attendance.'
                : (_onDuty
                    ? (canClockOut
                        ? 'You are on duty. Clock out traces location and ends the day.'
                        : 'Return to the campus pin set by admin to Clock out.')
                    : (canClockIn ? 'Ready to mark attendance' : 'Complete location and network checks above')),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: SchoolTheme.slate),
          ),
          if (disclaimer.isNotEmpty) ...[
            const SizedBox(height: 20),
            Material(
              color: SchoolTheme.pageBg,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline, size: 20, color: SchoolTheme.primaryBlue),
                    const SizedBox(width: 10),
                    Expanded(child: Text(disclaimer, style: Theme.of(context).textTheme.bodySmall)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.icon,
    required this.title,
    required this.ok,
    required this.statusLine,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final bool ok;
  final String statusLine;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final color = ok ? SchoolTheme.presentGreen : SchoolTheme.leaveOrange;
    return Material(
      elevation: 0,
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      shadowColor: Colors.black26,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
          boxShadow: const [SchoolTheme.cardShadow],
        ),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(statusLine, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(detail, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
