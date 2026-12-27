import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/services/analytics_service.dart';
import '../../../../domain/services/gamification_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../settings/providers/settings_notifier.dart';
import '../../tracking/providers/tracking_notifier.dart';

const String gamificationStatsSettingKey = 'gamification_stats';

final analyticsRangeProvider =
    NotifierProvider<AnalyticsRangeNotifier, AnalyticsRange>(
  AnalyticsRangeNotifier.new,
);

class AnalyticsRangeNotifier extends Notifier<AnalyticsRange> {
  @override
  AnalyticsRange build() => AnalyticsRange.sevenDays;

  void setRange(AnalyticsRange range) {
    state = range;
  }
}

final analyticsMetricProvider =
    NotifierProvider<AnalyticsMetricNotifier, AnalyticsMetric>(
  AnalyticsMetricNotifier.new,
);

class AnalyticsMetricNotifier extends Notifier<AnalyticsMetric> {
  @override
  AnalyticsMetric build() => AnalyticsMetric.focusMinutes;

  void setMetric(AnalyticsMetric metric) {
    state = metric;
  }
}

final gamificationStatsProvider = Provider<GamificationStats>((ref) {
  final activities = ref.watch(activityNotifierProvider).value ?? const [];
  final stats = GamificationService.calculate(activities);

  // Cache snapshot statistik ke Drift AppSettings secara async tanpa blok UI.
  Future<void>.microtask(() async {
    final settingsRepo = ref.read(settingsRepositoryProvider);
    await settingsRepo.setSetting(
      gamificationStatsSettingKey,
      jsonEncode(stats.toJson()),
    );
  });

  return stats;
});

final analyticsSummaryProvider = Provider<AnalyticsSummary>((ref) {
  final activities = ref.watch(activityNotifierProvider).value ?? const [];
  return AnalyticsService.calculate(activities);
});

final analyticsSeriesProvider = Provider<AnalyticsSeries>((ref) {
  final activities = ref.watch(activityNotifierProvider).value ?? const [];
  final sessions = ref.watch(trackingSessionsProvider).value ?? const [];
  final range = ref.watch(analyticsRangeProvider);
  return AnalyticsService.buildSeries(
    activities,
    range: range,
    trackingSessions: sessions,
  );
});
