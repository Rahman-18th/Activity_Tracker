import '../entities/activity.dart';

abstract class RemoteActivityDataSource {
  Future<Activity> upsertActivity({
    required String userId,
    required Activity activity,
  });

  Future<List<Activity>> fetchChangesSince({
    required String userId,
    DateTime? sinceUtc,
  });
}
