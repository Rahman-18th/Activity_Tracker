import '../entities/activity.dart';
import '../services/ai_coach_service.dart';
import '../services/micro_mission_service.dart';
import '../services/voice_activity_parser.dart';

enum AiFailureReason {
  unauthenticated,
  rateLimited,
  unavailable,
  invalidResponse,
}

class AiAssistantException implements Exception {
  final AiFailureReason reason;
  final String message;

  const AiAssistantException(this.reason, this.message);

  @override
  String toString() => message;
}

abstract interface class AiAssistantRepository {
  Future<ParsedActivityDraft> parseActivity({
    required String transcript,
    required DateTime now,
  });

  Future<WeeklyRetrospective> generateWeeklyRetrospective({
    required WeeklyRetrospectiveInput input,
  });

  Future<MicroMissionPlan> generateMicroMission({
    required Activity activity,
  });
}
