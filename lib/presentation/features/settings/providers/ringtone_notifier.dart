import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/ringtone_platform_service.dart';
import '../../../../domain/entities/ringtone_settings.dart';
import '../../notifications/providers/notification_notifier.dart';
import 'settings_notifier.dart';

const String ringtoneSettingKey = 'ringtone_settings';

final ringtonePlatformServiceProvider = Provider<RingtonePlatformService>((ref) {
  return RingtonePlatformService();
});

final ringtoneSettingsProvider =
    AsyncNotifierProvider<RingtoneSettingsNotifier, RingtoneSettings>(
  RingtoneSettingsNotifier.new,
);

class RingtoneSettingsNotifier extends AsyncNotifier<RingtoneSettings> {
  @override
  Future<RingtoneSettings> build() async {
    final repo = ref.watch(settingsRepositoryProvider);
    final raw = await repo.getSetting(ringtoneSettingKey);
    RingtoneSettings settings = const RingtoneSettings();
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          settings = RingtoneSettings.fromJson(decoded);
        }
      } on FormatException {
        // Fallback ke default app chime.
      }
    }
    await ref.read(notificationServiceProvider).applyRingtoneSettings(settings);
    return settings;
  }

  Future<void> _saveAndApply(RingtoneSettings next) async {
    final repo = ref.read(settingsRepositoryProvider);
    await repo.setSetting(ringtoneSettingKey, jsonEncode(next.toJson()));
    await ref.read(notificationServiceProvider).applyRingtoneSettings(next);
  }

  Future<void> setSource(RingtoneSource source) async {
    final current = state.value ?? const RingtoneSettings();
    final next = current.copyWith(source: source);
    state = await AsyncValue.guard(() async {
      await _saveAndApply(next);
      return next;
    });
  }

  /// Validasi ukuran (maks 2 MB), format, dan durasi (1–15 detik) sebelum menyimpan.
  /// Mengembalikan pesan error Bahasa Indonesia jika gagal, atau `null` bila sukses.
  Future<String?> importCustomRingtone({
    required String sourcePath,
    required String fileName,
    required int fileSizeBytes,
  }) async {
    final platform = ref.read(ringtonePlatformServiceProvider);
    final durationMs = await platform.getAudioDurationMs(sourcePath);

    final error = RingtoneValidator.validate(
      fileName: fileName,
      fileSizeBytes: fileSizeBytes,
      durationMs: durationMs,
    );
    if (error != null) {
      return error;
    }

    final current = state.value ?? const RingtoneSettings();
    final previousPath = current.customFilePath;

    try {
      final savedPath = await platform.copyToAppRingtones(
        sourcePath: sourcePath,
        fileName: fileName,
      );
      final next = RingtoneSettings(
        source: RingtoneSource.customFile,
        customFilePath: savedPath,
        customFileName: fileName,
        customDurationMs: durationMs,
        customFileSizeBytes: fileSizeBytes,
      );
      await _saveAndApply(next);
      if (previousPath != null && previousPath != savedPath) {
        await platform.deleteCustomFile(previousPath);
      }
      if (ref.mounted) {
        state = AsyncData(next);
      }
      return null;
    } catch (_) {
      return 'Gagal menyimpan file nada dering. Coba pilih file lain.';
    }
  }

  Future<void> removeCustomRingtone() async {
    final current = state.value ?? const RingtoneSettings();
    final previousPath = current.customFilePath;
    final next = current.copyWith(
      source: current.source == RingtoneSource.customFile
          ? RingtoneSource.appChime
          : current.source,
      clearCustomFile: true,
    );
    state = await AsyncValue.guard(() async {
      await _saveAndApply(next);
      await ref.read(ringtonePlatformServiceProvider).deleteCustomFile(
            previousPath,
          );
      return next;
    });
  }

  Future<bool> previewCurrent() async {
    final current = state.value ?? const RingtoneSettings();
    return ref.read(ringtonePlatformServiceProvider).preview(current);
  }
}
