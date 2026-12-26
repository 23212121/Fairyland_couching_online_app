import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

Future<bool?> startCoachingCheckout(BuildContext context, WidgetRef ref, Map<String, dynamic> course) async {
  final id = course['id']?.toString();
  if (id == null || id.isEmpty) return false;
  await context.push('/course/$id');
  return true;
}
