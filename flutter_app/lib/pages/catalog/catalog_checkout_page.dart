import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../api.dart';
import '../../format.dart';
import '../../session.dart';
import '../../theme/student_coach_theme.dart';
import '../../widgets.dart';
import 'catalog_format.dart';
import 'razorpay_checkout.dart';

class CatalogCheckoutPage extends ConsumerStatefulWidget {
  const CatalogCheckoutPage({super.key, required this.courseId});

  final String courseId;

  @override
  ConsumerState<CatalogCheckoutPage> createState() => _CatalogCheckoutPageState();
}

class _CatalogCheckoutPageState extends ConsumerState<CatalogCheckoutPage> {
  Map<String, dynamic>? course;
  Map<String, dynamic>? order;
  String method = 'upi';
  bool loading = true;
  bool paying = false;
  String? error;
  Timer? poll;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    poll?.cancel();
    super.dispose();
  }

  Map<String, dynamic> get card => catalogCard(course ?? {});

  Future<void> _start() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final api = ref.read(apiProvider);
      final loaded = await api.catalogCourse(widget.courseId);
      final loadedCard = catalogCard(loaded);
      if (loadedCard['free'] == true) {
        await api.enrollFreeCourse(widget.courseId);
        if (!mounted) return;
        showMessage(context, 'Course unlocked');
        context.go('/content/course/${widget.courseId}');
        return;
      }
      final created = await api.createOrder(widget.courseId);
      if (!mounted) return;
      setState(() {
        course = loaded;
        order = created;
        loading = false;
      });
      _watch();
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        loading = false;
      });
    }
  }

  void _watch() {
    poll?.cancel();
    final paymentId = order?['paymentId']?.toString();
    if (paymentId == null) return;
    poll = Timer.periodic(const Duration(seconds: 4), (_) => _sync(paymentId));
  }

  Future<void> _sync(String paymentId) async {
    try {
      final status = await ref.read(apiProvider).syncPayment(paymentId);
      if (!mounted) return;
      if (status['status']?.toString() == 'CAPTURED') {
        poll?.cancel();
        showMessage(context, 'Payment received. All course videos are now unlocked.');
        context.go('/content/course/${widget.courseId}');
      }
    } catch (_) {}
  }

  Future<void> _pay({String? checkoutMethod}) async {
    final created = order;
    if (created == null) return;
    setState(() => paying = true);
    try {
      await openRazorpayCheckout(
        key: created['keyId']?.toString() ?? '',
        orderId: created['orderId']?.toString() ?? '',
        amountPaise: (created['amountPaise'] as num?)?.toInt() ?? 0,
        name: 'Fairyland Group Of Education',
        description: card['title']?.toString() ?? 'Course',
        email: ref.read(sessionProvider).email ?? '',
        contact: null,
        method: checkoutMethod,
        onSuccess: (orderId, paymentId, signature) async {
          try {
            await ref.read(apiProvider).verifyPayment(orderId, paymentId, signature);
            if (!mounted) return;
            poll?.cancel();
            showMessage(context, 'Payment received. All course videos are now unlocked.');
            context.go('/content/course/${widget.courseId}');
          } catch (err) {
            if (mounted) showMessage(context, errorText(err));
          }
        },
        onError: (message) {
          if (mounted) showMessage(context, message);
        },
      );
    } catch (err) {
      if (mounted) showMessage(context, errorText(err));
    } finally {
      if (mounted) setState(() => paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StudentCoachColors.pageBg,
      appBar: fairylandAppBar(context, title: 'Pay for course'),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
              ? EmptyView(title: error!, detail: 'Check Razorpay keys on the billing service, then try again.')
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 700;
                    final details = _CoursePane(card: card, order: order ?? {});
                    final pay = _PayPane(
                      card: card,
                      order: order ?? {},
                      method: method,
                      paying: paying,
                      onMethod: (value) => setState(() => method = value),
                      onPay: _pay,
                    );
                    if (!wide) {
                      return ListView(
                        padding: CoachLayout.pagePadding(context),
                        children: [details, const SizedBox(height: 16), pay],
                      );
                    }
                    return Padding(
                      padding: CoachLayout.pagePadding(context, bottom: 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: SingleChildScrollView(child: details)),
                          const SizedBox(width: 20),
                          Expanded(flex: 4, child: SingleChildScrollView(child: pay)),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

class _CoursePane extends StatelessWidget {
  const _CoursePane({required this.card, required this.order});
  final Map<String, dynamic> card;
  final Map<String, dynamic> order;

  @override
  Widget build(BuildContext context) {
    final banner = card['bannerUrl']?.toString();
    final amount = money(card['priceInr']);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Course details', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: banner == null || banner.isEmpty
                      ? Container(width: 112, height: 84, color: const Color(0xFFE2E8F0), child: const Icon(Icons.menu_book_outlined, size: 36))
                      : Image.network(banner, width: 112, height: 84, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 112, height: 84, color: const Color(0xFFE2E8F0))),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(card['title']?.toString() ?? 'Course', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                      const SizedBox(height: 4),
                      Text(card['catalogSubjectTitle']?.toString() ?? 'Online coaching', style: const TextStyle(color: Color(0xFF64748B))),
                      if (card['teacherName'] != null) Text('Teacher: ${card['teacherName']}', style: const TextStyle(color: Color(0xFF475569))),
                    ],
                  ),
                ),
              ],
            ),
            if ((card['description'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(card['description'].toString()),
            ],
            const SizedBox(height: 18),
            _row('Videos', '${card['videoCount'] ?? 0}'),
            _row('Chapters', '${card['chapterCount'] ?? 0}'),
            _row('Validity', '${card['validityDays'] ?? 400} days from purchase'),
            _row('Payment ref', order['referenceCode']?.toString() ?? '—'),
            const Divider(height: 28),
            Row(
              children: [
                const Text('Amount payable', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const Spacer(),
                Text(amount, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 28, color: Color(0xFF1E3A5F))),
              ],
            ),
            const SizedBox(height: 8),
            const Text('Pay with UPI QR, credit/debit card, net banking or UPI apps. Access unlocks as soon as Razorpay confirms the payment.', style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(color: Color(0xFF64748B)))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _PayPane extends StatelessWidget {
  const _PayPane({
    required this.card,
    required this.order,
    required this.method,
    required this.paying,
    required this.onMethod,
    required this.onPay,
  });

  final Map<String, dynamic> card;
  final Map<String, dynamic> order;
  final String method;
  final bool paying;
  final ValueChanged<String> onMethod;
  final Future<void> Function({String? checkoutMethod}) onPay;

  @override
  Widget build(BuildContext context) {
    final amount = money(card['priceInr']);
    final qrImage = order['qrImageUrl']?.toString();
    final qrPayload = order['qrPayload']?.toString() ?? '';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Pay $amount', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Scan the QR or choose another method', style: TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _chip(Icons.qr_code_2, 'UPI QR', 'upi'),
                _chip(Icons.credit_card, 'Credit / Debit card', 'card'),
                _chip(Icons.account_balance, 'Net banking', 'netbanking'),
                _chip(Icons.phone_android, 'UPI apps', 'upi_app'),
                _chip(Icons.payments_outlined, 'All methods', 'all'),
              ],
            ),
            const SizedBox(height: 18),
            Center(
              child: Container(
                width: 244,
                height: 244,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(16)),
                child: qrImage != null && qrImage.isNotEmpty
                    ? Image.network(qrImage, width: 220, height: 220, fit: BoxFit.contain, errorBuilder: (_, __, ___) => _qr(qrPayload))
                    : _qr(qrPayload),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              method == 'upi'
                  ? 'Scan with GPay, PhonePe, Paytm or any UPI app. Amount $amount.'
                  : _copyFor(method, amount),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF475569)),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: qrPayload.isEmpty
                  ? null
                  : () async {
                      await Clipboard.setData(ClipboardData(text: qrPayload));
                      if (context.mounted) showMessage(context, 'UPI link copied');
                    },
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy UPI link'),
            ),
            FilledButton.icon(
              onPressed: paying ? null : () => onPay(checkoutMethod: method == 'all' ? null : (method == 'upi_app' ? 'upi' : method)),
              icon: Icon(method == 'upi' ? Icons.qr_code_scanner : Icons.lock_outline),
              label: Text(paying ? 'Opening Razorpay…' : (method == 'upi' ? 'Pay with UPI on Razorpay' : 'Continue to Razorpay')),
            ),
            const SizedBox(height: 12),
            const Text('Powered by Razorpay · Fairyland Group Of Education', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8))),
          ],
        ),
      ),
    );
  }

  Widget _chip(IconData icon, String label, String value) {
    final selected = method == value;
    return ChoiceChip(
      showCheckmark: false,
      avatar: Icon(icon, size: 18, color: selected ? Colors.white : const Color(0xFF1E3A5F)),
      label: Text(label),
      selected: selected,
      selectedColor: const Color(0xFF1E3A5F),
      labelStyle: TextStyle(color: selected ? Colors.white : const Color(0xFF1E3A5F), fontWeight: FontWeight.w600),
      onSelected: (_) => onMethod(value),
    );
  }

  Widget _qr(String data) {
    if (data.isEmpty) {
      return const SizedBox(width: 220, height: 220, child: Center(child: CircularProgressIndicator()));
    }
    return SizedBox(
      width: 220,
      height: 220,
      child: QrImageView(data: data, size: 220, backgroundColor: Colors.white),
    );
  }

  String _copyFor(String value, String amount) {
    return switch (value) {
      'card' => 'Pay $amount with Visa, Mastercard, RuPay or any debit/credit card. The QR above also works for UPI.',
      'netbanking' => 'Pay $amount using your bank’s net banking on Razorpay. The QR above also works for UPI.',
      'all' => 'Pay $amount by UPI QR, card, net banking, wallet or any method Razorpay offers.',
      _ => 'Pay $amount in GPay, PhonePe, Paytm or any UPI app.',
    };
  }
}
