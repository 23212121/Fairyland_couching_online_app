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
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final item = items[index];
                return ListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE4DDD0))),
                  leading: const CircleAvatar(child: Icon(Icons.play_circle_outline)),
                  title: Text(item.title),
                  subtitle: Text('Downloaded · ${formatWhen(item.savedAt)}'),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
