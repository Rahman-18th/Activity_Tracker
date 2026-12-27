import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/domain/repositories/ai_assistant_repository.dart';
import 'package:activity_tracker/domain/services/ai_coach_service.dart';
import 'package:activity_tracker/domain/services/micro_mission_service.dart';
import 'package:activity_tracker/domain/services/voice_activity_parser.dart';
import 'package:activity_tracker/presentation/features/ai/providers/ai_assistant_notifier.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAiRepository implements AiAssistantRepository {
  final AiAssistantException? error;
  final ParsedActivityDraft? parseResult;
  final WeeklyRetrospective? retrospectiveResult;

  _FakeAiRepository({
    this.error,
    this.parseResult,
    this.retrospectiveResult,
  });

  @override
  Future<ParsedActivityDraft> parseActivity({
    required String transcript,
    required DateTime now,
  }) async {
    if (error != null) throw error!;
    return parseResult!;
  }

  @override
  Future<WeeklyRetrospective> generateWeeklyRetrospective({
    required WeeklyRetrospectiveInput input,
  }) async {
    if (error != null) throw error!;
    return retrospectiveResult!;
  }

  @override
  Future<MicroMissionPlan> generateMicroMission({
    required Activity activity,
  }) async {
    if (error != null) throw error!;
    return MicroMissionService.buildLocalPlan(activity);
  }
}

