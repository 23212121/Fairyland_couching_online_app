import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';
import 'catalog/razorpay_checkout.dart';

class CoursesPage extends ConsumerStatefulWidget {
  const CoursesPage({super.key});

  @override
  ConsumerState<CoursesPage> createState() => _CoursesPageState();
}

class _CoursesPageState extends ConsumerState<CoursesPage> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = _load();
  }

  Future<List<Map<String, dynamic>>> _load() {
    final role = ref.read(sessionProvider).role;
    final api = ref.read(apiProvider);
    if (role == 'STUDENT') return api.courses();
    return api.myCourses();
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    return Scaffold(
      body: SizedBox.expand(
        child: RefreshIndicator(
        onRefresh: () async => setState(() => future = _load()),
        child: FutureBuilder(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return EmptyView(title: errorText(snapshot.error!));
            final courses = snapshot.data ?? [];
            if (courses.isEmpty) {
              return const EmptyView(title: 'No courses yet', detail: 'Published courses and your enrolled courses show up here.');
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: courses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) => SizedBox(width: double.infinity, child: CourseCard(course: courses[index])),
            );
          },
        ),
      ),
      ),
      floatingActionButton: isAdmin(role)
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/course-wizard');
                setState(() => future = _load());
              },
              icon: const Icon(Icons.add),
              label: const Text('Course'),
            )
          : null,
    );
  }
}

