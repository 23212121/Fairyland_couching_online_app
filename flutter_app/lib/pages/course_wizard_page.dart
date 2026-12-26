import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../widgets.dart';

class CourseWizardPage extends ConsumerStatefulWidget {
  const CourseWizardPage({super.key, this.existing});

  final Map<String, dynamic>? existing;

  @override
  ConsumerState<CourseWizardPage> createState() => _CourseWizardPageState();
}

class _CourseWizardPageState extends ConsumerState<CourseWizardPage> {
  static const _blue = Color(0xFF2563EB);
  static const _pageBg = Color(0xFFF3F6FB);
  static const _muted = Color(0xFF64748B);
  static const _ink = Color(0xFF0F172A);

  int step = 0;
  bool busy = false;
  bool freeCourse = false;
  bool hasDiscount = false;
  bool lifetime = false;
  bool published = true;
  bool allowPreview = true;
  String status = 'Active';
  String? teacherId;
  String? catalogSectionId;
  List<Map<String, dynamic>> teachers = [];
  List<Map<String, dynamic>> catalogBatches = [];

  late final title = TextEditingController(text: widget.existing?['title']?.toString() ?? '');
  late final description = TextEditingController(text: widget.existing?['description']?.toString() ?? '');
  late final className = TextEditingController(text: widget.existing?['className']?.toString() ?? '');
  late final sectionName = TextEditingController(text: widget.existing?['sectionName']?.toString() ?? 'All');
  late final subjectCode = TextEditingController(text: widget.existing?['subjectCode']?.toString() ?? '');
  late final price = TextEditingController(text: _initialListPrice());
  late final discounted = TextEditingController(text: widget.existing?['priceInr']?.toString() ?? '');
  late final months = TextEditingController(text: (widget.existing?['validityMonths'] ?? 12).toString());
  late final plan30 = TextEditingController(text: '199');
  late final plan180 = TextEditingController(text: '599');
  late final plan400 = TextEditingController(text: '999');
  bool offer30 = true;
  bool offer180 = true;
  bool offer400 = true;

  Future<void> _loadTeachersAndBatches() async {
    try {
      final api = ref.read(apiProvider);
      final results = await Future.wait([
        api.users(role: 'TEACHER'),
        api.myClassCatalogBatches(),
      ]);
      if (!mounted) return;
      setState(() {
        teachers = List<Map<String, dynamic>>.from(results[0] as List);
        catalogBatches = List<Map<String, dynamic>>.from(results[1] as List);
      });
    } catch (_) {}
  }

  final steps = const [
    ('Basic', 'Essential course details entry'),
    ('Info', 'Provide key course information'),
    ('Pricing', 'Set course pricing options'),
    ('Media', 'Upload course media content'),
    ('SEO', 'Optimize course for search engines'),
    ('Publish', 'Publish your course'),
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    catalogSectionId = existing?['catalogSectionId']?.toString();
    if (existing != null) {
      freeCourse = existing['free'] == true;
      lifetime = existing['lifetime'] == true || freeCourse;
      hasDiscount = existing['discountEnabled'] == true;
      published = existing['published'] == true;
      step = 0;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadTeachersAndBatches());
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    className.dispose();
    sectionName.dispose();
    subjectCode.dispose();
    price.dispose();
    discounted.dispose();
    months.dispose();
    plan30.dispose();
    plan180.dispose();
    plan400.dispose();
    super.dispose();
  }

  String _initialListPrice() {
    final list = widget.existing?['listPriceInr'];
    if (list != null) return list.toString();
    return widget.existing?['priceInr']?.toString() ?? '';
  }

  double get _listPrice => double.tryParse(price.text.trim()) ?? 0;
  double get _salePrice => double.tryParse(discounted.text.trim()) ?? 0;

  double get _discountPct {
    if (_listPrice <= 0 || _salePrice <= 0 || _salePrice >= _listPrice) return 0;
    return ((_listPrice - _salePrice) / _listPrice) * 100;
  }

