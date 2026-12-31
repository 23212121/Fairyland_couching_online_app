import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../api.dart';
import '../../picked_video_file.dart';
import '../../theme/coach_layout.dart';
import '../../widgets/fairyland_app_bar.dart';
import '../../services/multipart_video_upload_service.dart';
import '../../services/web_video_picker.dart';
class ContentLibraryUploadPage extends ConsumerStatefulWidget {
  const ContentLibraryUploadPage({super.key});

  @override
  ConsumerState<ContentLibraryUploadPage> createState() => _ContentLibraryUploadPageState();
}

class _ContentLibraryUploadPageState extends ConsumerState<ContentLibraryUploadPage> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  PickedVideoFile? video;
  bool uploading = false;
  double progress = 0;
  String? error;
  String? status;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> pickVideo() async {
    setState(() => error = null);
    try {
      PickedVideoFile? picked;
      if (kIsWeb) {
        picked = await pickLargeVideoForUpload(allowedExtensions: const ['mp4', 'mov', 'webm', 'mkv', 'avi', 'm4v']);
      } else {
        final result = await FilePicker.platform.pickFiles(type: FileType.video, withReadStream: true);
        if (result != null && result.files.isNotEmpty) {
          picked = PickedVideoFile.fromPlatform(result.files.single);
        }
      }
      if (picked == null) return;
      final file = picked;
      setState(() {
        video = file;
        if (_titleCtrl.text.trim().isEmpty) {
          final name = file.name;
          final dot = name.lastIndexOf('.');
          _titleCtrl.text = dot > 0 ? name.substring(0, dot) : name;
        }
      });
    } catch (err) {
      setState(() => error = errorText(err));
    }
  }

  Future<void> upload() async {
    final file = video;
    final title = _titleCtrl.text.trim();
    if (file == null || title.isEmpty) {
      setState(() => error = 'Choose a video and enter a title');
      return;
    }
    setState(() {
      uploading = true;
      error = null;
      progress = 0;
      status = 'Uploading…';
    });
    try {
      final service = MultipartVideoUploadService(ref.read(apiProvider));
      await service.upload(
        video: file,
        contentLibrary: true,
        title: title,
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            progress = p.fraction;
            status = '${p.uploadedParts}/${p.totalParts} parts';
          });
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved to content library as draft (not on student menus)')),
      );
      context.go('/lms/content-library');
    } catch (err) {
      if (!mounted) return;
      setState(() {
        error = errorText(err);
        uploading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: coachingAlignedAppBar(
        context,
        AppBar(
          automaticallyImplyLeading: false,
          leading: coachingAppBarLeading(context),
          title: const Text('Upload to content library'),
        ),
      ),
      body: ListView(
        padding: CoachLayout.pagePadding(context),
        children: [
          const Text(
            'Videos land in the library as drafts. Students only see items after you add them to a learning plan and publish an assignment.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleCtrl,
            decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: uploading ? null : pickVideo,
            icon: const Icon(Icons.video_file_outlined),
            label: Text(video == null ? 'Choose video' : video!.name),
          ),
          if (uploading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: progress > 0 ? progress : null),
            if (status != null) Text(status!, style: Theme.of(context).textTheme.bodySmall),
          ],
          if (error != null) ...[
            const SizedBox(height: 12),
            Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: uploading ? null : upload,
            child: const Text('Upload draft'),
          ),
        ],
      ),
    );
  }
}