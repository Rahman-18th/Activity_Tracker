enum ActivityStatus {
  planned,
  inProgress,
  paused,
  done,
  cancelled;

  String get label {
    switch (this) {
      case ActivityStatus.planned:
        return 'Direncanakan';
      case ActivityStatus.inProgress:
        return 'Berjalan';
      case ActivityStatus.paused:
        return 'Dijeda';
      case ActivityStatus.done:
        return 'Selesai';
      case ActivityStatus.cancelled:
        return 'Dibatalkan';
    }
  }

  static ActivityStatus fromNameOrFallback(
    String? value, {
    bool isDoneFallback = false,
  }) {
    if (value != null) {
      for (final status in ActivityStatus.values) {
        if (status.name == value) {
          return status;
        }
      }
    }
    return isDoneFallback ? ActivityStatus.done : ActivityStatus.planned;
  }
}

class Activity {
  static const int maxNameLength = 100;
  static const int maxDurationMinutes = 1440;
  static int _idCounter = 0;

  final String id;
  final String name;
  final int durationMinutes;
  final ActivityStatus status;
  final int? actualDurationMinutes;
  final DateTime? startedAt;
  final int elapsedSeconds;
  final DateTime createdAt;

  bool get isDone => status == ActivityStatus.done;

  bool get isActive =>
      status == ActivityStatus.planned ||
      status == ActivityStatus.inProgress ||
      status == ActivityStatus.paused;

  Activity({
    String? id,
    required String name,
    required this.durationMinutes,
    bool isDone = false,
    ActivityStatus? status,
    this.actualDurationMinutes,
    this.startedAt,
    this.elapsedSeconds = 0,
    DateTime? createdAt,
  })  : id = id ?? '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}',
        name = name.trim(),
        status =
            status ?? (isDone ? ActivityStatus.done : ActivityStatus.planned),
        createdAt = createdAt ?? DateTime.now() {
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Nama tidak boleh kosong');
    }
    if (this.name.length > maxNameLength) {
      throw ArgumentError.value(
        name,
        'name',
        'Nama maksimal $maxNameLength karakter',
      );
    }
    if (durationMinutes <= 0 || durationMinutes > maxDurationMinutes) {
      throw ArgumentError.value(
        durationMinutes,
        'durationMinutes',
        'Durasi harus antara 1 dan $maxDurationMinutes menit',
      );
    }
    if (actualDurationMinutes != null && actualDurationMinutes! < 0) {
      throw ArgumentError.value(
        actualDurationMinutes,
        'actualDurationMinutes',
        'Durasi aktual tidak boleh negatif',
      );
    }
    if (elapsedSeconds < 0) {
      throw ArgumentError.value(
        elapsedSeconds,
        'elapsedSeconds',
        'Durasi berjalan tidak boleh negatif',
      );
    }
  }

  Activity copyWith({
    String? id,
    String? name,
    int? durationMinutes,
    bool? isDone,
    ActivityStatus? status,
    int? actualDurationMinutes,
    bool clearActualDurationMinutes = false,
    DateTime? startedAt,
    bool clearStartedAt = false,
    int? elapsedSeconds,
    DateTime? createdAt,
  }) {
    final ActivityStatus nextStatus;
    if (status != null) {
      nextStatus = status;
    } else if (isDone != null) {
      if (isDone) {
        nextStatus = ActivityStatus.done;
      } else {
        nextStatus = this.status == ActivityStatus.done
            ? ActivityStatus.planned
            : this.status;
      }
    } else {
      nextStatus = this.status;
    }

    return Activity(
      id: id ?? this.id,
      name: name ?? this.name,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      status: nextStatus,
      actualDurationMinutes: clearActualDurationMinutes
          ? null
          : (actualDurationMinutes ?? this.actualDurationMinutes),
      startedAt: clearStartedAt ? null : (startedAt ?? this.startedAt),
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'durationMinutes': durationMinutes,
      'status': status.name,
      'isDone': isDone,
      'actualDurationMinutes': actualDurationMinutes,
      'startedAt': startedAt?.toIso8601String(),
      'elapsedSeconds': elapsedSeconds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Activity.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final durationMinutes = json['durationMinutes'];
    final statusRaw = json['status'];
    final isDoneRaw = json['isDone'];
    final actualRaw = json['actualDurationMinutes'];
    final startedAtRaw = json['startedAt'];
    final elapsedRaw = json['elapsedSeconds'];
    final createdAtRaw = json['createdAt'];

    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Field "id" aktivitas tidak valid.');
    }
    if (name is! String) {
      throw const FormatException('Field "name" aktivitas tidak valid.');
    }
    if (durationMinutes is! int) {
      throw const FormatException(
        'Field "durationMinutes" aktivitas tidak valid.',
      );
    }
    if (statusRaw != null && statusRaw is! String) {
      throw const FormatException('Field "status" aktivitas tidak valid.');
    }
    if (isDoneRaw != null && isDoneRaw is! bool) {
      throw const FormatException('Field "isDone" aktivitas tidak valid.');
    }
    if (actualRaw != null && actualRaw is! int) {
      throw const FormatException(
        'Field "actualDurationMinutes" aktivitas tidak valid.',
      );
    }
    if (elapsedRaw != null && elapsedRaw is! int) {
      throw const FormatException(
        'Field "elapsedSeconds" aktivitas tidak valid.',
      );
    }
    if (createdAtRaw is! String) {
      throw const FormatException('Field "createdAt" aktivitas tidak valid.');
    }

    DateTime? parsedStartedAt;
    if (startedAtRaw != null) {
      if (startedAtRaw is! String) {
        throw const FormatException('Field "startedAt" aktivitas tidak valid.');
      }
      parsedStartedAt = DateTime.tryParse(startedAtRaw);
      if (parsedStartedAt == null) {
        throw const FormatException(
          'Format tanggal "startedAt" tidak valid.',
        );
      }
    }

    final parsedCreatedAt = DateTime.tryParse(createdAtRaw);
    if (parsedCreatedAt == null) {
      throw const FormatException('Format tanggal "createdAt" tidak valid.');
    }

    final status = ActivityStatus.fromNameOrFallback(
      statusRaw as String?,
      isDoneFallback: (isDoneRaw as bool?) ?? false,
    );

    try {
      return Activity(
        id: id,
        name: name,
        durationMinutes: durationMinutes,
        status: status,
        actualDurationMinutes: actualRaw as int?,
        startedAt: parsedStartedAt,
        elapsedSeconds: (elapsedRaw as int?) ?? 0,
        createdAt: parsedCreatedAt,
      );
    } on ArgumentError catch (e) {
      throw FormatException('Data aktivitas tidak valid: ${e.message}');
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Activity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          durationMinutes == other.durationMinutes &&
          status == other.status &&
          actualDurationMinutes == other.actualDurationMinutes &&
          startedAt == other.startedAt &&
          elapsedSeconds == other.elapsedSeconds &&
          createdAt == other.createdAt;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        durationMinutes,
        status,
        actualDurationMinutes,
        startedAt,
        elapsedSeconds,
        createdAt,
      );
}
