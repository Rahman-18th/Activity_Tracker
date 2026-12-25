import '../entities/activity.dart';

class DailyActivitySummary {
  final DateTime date;
  final int completedCount;
  final int focusMinutes;

  const DailyActivitySummary({
    required this.date,
    required this.completedCount,
    required this.focusMinutes,
  });
}

class AnalyticsSummary {
  final int totalActivitiesCount;
  final int totalCompletedCount;
  final double completionRate;
  final int totalFocusMinutes;
  final List<DailyActivitySummary> last7Days;
  final List<DailyActivitySummary> last28Days;

  const AnalyticsSummary({
    required this.totalActivitiesCount,
    required this.totalCompletedCount,
    required this.completionRate,
    required this.totalFocusMinutes,
    required this.last7Days,
    required this.last28Days,
  });

  double get totalFocusHours => totalFocusMinutes / 60.0;
}

class AnalyticsService {
  static DateTime _dayOnlyLocal(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static AnalyticsSummary calculate(
    List<Activity> activities, {
    DateTime? now,
  }) {
    final visible = activities.where((a) => !a.isDeleted).toList();
    final completed =
        visible.where((a) => a.status == ActivityStatus.done).toList();

    final countByDay = <DateTime, int>{};
    final minutesByDay = <DateTime, int>{};
    var totalFocusMinutes = 0;

    for (final activity in completed) {
      final effectiveMinutes =
          activity.actualDurationMinutes ?? activity.durationMinutes;
      final day = _dayOnlyLocal(activity.updatedAt);

      totalFocusMinutes += effectiveMinutes;
      countByDay[day] = (countByDay[day] ?? 0) + 1;
      minutesByDay[day] = (minutesByDay[day] ?? 0) + effectiveMinutes;
    }

    final today = _dayOnlyLocal(now ?? DateTime.now());

    List<DailyActivitySummary> buildWindow(int days) {
      return List.generate(days, (index) {
        final offset = days - 1 - index;
        final date = today.subtract(Duration(days: offset));
        return DailyActivitySummary(
          date: date,
          completedCount: countByDay[date] ?? 0,
          focusMinutes: minutesByDay[date] ?? 0,
        );
      });
    }

    final completionRate =
        visible.isEmpty ? 0.0 : completed.length / visible.length;

    return AnalyticsSummary(
      totalActivitiesCount: visible.length,
      totalCompletedCount: completed.length,
      completionRate: completionRate,
      totalFocusMinutes: totalFocusMinutes,
      last7Days: buildWindow(7),
      last28Days: buildWindow(28),
    );
  }
}
