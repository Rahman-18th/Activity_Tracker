import '../entities/activity.dart';

enum EnergyProfileType {
  morningLark,
  nightOwl,
  custom;

  String get key {
    switch (this) {
      case EnergyProfileType.morningLark:
        return 'morning_lark';
      case EnergyProfileType.nightOwl:
        return 'night_owl';
      case EnergyProfileType.custom:
        return 'custom';
    }
  }

  String get label {
    switch (this) {
      case EnergyProfileType.morningLark:
        return 'Morning Lark';
      case EnergyProfileType.nightOwl:
        return 'Night Owl';
      case EnergyProfileType.custom:
        return 'Kustom';
    }
  }

  String get description {
    switch (this) {
      case EnergyProfileType.morningLark:
        return 'Fokus puncak di pagi hari (06:00–12:00).';
      case EnergyProfileType.nightOwl:
        return 'Fokus puncak di malam hari (18:00–23:00).';
      case EnergyProfileType.custom:
        return 'Atur sendiri tingkat energi tiap rentang waktu.';
    }
  }

  static EnergyProfileType fromKey(String? value) {
    switch (value) {
      case 'night_owl':
      case 'nightOwl':
        return EnergyProfileType.nightOwl;
      case 'custom':
        return EnergyProfileType.custom;
      case 'morning_lark':
      case 'morningLark':
      default:
        return EnergyProfileType.morningLark;
    }
  }
}

class EnergyTimeSlot {
  final String id;
  final String label;
  final int startHour;
  final int endHour;
  final EnergyLevel energyLevel;

  const EnergyTimeSlot({
    required this.id,
    required this.label,
    required this.startHour,
    required this.endHour,
    required this.energyLevel,
  });

  /// Mendukung rentang normal (mis. 6..12) maupun melewati tengah malam (22..6).
  bool containsHour(int hour) {
    final normalized = hour % 24;
    if (startHour < endHour) {
      return normalized >= startHour && normalized < endHour;
    }
    return normalized >= startHour || normalized < endHour;
  }

  String get rangeLabel {
    final start = startHour.toString().padLeft(2, '0');
    final end = (endHour == 24 ? 0 : endHour).toString().padLeft(2, '0');
    return '$start:00–$end:00';
  }

  EnergyTimeSlot copyWith({
    String? id,
    String? label,
    int? startHour,
    int? endHour,
    EnergyLevel? energyLevel,
  }) {
    return EnergyTimeSlot(
      id: id ?? this.id,
      label: label ?? this.label,
      startHour: startHour ?? this.startHour,
      endHour: endHour ?? this.endHour,
      energyLevel: energyLevel ?? this.energyLevel,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'startHour': startHour,
      'endHour': endHour,
      'energyLevel': energyLevel.name,
    };
  }

  factory EnergyTimeSlot.fromJson(Map<String, dynamic> json) {
    return EnergyTimeSlot(
      id: (json['id'] as String?) ?? 'slot',
      label: (json['label'] as String?) ?? 'Slot',
      startHour: (json['startHour'] as int?) ?? 0,
      endHour: (json['endHour'] as int?) ?? 24,
      energyLevel: EnergyLevel.fromNameOrFallback(
        json['energyLevel'] as String?,
      ),
    );
  }
}

class EnergyProfile {
  final EnergyProfileType type;
  final List<EnergyTimeSlot> slots;

  const EnergyProfile({
    required this.type,
    required this.slots,
  });

  static const List<EnergyTimeSlot> _morningLarkSlots = [
    EnergyTimeSlot(
      id: 'morning',
      label: 'Pagi',
      startHour: 6,
      endHour: 12,
      energyLevel: EnergyLevel.high,
    ),
    EnergyTimeSlot(
      id: 'afternoon',
      label: 'Siang',
      startHour: 12,
      endHour: 17,
      energyLevel: EnergyLevel.medium,
    ),
    EnergyTimeSlot(
      id: 'evening',
      label: 'Sore/Malam',
      startHour: 17,
      endHour: 22,
      energyLevel: EnergyLevel.low,
    ),
    EnergyTimeSlot(
      id: 'night',
      label: 'Dini Hari',
      startHour: 22,
      endHour: 6,
      energyLevel: EnergyLevel.low,
    ),
  ];