  Future<void> _save() async {
    if (title.text.trim().isEmpty) {
      showMessage(context, 'Enter a subject name');
      setState(() => step = 0);
      return;
    }
    final isFree = freeCourse;
    final list = isFree ? 0.0 : _listPrice;
    if (!isFree && list < 1) {
      showMessage(context, 'Enter a course fee of at least ₹1');
      setState(() => step = 2);
      return;
    }
    if (hasDiscount && !isFree && (_salePrice < 1 || _salePrice >= list)) {
      showMessage(context, 'Discounted price must be lower than the course fee');
      setState(() => step = 2);
      return;
    }
    final monthCount = int.tryParse(months.text.trim()) ?? 12;
    final validityDays = lifetime || isFree ? null : monthCount * 30;
    final now = DateTime.now().toUtc();
    final end = now.add(const Duration(days: 3650));
    setState(() => busy = true);
    try {
      final plans = <Map<String, dynamic>>[];
      if (!isFree && !lifetime) {
        if (offer30) plans.add({'name': '30 Days', 'amountInr': _num(plan30.text, 199), 'validityDays': 30, 'recommended': false});
        if (offer180) plans.add({'name': '180 Days', 'amountInr': _num(plan180.text, 599), 'validityDays': 180, 'recommended': false});
        if (offer400) plans.add({'name': '400 Days', 'amountInr': _num(plan400.text, 999), 'validityDays': 400, 'recommended': true});
        if (plans.isEmpty) {
          plans.add({
            'name': '$monthCount Months',
            'amountInr': hasDiscount ? _salePrice : list,
            'validityDays': validityDays ?? 365,
            'recommended': true,
          });
        }
      }
      await ref.read(apiProvider).saveCourse({
        'title': title.text.trim(),
        'description': description.text.trim(),
        'priceInr': list,
        'startAt': now.toIso8601String(),
        'endAt': end.toIso8601String(),
        'published': published,
        'free': isFree,
        'discountEnabled': hasDiscount && !isFree,
        'discountedPriceInr': hasDiscount && !isFree ? _salePrice : null,
        'lifetime': lifetime || isFree,
        'validityMonths': lifetime || isFree ? null : monthCount,
        'validityDays': validityDays,
        'className': className.text.trim(),
        'sectionName': sectionName.text.trim(),
        'subjectCode': subjectCode.text.trim(),
        if (catalogSectionId != null && catalogSectionId!.isNotEmpty) 'catalogSectionId': catalogSectionId,
        if (teacherId != null) 'assignedTeacherId': teacherId,
        'pricingPlans': plans,
      }, id: widget.existing?['id']?.toString());
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  num _num(String raw, num fallback) => num.tryParse(raw.trim()) ?? fallback;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        title: Text(widget.existing == null ? 'Add New Course' : 'Edit Course', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: _Stepper(steps: steps, current: step, color: _blue),
          ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                  children: [
                    Card(
                      color: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFE8EEF5))),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (step == 0) _basic(),
                            if (step == 1) _info(),
                            if (step == 2) _pricing(),
                            if (step == 3) _media(),
                            if (step == 4) _seo(),
                            if (step == 5) _publish(),
                            const SizedBox(height: 22),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: step == 0 ? () => context.pop() : () => setState(() => step -= 1),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF475569),
                                      backgroundColor: const Color(0xFFF1F5F9),
                                      side: BorderSide.none,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: Text(step == 0 ? 'Cancel' : 'Previous'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: busy
                                        ? null
                                        : () {
                                            if (step < 5) {
                                              setState(() => step += 1);
                                            } else {
                                              _save();
                                            }
                                          },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _blue,
                                      padding: const EdgeInsets.symmetric(vertical: 16),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                    ),
                                    child: busy
                                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                        : Text(step < 5 ? 'Next' : 'Save course'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _basic() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(key: const ValueKey('wizard-title'), label: 'Subject Name', controller: title, isRequired: true, prefixIconData: Icons.menu_book_outlined),
        const AppFormFieldGap(),
        AppTextField(label: 'Class', controller: className, hintText: 'Class 10', prefixIconData: Icons.class_outlined),
        const AppFormFieldGap(),
        AppTextField(label: 'Section', controller: sectionName, hintText: 'A, B or All', prefixIconData: Icons.groups_outlined),
        if (catalogBatches.isNotEmpty) ...[
          const SizedBox(height: 12),
          DropdownButtonFormField<String?>(
            value: catalogBatches.any((b) => b['id']?.toString() == catalogSectionId) ? catalogSectionId : null,
            decoration: const InputDecoration(
              labelText: 'Link to coaching batch (auto-enroll after payment)',
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(value: null, child: Text('None')),
              for (final b in catalogBatches)
                DropdownMenuItem(
                  value: b['id']?.toString(),
                  child: Text('${b['displayName'] ?? b['name']} · ${b['className'] ?? ''}'),
                ),
            ],
            onChanged: (v) => setState(() => catalogSectionId = v),
          ),
        ],
        const AppFormFieldGap(),
        AppTextField(label: 'Subject Description', controller: description, maxLines: 4, minLines: 3, prefixIconData: Icons.notes_outlined),
      ],
    );
  }

  Widget _info() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(key: const ValueKey('wizard-code'), label: 'Subject Code', controller: subjectCode, hintText: 'MATH-10', prefixIconData: Icons.tag),
        const AppFormFieldGap(),
        AppDropdownField<String>(
          label: 'Assigned Teacher',
          value: teacherId ?? '',
          prefixIconData: Icons.person_outline,
          items: [
            const DropdownMenuItem(value: '', child: Text('Assign later')),
            for (final teacher in teachers)
              if ((teacher['id']?.toString() ?? '').isNotEmpty)
                DropdownMenuItem(value: teacher['id'].toString(), child: Text(teacher['fullName']?.toString() ?? 'Teacher')),
          ],
          onChanged: (value) => setState(() => teacherId = (value == null || value.isEmpty) ? null : value),
        ),
        const AppFormFieldGap(),
        const Text('Video Access', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 6),
        const Text('Subject enrolled students. Access is granted at subject level, not per video.', style: TextStyle(color: _muted, height: 1.4)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: allowPreview,
          onChanged: (value) => setState(() => allowPreview = value),
          title: const Text('Allow preview videos'),
        ),
      ],
    );
  }

  Widget _pricing() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Is this as a free course?', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: freeCourse,
          onChanged: (value) => setState(() {
            freeCourse = value ?? false;
            if (freeCourse) lifetime = true;
          }),
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Check if this is a free course'),
        ),
        const SizedBox(height: 8),
        AppTextField(
          key: const ValueKey('wizard-price'),
          label: 'Course price (₹)',
          controller: price,
          enabled: !freeCourse,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          prefixIconData: Icons.currency_rupee,
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 16),
        const Text('This course has a discount?', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: hasDiscount && !freeCourse,
          onChanged: freeCourse ? null : (value) => setState(() => hasDiscount = value ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('Check if this course has discount'),
        ),
        if (hasDiscount && !freeCourse) ...[
          AppTextField(
            label: 'Discounted price (₹)',
            controller: discounted,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            prefixIconData: Icons.local_offer_outlined,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
            onChanged: (_) => setState(() {}),
          ),
          if (_discountPct > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text.rich(
                TextSpan(
                  text: 'This course has ',
                  style: const TextStyle(color: _muted),
                  children: [
                    TextSpan(text: '${_discountPct.toStringAsFixed(2)}% Discount', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
        ],
        const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Divider()),
        const Text('Expiry period', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 8),
        Row(
          children: [
            _RadioChip(label: 'Lifetime', selected: lifetime || freeCourse, onTap: () => setState(() => lifetime = true)),
            const SizedBox(width: 16),
            _RadioChip(label: 'Limited time', selected: !lifetime && !freeCourse, onTap: freeCourse ? null : () => setState(() => lifetime = false)),
          ],
        ),
        if (!lifetime && !freeCourse) ...[
          const SizedBox(height: 16),
          AppTextField(
            label: 'Number of month',
            controller: months,
            keyboardType: TextInputType.number,
            prefixIconData: Icons.calendar_month_outlined,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
            child: const Text('After purchase, students can access the course until your selected time.', style: TextStyle(color: Color(0xFF2563EB), fontSize: 13)),
          ),
          const SizedBox(height: 18),
          const Text('Subscription plans', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 6),
          const Text('Students can pick a plan when they buy this subject.', style: TextStyle(color: _muted)),
          _PlanRow(label: '30 Days', price: plan30, enabled: offer30, onChanged: (v) => setState(() => offer30 = v)),
          _PlanRow(label: '180 Days', price: plan180, enabled: offer180, onChanged: (v) => setState(() => offer180 = v)),
          _PlanRow(label: '400 Days', price: plan400, enabled: offer400, onChanged: (v) => setState(() => offer400 = v)),
        ],
      ],
    );
  }

  Widget _media() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Subject image', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        SizedBox(height: 8),
        Text('You can add a cover from Videos later. Subject folders and published videos appear automatically for enrolled students.', style: TextStyle(color: _muted, height: 1.45)),
        SizedBox(height: 16),
        Text('Preview videos', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        SizedBox(height: 8),
        Text('Mark a video as Free Preview when you upload it. Paid videos stay locked until the student has an active enrollment.', style: TextStyle(color: _muted, height: 1.45)),
      ],
    );
  }

  Widget _seo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppTextField(label: 'Public description', controller: description, maxLines: 5, minLines: 3, prefixIconData: Icons.search),
        const SizedBox(height: 12),
        const Text('This text is shown on the student purchase popup and subject library.', style: TextStyle(color: _muted, height: 1.45)),
      ],
    );
  }

  Widget _publish() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Subject Status', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        const SizedBox(height: 8),
        Row(
          children: [
            _RadioChip(label: 'Active', selected: status == 'Active', onTap: () => setState(() => status = 'Active')),
            const SizedBox(width: 16),
            _RadioChip(
              label: 'Inactive',
              selected: status == 'Inactive',
              onTap: () => setState(() {
                status = 'Inactive';
                published = false;
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Publish Status', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: published && status == 'Active',
          onChanged: status == 'Inactive' ? null : (value) => setState(() => published = value),
          title: const Text('Published'),
          subtitle: const Text('Draft courses stay hidden from students'),
        ),
        const SizedBox(height: 8),
        Text(
          freeCourse
              ? 'Eligible students can open this subject without payment.'
              : lifetime
                  ? 'Students keep access after purchase until you unpublish the subject.'
                  : 'Access expires ${months.text.trim().isEmpty ? '12' : months.text.trim()} months after payment is confirmed.',
          style: const TextStyle(color: _muted, height: 1.45),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.steps, required this.current, required this.color});

  final List<(String, String)> steps;
  final int current;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (var i = 0; i < steps.length; i++) ...[
            if (i > 0) Container(width: 36, height: 2, color: i <= current ? color : const Color(0xFFE2E8F0)),
            SizedBox(
              width: 108,
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: i < current
                        ? color
                        : i == current
                            ? color
                            : const Color(0xFFE2E8F0),
                    foregroundColor: i <= current ? Colors.white : const Color(0xFF94A3B8),
                    child: i < current ? const Icon(Icons.check, size: 16) : Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  const SizedBox(height: 8),
                  Text(steps[i].$1, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700, color: i == current ? color : const Color(0xFF334155))),
                  Text(steps[i].$2, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8), height: 1.2)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RadioChip extends StatelessWidget {
  const _RadioChip({required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Row(
        children: [
          Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? const Color(0xFF2563EB) : const Color(0xFF94A3B8)),
          const SizedBox(width: 6),
          Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: selected ? const Color(0xFF2563EB) : const Color(0xFF334155))),
        ],
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.label, required this.price, required this.enabled, required this.onChanged});

  final String label;
  final TextEditingController price;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: enabled,
      onChanged: (value) => onChanged(value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      title: Row(
        children: [
          Expanded(child: Text(label)),
          SizedBox(
            width: 110,
            child: AppTextField(
              controller: price,
              enabled: enabled,
              compact: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              hintText: '₹ 0',
            ),
          ),
        ],
      ),
    );
  }
}
