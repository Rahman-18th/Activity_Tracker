import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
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

    group('buildSeries', () {
      final refNow = DateTime(2026, 12, 26, 14, 30);

      Activity doneAt(String id, DateTime localTime, int minutes) {
        return Activity(
          id: id,
          name: 'Task $id',
          durationMinutes: minutes,
          actualDurationMinutes: minutes,
          status: ActivityStatus.done,
          createdAt: localTime,
          updatedAt: localTime.toUtc(),
        );
      }

      test('1D menghasilkan 24 bucket per jam dalam 24 jam terakhir', () {
        final activities = [
          doneAt('h-1', DateTime(2026, 12, 26, 9, 15), 25),
          doneAt('h-2', DateTime(2026, 12, 26, 9, 45), 15),
          doneAt('h-3', DateTime(2026, 12, 25, 22, 10), 30),
          // Di luar 24 jam terakhir (tidak ikut)
          doneAt('h-old', DateTime(2026, 12, 25, 13, 0), 60),
        ];

        final series = AnalyticsService.buildSeries(
          activities,
          range: AnalyticsRange.oneDay,
          now: refNow,
        );

        expect(series.buckets.length, 24);
        expect(series.totalCompletedCount, 3);
        expect(series.totalFocusMinutes, 70);

        final nineAmBucket = series.buckets.firstWhere(
          (b) => b.start == DateTime(2026, 12, 26, 9),
        );
        expect(nineAmBucket.completedCount, 2);
        expect(nineAmBucket.focusMinutes, 40);
      });

      test('3D menghasilkan 12 bucket per 6 jam selama 3 hari kalender', () {
        final activities = [
          doneAt('d3-1', DateTime(2026, 12, 24, 7, 30), 20),
          doneAt('d3-2', DateTime(2026, 12, 25, 19, 0), 45),
          doneAt('d3-3', DateTime(2026, 12, 26, 2, 15), 30),
          // Di luar 3 hari
          doneAt('d3-old', DateTime(2026, 12, 23, 23, 59), 50),
        ];

        final series = AnalyticsService.buildSeries(
          activities,
          range: AnalyticsRange.threeDays,
          now: refNow,
        );

        expect(series.buckets.length, 12);
        expect(series.totalCompletedCount, 3);
        expect(series.totalFocusMinutes, 95);

        final slot = series.buckets.firstWhere(
          (b) => b.start == DateTime(2026, 12, 24, 6),
        );
        expect(slot.focusMinutes, 20);
      });

      test('7D menghasilkan 7 bucket harian', () {
        final activities = [
          doneAt('w-1', DateTime(2026, 12, 20, 8, 0), 40),
          doneAt('w-2', DateTime(2026, 12, 26, 10, 0), 20),
          doneAt('w-old', DateTime(2026, 12, 19, 23, 0), 90),
        ];

        final series = AnalyticsService.buildSeries(
          activities,
          range: AnalyticsRange.sevenDays,
          now: refNow,
        );

        expect(series.buckets.length, 7);
        expect(series.buckets.first.start, DateTime(2026, 12, 20));
        expect(series.buckets.last.start, DateTime(2026, 12, 26));
        expect(series.totalCompletedCount, 2);
        expect(series.totalFocusMinutes, 60);
      });

      test('Lifetime mengelompokkan per bulan dari aktivitas paling awal', () {
        final activities = [
          doneAt('l-1', DateTime(2026, 10, 5, 8, 0), 50),
          doneAt('l-2', DateTime(2026, 12, 12, 8, 0), 30),
          Activity(
            id: 'l-del',
            name: 'Terhapus',
            durationMinutes: 120,
            status: ActivityStatus.done,
            createdAt: DateTime(2026, 8, 1),
            updatedAt: DateTime(2026, 8, 1).toUtc(),
            deletedAt: DateTime(2026, 8, 2).toUtc(),
          ),
        ];

        final series = AnalyticsService.buildSeries(
          activities,
          range: AnalyticsRange.lifetime,
          now: refNow,
        );

        expect(series.buckets.length, 3); // Okt, Nov, Des 2026
        expect(series.buckets[0].focusMinutes, 50);
        expect(series.buckets[1].focusMinutes, 0);
        expect(series.buckets[2].focusMinutes, 30);
        expect(series.totalCompletedCount, 2);
        expect(series.totalFocusMinutes, 80);
      });

      test('Lifetime tanpa data selesai mengembalikan 1 bucket kosong aman', () {
        final series = AnalyticsService.buildSeries(
          const [],
          range: AnalyticsRange.lifetime,
          now: refNow,
        );

        expect(series.buckets.length, 1);
        expect(series.totalCompletedCount, 0);
        expect(series.totalFocusMinutes, 0);
      });

      test('buildSeries mengagregasi jarak, langkah, dan elevasi dari trackingSessions',
          () {
        final sessions = [
          TrackingSession(
            id: 'ts-1',
            title: 'Lari Pagi',
            status: TrackingStatus.completed,
            startedAt: DateTime(2026, 12, 26, 6, 0).toUtc(),
            endedAt: DateTime(2026, 12, 26, 7, 0).toUtc(),
            elapsedSeconds: 3600,
            distanceMeters: 5000,
            steps: 6400,
            elevationGainMeters: 45,
            updatedAt: DateTime(2026, 12, 26, 7, 0).toUtc(),
          ),
          // Sesi yang belum selesai tidak ikut grafik
          TrackingSession(
            id: 'ts-active',
            title: 'Masih Jalan',
            status: TrackingStatus.active,
            startedAt: DateTime(2026, 12, 26, 8, 0).toUtc(),
            distanceMeters: 1000,
            steps: 1200,
            elevationGainMeters: 10,
            updatedAt: DateTime(2026, 12, 26, 8, 0).toUtc(),
          ),
        ];

        final series = AnalyticsService.buildSeries(
          const [],
          range: AnalyticsRange.oneDay,
          trackingSessions: sessions,
          now: refNow,
        );

        expect(series.totalDistanceMeters, 5000);
        expect(series.totalSteps, 6400);
        expect(series.totalElevationGainMeters, 45);
        expect(series.formattedTotalFor(AnalyticsMetric.distanceKm), '5.00 km');
        expect(series.formattedTotalFor(AnalyticsMetric.steps), '6400 langkah');
        expect(series.formattedTotalFor(AnalyticsMetric.elevationGain), '+45 m');
      });
    });
  });
}
