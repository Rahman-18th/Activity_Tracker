import '../entities/activity.dart';
import '../entities/tracking_session.dart';

enum AnalyticsRange {
  oneDay,
  threeDays,
  sevenDays,
  lifetime;

  String get shortLabel {
    switch (this) {
      case AnalyticsRange.oneDay:
        return '1D';
      case AnalyticsRange.threeDays:
        return '3D';
      case AnalyticsRange.sevenDays:
        return '7D';
      case AnalyticsRange.lifetime:
        return 'Lifetime';
    }
  }
}

enum AnalyticsMetric {
  focusMinutes,
  completedCount,
  distanceKm,
  steps,
  elevationGain;

  String get label {
    switch (this) {
      case AnalyticsMetric.focusMinutes:
        return 'Menit fokus';
      case AnalyticsMetric.completedCount:
        return 'Selesai';
      case AnalyticsMetric.distanceKm:
        return 'Jarak';
      case AnalyticsMetric.steps:
        return 'Langkah';
      case AnalyticsMetric.elevationGain:
        return 'Elevasi';
    }
  }

  String get chipLabel {
    switch (this) {
      case AnalyticsMetric.focusMinutes:
        return 'Fokus';
      case AnalyticsMetric.completedCount:
        return 'Selesai';
      case AnalyticsMetric.distanceKm:
        return 'Jarak';
      case AnalyticsMetric.steps:
        return 'Langkah';
      case AnalyticsMetric.elevationGain:
        return 'Elevasi';
    }
  }

  String get unit {
    switch (this) {
      case AnalyticsMetric.focusMinutes:
        return 'mnt';
      case AnalyticsMetric.completedCount:
        return 'aktivitas';
      case AnalyticsMetric.distanceKm:
        return 'km';
      case AnalyticsMetric.steps:
        return 'langkah';
      case AnalyticsMetric.elevationGain:
        return 'm';
    }
  }

  bool get isTrackingMetric =>
      this == AnalyticsMetric.distanceKm ||
      this == AnalyticsMetric.steps ||
      this == AnalyticsMetric.elevationGain;
}

class AnalyticsBucket {
  final DateTime start;
  final DateTime end;
  final String label;
  final String tooltipLabel;
  final int completedCount;
  final int focusMinutes;
  final double distanceMeters;
  final int steps;
  final double elevationGainMeters;

  const AnalyticsBucket({
    required this.start,
    required this.end,
    required this.label,
    required this.tooltipLabel,
    required this.completedCount,
    required this.focusMinutes,
    this.distanceMeters = 0.0,
    this.steps = 0,
    this.elevationGainMeters = 0.0,
  });

  double numericValueFor(AnalyticsMetric metric) {
    switch (metric) {
      case AnalyticsMetric.focusMinutes:
        return focusMinutes.toDouble();
      case AnalyticsMetric.completedCount:
        return completedCount.toDouble();
      case AnalyticsMetric.distanceKm:
        return distanceMeters / 1000.0;
      case AnalyticsMetric.steps:
        return steps.toDouble();
      case AnalyticsMetric.elevationGain:
        return elevationGainMeters;
    }
  }

  String formattedValueFor(AnalyticsMetric metric) {
    switch (metric) {
      case AnalyticsMetric.focusMinutes:
        return '$focusMinutes mnt';
      case AnalyticsMetric.completedCount:
        return '$completedCount aktivitas';
      case AnalyticsMetric.distanceKm:
        return '${(distanceMeters / 1000.0).toStringAsFixed(2)} km';
      case AnalyticsMetric.steps:
        return '$steps langkah';
      case AnalyticsMetric.elevationGain:
        return '+${elevationGainMeters.round()} m';
    }
  }
}

class AnalyticsSeries {
  final AnalyticsRange range;
  final List<AnalyticsBucket> buckets;
  final int totalCompletedCount;
  final int totalFocusMinutes;
  final double totalDistanceMeters;
  final int totalSteps;
  final double totalElevationGainMeters;

  const AnalyticsSeries({
    required this.range,
    required this.buckets,
    required this.totalCompletedCount,
    required this.totalFocusMinutes,
    this.totalDistanceMeters = 0.0,
    this.totalSteps = 0,
    this.totalElevationGainMeters = 0.0,
  });

