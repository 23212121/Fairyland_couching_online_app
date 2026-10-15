import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../format.dart';
import '../widgets.dart';

class PaymentsPage extends ConsumerWidget {
  const PaymentsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: ref.read(apiProvider).payments(mine: false),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return snapshot.hasError ? EmptyView(title: errorText(snapshot.error!)) : const Center(child: CircularProgressIndicator());
        }
        final rows = snapshot.data!;
        if (rows.isEmpty) return const EmptyView(title: 'No payments yet');
        return ListView.builder(
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            return ListTile(
              title: Text(row['courseTitle']?.toString() ?? 'Course'),
              subtitle: Text('${formatWhen(row['createdAt'])} · ${row['status']}'),
              trailing: Text(money(row['amountInr'])),
            );
          },
        );
      },
    );
  }
}
