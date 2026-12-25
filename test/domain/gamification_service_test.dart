import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/gamification_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GamificationService', () {
    final today = DateTime(2026, 12, 25, 12, 0);

    Activity doneOn(
      String id,
      DateTime day, {
      int durationMinutes = 30,
      int? actualMinutes,
      DateTime? deletedAt,
    }) {
      return Activity(
        id: id,
        name: 'Task $id',
        durationMinutes: durationMinutes,
        actualDurationMinutes: actualMinutes,
        status: ActivityStatus.done,
        createdAt: day,
        updatedAt: day.toUtc(),
        deletedAt: deletedAt,
      );
    }

    test('daftar kosong menghasilkan streak 0, poin 0, dan semua lencana terkunci',
        () {
      final stats = GamificationService.calculate(const [], now: today);
      expect(stats.currentStreakDays, 0);
      expect(stats.longestStreakDays, 0);
      expect(stats.totalPoints, 0);
      expect(stats.totalCompletedTasks, 0);
      expect(stats.activeDaysCount, 0);
      expect(stats.badges.every((b) => !b.unlocked), isTrue);
    });

    test('menghitung streak aktif, masa tenggang kemarin, dan streak terpanjang',
        () {
      final activities = [
        // Streak lama 4 hari (10-13 Des)
        doneOn('1', DateTime(2026, 12, 10, 9, 0)),
        doneOn('2', DateTime(2026, 12, 11, 9, 0)),
        doneOn('3', DateTime(2026, 12, 12, 9, 0)),
        doneOn('4', DateTime(2026, 12, 13, 9, 0)),
        // 2 tugas di hari yang sama dihitung 1 hari aktif
        doneOn('5', DateTime(2026, 12, 23, 8, 0)),
        doneOn('6', DateTime(2026, 12, 23, 19, 0)),
        doneOn('7', DateTime(2026, 12, 24, 10, 0)),
        // Tugas soft-deleted tidak dihitung
        doneOn(
          'del',
          today,
          deletedAt: today.toUtc(),
        ),
      ];

      final stats = GamificationService.calculate(activities, now: today);
      // Masa tenggang: kemarin (24) & lusa (23) -> streak aktif 2 hari
      expect(stats.currentStreakDays, 2);
      expect(stats.longestStreakDays, 4);
      expect(stats.activeDaysCount, 6);
      expect(stats.totalCompletedTasks, 7);
    });

    test('streak aktif kembali 0 jika tidak ada penyelesaian hari ini atau kemarin',
        () {
      final stats = GamificationService.calculate(
        [doneOn('old', DateTime(2026, 12, 22, 10, 0))],
        now: today,
      );
      expect(stats.currentStreakDays, 0);
      expect(stats.longestStreakDays, 1);
    });

    test('menghitung poin dari durasi aktual & membuka lencana dengan tepat', () {
      final activities = List.generate(
        10,
        (i) => doneOn(
          'f-$i',
          today.subtract(Duration(days: i)),
          durationMinutes: 60,
          actualMinutes: 60,
        ),
      );

      final stats = GamificationService.calculate(activities, now: today);
      // Per task: 10 + (60 ~/ 5 = 12) = 22 poin -> 10 task = 220 poin
      expect(stats.totalPoints, 220);
      expect(stats.totalFocusMinutes, 600);
      expect(stats.currentStreakDays, 10);
      expect(stats.longestStreakDays, 10);
      expect(stats.badges.every((b) => b.unlocked), isTrue);

      final restored = GamificationStats.fromJson(stats.toJson());
      expect(restored.totalPoints, stats.totalPoints);
      expect(restored.currentStreakDays, stats.currentStreakDays);
      expect(restored.badges.length, stats.badges.length);
    });
  });
}
