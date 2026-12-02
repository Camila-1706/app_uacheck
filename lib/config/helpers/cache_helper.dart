import 'dart:io';

import 'package:path_provider/path_provider.dart';

class CacheHelper {
  static Future<int> getCacheSizeBytes() async {
    final tempDirectory = await getTemporaryDirectory();
    if (!await tempDirectory.exists()) return 0;

    var totalBytes = 0;
    final entities = await tempDirectory.list(recursive: true).toList();
    for (final entity in entities) {
      if (entity is File) totalBytes += await entity.length();
    }
    return totalBytes;
  }

  static Future<void> clearCache() async {
    final tempDirectory = await getTemporaryDirectory();
    if (!await tempDirectory.exists()) return;

    final entities = await tempDirectory.list().toList();
    for (final entity in entities) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {
        // si un archivo está en uso, se salta y se borra la próxima vez
      }
    }
  }

  // 1536 -> "1.5 KB"
  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
