enum RingtoneSource {
  systemDefault,
  appChime,
  customFile;

  String get key {
    switch (this) {
      case RingtoneSource.systemDefault:
        return 'system_default';
      case RingtoneSource.appChime:
        return 'app_chime';
      case RingtoneSource.customFile:
        return 'custom_file';
    }
  }

  String get label {
    switch (this) {
      case RingtoneSource.systemDefault:
        return 'Default';
      case RingtoneSource.appChime:
        return 'Aplikasi';
      case RingtoneSource.customFile:
        return 'Upload';
    }
  }

  static RingtoneSource fromKey(String? value) {
    switch (value) {
      case 'app_chime':
      case 'appChime':
        return RingtoneSource.appChime;
      case 'custom_file':
      case 'customFile':
        return RingtoneSource.customFile;
      case 'system_default':
      case 'systemDefault':
      default:
        return RingtoneSource.systemDefault;
    }
  }
}

class RingtoneSettings {
  static const int minDurationMs = 1000;
  static const int maxDurationMs = 15000;
  static const int maxFileSizeBytes = 2 * 1024 * 1024; // 2 MB
  static const List<String> allowedExtensions = ['mp3', 'wav', 'm4a', 'ogg'];

  final RingtoneSource source;
  final String? customFilePath;
  final String? customFileName;
  final int? customDurationMs;
  final int? customFileSizeBytes;

  const RingtoneSettings({
    this.source = RingtoneSource.appChime,
    this.customFilePath,
    this.customFileName,
    this.customDurationMs,
    this.customFileSizeBytes,
  });

  bool get hasCustomFile =>
      customFilePath != null && customFilePath!.trim().isNotEmpty;

  /// Suffix channel Android 8+ agar perubahan suara benar-benar membuat channel baru.
  String get notificationChannelSuffix {
    switch (source) {
      case RingtoneSource.systemDefault:
        return 'default';
      case RingtoneSource.appChime:
        return 'chime';
      case RingtoneSource.customFile:
        if (!hasCustomFile) return 'chime';
        var hash = 0x811c9dc5;
        for (final codeUnit in customFilePath!.codeUnits) {
          hash ^= codeUnit;
          hash = (hash * 0x01000193) & 0xffffffff;
        }
        return 'custom_${(hash & 0x7fffffff).toRadixString(16)}';
    }
  }

  RingtoneSettings copyWith({
    RingtoneSource? source,
    String? customFilePath,
    bool clearCustomFile = false,
    String? customFileName,
    int? customDurationMs,
    int? customFileSizeBytes,
  }) {
    return RingtoneSettings(
      source: source ?? this.source,
      customFilePath:
          clearCustomFile ? null : (customFilePath ?? this.customFilePath),
      customFileName:
          clearCustomFile ? null : (customFileName ?? this.customFileName),
      customDurationMs:
          clearCustomFile ? null : (customDurationMs ?? this.customDurationMs),
      customFileSizeBytes: clearCustomFile
          ? null
          : (customFileSizeBytes ?? this.customFileSizeBytes),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'source': source.key,
      'customFilePath': customFilePath,
      'customFileName': customFileName,
      'customDurationMs': customDurationMs,
      'customFileSizeBytes': customFileSizeBytes,
    };
  }

  factory RingtoneSettings.fromJson(Map<String, dynamic> json) {
    return RingtoneSettings(
      source: RingtoneSource.fromKey(json['source'] as String?),
      customFilePath: json['customFilePath'] as String?,
      customFileName: json['customFileName'] as String?,
      customDurationMs: json['customDurationMs'] as int?,
      customFileSizeBytes: json['customFileSizeBytes'] as int?,
    );
  }
}

class RingtoneValidator {
  /// Mengembalikan pesan error Bahasa Indonesia jika file tidak valid, atau `null` bila valid.
  static String? validate({
    required String fileName,
    required int fileSizeBytes,
    int? durationMs,
  }) {
    final dotIndex = fileName.lastIndexOf('.');
    final ext = dotIndex >= 0
        ? fileName.substring(dotIndex + 1).toLowerCase()
        : '';
    if (!RingtoneSettings.allowedExtensions.contains(ext)) {
      return 'Format audio harus MP3, WAV, M4A, atau OGG.';
    }
    if (fileSizeBytes <= 0) {
      return 'File audio kosong atau tidak dapat dibaca.';
    }
    if (fileSizeBytes > RingtoneSettings.maxFileSizeBytes) {
      return 'Ukuran file maksimal 2 MB.';
    }
    if (durationMs != null) {
      if (durationMs < RingtoneSettings.minDurationMs) {
        return 'Durasi nada dering minimal 1 detik.';
      }
      if (durationMs > RingtoneSettings.maxDurationMs) {
        return 'Durasi nada dering maksimal 15 detik (pengingat singkat).';
      }
    }
    return null;
  }
}
