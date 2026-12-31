import 'package:flutter/material.dart';

import '../downloads.dart';
import '../format.dart';
import '../widgets.dart';

class UsageHistoryPage extends StatefulWidget {
  const UsageHistoryPage({super.key});

  @override
  State<UsageHistoryPage> createState() => _UsageHistoryPageState();
}

class _UsageHistoryPageState extends State<UsageHistoryPage> {
  late Future<List<SavedClass>> future = DownloadLibrary.all();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: fairylandAppBar(context, title: 'Usage history'),
      body: RefreshIndicator(
        onRefresh: () async => setState(() => future = DownloadLibrary.all()),
        child: FutureBuilder(
          future: future,
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final items = snapshot.data!..sort((a, b) => b.savedAt.compareTo(a.savedAt));
            if (items.isEmpty) {
              return const EmptyView(
                title: 'No activity yet',
                detail: 'Downloaded classes and watched recordings will appear here.',
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                CoachRecordTable(
                  minWidth: 720,
                  rows: [
                    for (final item in items) {'title': item.title, 'savedAt': item.savedAt, 'kind': 'Downloaded'},
                  ],
                  valueFor: (row, field) {
                    switch (field) {
                      case 'title':
                        return row['title']?.toString() ?? '';
                      case 'kind':
                        return row['kind']?.toString() ?? '';
                      case 'saved':
                        return formatWhen(row['savedAt']);
                      default:
                        return '';
                    }
                  },
                  columns: const [
                    CoachTableColumn(label: 'Class', field: 'title', flex: 4),
                    CoachTableColumn(label: 'Activity', field: 'kind', flex: 2),
                    CoachTableColumn(label: 'Saved', field: 'saved', flex: 3),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
