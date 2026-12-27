import '../entities/activity.dart';

enum ActivityFilter {
  all,
  active,
  done;

  String get label {
    switch (this) {
      case ActivityFilter.all:
        return 'Semua';
      case ActivityFilter.active:
        return 'Aktif';
      case ActivityFilter.done:
        return 'Selesai';
    }
  }

  bool matches(Activity activity) {
    switch (this) {
      case ActivityFilter.all:
        return true;
      case ActivityFilter.active:
        return activity.isActive;
      case ActivityFilter.done:
        return activity.isDone;
    }
  }
}

class ActivityDateGroup {
  final DateTime date;
  final List<Activity> activities;

  const ActivityDateGroup({
    required this.date,
    required this.activities,
  });
}

List<ActivityDateGroup> groupActivitiesByDate(List<Activity> activities) {
  final grouped = <DateTime, List<Activity>>{};

  for (final activity in activities) {
    final anchor = (activity.scheduledAt ?? activity.createdAt).toLocal();
    final dayKey = DateTime(anchor.year, anchor.month, anchor.day);
    grouped.putIfAbsent(dayKey, () => []).add(activity);
  }

  final sortedDates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

  return sortedDates.map((date) {
    final items = List<Activity>.from(grouped[date]!)
      ..sort(
        (a, b) => (a.scheduledAt ?? a.createdAt)
            .compareTo(b.scheduledAt ?? b.createdAt),
      );
    return ActivityDateGroup(date: date, activities: items);
  }).toList();
}
