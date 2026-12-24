import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/activity_timer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivityTimerLogic', () {
    final baseCreatedAt = DateTime(2026, 12, 25, 7, 0);

    Activity createPlanned({int durationMinutes = 30}) => Activity(
          id: 'timer-1',
          name: 'Deep Work',
          durationMinutes: durationMinutes,
          createdAt: baseCreatedAt,
        );

    test('start menyimpan startedAt dan mengubah status ke inProgress', () {
      final started = ActivityTimerLogic.start(
        createPlanned(),
        now: DateTime(2026, 12, 25, 8, 0, 0, 750),
      );

      expect(started.status, ActivityStatus.inProgress);
      expect(started.startedAt, DateTime(2026, 12, 25, 8, 0, 0));
      expect(started.elapsedSeconds, 0);
      expect(started.actualDurationMinutes, isNull);
    });

    test('elapsed dan remaining akurat meski aplikasi lama di background', () {
      final startTime = DateTime(2026, 12, 25, 8, 0, 0);
      final started = ActivityTimerLogic.start(createPlanned(), now: startTime);

      final afterBackground = DateTime(2026, 12, 25, 8, 12, 30);
      expect(
        ActivityTimerLogic.elapsed(started, now: afterBackground),
        const Duration(minutes: 12, seconds: 30),
      );
      expect(
        ActivityTimerLogic.remaining(started, now: afterBackground),
        const Duration(minutes: 17, seconds: 30),
      );
      expect(
        ActivityTimerLogic.isOvertime(started, now: afterBackground),
        isFalse,
      );
      expect(
        ActivityTimerLogic.progress(started, now: afterBackground),
        closeTo(750 / 1800, 0.0001),
      );
    });

    test('pause lalu resume tidak menghitung waktu saat dijeda', () {
      final t0 = DateTime(2026, 12, 25, 8, 0, 0);
      final started = ActivityTimerLogic.start(createPlanned(), now: t0);

      final paused = ActivityTimerLogic.pause(
        started,
        now: DateTime(2026, 12, 25, 8, 5, 0),
      );
      expect(paused.status, ActivityStatus.paused);
      expect(paused.startedAt, isNull);
      expect(paused.elapsedSeconds, 300);

      // 10 menit berlalu selama jeda — tidak boleh bertambah
      expect(
        ActivityTimerLogic.elapsed(
          paused,
          now: DateTime(2026, 12, 25, 8, 15, 0),
        ),
        const Duration(minutes: 5),
      );

      final resumed = ActivityTimerLogic.resume(
        paused,
        now: DateTime(2026, 12, 25, 8, 15, 0),
      );
      expect(resumed.status, ActivityStatus.inProgress);
      expect(resumed.startedAt, DateTime(2026, 12, 25, 8, 15, 0));
      expect(resumed.elapsedSeconds, 300);

      final finished = ActivityTimerLogic.finish(
        resumed,
        now: DateTime(2026, 12, 25, 8, 18, 0),
      );
      expect(finished.status, ActivityStatus.done);
      expect(finished.isDone, isTrue);
      expect(finished.startedAt, isNull);
      expect(finished.elapsedSeconds, 480);
      expect(finished.actualDurationMinutes, 8);
    });

    test('finish saat overtime menghitung durasi aktual & clamp remaining ke 0',
        () {
      final started = ActivityTimerLogic.start(
        createPlanned(durationMinutes: 10),
        now: DateTime(2026, 12, 25, 9, 0, 0),
      );

      final afterOvertime = DateTime(2026, 12, 25, 9, 12, 15);
      expect(
        ActivityTimerLogic.isOvertime(started, now: afterOvertime),
        isTrue,
      );
      expect(
        ActivityTimerLogic.remaining(started, now: afterOvertime),
        Duration.zero,
      );
      expect(
        ActivityTimerLogic.overtime(started, now: afterOvertime),
        const Duration(minutes: 2, seconds: 15),
      );
      expect(
        ActivityTimerLogic.progress(started, now: afterOvertime),
        1.0,
      );

      final finished =
          ActivityTimerLogic.finish(started, now: afterOvertime);
      expect(finished.actualDurationMinutes, 13);
      expect(finished.elapsedSeconds, 735);
    });

    test('waktu mundur (clock skew) tidak menghasilkan durasi negatif', () {
      final started = ActivityTimerLogic.start(
        createPlanned(),
        now: DateTime(2026, 12, 25, 10, 0, 0),
      );
      final earlier = DateTime(2026, 12, 25, 9, 55, 0);

      expect(
        ActivityTimerLogic.elapsed(started, now: earlier),
        Duration.zero,
      );
    });

    test('cancel dan reset memperbarui status dan state timer dengan benar', () {
      final started = ActivityTimerLogic.start(
        createPlanned(),
        now: DateTime(2026, 12, 25, 10, 0, 0),
      );
      final cancelled = ActivityTimerLogic.cancel(
        started,
        now: DateTime(2026, 12, 25, 10, 4, 0),
      );
      expect(cancelled.status, ActivityStatus.cancelled);
      expect(cancelled.startedAt, isNull);
      expect(cancelled.elapsedSeconds, 240);

      final reset = ActivityTimerLogic.reset(cancelled);
      expect(reset.status, ActivityStatus.planned);
      expect(reset.startedAt, isNull);
      expect(reset.elapsedSeconds, 0);
      expect(reset.actualDurationMinutes, isNull);
    });

    test('calculateActualMinutes dan formatDuration bekerja akurat', () {
      expect(ActivityTimerLogic.calculateActualMinutes(Duration.zero), 0);
      expect(
        ActivityTimerLogic.calculateActualMinutes(const Duration(seconds: 1)),
        1,
      );
      expect(
        ActivityTimerLogic.calculateActualMinutes(const Duration(seconds: 60)),
        1,
      );
      expect(
        ActivityTimerLogic.calculateActualMinutes(const Duration(seconds: 61)),
        2,
      );
      expect(
        ActivityTimerLogic.calculateActualMinutes(const Duration(minutes: 25)),
        25,
      );

      expect(
        ActivityTimerLogic.formatDuration(const Duration(minutes: 5, seconds: 9)),
        '05:09',
      );
      expect(
        ActivityTimerLogic.formatDuration(
          const Duration(hours: 1, minutes: 2, seconds: 3),
        ),
        '1:02:03',
      );
    });
  });
}