  double totalNumericFor(AnalyticsMetric metric) {
    switch (metric) {
      case AnalyticsMetric.focusMinutes:
        return totalFocusMinutes.toDouble();
      case AnalyticsMetric.completedCount:
        return totalCompletedCount.toDouble();
      case AnalyticsMetric.distanceKm:
        return totalDistanceMeters / 1000.0;
      case AnalyticsMetric.steps:
        return totalSteps.toDouble();
      case AnalyticsMetric.elevationGain:
        return totalElevationGainMeters;
    }
  }

  String formattedTotalFor(AnalyticsMetric metric) {
    switch (metric) {
      case AnalyticsMetric.focusMinutes:
        return '$totalFocusMinutes mnt';
      case AnalyticsMetric.completedCount:
        return '$totalCompletedCount aktivitas';
      case AnalyticsMetric.distanceKm:
        return '${(totalDistanceMeters / 1000.0).toStringAsFixed(2)} km';
      case AnalyticsMetric.steps:
        return '$totalSteps langkah';
      case AnalyticsMetric.elevationGain:
        final rounded = totalElevationGainMeters.round();
        return rounded > 0 ? '+$rounded m' : '0 m';
    }
  }

  String questionTitle(AnalyticsMetric metric) {
    final subject = switch (metric) {
      AnalyticsMetric.focusMinutes => 'Menit fokus',
      AnalyticsMetric.completedCount => 'Aktivitas selesai',
      AnalyticsMetric.distanceKm => 'Jarak tempuh (km)',
      AnalyticsMetric.steps => 'Total langkah',
      AnalyticsMetric.elevationGain => 'Elevation gain (m)',
    };
    switch (range) {
      case AnalyticsRange.oneDay:
        return '$subject per jam, 24 jam terakhir';
      case AnalyticsRange.threeDays:
        return '$subject per 6 jam, 3 hari terakhir';
      case AnalyticsRange.sevenDays:
        return '$subject per hari, 7 hari terakhir';
      case AnalyticsRange.lifetime:
        return '$subject per bulan, sepanjang waktu';
    }
  }

  double get totalFocusHours => totalFocusMinutes / 60.0;
}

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

class _BucketTotals {
  int completedCount = 0;
  int focusMinutes = 0;
  double distanceMeters = 0.0;
  int steps = 0;
  double elevationGainMeters = 0.0;
}

class AnalyticsService {
  static const List<String> _weekdayShort = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static DateTime _dayOnlyLocal(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static DateTime _hourOnlyLocal(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day, local.hour);
  }

  static String _twoDigits(int value) => value.toString().padLeft(2, '0');

  static int _effectiveMinutes(Activity activity) =>
      activity.actualDurationMinutes ?? activity.durationMinutes;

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
      final effectiveMinutes = _effectiveMinutes(activity);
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

  static AnalyticsSeries buildSeries(
    List<Activity> activities, {
    required AnalyticsRange range,
    List<TrackingSession> trackingSessions = const [],
    DateTime? now,
  }) {
    final completed = activities
        .where((a) => !a.isDeleted && a.status == ActivityStatus.done)
        .toList();
    final tracked = trackingSessions
        .where((s) => s.status == TrackingStatus.completed)
        .toList();
    final reference = (now ?? DateTime.now()).toLocal();

    switch (range) {
      case AnalyticsRange.oneDay:
        return _buildHourlySeries(completed, tracked, reference);
      case AnalyticsRange.threeDays:
        return _buildSixHourSeries(completed, tracked, reference);
      case AnalyticsRange.sevenDays:
        return _buildDailySeries(completed, tracked, reference, days: 7);
      case AnalyticsRange.lifetime:
        return _buildMonthlyLifetimeSeries(completed, tracked, reference);
    }
  }

