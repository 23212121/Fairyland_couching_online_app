import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

class StudentAdmissionPage extends ConsumerStatefulWidget {
  const StudentAdmissionPage({super.key});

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
  String institute = 'Fairyland';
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
    load();
  }

  @override
  void dispose() {
    for (final controller in [name, email, phone, alternate, parent, parentPhone, parentEmail, address, pin, school, previous, birth, admission, courseStart, courseEnd, fee, discount, received, username, password, confirm]) {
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
      setState(() {
        options = loadedOptions;
        rows = loadedRows;
        course ??= courses.isEmpty ? null : courses.first;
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
      institute = 'Fairyland';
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
    if (!isAdmin(ref.read(sessionProvider).role)) {
      showMessage(context, 'Only an administrator can save an admission');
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
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final admin = isAdmin(ref.watch(sessionProvider).role);
    final cities = stateName == null ? const <String>[] : _strings((options['cities'] as Map?)?[stateName]);
    return Scaffold(
      appBar: AppBar(title: const Text('Student admission')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Student registration', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          Text('Basic student information', style: Theme.of(context).textTheme.titleMedium),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Student full name *')),
          _dateField(birth, 'Date of birth *', () => pickDate(birth, last: DateTime.now())),
          const SizedBox(height: 8),
          const Text('Gender'),
          Wrap(
            spacing: 8,
            children: [
              for (final item in _strings(options['genders']))
                ChoiceChip(label: Text(item), selected: gender == item, onSelected: (_) => setState(() => gender = gender == item ? null : item)),
            ],
          ),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile number *')),
          TextField(controller: alternate, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Alternate mobile number')),
          TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Student email')),
          OutlinedButton.icon(onPressed: pickPhoto, icon: const Icon(Icons.photo_outlined), label: Text(photoName ?? 'Student photo')),
          TextField(controller: parent, decoration: const InputDecoration(labelText: 'Parent/guardian name *')),
          TextField(controller: parentPhone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Parent mobile number *')),
          TextField(controller: parentEmail, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Parent email')),
          TextField(controller: address, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Address')),
          _menu('State', stateName, _strings(options['states']), (value) => setState(() { stateName = value; city = null; })),
          if (cities.isNotEmpty) _menu('City', city, cities, (value) => setState(() => city = value)),
          TextField(controller: pin, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'PIN code')),
          const SizedBox(height: 16),
          Text('Academic details', style: Theme.of(context).textTheme.titleMedium),
          const ListTile(contentPadding: EdgeInsets.zero, title: Text('Student ID'), subtitle: Text('Auto-generated when you save')),
          _menu('Institute *', institute, _strings(options['institutes']), (value) => setState(() => institute = value ?? institute)),
          _menu('Class/grade *', className, _strings(options['classes']), (value) => setState(() => className = value ?? className)),
          _menu('Board', board, _strings(options['boards']), (value) => setState(() => board = value)),
          TextField(controller: school, decoration: const InputDecoration(labelText: 'School name')),
          _menu('Academic session *', session, _strings(options['sessions']), (value) => setState(() => session = value ?? session)),
          const SizedBox(height: 8),
          const Text('Subjects'),
          Wrap(
            spacing: 8,
            children: [
              for (final item in _strings(options['subjects']))
                FilterChip(label: Text(item), selected: subjects.contains(item), onSelected: (on) => setState(() => on ? subjects.add(item) : subjects.remove(item))),
            ],
          ),
          TextField(controller: previous, decoration: const InputDecoration(labelText: 'Previous qualification')),
          const SizedBox(height: 16),
          Text('Course and fee details', style: Theme.of(context).textTheme.titleMedium),
          _menu('Course name *', course, _strings(options['courses']), (value) => setState(() => course = value)),
          _menu('Batch name', batch, _strings(options['batches']), (value) => setState(() => batch = value)),
          _menu('Assigned teacher', teacherId, [for (final item in _teachers()) item['id'].toString()], (value) => setState(() => teacherId = value), labels: {for (final item in _teachers()) item['id'].toString(): item['fullName']?.toString() ?? 'Teacher'}),
          _dateField(admission, 'Admission date *', () => pickDate(admission)),
          _dateField(courseStart, 'Course start date', () => pickDate(courseStart)),
          _dateField(courseEnd, 'Course end date', () => pickDate(courseEnd)),
          TextField(controller: fee, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Total course fee')),
          _menu('Discount', discountType, _strings(options['discountTypes']), (value) => setState(() => discountType = value ?? discountType), labels: const {'AMOUNT': 'Amount', 'PERCENT': 'Percentage'}),
          TextField(controller: discount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: discountType == 'PERCENT' ? 'Discount percent' : 'Discount amount')),
          TextField(controller: received, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Amount received')),
          _menu('Payment status *', payment, _strings(options['paymentStatuses']), (value) => setState(() => payment = value ?? payment), labels: const {'PAID': 'Paid', 'PARTIAL': 'Partial', 'UNPAID': 'Unpaid', 'PENDING': 'Pending'}),
          _menu('Enrollment status *', enrollment, _strings(options['enrollmentStatuses']), (value) => setState(() => enrollment = value ?? enrollment), labels: const {'ACTIVE': 'Active', 'INACTIVE': 'Inactive', 'PENDING': 'Pending'}),
          const SizedBox(height: 16),
          Text('Login and account', style: Theme.of(context).textTheme.titleMedium),
          TextField(
            controller: username,
            decoration: const InputDecoration(labelText: 'Username *'),
            onChanged: (_) => usernameEdited = true,
          ),
          TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password *')),
          TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Confirm password *')),
          _menu('Account status *', account, _strings(options['accountStatuses']), (value) => setState(() => account = value ?? account), labels: const {'ACTIVE': 'Active', 'INACTIVE': 'Inactive', 'BLOCKED': 'Blocked'}),
          const SizedBox(height: 8),
          const Text('The password is sent once and stored as a secure hash. It is not kept on this form.'),
          const SizedBox(height: 12),
          if (admin)
            Row(
              children: [
                Expanded(child: FilledButton(onPressed: saving ? null : save, child: Text(saving ? 'Saving...' : 'Save admission'))),
                const SizedBox(width: 12),
                Expanded(child: OutlinedButton(onPressed: saving ? null : reset, child: const Text('Reset'))),
              ],
            )
          else
            const Text('Only an administrator can write this form.'),
          const SizedBox(height: 24),
          Text('Admissions', style: Theme.of(context).textTheme.titleMedium),
          if (rows.isEmpty) const EmptyView(title: 'No admissions yet'),
          for (final row in rows)
            Card(
              child: ListTile(
                title: Text('${row['studentCode'] ?? ''} · ${row['fullName'] ?? ''}'),
                subtitle: Text('${row['className'] ?? ''} · ${row['courseName'] ?? ''}\n${row['phone'] ?? ''} · ${row['parentName'] ?? ''}\nSign in: ${row['signInEmail'] ?? ''}\n${row['smsBody'] == null ? 'No admission SMS yet' : 'SMS from ${row['smsFrom']} to ${row['smsTo']}: ${row['smsBody']}'}\n${_label(row['paymentStatus'])} · ${money(row['outstanding'])} outstanding · ${_label(row['accountStatus'])}'),
                isThreeLine: true,
              ),
            ),
        ],
      ),
    );
  }

  Widget _dateField(TextEditingController controller, String label, VoidCallback onPick) {
    return TextField(
      controller: controller,
      readOnly: true,
      decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today_outlined)),
      onTap: onPick,
    );
  }

  Widget _menu(String label, String? value, List<String> items, ValueChanged<String?> onChanged, {Map<String, String>? labels}) {
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-$value-${items.length}'),
      initialValue: value != null && items.contains(value) ? value : null,
      decoration: InputDecoration(labelText: label),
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
