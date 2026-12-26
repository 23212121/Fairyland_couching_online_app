import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CatalogEmbed extends StatelessWidget {
  const CatalogEmbed({super.key, required this.url, required this.title});

  final String url;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FilledButton.icon(
        onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.play_circle_outline),
        label: Text('Play $title'),
      ),
    );
  }
}
