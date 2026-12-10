import 'dart:js_util' as js_util;

import 'package:flutter/foundation.dart';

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
  final ctor = js_util.getProperty(js_util.globalThis, 'Razorpay');
  if (ctor == null) {
    onError('Razorpay checkout is not loaded');
    return;
  }
  final options = <String, dynamic>{
    'key': key,
    'amount': amountPaise,
    'currency': 'INR',
    'name': name,
    'description': description,
    'order_id': orderId,
    'prefill': {
      'email': email,
      if (contact != null && contact.isNotEmpty) 'contact': contact,
    },
    'theme': {'color': '#1E3A5F'},
    'modal': {
      'ondismiss': js_util.allowInterop(() {
        onError('Payment window was closed');
      }),
    },
    'handler': js_util.allowInterop((dynamic response) {
      try {
        final paidOrder = js_util.getProperty(response, 'razorpay_order_id')?.toString() ?? orderId;
        final paymentId = js_util.getProperty(response, 'razorpay_payment_id')?.toString() ?? '';
        final signature = js_util.getProperty(response, 'razorpay_signature')?.toString() ?? '';
        onSuccess(paidOrder, paymentId, signature);
      } catch (err) {
        onError(err.toString());
      }
    }),
  };
  if (method != null) {
    options['config'] = {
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
  try {
    final checkout = js_util.callConstructor(ctor, [js_util.jsify(options)]);
    js_util.callMethod(checkout, 'open', []);
  } catch (err) {
    debugPrint('Razorpay open failed: $err');
    onError('Could not open Razorpay checkout');
  }
}
