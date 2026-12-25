import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/services/analytics_service.dart';
import '../../../../domain/services/gamification_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../settings/providers/settings_notifier.dart';

const String gamificationStatsSettingKey = 'gamification_stats';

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
