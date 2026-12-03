import 'dart:io';

import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/files/image_store.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 20 (عارض الصورة): عرض كامل الشاشة مع التكبير باللمس ومعالجة فقد الملف دون كشف المسار الخام.
class PhotoViewerPage extends ConsumerWidget {
  const PhotoViewerPage({super.key, required this.relativePath});

  final String relativePath;

  static Future<void> open(BuildContext context, String relativePath) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoViewerPage(relativePath: relativePath),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(imageStoreProvider);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('معاينة الصورة'),
        actions: [
          IconAction(
            icon: Icons.close_rounded,
            tooltip: 'إغلاق',
            color: Colors.white,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
      body: FutureBuilder<File>(
        future: store.resolveFile(relativePath),
        builder: (context, snapshot) {
          final file = snapshot.data;
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          }
          if (file == null || !file.existsSync()) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(EnjazSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.broken_image_outlined,
                      size: 56,
                      color: Colors.white70,
                    ),
                    const SizedBox(height: EnjazSpacing.md),
                    Text(
                      'تعذر العثور على ملف الصورة في التخزين المحلي.',
                      textAlign: TextAlign.center,
                      style: Theme.of(
                        context,
                      ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                    ),
                  ],
                ),
              ),
            );
          }
          return Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: Image.file(file),
            ),
          );
        },
      ),
    );
  }
}