class CourseCard extends StatelessWidget {
  const CourseCard({super.key, required this.course});
  final Map<String, dynamic> course;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/course/${course['id']}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(course['title']?.toString() ?? 'Course', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(course['description']?.toString() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Chip(label: Text(course['free'] == true ? 'Free' : money(course['priceInr']))),
                  Chip(label: Text(accessLabel(course['access']?.toString()))),
                  if (course['daysLeft'] != null) Chip(label: Text('${course['daysLeft']} days left')),
                  Chip(label: Text('${formatWhen(course['startAt'])} – ${formatWhen(course['endAt'])}')),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class CourseDetailPage extends ConsumerStatefulWidget {
  const CourseDetailPage({super.key, required this.id});
  final String id;

  @override
  ConsumerState<CourseDetailPage> createState() => _CourseDetailPageState();
}

class _CourseDetailPageState extends ConsumerState<CourseDetailPage> {
  late Future<Map<String, dynamic>> future;

  @override
  void initState() {
    super.initState();
    future = ref.read(apiProvider).course(widget.id);
  }

  Future<void> buy(Map<String, dynamic> course, {String? planId}) async {
    try {
      final order = await ref.read(apiProvider).createOrder(widget.id, planId: planId);
      if (!mounted) return;
      await openRazorpayCheckout(
        key: order['keyId']?.toString() ?? '',
        orderId: order['orderId']?.toString() ?? '',
        amountPaise: (order['amountPaise'] as num?)?.toInt() ?? 0,
        name: 'Fairyland Group Of Education',
        description: course['title']?.toString() ?? 'Subject',
        email: ref.read(sessionProvider).email ?? '',
        onSuccess: (orderId, paymentId, signature) async {
          try {
            await ref.read(apiProvider).verifyPayment(orderId, paymentId, signature);
            if (mounted) {
              showMessage(context, 'Payment received. The subject is now unlocked.');
              setState(() => future = ref.read(apiProvider).course(widget.id));
            }
          } catch (error) {
            if (mounted) showMessage(context, errorText(error));
          }
        },
        onError: (message) {
          if (mounted) showMessage(context, message);
        },
      );
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(sessionProvider).role;
    return FutureBuilder(
      future: future,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(appBar: fairylandAppBar(context, title: 'Course'), body: snapshot.hasError ? EmptyView(title: errorText(snapshot.error!)) : const Center(child: CircularProgressIndicator()));
        }
        final course = snapshot.data!;
        if (role == 'STUDENT') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.go('/content/course/${course['id']}');
          });
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final catalogSectionId = course['catalogSectionId']?.toString();
        if (catalogSectionId != null && catalogSectionId.isNotEmpty && catalogSectionId != 'null') {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) context.go('/content/course/${course['id']}');
          });
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final subjects = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        final enrolled = course['enrolled'] == true;
        final canOpenContent = enrolled || course['free'] == true || isAdmin(role) || role == 'TEACHER';
        return Scaffold(
          appBar: fairylandAppBar(
            context,
            title: course['title']?.toString() ?? 'Course',
            actions: [
              if (isAdmin(role))
                IconButton(
                  onPressed: () async {
                    await context.push('/course-form', extra: course);
                    setState(() => future = ref.read(apiProvider).course(widget.id));
                  },
                  icon: const Icon(Icons.edit_outlined),
                ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(course['description']?.toString() ?? ''),
              const SizedBox(height: 12),
              Text(
                course['free'] == true
                    ? 'Free · unlimited access while published'
                    : '${money(course['priceInr'])} · ${formatWhen(course['startAt'])} to ${formatWhen(course['endAt'])}',
              ),
              const SizedBox(height: 8),
              Text(accessLabel(course['access']?.toString())),
              if (course['daysLeft'] != null) Text('${course['daysLeft']} days remaining'),
              const SizedBox(height: 16),
              if (role == 'STUDENT' && course['free'] != true && (course['access'] == 'NOT_ENROLLED' || course['access'] == 'ENDED'))
                FilledButton(
                  onPressed: () async {
                    final planId = await showSubjectPurchaseSheet(context, course);
                    if (planId != null && mounted) await buy(course, planId: planId.isEmpty ? null : planId);
                  },
                  child: Text(course['access'] == 'ENDED' ? 'Renew subject' : 'Buy subject'),
                ),
              if (enrolled || isAdmin(role) || role == 'TEACHER')
                OutlinedButton(onPressed: () => context.push('/chat/${course['id']}', extra: course['title']), child: const Text('Course chat')),
              if (!canOpenContent)
                const Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('Buy this course to open its videos, folders, live classes, and quizzes.'),
                ),
              if (canOpenContent) const SectionLabel('Subject folders'),
              if (isAdmin(role) || role == 'TEACHER')
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _addSubject(course),
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('Add subject'),
                  ),
                ),
              if (isAdmin(role))
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(onPressed: () => _assign(course, subjects), icon: const Icon(Icons.person_add_alt), label: const Text('Assign teacher')),
                ),
              if (canOpenContent)
                for (final subject in subjects)
                  Card(
                    child: ListTile(
                      title: Text(subject['title']?.toString() ?? 'Subject'),
                      subtitle: Text(subject['description']?.toString() ?? ''),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/subject/${subject['id']}'),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addSubject(Map<String, dynamic> course) async {
    final title = TextEditingController();
    final description = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New subject folder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppTextField(label: 'Subject', controller: title, prefixIconData: Icons.subject_outlined),
            const AppFormFieldGap(height: 12),
            AppTextField(label: 'Description', controller: description, prefixIconData: Icons.notes_outlined),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Create')),
        ],
      ),
    );
    if (saved != true || title.text.trim().isEmpty) return;
    try {
      await ref.read(apiProvider).addSubject(course['id'].toString(), title.text.trim(), description.text.trim());
      setState(() => future = ref.read(apiProvider).course(widget.id));
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _assign(Map<String, dynamic> course, List<Map<String, dynamic>> subjects) async {
    try {
      final teachers = await ref.read(apiProvider).users(role: 'TEACHER');
      if (!mounted) return;
      if (teachers.isEmpty || subjects.isEmpty) {
        showMessage(context, 'Add a subject folder and a teacher account first');
        return;
      }
      String? teacherId = teachers.isEmpty ? null : teachers.first['id'].toString();
      String? subjectId = subjects.isEmpty ? null : subjects.first['id'].toString();
      final saved = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setLocal) => AlertDialog(
            title: const Text('Assign teacher'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppDropdownField<String>(
                  label: 'Teacher',
                  value: teacherId,
                  prefixIconData: Icons.person_outline,
                  items: [for (final teacher in teachers) DropdownMenuItem(value: teacher['id'].toString(), child: Text(teacher['fullName']?.toString() ?? 'Teacher'))],
                  onChanged: (value) => setLocal(() => teacherId = value),
                ),
                const AppFormFieldGap(height: 12),
                AppDropdownField<String>(
                  label: 'Subject',
                  value: subjectId,
                  prefixIconData: Icons.folder_outlined,
                  items: [for (final subject in subjects) DropdownMenuItem(value: subject['id'].toString(), child: Text(subject['title']?.toString() ?? 'Subject'))],
                  onChanged: (value) => setLocal(() => subjectId = value),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Assign')),
            ],
          ),
        ),
      );
      if (saved == true && teacherId != null) {
        await ref.read(apiProvider).assignTeacher(course['id'].toString(), teacherId!, subjectId: subjectId);
        if (mounted) showMessage(context, 'Teacher assigned');
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }
}

class CourseFormPage extends ConsumerStatefulWidget {
  const CourseFormPage({super.key, this.existing});
  final Map<String, dynamic>? existing;