  static AnalyticsSeries _buildHourlySeries(
    List<Activity> completed,
    List<TrackingSession> tracked,
    DateTime reference,
  ) {
    final currentHour = _hourOnlyLocal(reference);
    final startWindow = currentHour.subtract(const Duration(hours: 23));
    final map = <DateTime, _BucketTotals>{};

    for (final activity in completed) {
      final key = _hourOnlyLocal(activity.updatedAt);
      if (key.isBefore(startWindow) || key.isAfter(currentHour)) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.completedCount += 1;
      bucket.focusMinutes += _effectiveMinutes(activity);
    }

    for (final session in tracked) {
      final key = _hourOnlyLocal(session.endedAt ?? session.startedAt);
      if (key.isBefore(startWindow) || key.isAfter(currentHour)) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.distanceMeters += session.distanceMeters;
      bucket.steps += session.steps;
      bucket.elevationGainMeters += session.elevationGainMeters;
    }

    return _assembleSeries(
      range: AnalyticsRange.oneDay,
      keys: List.generate(
        24,
        (i) => startWindow.add(Duration(hours: i)),
      ),
      map: map,
      toBucket: (start, totals) {
        final end = start.add(const Duration(hours: 1));
        return AnalyticsBucket(
          start: start,
          end: end,
          label: _twoDigits(start.hour),
          tooltipLabel:
              '${start.day} ${_monthShort[start.month - 1]}, ${_twoDigits(start.hour)}:00-${_twoDigits(end.hour)}:00',
          completedCount: totals.completedCount,
          focusMinutes: totals.focusMinutes,
          distanceMeters: totals.distanceMeters,
          steps: totals.steps,
          elevationGainMeters: totals.elevationGainMeters,
        );
      },
    );
  }

  static AnalyticsSeries _buildSixHourSeries(
    List<Activity> completed,
    List<TrackingSession> tracked,
    DateTime reference,
  ) {
    final today = _dayOnlyLocal(reference);
    final startDay = today.subtract(const Duration(days: 2));
    final endExclusive = today.add(const Duration(days: 1));
    final map = <DateTime, _BucketTotals>{};

    DateTime? toSlot(DateTime raw) {
      final local = raw.toLocal();
      if (local.isBefore(startDay) || !local.isBefore(endExclusive)) {
        return null;
      }
      final slotHour = (local.hour ~/ 6) * 6;
      return DateTime(local.year, local.month, local.day, slotHour);
    }

    for (final activity in completed) {
      final key = toSlot(activity.updatedAt);
      if (key == null) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.completedCount += 1;
      bucket.focusMinutes += _effectiveMinutes(activity);
    }

    for (final session in tracked) {
      final key = toSlot(session.endedAt ?? session.startedAt);
      if (key == null) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.distanceMeters += session.distanceMeters;
      bucket.steps += session.steps;
      bucket.elevationGainMeters += session.elevationGainMeters;
    }

    return _assembleSeries(
      range: AnalyticsRange.threeDays,
      keys: List.generate(
        12,
        (i) => startDay.add(Duration(hours: i * 6)),
      ),
      map: map,
      toBucket: (start, totals) {
        final end = start.add(const Duration(hours: 6));
        final dayLabel = _weekdayShort[start.weekday - 1];
        final slotLabel = start.hour == 0 ? dayLabel : _twoDigits(start.hour);
        final endHour = end.hour == 0 ? 24 : end.hour;
        return AnalyticsBucket(
          start: start,
          end: end,
          label: slotLabel,
          tooltipLabel:
              '$dayLabel ${start.day} ${_monthShort[start.month - 1]}, ${_twoDigits(start.hour)}:00-${_twoDigits(endHour)}:00',
          completedCount: totals.completedCount,
          focusMinutes: totals.focusMinutes,
          distanceMeters: totals.distanceMeters,
          steps: totals.steps,
          elevationGainMeters: totals.elevationGainMeters,
        );
      },
    );
  }

  static AnalyticsSeries _buildDailySeries(
    List<Activity> completed,
    List<TrackingSession> tracked,
    DateTime reference, {
    required int days,
  }) {
    final today = _dayOnlyLocal(reference);
    final startDay = today.subtract(Duration(days: days - 1));
    final map = <DateTime, _BucketTotals>{};

    for (final activity in completed) {
      final key = _dayOnlyLocal(activity.updatedAt);
      if (key.isBefore(startDay) || key.isAfter(today)) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.completedCount += 1;
      bucket.focusMinutes += _effectiveMinutes(activity);
    }

    for (final session in tracked) {
      final key = _dayOnlyLocal(session.endedAt ?? session.startedAt);
      if (key.isBefore(startDay) || key.isAfter(today)) continue;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.distanceMeters += session.distanceMeters;
      bucket.steps += session.steps;
      bucket.elevationGainMeters += session.elevationGainMeters;
    }

    return _assembleSeries(
      range: AnalyticsRange.sevenDays,
      keys: List.generate(days, (i) => startDay.add(Duration(days: i))),
      map: map,
      toBucket: (start, totals) {
        final end = start.add(const Duration(days: 1));
        final dayLabel = _weekdayShort[start.weekday - 1];
        return AnalyticsBucket(
          start: start,
          end: end,
          label: dayLabel,
          tooltipLabel:
              '$dayLabel, ${start.day} ${_monthShort[start.month - 1]} ${start.year}',
          completedCount: totals.completedCount,
          focusMinutes: totals.focusMinutes,
          distanceMeters: totals.distanceMeters,
          steps: totals.steps,
          elevationGainMeters: totals.elevationGainMeters,
        );
      },
    );
  }

