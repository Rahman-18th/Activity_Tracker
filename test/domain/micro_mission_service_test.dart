import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/activity_timer.dart';
import 'package:activity_tracker/domain/services/micro_mission_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Activity deferCount', () {
    test('menolak deferCount negatif dan mendukung JSON round-trip', () {
      expect(
        () => Activity(name: 'Tes', durationMinutes: 20, deferCount: -1),
        throwsArgumentError,
      );

      final createdAt = DateTime(2026, 12, 26, 9, 0);
      final activity = Activity(
        id: 'def-1',
        name: 'Baca Buku',
        durationMinutes: 30,
        deferCount: 3,
        createdAt: createdAt,
        updatedAt: createdAt.toUtc(),
      );

      final json = activity.toJson();
      expect(json['deferCount'], 3);
      final restored = Activity.fromJson(json);
      expect(restored.deferCount, 3);

      // JSON lama tanpa field deferCount otomatis 0.
      json.remove('deferCount');
      expect(Activity.fromJson(json).deferCount, 0);
    });
  });

  group('MicroMissionService', () {
    test('isOverdue dan shouldSuggestShrink akurat untuk aktif, ditunda, dan selesai',
        () {
      final now = DateTime(2026, 12, 26, 10, 0);
      final overdue = Activity(
        id: 'ov-1',
        name: 'Laporan',
        durationMinutes: 45,
        scheduledAt: now.subtract(const Duration(minutes: 20)),
        createdAt: now.subtract(const Duration(hours: 2)),
      );
      final deferredTwice = Activity(
        id: 'ov-2',
        name: 'Coding Fitur',
        durationMinutes: 60,
        deferCount: 2,
        scheduledAt: now.add(const Duration(hours: 2)),
        createdAt: now,
      );
      final normal = Activity(
        id: 'ov-3',
        name: 'Santai',
        durationMinutes: 20,
        deferCount: 1,
        scheduledAt: now.add(const Duration(hours: 2)),
        createdAt: now,
      );
      final done = overdue.copyWith(status: ActivityStatus.done);

      expect(MicroMissionService.isOverdue(overdue, now: now), isTrue);
      expect(MicroMissionService.shouldSuggestShrink(overdue, now: now), isTrue);
      expect(
        MicroMissionService.shouldSuggestShrink(deferredTwice, now: now),
        isTrue,
      );
      expect(MicroMissionService.shouldSuggestShrink(normal, now: now), isFalse);
      expect(MicroMissionService.shouldSuggestShrink(done, now: now), isFalse);
    });

    test('defer mendorong jadwal dari waktu sekarang atau jadwal mendatang dan menambah deferCount',
        () {
      final now = DateTime(2026, 12, 26, 10, 0);
      final unscheduled = Activity(
        id: 'd-1',
        name: 'Tulis Email',
        durationMinutes: 15,
        createdAt: now,
      );
      final deferred1 = MicroMissionService.defer(unscheduled, now: now);
      expect(deferred1.deferCount, 1);
      expect(deferred1.scheduledAt, DateTime(2026, 12, 26, 11, 0));

      final deferred2 = MicroMissionService.defer(deferred1, now: now);
      expect(deferred2.deferCount, 2);
      expect(deferred2.scheduledAt, DateTime(2026, 12, 26, 12, 0));
    });

    test('deferIfRescheduledLater hanya menambah hitungan jika jadwal dimundurkan',
        () {
      final t1 = DateTime(2026, 12, 26, 10, 0);
      final original = Activity(
        id: 'r-1',
        name: 'Review PR',
        durationMinutes: 30,
        scheduledAt: t1,
        createdAt: t1,
      );

      final movedLater = original.copyWith(
        scheduledAt: t1.add(const Duration(hours: 2)),
      );
      expect(
        MicroMissionService.deferIfRescheduledLater(
          original: original,
          edited: movedLater,
        ).deferCount,
        1,
      );

      final movedEarlier = original.copyWith(
        scheduledAt: t1.subtract(const Duration(minutes: 30)),
      );
      expect(
        MicroMissionService.deferIfRescheduledLater(
          original: original,
          edited: movedEarlier,
        ).deferCount,
        0,
      );
    });

    test('buildLocalPlan memilih template kontekstual berdurasi 2 menit', () {
      final coding = Activity(
        id: 'p-1',
        name: 'Belajar Flutter State',
        durationMinutes: 60,
      );
      final plan = MicroMissionService.buildLocalPlan(coding);
      expect(plan.isAiGenerated, isFalse);
      expect(plan.steps.length, 3);
      expect(plan.steps.every((s) => s.durationMinutes == 2), isTrue);
      expect(plan.steps.first.title, contains('file'));

      final writing = Activity(
        id: 'p-2',
        name: 'Tulis laporan bulanan',
        durationMinutes: 45,
      );
      expect(
        MicroMissionService.buildLocalPlan(writing).steps.first.title,
        contains('dokumen'),
      );

      final generic = Activity(
        id: 'p-3',
        name: 'Urus administrasi',
        durationMinutes: 30,
      );
      expect(
        MicroMissionService.buildLocalPlan(generic).steps.first.instruction,
        contains('Urus administrasi'),
      );
    });
  });

  group('ActivityTimerLogic targetMinutesOverride', () {
    test('menghitung sisa waktu, progres, dan overtime untuk misi 2 menit', () {
      final start = DateTime(2026, 12, 26, 10, 0, 0);
      final activity = ActivityTimerLogic.start(
        Activity(id: 't-1', name: 'Deep Work', durationMinutes: 60),
        now: start,
      );

      final mid = start.add(const Duration(seconds: 60));
      expect(
        ActivityTimerLogic.remaining(
          activity,
          now: mid,
          targetMinutesOverride: 2,
        ),
        const Duration(seconds: 60),
      );
      expect(
        ActivityTimerLogic.progress(
          activity,
          now: mid,
          targetMinutesOverride: 2,
        ),
        closeTo(0.5, 0.001),
      );
      expect(
        ActivityTimerLogic.isOvertime(
          activity,
          now: mid,
          targetMinutesOverride: 2,
        ),
        isFalse,
      );

      final afterTwo = start.add(const Duration(seconds: 150));
      expect(
        ActivityTimerLogic.isOvertime(
          activity,
          now: afterTwo,
          targetMinutesOverride: 2,
        ),
        isTrue,
      );
      expect(
        ActivityTimerLogic.overtime(
          activity,
          now: afterTwo,
          targetMinutesOverride: 2,
        ),
        const Duration(seconds: 30),
      );
    });
  });
}
