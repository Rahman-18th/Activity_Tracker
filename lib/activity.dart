enum EnergyLevel {
  low,
  medium,
  high;

  String get label {
    switch (this) {
      case EnergyLevel.low:
        return 'Rendah';
      case EnergyLevel.medium:
        return 'Sedang';
      case EnergyLevel.high:
        return 'Tinggi';
    }
  }

  int get rank {
    switch (this) {
      case EnergyLevel.low:
        return 1;
      case EnergyLevel.medium:
        return 2;
      case EnergyLevel.high:
        return 3;
    }
  }

  static EnergyLevel fromNameOrFallback(String? value) {
    if (value != null) {
      for (final level in EnergyLevel.values) {
        if (level.name == value) {
          return level;
        }
      }
    }
    return EnergyLevel.medium;
  }
}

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

enum SyncStatus {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete;

  static SyncStatus fromNameOrFallback(String? value) {
    if (value != null) {
      for (final status in SyncStatus.values) {
        if (status.name == value) {
          return status;
        }
      }
    }
    return SyncStatus.synced;
  }
}

DateTime truncateToUtcSeconds(DateTime value) {
  final utc = value.toUtc();
  return DateTime.fromMillisecondsSinceEpoch(
    (utc.millisecondsSinceEpoch ~/ 1000) * 1000,
    isUtc: true,
  );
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
  final DateTime? scheduledAt;
  final bool hourlyReminder;
  final EnergyLevel energyLevel;
  final int deferCount;
  final String? remoteId;
  final int version;
  final SyncStatus syncStatus;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  bool get isDone => status == ActivityStatus.done;

  bool get isDeleted => deletedAt != null;

  bool get isActive =>
      deletedAt == null &&
      (status == ActivityStatus.planned ||
          status == ActivityStatus.inProgress ||
          status == ActivityStatus.paused);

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
    this.scheduledAt,
    this.hourlyReminder = false,
    this.energyLevel = EnergyLevel.medium,
    this.deferCount = 0,
    this.remoteId,
    this.version = 1,
    this.syncStatus = SyncStatus.synced,
    DateTime? updatedAt,
    DateTime? deletedAt,
  })  : id = id ?? '${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}',
        name = name.trim(),
        status =
            status ?? (isDone ? ActivityStatus.done : ActivityStatus.planned),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = (updatedAt ?? createdAt ?? DateTime.now()).toUtc(),
        deletedAt = deletedAt?.toUtc() {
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
    if (version < 1) {
      throw ArgumentError.value(
        version,
        'version',
        'Versi tidak boleh kurang dari 1',
      );
    }
    if (deferCount < 0) {
      throw ArgumentError.value(
        deferCount,
        'deferCount',
        'Jumlah penundaan tidak boleh negatif',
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
    DateTime? scheduledAt,
    bool clearScheduledAt = false,
    bool? hourlyReminder,
    EnergyLevel? energyLevel,
    int? deferCount,
    String? remoteId,
    bool clearRemoteId = false,
    int? version,
    SyncStatus? syncStatus,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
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
      scheduledAt: clearScheduledAt ? null : (scheduledAt ?? this.scheduledAt),
      hourlyReminder: hourlyReminder ?? this.hourlyReminder,
      energyLevel: energyLevel ?? this.energyLevel,
      deferCount: deferCount ?? this.deferCount,
      remoteId: clearRemoteId ? null : (remoteId ?? this.remoteId),
      version: version ?? this.version,
      syncStatus: syncStatus ?? this.syncStatus,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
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
      'scheduledAt': scheduledAt?.toIso8601String(),
      'hourlyReminder': hourlyReminder,
      'energyLevel': energyLevel.name,
      'deferCount': deferCount,
      'remoteId': remoteId,
      'version': version,
      'syncStatus': syncStatus.name,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'deletedAt': deletedAt?.toUtc().toIso8601String(),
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
    final scheduledAtRaw = json['scheduledAt'];
    final hourlyReminderRaw = json['hourlyReminder'];
    final energyLevelRaw = json['energyLevel'];
    final deferCountRaw = json['deferCount'];
    final remoteIdRaw = json['remoteId'];
    final versionRaw = json['version'];
    final syncStatusRaw = json['syncStatus'];
    final updatedAtRaw = json['updatedAt'];
    final deletedAtRaw = json['deletedAt'];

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
    if (hourlyReminderRaw != null && hourlyReminderRaw is! bool) {
      throw const FormatException(
        'Field "hourlyReminder" aktivitas tidak valid.',
      );
    }
    if (energyLevelRaw != null && energyLevelRaw is! String) {
      throw const FormatException('Field "energyLevel" aktivitas tidak valid.');
    }
    if (deferCountRaw != null && deferCountRaw is! int) {
      throw const FormatException('Field "deferCount" aktivitas tidak valid.');
    }
    if (remoteIdRaw != null && remoteIdRaw is! String) {
      throw const FormatException('Field "remoteId" aktivitas tidak valid.');
    }
    if (versionRaw != null && versionRaw is! int) {
      throw const FormatException('Field "version" aktivitas tidak valid.');
    }
    if (syncStatusRaw != null && syncStatusRaw is! String) {
      throw const FormatException('Field "syncStatus" aktivitas tidak valid.');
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

    DateTime? parsedScheduledAt;
    if (scheduledAtRaw != null) {
      if (scheduledAtRaw is! String) {
        throw const FormatException(
          'Field "scheduledAt" aktivitas tidak valid.',
        );
      }
      parsedScheduledAt = DateTime.tryParse(scheduledAtRaw);
      if (parsedScheduledAt == null) {
        throw const FormatException(
          'Format tanggal "scheduledAt" tidak valid.',
        );
      }
    }

    DateTime? parsedUpdatedAt;
    if (updatedAtRaw != null) {
      if (updatedAtRaw is! String) {
        throw const FormatException('Field "updatedAt" aktivitas tidak valid.');
      }
      parsedUpdatedAt = DateTime.tryParse(updatedAtRaw)?.toUtc();
      if (parsedUpdatedAt == null) {
        throw const FormatException(
          'Format tanggal "updatedAt" tidak valid.',
        );
      }
    }

    DateTime? parsedDeletedAt;
    if (deletedAtRaw != null) {
      if (deletedAtRaw is! String) {
        throw const FormatException('Field "deletedAt" aktivitas tidak valid.');
      }
      parsedDeletedAt = DateTime.tryParse(deletedAtRaw)?.toUtc();
      if (parsedDeletedAt == null) {
        throw const FormatException(
          'Format tanggal "deletedAt" tidak valid.',
        );
      }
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
        scheduledAt: parsedScheduledAt,
        hourlyReminder: (hourlyReminderRaw as bool?) ?? false,
        energyLevel: EnergyLevel.fromNameOrFallback(energyLevelRaw as String?),
        deferCount: (deferCountRaw as int?) ?? 0,
        remoteId: remoteIdRaw as String?,
        version: (versionRaw as int?) ?? 1,
        syncStatus: SyncStatus.fromNameOrFallback(syncStatusRaw as String?),
        updatedAt: parsedUpdatedAt,
        deletedAt: parsedDeletedAt,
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
          createdAt == other.createdAt &&
          scheduledAt == other.scheduledAt &&
          hourlyReminder == other.hourlyReminder &&
          energyLevel == other.energyLevel &&
          deferCount == other.deferCount &&
          remoteId == other.remoteId &&
          version == other.version &&
          syncStatus == other.syncStatus &&
          updatedAt == other.updatedAt &&
          deletedAt == other.deletedAt;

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
        scheduledAt,
        hourlyReminder,
        energyLevel,
        deferCount,
        remoteId,
        version,
        syncStatus,
        updatedAt,
        deletedAt,
      );
}