  static AnalyticsSeries _buildMonthlyLifetimeSeries(
    List<Activity> completed,
    List<TrackingSession> tracked,
    DateTime reference,
  ) {
    final currentMonth = DateTime(reference.year, reference.month);
    if (completed.isEmpty && tracked.isEmpty) {
      return AnalyticsSeries(
        range: AnalyticsRange.lifetime,
        buckets: [
          AnalyticsBucket(
            start: currentMonth,
            end: DateTime(currentMonth.year, currentMonth.month + 1),
            label: _monthShort[currentMonth.month - 1],
            tooltipLabel:
                '${_monthShort[currentMonth.month - 1]} ${currentMonth.year}',
            completedCount: 0,
            focusMinutes: 0,
          ),
        ],
        totalCompletedCount: 0,
        totalFocusMinutes: 0,
      );
    }

    var earliestMonth = currentMonth;
    final map = <DateTime, _BucketTotals>{};

    for (final activity in completed) {
      final local = activity.updatedAt.toLocal();
      final key = DateTime(local.year, local.month);
      if (key.isBefore(earliestMonth)) earliestMonth = key;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.completedCount += 1;
      bucket.focusMinutes += _effectiveMinutes(activity);
    }

    for (final session in tracked) {
      final local = (session.endedAt ?? session.startedAt).toLocal();
      final key = DateTime(local.year, local.month);
      if (key.isBefore(earliestMonth)) earliestMonth = key;
      final bucket = map.putIfAbsent(key, _BucketTotals.new);
      bucket.distanceMeters += session.distanceMeters;
      bucket.steps += session.steps;
      bucket.elevationGainMeters += session.elevationGainMeters;
    }

    final keys = <DateTime>[];
    var cursor = earliestMonth;
    while (!cursor.isAfter(currentMonth)) {
      keys.add(cursor);
      cursor = DateTime(cursor.year, cursor.month + 1);
    }

    return _assembleSeries(
      range: AnalyticsRange.lifetime,
      keys: keys,
      map: map,
      toBucket: (start, totals) {
        final end = DateTime(start.year, start.month + 1);
        final shortYear = (start.year % 100).toString().padLeft(2, '0');
        return AnalyticsBucket(
          start: start,
          end: end,
          label: '${_monthShort[start.month - 1]} $shortYear',
          tooltipLabel: '${_monthShort[start.month - 1]} ${start.year}',
          completedCount: totals.completedCount,
          focusMinutes: totals.focusMinutes,
          distanceMeters: totals.distanceMeters,
          steps: totals.steps,
          elevationGainMeters: totals.elevationGainMeters,
        );
      },
    );
  }

  static AnalyticsSeries _assembleSeries({
    required AnalyticsRange range,
    required List<DateTime> keys,
    required Map<DateTime, _BucketTotals> map,
    required AnalyticsBucket Function(DateTime start, _BucketTotals totals)
        toBucket,
  }) {
    var totalCount = 0;
    var totalMinutes = 0;
    var totalDistance = 0.0;
    var totalSteps = 0;
    var totalElevation = 0.0;

    final buckets = keys.map((key) {
      final totals = map[key] ?? _BucketTotals();
      totalCount += totals.completedCount;
      totalMinutes += totals.focusMinutes;
      totalDistance += totals.distanceMeters;
      totalSteps += totals.steps;
      totalElevation += totals.elevationGainMeters;
      return toBucket(key, totals);
    }).toList();

    return AnalyticsSeries(
      range: range,
      buckets: buckets,
      totalCompletedCount: totalCount,
      totalFocusMinutes: totalMinutes,
      totalDistanceMeters: totalDistance,
      totalSteps: totalSteps,
      totalElevationGainMeters: totalElevation,
    );
  }
}
