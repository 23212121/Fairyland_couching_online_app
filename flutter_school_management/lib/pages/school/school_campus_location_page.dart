import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../api.dart';
import '../../format.dart';
import '../../location_map_link.dart';
import '../../session.dart';
import '../../widgets.dart';
import 'school_theme.dart';

/// Admin sets the campus GPS pin. Employees can Clock-IN / Clock-OUT only inside this radius.
class SchoolCampusLocationPage extends ConsumerStatefulWidget {
  const SchoolCampusLocationPage({super.key});

  @override
  ConsumerState<SchoolCampusLocationPage> createState() => _SchoolCampusLocationPageState();
}

class _SchoolCampusLocationPageState extends ConsumerState<SchoolCampusLocationPage> {
  final name = TextEditingController();
  final lat = TextEditingController();
  final lng = TextEditingController();
  final radius = TextEditingController(text: '100');
  final mapLink = TextEditingController();

  bool loading = true;
  bool saving = false;
  bool locating = false;
  bool saved = false;
  String? loadError;
  String? updatedAt;
  String? updatedBy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    name.dispose();
    lat.dispose();
    lng.dispose();
    radius.dispose();
    mapLink.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      loadError = null;
    });
    try {
      final data = await ref.read(apiProvider).hrmCampusSite();
      if (!mounted) return;
      _apply(data);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        loadError = errorText(err);
        loading = false;
      });
    }
  }

  void _apply(Map<String, dynamic> data) {
    final latitude = (data['latitude'] as num?)?.toDouble();
    final longitude = (data['longitude'] as num?)?.toDouble();
    name.text = data['schoolName']?.toString() ?? '';
    lat.text = latitude == null ? '' : latitude.toStringAsFixed(6);
    lng.text = longitude == null ? '' : longitude.toStringAsFixed(6);
    radius.text = '${(data['radiusMeters'] as num?)?.toInt() ?? 100}';
    mapLink.text = (latitude != null && longitude != null) ? mapLinkFromCoordinates(latitude, longitude) : '';
    setState(() {
      saved = data['saved'] == true;
      updatedAt = data['updatedAt']?.toString();
      updatedBy = data['updatedBy']?.toString();
      loading = false;
      loadError = null;
    });
  }

  Future<void> _useCurrentLocation() async {
    setState(() => locating = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        if (mounted) showMessage(context, 'Allow location so you can pin the campus from where you are standing.');
        return;
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (!mounted) return;
      setState(() {
        lat.text = position.latitude.toStringAsFixed(6);
        lng.text = position.longitude.toStringAsFixed(6);
        mapLink.text = mapLinkFromCoordinates(position.latitude, position.longitude);
      });
      showMessage(context, 'Captured your current GPS. Save to make this the clock-in / clock-out location.');
    } catch (err) {
      if (mounted) showMessage(context, 'Could not read GPS: ${errorText(err)}');
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  void _onMapLinkChanged(String value) {
    final coords = coordinatesFromMapLink(value);
    if (coords?.lat == null || coords?.lng == null) return;
    lat.text = coords!.lat!.toStringAsFixed(6);
    lng.text = coords.lng!.toStringAsFixed(6);
  }

  Future<void> _openMap() async {
    final link = mapLink.text.trim().isNotEmpty
        ? mapLink.text.trim()
        : () {
            final latitude = double.tryParse(lat.text.trim());
            final longitude = double.tryParse(lng.text.trim());
            if (latitude == null || longitude == null) return '';
            return mapLinkFromCoordinates(latitude, longitude);
          }();
    if (link.isEmpty) {
      showMessage(context, 'Set coordinates or paste a Google Maps link first.');
      return;
    }
    final uri = Uri.parse(link);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      showMessage(context, 'Could not open the map link.');
    }
  }

  Future<void> _save() async {
    final latitude = double.tryParse(lat.text.trim());
    final longitude = double.tryParse(lng.text.trim());
    final radiusM = int.tryParse(radius.text.trim());
    if (latitude == null || longitude == null) {
      showMessage(context, 'Enter latitude and longitude, or stand at campus and tap Use current location.');
      return;
    }
    if (radiusM == null || radiusM < 20 || radiusM > 2000) {
      showMessage(context, 'Radius must be between 20 and 2000 metres.');
      return;
    }
    setState(() => saving = true);
    try {
      final data = await ref.read(apiProvider).hrmSaveCampusSite(
            schoolName: name.text.trim(),
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusM,
          );
      if (!mounted) return;
      _apply(data);
      showMessage(context, 'Campus location saved. Employees can Clock-IN and Clock-OUT only inside this radius.');
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    if (!isAdmin(session.role)) {
      return const EmptyView(
        title: 'Administrators only',
        detail: 'An administrator sets the campus pin. Employees then Clock-IN and Clock-OUT only at that location.',
      );
    }
    if (loading) return const Center(child: CircularProgressIndicator());

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Clock location',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: SchoolTheme.navy),
        ),
        const SizedBox(height: 6),
        const Text(
          'Stand at the school gate or office, capture GPS, and save. Teachers and staff can Clock-IN and Clock-OUT only inside this radius.',
          style: TextStyle(color: Color(0xFF5C6670)),
        ),
        if (loadError != null) ...[
          const SizedBox(height: 12),
          Text(loadError!, style: const TextStyle(color: AppColors.error)),
        ],
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(label: 'Campus name', controller: name, prefixIconData: Icons.school_outlined),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Latitude',
                  controller: lat,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  prefixIconData: Icons.my_location,
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Longitude',
                  controller: lng,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  prefixIconData: Icons.explore_outlined,
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Permitted radius (metres)',
                  controller: radius,
                  keyboardType: TextInputType.number,
                  prefixIconData: Icons.radar_outlined,
                  helperText: 'Employees outside this circle cannot Clock-IN or Clock-OUT. Typical: 80–150 m.',
                ),
                const AppFormFieldGap(),
                AppTextField(
                  label: 'Google Maps link (optional)',
                  controller: mapLink,
                  prefixIconData: Icons.map_outlined,
                  onChanged: _onMapLinkChanged,
                  helperText: 'Paste a maps link to fill coordinates, or save first then open the map.',
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: locating ? null : _useCurrentLocation,
                  icon: locating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.gps_fixed),
                  label: Text(locating ? 'Reading GPS…' : 'Use my current location'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _openMap,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open on map'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: saving ? null : _save,
                  icon: saving
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_outlined),
                  label: Text(saving ? 'Saving…' : 'Save campus location'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: SchoolTheme.emerald,
                  ),
                ),
                if (saved) ...[
                  const SizedBox(height: 12),
                  Text(
                    [
                      'Saved campus pin is active for Clock-IN and Clock-OUT.',
                      if (updatedBy != null && updatedBy!.isNotEmpty) 'Last updated by $updatedBy.',
                      if (updatedAt != null && updatedAt!.isNotEmpty) updatedAt!.replaceFirst('T', ' ').split('.').first,
                    ].join(' '),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: SchoolTheme.teal),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      'No admin pin yet. The default campus coordinates are shown until you save.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: SchoolTheme.slate),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
