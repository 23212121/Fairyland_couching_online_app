import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../api.dart';
import '../format.dart';
import '../session.dart';
import '../widgets.dart';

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
      body: RefreshIndicator(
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
              itemBuilder: (context, index) => CourseCard(course: courses[index]),
            );
          },
        ),
      ),
      floatingActionButton: isAdmin(role)
          ? FloatingActionButton.extended(
              onPressed: () async {
                await context.push('/course-form');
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
    return Card(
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
                  Chip(label: Text(money(course['priceInr']))),
                  Chip(label: Text(accessLabel(course['access']?.toString()))),
                  Chip(label: Text('${formatWhen(course['startAt'])} – ${formatWhen(course['endAt'])}')),
                ],
              ),
            ],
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
  Razorpay? razorpay;

  @override
  void initState() {
    super.initState();
    future = ref.read(apiProvider).course(widget.id);
  }

  @override
  void dispose() {
    razorpay?.clear();
    super.dispose();
  }

  Future<void> buy(Map<String, dynamic> course) async {
    try {
      final order = await ref.read(apiProvider).createOrder(widget.id);
      razorpay ??= Razorpay();
      razorpay!
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse response) async {
          try {
            await ref.read(apiProvider).verifyPayment(response.orderId ?? '', response.paymentId ?? '', response.signature ?? '');
            if (mounted) {
              showMessage(context, 'Payment received. The course opens at its start time.');
              setState(() => future = ref.read(apiProvider).course(widget.id));
            }
          } catch (error) {
            if (mounted) showMessage(context, errorText(error));
          }
        })
        ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
          if (mounted) showMessage(context, response.message ?? 'Payment was not completed');
        });
      razorpay!.open({
        'key': order['keyId'],
        'amount': order['amountPaise'],
        'order_id': order['orderId'],
        'name': 'FAIRYLAND',
        'description': course['title'],
        'currency': 'INR',
        'prefill': {'email': ref.read(sessionProvider).email ?? ''},
      });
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
        final subjects = (course['subjects'] as List? ?? []).map((item) => Map<String, dynamic>.from(item as Map)).toList();
        final enrolled = course['enrolled'] == true;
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
              Text('${money(course['priceInr'])} · ${formatWhen(course['startAt'])} to ${formatWhen(course['endAt'])}'),
              const SizedBox(height: 8),
              Text(accessLabel(course['access']?.toString())),
              const SizedBox(height: 16),
              if (role == 'STUDENT' && !enrolled) FilledButton(onPressed: () => buy(course), child: const Text('Buy course')),
              if (enrolled || isAdmin(role) || role == 'TEACHER')
                OutlinedButton(onPressed: () => context.push('/chat/${course['id']}', extra: course['title']), child: const Text('Course chat')),
              const SectionLabel('Subject folders'),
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
