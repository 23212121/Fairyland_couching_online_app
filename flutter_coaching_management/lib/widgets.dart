import 'package:flutter/material.dart';

export 'widgets/app_text_field.dart';
export 'widgets/teacher_multi_select.dart';
export 'widgets/fairyland_app_bar.dart';
export 'widgets/fairyland_logo.dart';
export 'widgets/notification_center.dart';
export 'widgets/sidebar_brand_header.dart';
export 'widgets/coach_record_table.dart';
export 'theme/app_theme.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.title, this.detail});

  final String title;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 42, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (detail != null) ...[
              const SizedBox(height: 6),
              Text(detail!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}

class VideoRow extends StatelessWidget {
  const VideoRow({super.key, required this.name, this.subtitle, this.imageUrl, this.headers, this.onTap});

  final String name;
  final String? subtitle;
  final String? imageUrl;
  final Map<String, String>? headers;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 72,
          height: 72,
          child: Stack(
            fit: StackFit.expand,
            children: [
              imageUrl == null
                  ? const ColoredBox(color: Color(0xFFE4DDD0))
                  : Image.network(imageUrl!, headers: headers, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE4DDD0))),
              Positioned(
                top: 4,
                left: 4,
                child: Material(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(Icons.play_circle_outline, size: 18, color: Theme.of(context).colorScheme.primary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      title: Text(name),
      subtitle: subtitle == null || subtitle!.isEmpty ? null : Text(subtitle!),
      trailing: onTap != null ? const Icon(Icons.play_circle_outline) : null,
      onTap: onTap,
    );
  }
}

class MenuFolderCard extends StatelessWidget {
  const MenuFolderCard({
    super.key,
    required this.name,
    this.description,
    this.imageUrl,
    this.headers,
    this.onTap,
  });

  final String name;
  final String? description;
  final String? imageUrl;
  final Map<String, String>? headers;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = description?.trim() ?? '';
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 7,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.folder_outlined, size: 22, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 6),
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                      if (text.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(text, maxLines: 3, overflow: TextOverflow.ellipsis),
                      ],
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: imageUrl == null
                    ? const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 36))
                    : Image.network(
                        imageUrl!,
                        headers: headers,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFE4DDD0), child: Icon(Icons.folder_outlined, size: 36)),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