  @override
  ConsumerState<CourseFormPage> createState() => _CourseFormPageState();
}

class _CourseFormPageState extends ConsumerState<CourseFormPage> {
  late final title = TextEditingController(text: widget.existing?['title']?.toString() ?? '');
  late final description = TextEditingController(text: widget.existing?['description']?.toString() ?? '');
  late final price = TextEditingController(text: widget.existing?['priceInr']?.toString() ?? '');
  late DateTime start = DateTime.tryParse(widget.existing?['startAt']?.toString() ?? '')?.toLocal() ?? DateTime.now().add(const Duration(days: 1));
  late DateTime end = DateTime.tryParse(widget.existing?['endAt']?.toString() ?? '')?.toLocal() ?? DateTime.now().add(const Duration(days: 30));
  late bool published = widget.existing?['published'] == true;
  bool busy = false;

  Future<void> pick(bool isStart) async {
    final current = isStart ? start : end;
    final date = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: DateTime(2100), initialDate: current);
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(current));
    if (time == null) return;
    setState(() {
      final value = DateTime(date.year, date.month, date.day, time.hour, time.minute);
      if (isStart) {
        start = value;
      } else {
        end = value;
      }
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      await ref.read(apiProvider).saveCourse({
        'title': title.text.trim(),
        'description': description.text.trim(),
        'priceInr': num.parse(price.text.trim()),
        'startAt': start.toUtc().toIso8601String(),
        'endAt': end.toUtc().toIso8601String(),
        'published': published,
      }, id: widget.existing?['id']?.toString());
      if (mounted) context.pop();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: widget.existing == null ? 'New course' : 'Edit course'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppTextField(label: 'Title', controller: title, isRequired: true, prefixIconData: Icons.title),
          const AppFormFieldGap(),
          AppTextField(label: 'Description', controller: description, maxLines: 4, minLines: 2, prefixIconData: Icons.description_outlined),
          const AppFormFieldGap(),
          AppTextField(label: 'Price in INR', controller: price, keyboardType: TextInputType.number, prefixIconData: Icons.currency_rupee),
          const SizedBox(height: 12),
          ListTile(title: const Text('Starts'), subtitle: Text(formatWhen(start.toUtc().toIso8601String())), onTap: () => pick(true)),
          ListTile(title: const Text('Ends'), subtitle: Text(formatWhen(end.toUtc().toIso8601String())), onTap: () => pick(false)),
          SwitchListTile(value: published, onChanged: (value) => setState(() => published = value), title: const Text('Published')),
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : save, child: const Text('Save course')),
        ],
      ),
    );
  }
}

Future<String?> showSubjectPurchaseSheet(BuildContext context, Map<String, dynamic> course) {
  final plans = (course['plans'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
  Map<String, dynamic>? selected = plans.isEmpty
      ? null
      : plans.firstWhere((item) => item['recommended'] == true, orElse: () => plans.last);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (context) {
      return StatefulBuilder(
        builder: (context, setLocal) {
          final payable = selected?['amountInr'] ?? course['priceInr'];
          final days = selected?['validityDays'] ?? course['validityDays'];
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Purchase Subject', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(20)),
                      child: const Text('Premium', style: TextStyle(color: Color(0xFFB45309), fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(course['title']?.toString() ?? 'Subject', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                if ((course['className']?.toString() ?? '').isNotEmpty)
                  Text(course['className'].toString(), style: const TextStyle(color: Color(0xFF64748B))),
                const SizedBox(height: 8),
                Text(
                  (course['description']?.toString().isNotEmpty == true)
                      ? course['description'].toString()
                      : 'Video lectures, notes and practice for this subject.',
                  style: const TextStyle(color: Color(0xFF475569), height: 1.4),
                ),
                const SizedBox(height: 16),
                const Text('Select your subscription plan', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                if (plans.isEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(course['lifetime'] == true ? 'Lifetime access' : '${course['validityDays'] ?? ''} days'),
                    trailing: Text(money(payable), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  )
                else
                  for (final plan in plans)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: selected?['id'] == plan['id'] ? const Color(0xFFEFF6FF) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          onTap: () => setLocal(() => selected = plan),
                          borderRadius: BorderRadius.circular(12),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                Icon(selected?['id'] == plan['id'] ? Icons.radio_button_checked : Icons.radio_button_off, color: const Color(0xFF2563EB)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(plan['name']?.toString() ?? 'Plan', style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text('${plan['validityDays']} days access', style: const TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                                    ],
                                  ),
                                ),
                                Text(money(plan['amountInr']), style: const TextStyle(fontWeight: FontWeight.w800)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                const Divider(height: 24),
                Row(
                  children: [
                    Text(selected?['name']?.toString() ?? (days == null ? 'Selected plan' : '$days Days'), style: const TextStyle(color: Color(0xFF64748B))),
                    const Spacer(),
                    Text(money(payable), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 6),
                const Text('Access starts after payment is verified. Expiry is counted in calendar days from confirmation.', style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.35)),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, selected?['id']?.toString() ?? ''),
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), backgroundColor: const Color(0xFF2563EB)),
                    child: const Text('Proceed to Payment'),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
