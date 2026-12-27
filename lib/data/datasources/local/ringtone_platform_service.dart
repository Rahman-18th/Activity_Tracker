import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../../domain/entities/ringtone_settings.dart';

class RingtonePlatformService {
  static const MethodChannel _channel =
      MethodChannel('com.rahman18th.activity_tracker/ringtone');

  Future<int?> getAudioDurationMs(String filePath) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      return await _channel.invokeMethod<int>(
        'getAudioDurationMs',
        {'path': filePath},
      );
    } catch (_) {
      return null;
    }
  }

  Future<String?> getContentUri(String filePath) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }
    try {
      return await _channel.invokeMethod<String>(
        'getContentUri',
        {'path': filePath},
      );
    } catch (_) {
      return null;
    }
  }

  Future<bool> preview(RingtoneSettings settings) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }
    try {
      final result = await _channel.invokeMethod<bool>(
        'previewAudio',
        {
          'mode': settings.source.key,
          'path': settings.customFilePath,
        },
      );
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> stopPreview() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await _channel.invokeMethod<bool>('stopPreview');
    } catch (_) {}
  }

  Future<String> copyToAppRingtones({
    required String sourcePath,
    required String fileName,
  }) async {
    final baseDir = (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
        ? await getApplicationSupportDirectory()
        : await getApplicationDocumentsDirectory();
    final ringtonesDir = Directory(p.join(baseDir.path, 'ringtones'));
    if (!await ringtonesDir.exists()) {
      await ringtonesDir.create(recursive: true);
    }
    final dotIndex = fileName.lastIndexOf('.');
    final ext = dotIndex >= 0
        ? fileName.substring(dotIndex).toLowerCase()
        : '.mp3';
    final targetPath = p.join(
      ringtonesDir.path,
      'custom_${DateTime.now().millisecondsSinceEpoch}$ext',
    );
    await File(sourcePath).copy(targetPath);
    return targetPath;
  }

  Future<void> deleteCustomFile(String? path) async {
    if (path == null || path.trim().isEmpty) {
      return;
    }
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
