import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../location_map_link.dart';
import '../router_utils.dart';
import '../session.dart';
import '../widgets.dart';

class StudentAdmissionPage extends ConsumerStatefulWidget {
  const StudentAdmissionPage({super.key, this.fromBoard = false});

  final bool fromBoard;

  @override
  ConsumerState<StudentAdmissionPage> createState() => _StudentAdmissionPageState();
}

class _StudentAdmissionPageState extends ConsumerState<StudentAdmissionPage> {
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final alternate = TextEditingController();
  final parent = TextEditingController();
  final parentPhone = TextEditingController();
  final parentEmail = TextEditingController();
  final address = TextEditingController();
  final pin = TextEditingController();
  final locationMapLink = TextEditingController();
  double? locationLatitude;
  double? locationLongitude;
  bool locationLinkEdited = false;
  final school = TextEditingController();
  final previous = TextEditingController();
  final birth = TextEditingController();
  final admission = TextEditingController();
  final courseStart = TextEditingController();
  final courseEnd = TextEditingController();
  final fee = TextEditingController();
  final discount = TextEditingController(text: '0');
  final received = TextEditingController(text: '0');
  final username = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();

  Map<String, dynamic> options = {};
  List<Map<String, dynamic>> rows = [];
  String? gender;
  String? stateName;
  String? city;
  String institute = 'FAIRYLAND';
  String className = 'Class 10';
  String? board;
  String session = '2026-27';
  String? course;
  String? batch;
  String? teacherId;
  String discountType = 'AMOUNT';
  String payment = 'PENDING';
  String enrollment = 'PENDING';
  String account = 'ACTIVE';
  final subjects = <String>{};
  List<int>? photo;
  String? photoName;
  bool usernameEdited = false;
  bool loading = true;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    admission.text = _iso(now);
    name.addListener(() {
      if (!usernameEdited) username.text = _slug(name.text);
    });
    address.addListener(_maybeRefreshMapLink);
    pin.addListener(_maybeRefreshMapLink);
    load();
  }

  Future<void> _useCurrentLocation() async {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      if (mounted) showMessage(context, 'Allow location access to pin the exact address on the map');
      return;
    }
    try {
      final position = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high));
      setState(() {
        locationLatitude = position.latitude;
        locationLongitude = position.longitude;
        locationLinkEdited = true;
        locationMapLink.text = mapLinkFromCoordinates(position.latitude, position.longitude);
      });
    } catch (_) {
      if (mounted) showMessage(context, 'Could not read GPS location. Enter address or paste a Google Maps link.');
    }
  }

  Future<void> _openMapLink() async {
    final link = locationMapLink.text.trim();
    if (link.isEmpty) {
      showMessage(context, 'Add address or use GPS to build a map link first');
      return;
    }
    final uri = Uri.parse(link);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showMessage(context, 'Could not open the map link');
    }
  }

  Future<void> _copyMapLink() async {
    final link = locationMapLink.text.trim();
    if (link.isEmpty) {
      showMessage(context, 'No map link to copy yet');
      return;
    }
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) showMessage(context, 'Map link copied — share it with the technician or lab');
  }

  void _refreshMapLinkFromAddress() {
    setState(() {
      locationLinkEdited = false;
      _applyMapLinkFromAddress();
    });
  }

  void _onLocationLinkChanged(String value) {
    locationLinkEdited = true;
    final coords = coordinatesFromMapLink(value);
    setState(() {
      locationLatitude = coords?.lat;
      locationLongitude = coords?.lng;
    });
  }

  void _maybeRefreshMapLink() {
    if (locationLinkEdited || !mounted) return;
    setState(_applyMapLinkFromAddress);
  }

  void _applyMapLinkFromAddress() {
    final link = mapLinkFromAddress(
      address: address.text,
      city: city,
      state: stateName,
      pinCode: pin.text,
    );
    if (link.isEmpty) return;
    locationLatitude = null;
    locationLongitude = null;
    locationMapLink.text = link;
  }

  @override
  void dispose() {
    address.removeListener(_maybeRefreshMapLink);
    pin.removeListener(_maybeRefreshMapLink);
    for (final controller in [name, email, phone, alternate, parent, parentPhone, parentEmail, address, pin, locationMapLink, school, previous, birth, admission, courseStart, courseEnd, fee, discount, received, username, password, confirm]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> load() async {
    try {
      final api = ref.read(apiProvider);
      final loadedOptions = await api.registrationOptions();
      final loadedRows = await api.registrations();
      if (!mounted) return;
      final courses = _strings(loadedOptions['courses']);
      final session = ref.read(sessionProvider);
      setState(() {
        options = loadedOptions;
        rows = loadedRows;
        course ??= courses.isEmpty ? null : courses.first;
        if (session.role == 'TEACHER' && session.userId != null) {
          teacherId = session.userId;
        }
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => loading = false);
      showMessage(context, errorText(error));
    }
  }

  Future<void> pickDate(TextEditingController controller, {DateTime? first, DateTime? last}) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(controller.text) ?? now,
      firstDate: first ?? DateTime(1990),
      lastDate: last ?? DateTime(now.year + 6),
    );
    if (picked != null) setState(() => controller.text = _iso(picked));
  }

  Future<void> pickPhoto() async {
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'], withData: true);
    if (picked == null || picked.files.isEmpty) return;
    setState(() {
      photo = picked.files.single.bytes;
      photoName = picked.files.single.name;
    });
  }

  void reset() {
    for (final controller in [name, email, phone, alternate, parent, parentPhone, parentEmail, address, pin, school, previous, birth, courseStart, courseEnd, password, confirm]) {
      controller.clear();
    }
    fee.clear();
    discount.text = '0';
    received.text = '0';
    username.clear();
    setState(() {
      gender = null;
      stateName = null;
      city = null;
      locationMapLink.clear();
      locationLatitude = null;
      locationLongitude = null;
      locationLinkEdited = false;
      institute = 'FAIRYLAND';
      className = 'Class 10';
      board = null;
      session = '2026-27';
      course = _strings(options['courses']).firstOrNull;
      batch = null;
      teacherId = null;
      discountType = 'AMOUNT';
      payment = 'PENDING';
      enrollment = 'PENDING';
      account = 'ACTIVE';
      subjects.clear();
      photo = null;
      photoName = null;
      usernameEdited = false;
      admission.text = _iso(DateTime.now());
    });
  }

  Future<void> save() async {
    final role = ref.read(sessionProvider).role;
    if (!isAdmin(role) && role != 'TEACHER') {
      showMessage(context, 'Only a teacher or administrator can register a student');
      return;
    }
    if (password.text != confirm.text) {
      showMessage(context, 'Password and confirm password must match');
      return;
    }
    setState(() => saving = true);
    try {
      final saved = await ref.read(apiProvider).registerStudent({
        'fullName': name.text.trim(),
        'dateOfBirth': _blank(birth.text),
        'gender': gender,
        'email': email.text.trim(),
        'phone': phone.text.trim(),
        'alternatePhone': alternate.text.trim(),
        'parentName': parent.text.trim(),
        'parentPhone': parentPhone.text.trim(),
        'parentEmail': parentEmail.text.trim(),
        'address': address.text.trim(),
        'state': stateName,
        'city': city,
        'pinCode': pin.text.trim(),
        'mapLocationLink': locationMapLink.text.trim(),
        if (locationLatitude != null) 'latitude': locationLatitude,
        if (locationLongitude != null) 'longitude': locationLongitude,
        'institute': institute,
        'className': className,
        'board': board,
        'schoolName': school.text.trim(),
        'academicSession': session,
        'subjects': subjects.toList(),
        'previousQualification': previous.text.trim(),
        'courseName': course,
        'batchName': batch,
        'teacherId': teacherId,
        'admissionDate': _blank(admission.text),
        'courseStart': _blank(courseStart.text),
        'courseEnd': _blank(courseEnd.text),
        'totalFee': num.tryParse(fee.text.trim()) ?? 0,
        'discountType': discountType,
        'discountValue': num.tryParse(discount.text.trim()) ?? 0,
        'amountReceived': num.tryParse(received.text.trim()) ?? 0,
        'paymentStatus': payment,
        'enrollmentStatus': enrollment,
        'username': username.text.trim(),
        'password': password.text,
        'confirmPassword': confirm.text,
        'accountStatus': account,
      }, photo: photo, photoName: photoName);
      final sms = 'SMS from ${saved['smsFrom']} to ${saved['smsTo']}: ${saved['smsBody']}';
      if (widget.fromBoard && mounted) {
        final code = saved['studentCode']?.toString() ?? '';
        showMessage(context, code.isEmpty ? 'Student registered. $sms' : 'Student ID $code created. $sms');
        context.pop();
        return;
      }
      reset();
      await load();
      if (mounted) showMessage(context, sms);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final embedded = inSchoolManageShell(context);
    if (loading) {
      return embedded
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final role = ref.watch(sessionProvider).role;
    final canSave = isAdmin(role) || role == 'TEACHER';
    final cities = stateName == null ? const <String>[] : _strings((options['cities'] as Map?)?[stateName]);
    final body = ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Student registration', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFE7F3EE),
            child: ListTile(
              leading: const Icon(Icons.badge_outlined, color: Color(0xFF0E6B56)),
              title: const Text('Student ID'),
              subtitle: Text(
                widget.fromBoard
                    ? 'The system assigns a unique ID when you save, for example STU-${DateTime.now().year}-0001. You do not type this yourself.'
                    : 'Each student gets a unique system ID (STU-year-number) at registration. It appears in the list after save.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Basic student information', style: Theme.of(context).textTheme.titleMedium),
          const AppFormFieldGap(height: 12),
          AppTextField(label: 'Student full name', controller: name, isRequired: true, prefixIconData: Icons.person_outline),
          const AppFormFieldGap(),
          _dateField(birth, 'Date of birth', () => pickDate(birth, last: DateTime.now()), required: true),
          const AppFormFieldGap(),
          const Text('Gender'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final item in _strings(options['genders']))
                ChoiceChip(label: Text(item), selected: gender == item, onSelected: (_) => setState(() => gender = gender == item ? null : item)),
            ],
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Mobile number', controller: phone, keyboardType: TextInputType.phone, isRequired: true, prefixIconData: Icons.phone_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Alternate mobile number', controller: alternate, keyboardType: TextInputType.phone, prefixIconData: Icons.phone_android_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Student email', controller: email, keyboardType: TextInputType.emailAddress, prefixIconData: Icons.mail_outline),
          const AppFormFieldGap(),
          OutlinedButton.icon(onPressed: pickPhoto, icon: const Icon(Icons.photo_outlined), label: Text(photoName ?? 'Student photo')),
          const AppFormFieldGap(),
          AppTextField(label: 'Parent/guardian name', controller: parent, isRequired: true, prefixIconData: Icons.family_restroom_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Parent mobile number', controller: parentPhone, keyboardType: TextInputType.phone, isRequired: true, prefixIconData: Icons.phone_in_talk_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Parent email', controller: parentEmail, keyboardType: TextInputType.emailAddress, prefixIconData: Icons.alternate_email_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Address', controller: address, minLines: 2, maxLines: 4, prefixIconData: Icons.home_outlined),
          const AppFormFieldGap(),
          _menu('State', stateName, _strings(options['states']), (value) => setState(() { stateName = value; city = null; _maybeRefreshMapLink(); }), icon: Icons.map_outlined),
          if (cities.isNotEmpty) ...[const AppFormFieldGap(), _menu('City', city, cities, (value) => setState(() { city = value; _maybeRefreshMapLink(); }), icon: Icons.location_city_outlined)],
          const AppFormFieldGap(),
          AppTextField(label: 'PIN code', controller: pin, keyboardType: TextInputType.number, prefixIconData: Icons.pin_outlined),
          const AppFormFieldGap(height: 12),
          Text('Location map link', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Share this link with a technician or lab so they can open Maps, search the address, and navigate to the exact pin.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey.shade700),
          ),
          const AppFormFieldGap(height: 8),
          AppTextField(
            label: 'Google Maps link',
            controller: locationMapLink,
            minLines: 2,
            maxLines: 3,
            prefixIconData: Icons.map_outlined,
            helperText: locationLatitude != null && locationLongitude != null
                ? 'GPS pin: ${locationLatitude!.toStringAsFixed(5)}, ${locationLongitude!.toStringAsFixed(5)}'
                : 'Built from address when you pick state/city, or paste a shared Maps link',
            onChanged: _onLocationLinkChanged,
          ),
          const AppFormFieldGap(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(onPressed: _useCurrentLocation, icon: const Icon(Icons.my_location_outlined), label: const Text('Use GPS pin')),
              OutlinedButton.icon(onPressed: _refreshMapLinkFromAddress, icon: const Icon(Icons.refresh_outlined), label: const Text('From address')),
              OutlinedButton.icon(onPressed: _openMapLink, icon: const Icon(Icons.open_in_new_outlined), label: const Text('Open map')),
              OutlinedButton.icon(onPressed: _copyMapLink, icon: const Icon(Icons.link_outlined), label: const Text('Copy link')),
            ],
          ),
          const SizedBox(height: 16),
          Text('Academic details', style: Theme.of(context).textTheme.titleMedium),
          const ListTile(contentPadding: EdgeInsets.zero, title: Text('Student ID'), subtitle: Text('Auto-generated when you save')),
          _menu('Institute *', institute, _strings(options['institutes']), (value) => setState(() => institute = value ?? institute)),
          _menu('Class/grade *', className, _strings(options['classes']), (value) => setState(() => className = value ?? className)),
          _menu('Board', board, _strings(options['boards']), (value) => setState(() => board = value)),
          AppTextField(label: 'School name', controller: school, prefixIconData: Icons.school_outlined),
          const AppFormFieldGap(),
          _menu('Academic session *', session, _strings(options['sessions']), (value) => setState(() => session = value ?? session), icon: Icons.date_range_outlined),
          const AppFormFieldGap(),
          const Text('Subjects'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final item in _strings(options['subjects']))
                FilterChip(label: Text(item), selected: subjects.contains(item), onSelected: (on) => setState(() => on ? subjects.add(item) : subjects.remove(item))),
            ],
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Previous qualification', controller: previous, prefixIconData: Icons.history_edu_outlined),
          const SizedBox(height: 16),
          Text('Course and fee details', style: Theme.of(context).textTheme.titleMedium),
          _menu('Course name *', course, _strings(options['courses']), (value) => setState(() => course = value)),
          _menu('Batch name', batch, _strings(options['batches']), (value) => setState(() => batch = value)),
          _menu('Assigned teacher', teacherId, [for (final item in _teachers()) item['id'].toString()], (value) => setState(() => teacherId = value), labels: {for (final item in _teachers()) item['id'].toString(): item['fullName']?.toString() ?? 'Teacher'}),
          const AppFormFieldGap(),
          _dateField(admission, 'Admission date', () => pickDate(admission), required: true),
          const AppFormFieldGap(),
          _dateField(courseStart, 'Course start date', () => pickDate(courseStart)),
          const AppFormFieldGap(),
          _dateField(courseEnd, 'Course end date', () => pickDate(courseEnd)),
          const AppFormFieldGap(),
          AppTextField(label: 'Total course fee', controller: fee, keyboardType: TextInputType.number, prefixIconData: Icons.payments_outlined),
          const AppFormFieldGap(),
          _menu('Discount', discountType, _strings(options['discountTypes']), (value) => setState(() => discountType = value ?? discountType), labels: const {'AMOUNT': 'Amount', 'PERCENT': 'Percentage'}, icon: Icons.discount_outlined),
          const AppFormFieldGap(),
          AppTextField(
            label: discountType == 'PERCENT' ? 'Discount percent' : 'Discount amount',
            controller: discount,
            keyboardType: TextInputType.number,
            prefixIconData: Icons.percent_outlined,
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Amount received', controller: received, keyboardType: TextInputType.number, prefixIconData: Icons.account_balance_wallet_outlined),
          const AppFormFieldGap(),
          _menu('Payment status *', payment, _strings(options['paymentStatuses']), (value) => setState(() => payment = value ?? payment), labels: const {'PAID': 'Paid', 'PARTIAL': 'Partial', 'UNPAID': 'Unpaid', 'PENDING': 'Pending'}, icon: Icons.payment_outlined),
          const AppFormFieldGap(),
          _menu('Enrollment status *', enrollment, _strings(options['enrollmentStatuses']), (value) => setState(() => enrollment = value ?? enrollment), labels: const {'ACTIVE': 'Active', 'INACTIVE': 'Inactive', 'PENDING': 'Pending'}, icon: Icons.how_to_reg_outlined),
          const SizedBox(height: 16),
          Text('Login and account', style: Theme.of(context).textTheme.titleMedium),
          const AppFormFieldGap(height: 12),
          AppTextField(
            label: 'Sign-in username',
            controller: username,
            isRequired: true,
            helperText: 'For login only. Student ID is assigned separately by the system.',
            prefixIconData: Icons.account_circle_outlined,
            onChanged: (_) => usernameEdited = true,
          ),
          const AppFormFieldGap(),
          AppTextField(label: 'Password', controller: password, obscureText: true, isRequired: true, prefixIconData: Icons.lock_outline),
          const AppFormFieldGap(),
          AppTextField(label: 'Confirm password', controller: confirm, obscureText: true, isRequired: true, prefixIconData: Icons.lock_outline),
          const AppFormFieldGap(),
          _menu('Account status *', account, _strings(options['accountStatuses']), (value) => setState(() => account = value ?? account), labels: const {'ACTIVE': 'Active', 'INACTIVE': 'Inactive', 'BLOCKED': 'Blocked'}, icon: Icons.verified_user_outlined),
          const SizedBox(height: 8),
          const Text('The password is sent once and stored as a secure hash. It is not kept on this form.'),
          const SizedBox(height: 12),
          if (canSave)
            Row(
              children: [
                Expanded(child: FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Register student'))),
                const SizedBox(width: 12),
                Expanded(child: OutlinedButton(onPressed: saving ? null : reset, child: const Text('Reset'))),
              ],
            )
          else
            const Text('Only a teacher or administrator can register a student.'),
          const SizedBox(height: 24),
          Text('Admissions', style: Theme.of(context).textTheme.titleMedium),
          if (rows.isEmpty) const EmptyView(title: 'No admissions yet'),
          for (final row in rows)
            Card(
              child: ListTile(
                title: Text('${row['studentCode'] ?? ''} · ${row['fullName'] ?? ''}'),
                subtitle: Text(
                  '${row['className'] ?? ''} · ${row['courseName'] ?? ''}\n'
                  '${row['phone'] ?? ''} · ${row['parentName'] ?? ''}\n'
                  '${row['city'] ?? ''}${row['state'] != null ? ', ${row['state']}' : ''}\n'
                  '${row['mapLocationLink'] != null && row['mapLocationLink'].toString().isNotEmpty ? 'Map: ${row['mapLocationLink']}\n' : ''}'
                  'Sign in: ${row['signInEmail'] ?? ''}\n'
                  '${row['smsBody'] == null ? 'No admission SMS yet' : 'SMS from ${row['smsFrom']} to ${row['smsTo']}: ${row['smsBody']}'}\n'
                  '${_label(row['paymentStatus'])} · ${money(row['outstanding'])} outstanding · ${_label(row['accountStatus'])}',
                ),
                isThreeLine: true,
              ),
            ),
        ],
      );
    if (embedded) {
      return ColoredBox(color: const Color(0xFFF5F7FB), child: body);
    }
    return Scaffold(
      appBar: fairylandAppBar(context, title: widget.fromBoard ? 'Add student' : 'Student admission'),
      body: body,
    );
  }

  Widget _dateField(TextEditingController controller, String label, VoidCallback onPick, {bool required = false}) {
    return AppTextField(
      label: label,
      controller: controller,
      readOnly: true,
      isRequired: required,
      onTap: onPick,
      prefixIconData: Icons.calendar_today_outlined,
      suffixIcon: const Icon(Icons.date_range_outlined),
      hintText: 'Tap to pick date',
    );
  }

  Widget _menu(String label, String? value, List<String> items, ValueChanged<String?> onChanged, {Map<String, String>? labels, IconData? icon}) {
    final clean = label.replaceAll('*', '').trim();
    final required = label.contains('*');
    return AppDropdownField<String>(
      label: clean,
      isRequired: required,
      value: value != null && items.contains(value) ? value : null,
      prefixIconData: icon ?? Icons.arrow_drop_down_circle_outlined,
      items: [for (final item in items) DropdownMenuItem(value: item, child: Text(labels?[item] ?? item))],
      onChanged: onChanged,
    );
  }

  List<Map<String, dynamic>> _teachers() {
    final value = options['teachers'];
    if (value is! List) return const [];
    return [for (final item in value) if (item is Map) Map<String, dynamic>.from(item)];
  }

  List<String> _strings(dynamic value) {
    if (value is! List) return const [];
    return [for (final item in value) item.toString()];
  }

  String _iso(DateTime value) {
    return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  }

  String _slug(String value) {
    final cleaned = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '.').replaceAll(RegExp(r'^\.|\.$'), '');
    return cleaned.length < 3 ? '' : cleaned;
  }

  String? _blank(String value) {
    final cleaned = value.trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  String _label(dynamic value) {
    return switch (value?.toString()) {
      'PAID' => 'Paid',
      'PARTIAL' => 'Partial',
      'UNPAID' => 'Unpaid',
      'PENDING' => 'Pending',
      'ACTIVE' => 'Active',
      'INACTIVE' => 'Inactive',
      'BLOCKED' => 'Blocked',
      _ => value?.toString() ?? '',
    };
  }
}
