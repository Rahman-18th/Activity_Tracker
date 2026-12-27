import '../entities/activity.dart';

class ActivityTimerLogic {
  static DateTime _truncateToSeconds(DateTime dt) {
    return DateTime.fromMillisecondsSinceEpoch(
      (dt.millisecondsSinceEpoch ~/ 1000) * 1000,
      isUtc: dt.isUtc,
    );
  }

  static int _totalElapsedSeconds(Activity activity, DateTime now) {
    var total = activity.elapsedSeconds;
    if (activity.status == ActivityStatus.inProgress &&
        activity.startedAt != null) {
      final delta = now.difference(activity.startedAt!).inSeconds;
      if (delta > 0) {
        total += delta;
      }
    }
    return total;
  }

  static Duration elapsed(Activity activity, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return Duration(seconds: _totalElapsedSeconds(activity, current));
  }

  static Duration remaining(
    Activity activity, {
    DateTime? now,
    int? targetMinutesOverride,
  }) {
    final target = Duration(
      minutes: targetMinutesOverride ?? activity.durationMinutes,
    );
    final diff = target - elapsed(activity, now: now);
    return diff.isNegative ? Duration.zero : diff;
  }

  static bool isOvertime(
    Activity activity, {
    DateTime? now,
    int? targetMinutesOverride,
  }) {
    final target = Duration(
      minutes: targetMinutesOverride ?? activity.durationMinutes,
    );
    return elapsed(activity, now: now) > target;
  }

  static Duration overtime(
    Activity activity, {
    DateTime? now,
    int? targetMinutesOverride,
  }) {
    final target = Duration(
      minutes: targetMinutesOverride ?? activity.durationMinutes,
    );
    final diff = elapsed(activity, now: now) - target;
    return diff.isNegative ? Duration.zero : diff;
  }

  static double progress(
    Activity activity, {
    DateTime? now,
    int? targetMinutesOverride,
  }) {
    final targetSeconds =
        (targetMinutesOverride ?? activity.durationMinutes) * 60;
    if (targetSeconds <= 0) {
      return 1.0;
    }
    final ratio = elapsed(activity, now: now).inSeconds / targetSeconds;
    return ratio.clamp(0.0, 1.0);
  }

  static int calculateActualMinutes(Duration elapsed) {
    if (elapsed.inSeconds <= 0) {
      return 0;
    }
    return (elapsed.inSeconds / 60).ceil();
  }

  static Activity start(Activity activity, {DateTime? now}) {
    final current = _truncateToSeconds(now ?? DateTime.now());
    if (activity.status == ActivityStatus.inProgress) {
      return activity;
    }
    if (activity.status == ActivityStatus.paused) {
      return resume(activity, now: current);
    }
    return activity.copyWith(
      status: ActivityStatus.inProgress,
      startedAt: current,
      elapsedSeconds: 0,
      clearActualDurationMinutes: true,
    );
  }

  static Activity pause(Activity activity, {DateTime? now}) {
    if (activity.status != ActivityStatus.inProgress ||
        activity.startedAt == null) {
      return activity;
    }
    final current = now ?? DateTime.now();
    return activity.copyWith(
      status: ActivityStatus.paused,
      elapsedSeconds: _totalElapsedSeconds(activity, current),
      clearStartedAt: true,
    );
  }

  static Activity resume(Activity activity, {DateTime? now}) {
    if (activity.status != ActivityStatus.paused) {
      return activity;
    }
    final current = _truncateToSeconds(now ?? DateTime.now());
    return activity.copyWith(
      status: ActivityStatus.inProgress,
      startedAt: current,
    );
  }

  static Activity finish(Activity activity, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final totalSeconds = _totalElapsedSeconds(activity, current);
    final actualMinutes = calculateActualMinutes(
      Duration(seconds: totalSeconds),
    );
    return activity.copyWith(
      status: ActivityStatus.done,
      elapsedSeconds: totalSeconds,
      actualDurationMinutes: actualMinutes,
      clearStartedAt: true,
    );
  }

  static Activity cancel(Activity activity, {DateTime? now}) {
    final current = now ?? DateTime.now();
    final totalSeconds = _totalElapsedSeconds(activity, current);
    return activity.copyWith(
      status: ActivityStatus.cancelled,
      elapsedSeconds: totalSeconds,
      clearStartedAt: true,
    );
  }

  static Activity reset(Activity activity) {
    return activity.copyWith(
      status: ActivityStatus.planned,
      elapsedSeconds: 0,
      clearStartedAt: true,
      clearActualDurationMinutes: true,
    );
  }

  static String formatDuration(Duration duration) {
    final safeSeconds = duration.inSeconds.abs();
    final hours = safeSeconds ~/ 3600;
    final minutes = (safeSeconds % 3600) ~/ 60;
    final seconds = safeSeconds % 60;

    final mm = minutes.toString().padLeft(2, '0');
    final ss = seconds.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }
}
