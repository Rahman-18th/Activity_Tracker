import '../entities/activity.dart';
import '../entities/tracking_session.dart';
import 'analytics_service.dart';
import 'gamification_service.dart';

enum RetrospectiveSource { ai, localFallback }

class WeeklyRetrospectiveInput {
  final int completedCount;
  final int totalCount;
  final int focusMinutes;
  final int completionRatePercent;
  final int currentStreakDays;
  final int totalDeferredCount;
  final double distanceKm;
  final int steps;
  final double elevationGainMeters;
  final String? peakDayLabel;

  const WeeklyRetrospectiveInput({
    required this.completedCount,
    required this.totalCount,
    required this.focusMinutes,
    required this.completionRatePercent,
    required this.currentStreakDays,
    required this.totalDeferredCount,
    this.distanceKm = 0.0,
    this.steps = 0,
    this.elevationGainMeters = 0.0,
    this.peakDayLabel,
  });

  Map<String, dynamic> toJson() {
    return {
      'completedCount': completedCount,
      'totalCount': totalCount,
      'focusMinutes': focusMinutes,
      'completionRatePercent': completionRatePercent,
      'currentStreakDays': currentStreakDays,
      'totalDeferredCount': totalDeferredCount,
      'distanceKm': double.parse(distanceKm.toStringAsFixed(2)),
      'steps': steps,
      'elevationGainMeters': elevationGainMeters.round(),
      if (peakDayLabel != null) 'peakDayLabel': peakDayLabel,
    };
  }
}

class WeeklyRetrospective {
  final String headline;
  final List<String> highlights;
  final String suggestion;
  final RetrospectiveSource source;
  final String? fallbackNotice;

  const WeeklyRetrospective({
    required this.headline,
    required this.highlights,
    required this.suggestion,
    this.source = RetrospectiveSource.localFallback,
    this.fallbackNotice,
  });
}

class AiCoachService {
  static WeeklyRetrospectiveInput buildInput({
    required List<Activity> activities,
    required List<TrackingSession> trackingSessions,
    DateTime? now,
  }) {
    final anchor = (now ?? DateTime.now()).toLocal();
    final cutoff = DateTime(anchor.year, anchor.month, anchor.day)
        .subtract(const Duration(days: 6));

    final summary = AnalyticsService.calculate(activities, now: anchor);
    final stats = GamificationService.calculate(activities, now: anchor);
    final series7d = AnalyticsService.buildSeries(
      activities,
      range: AnalyticsRange.sevenDays,
      trackingSessions: trackingSessions,
      now: anchor,
    );

    final weekActivities = activities.where((a) {
      if (a.status == ActivityStatus.cancelled) {
        return false;
      }
      final ts = (a.scheduledAt ?? a.updatedAt).toLocal();
      return !ts.isBefore(cutoff);
    }).toList();

    final completedInWeek = weekActivities.where((a) => a.isDone).length;
    final deferredTotal = weekActivities.fold<int>(
      0,
      (sum, a) => sum + a.deferCount,
    );

    AnalyticsBucket? peak;
    for (final bucket in series7d.buckets) {
      if (bucket.focusMinutes > 0 &&
          (peak == null || bucket.focusMinutes > peak.focusMinutes)) {
        peak = bucket;
      }
    }

    final completionRate = weekActivities.isEmpty
        ? (summary.completionRate * 100).round()
        : ((completedInWeek / weekActivities.length) * 100).round();

    return WeeklyRetrospectiveInput(
      completedCount: series7d.totalCompletedCount,
      totalCount: weekActivities.length,
      focusMinutes: series7d.totalFocusMinutes,
      completionRatePercent: completionRate.clamp(0, 100),
      currentStreakDays: stats.currentStreakDays,
      totalDeferredCount: deferredTotal,
      distanceKm: series7d.totalDistanceMeters / 1000.0,
      steps: series7d.totalSteps,
      elevationGainMeters: series7d.totalElevationGainMeters,
      peakDayLabel: peak?.tooltipLabel,
    );
  }

  static WeeklyRetrospective buildLocalRetrospective(
    WeeklyRetrospectiveInput input, {
    String? fallbackNotice,
  }) {
    if (input.completedCount == 0 && input.steps == 0 && input.distanceKm == 0) {
      return WeeklyRetrospective(
        headline: 'Belum ada aktivitas selesai dalam 7 hari terakhir.',
        highlights: const [
          'Tambahkan satu aktivitas berdurasi singkat untuk memulai ritme.',
          'Gunakan tombol Mulai 2 Menit jika tugas terasa berat di awal.',
        ],
        suggestion:
            'Jadwalkan satu blok fokus 15 sampai 25 menit hari ini dan selesaikan sampai tuntas.',
        source: RetrospectiveSource.localFallback,
        fallbackNotice: fallbackNotice,
      );
    }

    final hours = input.focusMinutes ~/ 60;
    final remMinutes = input.focusMinutes % 60;
    final focusText = hours > 0 ? '$hours jam $remMinutes mnt' : '$remMinutes mnt';

    final highlights = <String>[
      '${input.completedCount} aktivitas selesai dengan total fokus $focusText.',
      'Tingkat penyelesaian 7 hari: ${input.completionRatePercent}% (streak ${input.currentStreakDays} hari).',
    ];

    if (input.peakDayLabel != null) {
      highlights.add('Hari paling produktif: ${input.peakDayLabel}.');
    } else if (input.distanceKm > 0 || input.steps > 0) {
      highlights.add(
        'Aktivitas fisik tercatat: ${input.distanceKm.toStringAsFixed(2)} km, ${input.steps} langkah, +${input.elevationGainMeters.round()} m elevasi.',
      );
    }

    final String suggestion;
    if (input.totalDeferredCount >= 3) {
      suggestion =
          'Ada ${input.totalDeferredCount} penundaan minggu ini. Pecah tugas yang tertunda memakai Mulai 2 Menit agar mudah dimulai.';
    } else if (input.completionRatePercent < 50 && input.totalCount >= 2) {
      suggestion =
          'Kurangi target durasi harian atau jadwalkan tugas berat ke jam energi tertinggi supaya lebih mudah tuntas.';
    } else if (input.currentStreakDays >= 3) {
      suggestion =
          'Pertahankan streak ${input.currentStreakDays} hari dengan menjaga satu sesi fokus inti di jam yang sama besok.';
    } else {
      suggestion =
          'Jaga konsistensi dengan minimal satu sesi selesai per hari agar streak mulai terbentuk.';
    }

    final headline = input.completionRatePercent >= 70
        ? 'Ritme mingguanmu solid dengan $focusText fokus.'
        : 'Ada progres $focusText minggu ini, masih ada ruang untuk lebih stabil.';

    return WeeklyRetrospective(
      headline: headline,
      highlights: highlights,
      suggestion: suggestion,
      source: RetrospectiveSource.localFallback,
      fallbackNotice: fallbackNotice,
    );
  }
}
