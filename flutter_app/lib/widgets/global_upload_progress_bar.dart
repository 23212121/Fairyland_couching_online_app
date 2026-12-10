import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../format.dart';
import '../pages/video_library/upload_video_session.dart';

/// Sticky bar while a video upload is in progress (visible across coaching routes).
class GlobalUploadProgressBar extends ConsumerWidget {
  const GlobalUploadProgressBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(uploadVideoSessionProvider);
    final active = session.uploading || (session.progress > 0 && session.progress < 1 && !session.done);
    if (!active && !session.failed && session.progress <= 0) return const SizedBox.shrink();
    if (session.done && !session.uploading && session.progress >= 1) {
      return const SizedBox.shrink();
    }
    final name = session.activeUploadName;
    final status = session.videoStatus ?? (session.uploading ? 'Uploading…' : 'Ready');
    final fraction = session.progress.clamp(0.0, 1.0);
    final total = session.activeUploadTotalBytes;
    final uploaded = session.uploadedBytes > 0
        ? session.uploadedBytes
        : total > 0
            ? (total * fraction).round()
            : 0;

    return Material(
      elevation: 4,
      color: const Color(0xFF1E293B),
      child: InkWell(
        onTap: () => context.go('/menu/upload-video'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(
                    session.failed ? Icons.error_outline : (session.done ? Icons.check_circle_outline : Icons.cloud_upload_outlined),
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name.isEmpty ? 'Video upload' : name,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    '${(fraction * 100).round()}%',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction == 0 ? null : fraction,
                  minHeight: 6,
                  backgroundColor: Colors.white24,
                  color: session.failed ? const Color(0xFFEF4444) : const Color(0xFF4F46E5),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  status,
                  if (total > 0) '${formatBytes(uploaded)} / ${formatBytes(total)}',
                  if (session.uploadSpeed > 0) '${formatBytes(session.uploadSpeed.round())}/s',
                  if (session.uploadStartedAt != null) formatUploadElapsed(session.uploadStartedAt!),
                  if (session.uploadEtaSeconds != null && session.uploadEtaSeconds! > 0) '~${formatUploadEta(session.uploadEtaSeconds!)} left',
                ].where((s) => s.isNotEmpty).join(' · '),
                style: const TextStyle(color: Colors.white70, fontSize: 12),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}