import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../data/datasources/local/device_speech_input_service.dart';
import '../../../../data/repositories/supabase_ai_assistant_repository.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/repositories/ai_assistant_repository.dart';
import '../../../../domain/repositories/speech_input_service.dart';
import '../../../../domain/services/ai_coach_service.dart';
import '../../../../domain/services/micro_mission_service.dart';
import '../../../../domain/services/voice_activity_parser.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../auth/providers/auth_notifier.dart';
import '../../tracking/providers/tracking_notifier.dart';

final speechInputServiceProvider = Provider<SpeechInputService>((ref) {
  return DeviceSpeechInputService();
});

final aiAssistantRepositoryProvider = Provider<AiAssistantRepository?>((ref) {
  if (!SupabaseConfig.isConfigured) {
    return null;
  }
  final isAuthenticated = ref.watch(authStateProvider).isAuthenticated;
  if (!isAuthenticated) {
    return null;
  }
  return SupabaseAiAssistantRepository(Supabase.instance.client);
});

class AiAssistantCoordinator implements MicroMissionAiGenerator {
  final AiAssistantRepository? _remote;

  const AiAssistantCoordinator(this._remote);

  Future<ParsedActivityDraft> parseActivity({
    required String transcript,
    DateTime? now,
  }) async {
    final anchor = now ?? DateTime.now();
    final remote = _remote;
    if (remote == null) {
      return VoiceActivityParser.parseLocal(
        transcript,
        now: anchor,
        fallbackNotice:
            'Mode offline/tamu: memakai parser lokal. Periksa sebelum menyimpan.',
      );
    }

    try {
      return await remote.parseActivity(transcript: transcript, now: anchor);
    } on AiAssistantException catch (err) {
      final notice = switch (err.reason) {
        AiFailureReason.rateLimited =>
          'Batas AI per jam tercapai, memakai parser lokal.',
        AiFailureReason.unauthenticated =>
          'Masuk ke akun untuk AI, sementara memakai parser lokal.',
        AiFailureReason.unavailable =>
          'AI sedang tidak tersedia/offline, memakai parser lokal.',
        AiFailureReason.invalidResponse =>
          'Respons AI tidak valid, memakai parser lokal.',
      };
      return VoiceActivityParser.parseLocal(
        transcript,
        now: anchor,
        fallbackNotice: notice,
      );
    } catch (_) {
      return VoiceActivityParser.parseLocal(
        transcript,
        now: anchor,
        fallbackNotice: 'AI sedang offline, memakai parser lokal.',
      );
    }
  }

  Future<WeeklyRetrospective> generateWeeklyRetrospective({
    required WeeklyRetrospectiveInput input,
  }) async {
    final remote = _remote;
    if (remote == null) {
      return AiCoachService.buildLocalRetrospective(
        input,
        fallbackNotice:
            'Mode offline/tamu: menampilkan ringkasan lokal dari data 7 hari.',
      );
    }

    try {
      return await remote.generateWeeklyRetrospective(input: input);
    } on AiAssistantException catch (err) {
      final notice = switch (err.reason) {
        AiFailureReason.rateLimited =>
          'Batas AI per jam tercapai, menampilkan ringkasan lokal.',
        AiFailureReason.unauthenticated =>
          'Masuk ke akun untuk AI Coach, menampilkan ringkasan lokal.',
        AiFailureReason.unavailable =>
          'AI Coach sedang tidak tersedia/offline, menampilkan ringkasan lokal.',
        AiFailureReason.invalidResponse =>
          'Respons AI tidak valid, menampilkan ringkasan lokal.',
      };
      return AiCoachService.buildLocalRetrospective(
        input,
        fallbackNotice: notice,
      );
    } catch (_) {
      return AiCoachService.buildLocalRetrospective(
        input,
        fallbackNotice: 'AI Coach sedang offline, menampilkan ringkasan lokal.',
      );
    }
  }

  @override
  Future<MicroMissionPlan?> generatePlan(Activity activity) async {
    final remote = _remote;
    if (remote == null) {
      return null;
    }
    try {
      return await remote.generateMicroMission(activity: activity);
    } catch (_) {
      return null;
    }
  }
}

final aiAssistantCoordinatorProvider = Provider<AiAssistantCoordinator>((ref) {
  return AiAssistantCoordinator(ref.watch(aiAssistantRepositoryProvider));
});

final weeklyRetrospectiveInputProvider =
    Provider<WeeklyRetrospectiveInput>((ref) {
  final activities = ref.watch(activityNotifierProvider).value ?? const [];
  final sessions = ref.watch(trackingSessionsProvider).value ?? const [];
  return AiCoachService.buildInput(
    activities: activities,
    trackingSessions: sessions,
  );
});

final localWeeklyRetrospectiveProvider = Provider<WeeklyRetrospective>((ref) {
  final input = ref.watch(weeklyRetrospectiveInputProvider);
  return AiCoachService.buildLocalRetrospective(input);
});

class AiRetrospectiveState {
  final WeeklyRetrospective? aiResult;
  final bool isLoading;

  const AiRetrospectiveState({
    this.aiResult,
    this.isLoading = false,
  });
}

final aiRetrospectiveControllerProvider =
    NotifierProvider<AiRetrospectiveController, AiRetrospectiveState>(
  AiRetrospectiveController.new,
);

class AiRetrospectiveController extends Notifier<AiRetrospectiveState> {
  @override
  AiRetrospectiveState build() => const AiRetrospectiveState();

  Future<void> requestRetrospective() async {
    if (state.isLoading) {
      return;
    }
    state = AiRetrospectiveState(aiResult: state.aiResult, isLoading: true);
    final input = ref.read(weeklyRetrospectiveInputProvider);
    final result = await ref
        .read(aiAssistantCoordinatorProvider)
        .generateWeeklyRetrospective(input: input);
    if (!ref.mounted) {
      return;
    }
    state = AiRetrospectiveState(aiResult: result, isLoading: false);
  }
}