  static const List<EnergyTimeSlot> _nightOwlSlots = [
    EnergyTimeSlot(
      id: 'morning',
      label: 'Pagi',
      startHour: 6,
      endHour: 12,
      energyLevel: EnergyLevel.low,
    ),
    EnergyTimeSlot(
      id: 'afternoon',
      label: 'Siang/Sore',
      startHour: 12,
      endHour: 18,
      energyLevel: EnergyLevel.medium,
    ),
    EnergyTimeSlot(
      id: 'evening',
      label: 'Malam',
      startHour: 18,
      endHour: 23,
      energyLevel: EnergyLevel.high,
    ),
    EnergyTimeSlot(
      id: 'night',
      label: 'Larut',
      startHour: 23,
      endHour: 6,
      energyLevel: EnergyLevel.medium,
    ),
  ];

  static const List<EnergyTimeSlot> defaultCustomSlots = [
    EnergyTimeSlot(
      id: 'morning',
      label: 'Pagi',
      startHour: 6,
      endHour: 12,
      energyLevel: EnergyLevel.high,
    ),
    EnergyTimeSlot(
      id: 'afternoon',
      label: 'Siang/Sore',
      startHour: 12,
      endHour: 18,
      energyLevel: EnergyLevel.medium,
    ),
    EnergyTimeSlot(
      id: 'evening',
      label: 'Malam',
      startHour: 18,
      endHour: 6,
      energyLevel: EnergyLevel.low,
    ),
  ];

  factory EnergyProfile.preset(
    EnergyProfileType type, {
    List<EnergyTimeSlot>? customSlots,
  }) {
    switch (type) {
      case EnergyProfileType.morningLark:
        return const EnergyProfile(
          type: EnergyProfileType.morningLark,
          slots: _morningLarkSlots,
        );
      case EnergyProfileType.nightOwl:
        return const EnergyProfile(
          type: EnergyProfileType.nightOwl,
          slots: _nightOwlSlots,
        );
      case EnergyProfileType.custom:
        return EnergyProfile(
          type: EnergyProfileType.custom,
          slots: customSlots != null && customSlots.isNotEmpty
              ? customSlots
              : defaultCustomSlots,
        );
    }
  }

  EnergyTimeSlot? slotAtHour(int hour) {
    for (final slot in slots) {
      if (slot.containsHour(hour)) {
        return slot;
      }
    }
    return slots.isEmpty ? null : slots.first;
  }

  EnergyLevel energyAtHour(int hour) =>
      slotAtHour(hour)?.energyLevel ?? EnergyLevel.medium;

  EnergyTimeSlot? bestSlotFor(EnergyLevel target) {
    for (final slot in slots) {
      if (slot.energyLevel == target) {
        return slot;
      }
    }
    return null;
  }

  EnergyProfile updateSlotEnergy(String slotId, EnergyLevel level) {
    return EnergyProfile(
      type: type,
      slots: slots
          .map(
            (slot) => slot.id == slotId ? slot.copyWith(energyLevel: level) : slot,
          )
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type.key,
      'slots': slots.map((slot) => slot.toJson()).toList(),
    };
  }

  factory EnergyProfile.fromJson(Map<String, dynamic> json) {
    final type = EnergyProfileType.fromKey(json['type'] as String?);
    final rawSlots = json['slots'];
    List<EnergyTimeSlot>? parsedSlots;
    if (rawSlots is List && rawSlots.isNotEmpty) {
      parsedSlots = rawSlots
          .whereType<Map<String, dynamic>>()
          .map(EnergyTimeSlot.fromJson)
          .toList();
    }
    if (type == EnergyProfileType.custom) {
      return EnergyProfile.preset(type, customSlots: parsedSlots);
    }
    return EnergyProfile.preset(type);
  }
}

enum EnergyMatchQuality {
  ideal,
  acceptable,
  mismatch;

  String get label {
    switch (this) {
      case EnergyMatchQuality.ideal:
        return 'Ideal';
      case EnergyMatchQuality.acceptable:
        return 'Cukup';
      case EnergyMatchQuality.mismatch:
        return 'Kurang Pas';
    }
  }
}

class EnergyRecommendation {
  final Activity activity;
  final int matchScore;
  final EnergyMatchQuality quality;
  final String reason;
  final EnergyTimeSlot? suggestedSlot;

  const EnergyRecommendation({
    required this.activity,
    required this.matchScore,
    required this.quality,
    required this.reason,
    this.suggestedSlot,
  });
}

