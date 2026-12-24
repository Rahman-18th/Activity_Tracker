import '../../domain/entities/activity.dart';
import '../../domain/repositories/activity_repository.dart';

class InMemoryActivityRepository implements ActivityRepository {
  final List<Activity> _activities = [];

  @override
  Future<List<Activity>> getActivities() async {
    return List.unmodifiable(_activities);
  }

  @override
  Future<void> addActivity(Activity activity) async {
    _activities.add(activity);
  }

  @override
  Future<void> updateActivity(Activity activity) async {
    final index = _activities.indexWhere((a) => a.id == activity.id);
    if (index != -1) {
      _activities[index] = activity;
    }
  }

  @override
  Future<void> deleteActivity(String id) async {
    _activities.removeWhere((a) => a.id == id);
  }
}
