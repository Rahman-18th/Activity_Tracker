import '../entities/activity.dart';

class AchievementBadge {
  final String id;
  final String title;
  final String description;
  final bool unlocked;

  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.unlocked,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'unlocked': unlocked,
      };

  factory AchievementBadge.fromJson(Map<String, dynamic> json) {
    return AchievementBadge(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      unlocked: (json['unlocked'] as bool?) ?? false,
    );
  }
}

class GamificationStats {
  final int currentStreakDays;
  final int longestStreakDays;
  final int totalPoints;
  final int totalCompletedTasks;
  final int totalFocusMinutes;
  final int activeDaysCount;
  final List<AchievementBadge> badges;

  const GamificationStats({
    required this.currentStreakDays,
    required this.longestStreakDays,
    required this.totalPoints,
    required this.totalCompletedTasks,
    required this.totalFocusMinutes,
    required this.activeDaysCount,
    required this.badges,
  });

  Map<String, dynamic> toJson() => {
        'currentStreakDays': currentStreakDays,
        'longestStreakDays': longestStreakDays,
        'totalPoints': totalPoints,
        'totalCompletedTasks': totalCompletedTasks,
        'totalFocusMinutes': totalFocusMinutes,
        'activeDaysCount': activeDaysCount,
        'badges': badges.map((b) => b.toJson()).toList(),
      };

  factory GamificationStats.fromJson(Map<String, dynamic> json) {
    final badgesRaw = (json['badges'] as List?) ?? const [];
    return GamificationStats(
      currentStreakDays: (json['currentStreakDays'] as int?) ?? 0,
      longestStreakDays: (json['longestStreakDays'] as int?) ?? 0,
      totalPoints: (json['totalPoints'] as int?) ?? 0,
      totalCompletedTasks: (json['totalCompletedTasks'] as int?) ?? 0,
      totalFocusMinutes: (json['totalFocusMinutes'] as int?) ?? 0,
      activeDaysCount: (json['activeDaysCount'] as int?) ?? 0,
      badges: badgesRaw
          .whereType<Map<String, dynamic>>()
          .map(AchievementBadge.fromJson)
          .toList(),
    );
  }
}

class GamificationService {
  static const int basePointsPerTask = 10;
  static const int minutesPerBonusPoint = 5;
  static const int maxBonusPointsPerTask = 60;

  static DateTime _dayOnlyLocal(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static int pointsForActivity(Activity activity) {
    final effectiveMinutes =
        activity.actualDurationMinutes ?? activity.durationMinutes;
    final bonus = (effectiveMinutes ~/ minutesPerBonusPoint)
        .clamp(0, maxBonusPointsPerTask);
    return basePointsPerTask + bonus;
  }

  static GamificationStats calculate(
    List<Activity> activities, {
    DateTime? now,
  }) {
    final completed = activities
        .where((a) => !a.isDeleted && a.status == ActivityStatus.done)
        .toList();

    if (completed.isEmpty) {
      return GamificationStats(
        currentStreakDays: 0,
        longestStreakDays: 0,
        totalPoints: 0,
        totalCompletedTasks: 0,
        totalFocusMinutes: 0,
        activeDaysCount: 0,
        badges: _buildBadges(
          completedCount: 0,
          longestStreak: 0,
          totalFocusMinutes: 0,
          totalPoints: 0,
        ),
      );
    }

    var totalPoints = 0;
    var totalFocusMinutes = 0;
    final uniqueDays = <DateTime>{};

    for (final activity in completed) {
      totalPoints += pointsForActivity(activity);
      totalFocusMinutes +=
          activity.actualDurationMinutes ?? activity.durationMinutes;
      uniqueDays.add(_dayOnlyLocal(activity.updatedAt));
    }

    final sortedDays = uniqueDays.toList()..sort();

    // Hitung streak terpanjang
    var longestStreak = 1;
    var runningStreak = 1;
    for (var i = 1; i < sortedDays.length; i++) {
      final diffDays = sortedDays[i].difference(sortedDays[i - 1]).inDays;
      if (diffDays == 1) {
        runningStreak++;
        if (runningStreak > longestStreak) {
          longestStreak = runningStreak;
        }
      } else {
        runningStreak = 1;
      }
    }

    // Hitung streak aktif (hari ini, atau masa tenggang sampai kemarin)
    final today = _dayOnlyLocal(now ?? DateTime.now());
    final yesterday = today.subtract(const Duration(days: 1));
    DateTime? cursor;
    if (uniqueDays.contains(today)) {
      cursor = today;
    } else if (uniqueDays.contains(yesterday)) {
      cursor = yesterday;
    }

    var currentStreak = 0;
    while (cursor != null && uniqueDays.contains(cursor)) {
      currentStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return GamificationStats(
      currentStreakDays: currentStreak,
      longestStreakDays: longestStreak,
      totalPoints: totalPoints,
      totalCompletedTasks: completed.length,
      totalFocusMinutes: totalFocusMinutes,
      activeDaysCount: uniqueDays.length,
      badges: _buildBadges(
        completedCount: completed.length,
        longestStreak: longestStreak,
        totalFocusMinutes: totalFocusMinutes,
        totalPoints: totalPoints,
      ),
    );
  }

  static List<AchievementBadge> _buildBadges({
    required int completedCount,
    required int longestStreak,
    required int totalFocusMinutes,
    required int totalPoints,
  }) {
    return [
      AchievementBadge(
        id: 'first_step',
        title: 'Langkah Pertama',
        description: 'Selesaikan 1 aktivitas pertama kamu.',
        unlocked: completedCount >= 1,
      ),
      AchievementBadge(
        id: 'streak_3',
        title: 'Konsisten 3 Hari',
        description: 'Pertahankan streak minimal 3 hari berturut-turut.',
        unlocked: longestStreak >= 3,
      ),
      AchievementBadge(
        id: 'streak_7',
        title: 'Minggu Penuh',
        description: 'Pertahankan streak minimal 7 hari berturut-turut.',
        unlocked: longestStreak >= 7,
      ),
      AchievementBadge(
        id: 'focus_600',
        title: 'Fokus 10 Jam',
        description: 'Kumpulkan total 600 menit fokus selesai.',
        unlocked: totalFocusMinutes >= 600,
      ),
      AchievementBadge(
        id: 'points_200',
        title: 'Kolektor Poin',
        description: 'Raih minimal 200 poin produktivitas.',
        unlocked: totalPoints >= 200,
      ),
    ];
  }
}