class EnergySyncService {
  static EnergyLevel currentEnergyLevel(
    EnergyProfile profile, {
    DateTime? now,
  }) {
    final local = (now ?? DateTime.now()).toLocal();
    return profile.energyAtHour(local.hour);
  }

  static EnergyRecommendation evaluate(
    Activity activity,
    EnergyProfile profile, {
    DateTime? now,
  }) {
    final local = (now ?? DateTime.now()).toLocal();
    final currentEnergy = profile.energyAtHour(local.hour);
    final diff = (activity.energyLevel.rank - currentEnergy.rank).abs();

    if (diff == 0) {
      return EnergyRecommendation(
        activity: activity,
        matchScore: 100,
        quality: EnergyMatchQuality.ideal,
        reason: 'Cocok dengan energi ${currentEnergy.label.toLowerCase()} saat ini',
        suggestedSlot: profile.slotAtHour(local.hour),
      );
    }

    final bestSlot = profile.bestSlotFor(activity.energyLevel);
    if (diff == 1) {
      return EnergyRecommendation(
        activity: activity,
        matchScore: 60,
        quality: EnergyMatchQuality.acceptable,
        reason: bestSlot != null
            ? 'Paling pas saat ${bestSlot.label} (${bestSlot.rangeLabel})'
            : 'Masih cukup sesuai untuk dikerjakan sekarang',
        suggestedSlot: bestSlot,
      );
    }

    return EnergyRecommendation(
      activity: activity,
      matchScore: 20,
      quality: EnergyMatchQuality.mismatch,
      reason: bestSlot != null
          ? 'Lebih ideal saat ${bestSlot.label} (${bestSlot.rangeLabel})'
          : 'Energi saat ini kurang selaras dengan tugas ini',
      suggestedSlot: bestSlot,
    );
  }

  /// Mengurutkan aktivitas secara lokal tanpa API AI:
  /// 1) Timer yang sedang `inProgress` / `paused` selalu di paling atas.
  /// 2) Aktivitas `planned` diurutkan berdasarkan kecocokan energi slot saat ini.
  /// 3) Tie-break: energi rendah -> durasi singkat dulu; energi tinggi -> fokus tinggi dulu.
  /// 4) Aktivitas `done` dan `cancelled` tetap di bagian bawah sesuai urutan asli.
  static List<Activity> smartReorder(
    List<Activity> activities,
    EnergyProfile profile, {
    DateTime? now,
  }) {
    final local = (now ?? DateTime.now()).toLocal();
    final currentEnergy = profile.energyAtHour(local.hour);

    final activeTimers = <Activity>[];
    final planned = <Activity>[];
    final finished = <Activity>[];

    for (final activity in activities) {
      if (activity.status == ActivityStatus.inProgress ||
          activity.status == ActivityStatus.paused) {
        activeTimers.add(activity);
      } else if (activity.status == ActivityStatus.planned) {
        planned.add(activity);
      } else {
        finished.add(activity);
      }
    }

    activeTimers.sort((a, b) {
      if (a.status != b.status) {
        return a.status == ActivityStatus.inProgress ? -1 : 1;
      }
      return a.createdAt.compareTo(b.createdAt);
    });

    planned.sort((a, b) {
      final scoreA = evaluate(a, profile, now: local).matchScore;
      final scoreB = evaluate(b, profile, now: local).matchScore;
      if (scoreA != scoreB) {
        return scoreB.compareTo(scoreA);
      }

      if (currentEnergy == EnergyLevel.low) {
        final durationCmp = a.durationMinutes.compareTo(b.durationMinutes);
        if (durationCmp != 0) {
          return durationCmp;
        }
      } else if (currentEnergy == EnergyLevel.high) {
        final rankCmp = b.energyLevel.rank.compareTo(a.energyLevel.rank);
        if (rankCmp != 0) {
          return rankCmp;
        }
      }

      return a.createdAt.compareTo(b.createdAt);
    });

    return [...activeTimers, ...planned, ...finished];
  }

  static List<EnergyRecommendation> adviseAll(
    List<Activity> activities,
    EnergyProfile profile, {
    DateTime? now,
  }) {
    final ordered = smartReorder(activities, profile, now: now)
        .where((a) => a.isActive)
        .toList();
    return ordered
        .map((activity) => evaluate(activity, profile, now: now))
        .toList();
  }
}
