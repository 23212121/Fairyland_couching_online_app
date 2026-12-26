import 'package:razorpay_flutter/razorpay_flutter.dart';

Future<void> openRazorpayCheckout({
  required String key,
  required String orderId,
  required int amountPaise,
  required String name,
  required String description,
  required String email,
  String? contact,
  String? method,
  required void Function(String orderId, String paymentId, String signature) onSuccess,
  required void Function(String message) onError,
}) async {
  final razorpay = Razorpay();
  razorpay
    ..on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse response) {
      razorpay.clear();
      onSuccess(response.orderId ?? orderId, response.paymentId ?? '', response.signature ?? '');
    })
    ..on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
      razorpay.clear();
      onError(response.message ?? 'Payment was not completed');
    })
    ..on(Razorpay.EVENT_EXTERNAL_WALLET, (_) {});
  razorpay.open({
    'key': key,
    'amount': amountPaise,
    'currency': 'INR',
    'name': name,
    'description': description,
    'order_id': orderId,
    'prefill': {'email': email, if (contact != null && contact.isNotEmpty) 'contact': contact},
    'theme': {'color': '#1E3A5F'},
    if (method != null) 'config': _methodConfig(method),
  });
}

Map<String, dynamic> _methodConfig(String method) {
  return {
    'display': {
      'blocks': {
        'preferred': {
          'name': 'Pay now',
          'instruments': [
            {'method': method},
          ],
        },
      },
      'sequence': ['block.preferred'],
      'preferences': {'show_default_blocks': false},
    },
  };
}