void main() {
  group('VoiceActivityParser', () {
    test('mem-parse nama, durasi, energi tinggi, dan jadwal nanti malam', () {
      final now = DateTime(2026, 12, 27, 10, 0);
      final draft = VoiceActivityParser.parseLocal(
        'Belajar Flutter 45 menit nanti malam',
        now: now,
      );

      expect(draft.name, 'Belajar Flutter');
      expect(draft.durationMinutes, 45);
      expect(draft.energyLevel, EnergyLevel.high);
      expect(draft.scheduledAt, DateTime(2026, 12, 27, 20, 0));
      expect(draft.hourlyReminder, isFalse);
      expect(draft.source, VoiceParseSource.localFallback);
    });

    test('mem-parse setengah jam, besok pagi, energi rendah, dan tiap jam', () {
      final now = DateTime(2026, 12, 27, 10, 0);
      final draft = VoiceActivityParser.parseLocal(
        'Rapikan meja setengah jam besok pagi tiap jam',
        now: now,
      );

      expect(draft.name, 'Rapikan meja');
      expect(draft.durationMinutes, 30);
      expect(draft.energyLevel, EnergyLevel.low);
      expect(draft.scheduledAt, DateTime(2026, 12, 28, 8, 0));
      expect(draft.hourlyReminder, isTrue);
    });

    test('mem-parse kombinasi jam + menit dan waktu eksplisit', () {
      final now = DateTime(2026, 12, 27, 9, 0);
      final draft = VoiceActivityParser.parseLocal(
        'Meeting tim jam 14:30 selama 1 jam 30 menit',
        now: now,
      );

      expect(draft.name, 'Meeting tim');
      expect(draft.durationMinutes, 90);
      expect(draft.scheduledAt, DateTime(2026, 12, 27, 14, 30));
    });

    test('default 25 menit bila durasi kosong dan menolak transkrip kosong', () {
      final draft = VoiceActivityParser.parseLocal('Baca artikel desain');
      expect(draft.durationMinutes, 25);
      expect(draft.scheduledAt, isNull);
      expect(() => VoiceActivityParser.parseLocal('   '), throwsArgumentError);
    });
  });

  group('AiCoachService', () {
    test('menampilkan ringkasan kosong jujur jika belum ada aktivitas 7 hari',
        () {
      final input = AiCoachService.buildInput(
        activities: const [],
        trackingSessions: const [],
        now: DateTime(2026, 12, 27, 12, 0),
      );
      final result = AiCoachService.buildLocalRetrospective(input);

      expect(result.source, RetrospectiveSource.localFallback);
      expect(result.headline, contains('Belum ada aktivitas selesai'));
      expect(result.highlights, isNotEmpty);
    });

    test('menghitung fakta 7 hari dan menyarankan shrinker saat banyak tunda',
        () {
      final now = DateTime(2026, 12, 27, 12, 0);
      final activities = [
        Activity(
          id: 'a-1',
          name: 'Sprint API',
          durationMinutes: 60,
          actualDurationMinutes: 60,
          status: ActivityStatus.done,
          deferCount: 2,
          createdAt: now,
          updatedAt: now.toUtc(),
        ),
        Activity(
          id: 'a-2',
          name: 'Laporan',
          durationMinutes: 30,
          status: ActivityStatus.planned,
          deferCount: 2,
          createdAt: now,
          updatedAt: now.toUtc(),
        ),
      ];
      final sessions = [
        TrackingSession(
          id: 't-1',
          title: 'Lari',
          status: TrackingStatus.completed,
          startedAt: now.toUtc(),
          endedAt: now.toUtc(),
          elapsedSeconds: 1800,
          distanceMeters: 3000,
          steps: 4000,
          elevationGainMeters: 25,
          updatedAt: now.toUtc(),
        ),
      ];

      final input = AiCoachService.buildInput(
        activities: activities,
        trackingSessions: sessions,
        now: now,
      );
      final result = AiCoachService.buildLocalRetrospective(input);

      expect(input.completedCount, 1);
      expect(input.focusMinutes, 60);
      expect(input.totalDeferredCount, 4);
      expect(result.suggestion, contains('Mulai 2 Menit'));
    });
  });

  group('AiAssistantCoordinator fallback', () {
    test('fallback lokal saat rate-limit (429) atau offline', () async {
      final rateLimited = AiAssistantCoordinator(
        _FakeAiRepository(
          error: const AiAssistantException(
            AiFailureReason.rateLimited,
            'limit',
          ),
        ),
      );

      final parsed = await rateLimited.parseActivity(
        transcript: 'Belajar Dart 35 menit',
        now: DateTime(2026, 12, 27, 10, 0),
      );
      expect(parsed.source, VoiceParseSource.localFallback);
      expect(parsed.durationMinutes, 35);
      expect(parsed.fallbackNotice, contains('Batas AI per jam'));

      final retro = await rateLimited.generateWeeklyRetrospective(
        input: const WeeklyRetrospectiveInput(
          completedCount: 2,
          totalCount: 3,
          focusMinutes: 90,
          completionRatePercent: 67,
          currentStreakDays: 2,
          totalDeferredCount: 0,
        ),
      );
      expect(retro.source, RetrospectiveSource.localFallback);
      expect(retro.fallbackNotice, contains('Batas AI per jam'));
    });

    test('mengembalikan hasil AI ketika Edge Function berhasil', () async {
      final coordinator = AiAssistantCoordinator(
        _FakeAiRepository(
          parseResult: const ParsedActivityDraft(
            name: 'Review Arsitektur',
            durationMinutes: 50,
            energyLevel: EnergyLevel.high,
            originalTranscript: 'Review arsitektur',
            source: VoiceParseSource.ai,
          ),
          retrospectiveResult: const WeeklyRetrospective(
            headline: 'Minggu produktif dengan 2 sesi utama.',
            highlights: ['Fokus meningkat.'],
            suggestion: 'Pertahankan blok pagi.',
            source: RetrospectiveSource.ai,
          ),
        ),
      );

      final parsed = await coordinator.parseActivity(
        transcript: 'Review arsitektur',
      );
      expect(parsed.source, VoiceParseSource.ai);
      expect(parsed.name, 'Review Arsitektur');
      expect(parsed.fallbackNotice, isNull);

      final retro = await coordinator.generateWeeklyRetrospective(
        input: const WeeklyRetrospectiveInput(
          completedCount: 2,
          totalCount: 2,
          focusMinutes: 100,
          completionRatePercent: 100,
          currentStreakDays: 3,
          totalDeferredCount: 0,
        ),
      );
      expect(retro.source, RetrospectiveSource.ai);
      expect(retro.headline, 'Minggu produktif dengan 2 sesi utama.');
    });
  });
}
