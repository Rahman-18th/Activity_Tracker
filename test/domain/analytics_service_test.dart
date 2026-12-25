import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AnalyticsService', () {
    final today = DateTime(2026, 12, 25, 12, 0);

    test('daftar kosong aman dari pembagian nol dan membentuk jendela 7/28 hari',
        () {
      final summary = AnalyticsService.calculate(const [], now: today);
      expect(summary.totalActivitiesCount, 0);
      expect(summary.totalCompletedCount, 0);
      expect(summary.completionRate, 0.0);
      expect(summary.totalFocusMinutes, 0);
      expect(summary.totalFocusHours, 0.0);
      expect(summary.last7Days.length, 7);
      expect(summary.last28Days.length, 28);
      expect(summary.last7Days.last.date, DateTime(2026, 12, 25));
      expect(summary.last7Days.first.date, DateTime(2026, 12, 19));
    });

    test('menghitung jam fokus, tingkat penyelesaian, dan agregasi harian', () {
      final activities = [
        Activity(
          id: 'a-1',
          name: 'Deep Work',
          durationMinutes: 60,
          actualDurationMinutes: 45,
          status: ActivityStatus.done,
          createdAt: today,
          updatedAt: today.toUtc(),
        ),
        Activity(
          id: 'a-2',
          name: 'Review',
          durationMinutes: 30,
          status: ActivityStatus.done,
          createdAt: today,
          updatedAt: today.subtract(const Duration(days: 1)).toUtc(),
        ),
        Activity(
          id: 'a-3',
          name: 'Masih Aktif',
          durationMinutes: 25,
          status: ActivityStatus.planned,
          createdAt: today,
          updatedAt: today.toUtc(),
        ),
        // Soft deleted tidak boleh masuk denominator maupun jam fokus
        Activity(
          id: 'a-del',
          name: 'Terhapus',
          durationMinutes: 90,
          status: ActivityStatus.done,
          createdAt: today,
          updatedAt: today.toUtc(),
          deletedAt: today.toUtc(),
        ),
      ];

      final summary = AnalyticsService.calculate(activities, now: today);
      expect(summary.totalActivitiesCount, 3);
      expect(summary.totalCompletedCount, 2);
      expect(summary.completionRate, closeTo(2 / 3, 0.0001));
      expect(summary.totalFocusMinutes, 75);
      expect(summary.totalFocusHours, closeTo(1.25, 0.0001));

      final todayBucket = summary.last7Days.last;
      final yesterdayBucket = summary.last7Days[5];
      expect(todayBucket.completedCount, 1);
      expect(todayBucket.focusMinutes, 45);
      expect(yesterdayBucket.completedCount, 1);
      expect(yesterdayBucket.focusMinutes, 30);
    });
  });
}
