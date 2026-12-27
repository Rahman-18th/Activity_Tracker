import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/repositories/ai_assistant_repository.dart';
import 'package:activity_tracker/domain/repositories/speech_input_service.dart';
import 'package:activity_tracker/domain/services/ai_coach_service.dart';
import 'package:activity_tracker/domain/services/micro_mission_service.dart';
import 'package:activity_tracker/domain/services/voice_activity_parser.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/ai/providers/ai_assistant_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSpeechInputService implements SpeechInputService {
  final String simulatedTranscript;

  _FakeSpeechInputService(this.simulatedTranscript);

  @override
  Future<bool> initialize() async => true;

  @override
  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(String message)? onError,
  }) async {
    onResult(simulatedTranscript, true);
  }

  @override
  Future<void> stopListening() async {}

  @override
  Future<void> cancel() async {}
}

class _FakeAiAssistantRepository implements AiAssistantRepository {
  @override
  Future<ParsedActivityDraft> parseActivity({
    required String transcript,
    required DateTime now,
  }) async {
    return ParsedActivityDraft(
      name: 'Belajar Dart',
      durationMinutes: 40,
      energyLevel: EnergyLevel.high,
      originalTranscript: transcript,
      source: VoiceParseSource.ai,
    );
  }

  @override
  Future<WeeklyRetrospective> generateWeeklyRetrospective({
    required WeeklyRetrospectiveInput input,
  }) async {
    return const WeeklyRetrospective(
      headline: 'Konsistensi minggu ini sangat baik.',
      highlights: ['1 sesi fokus utama selesai.'],
      suggestion: 'Ulangi jadwal yang sama besok pagi.',
      source: RetrospectiveSource.ai,
    );
  }

  @override
  Future<MicroMissionPlan> generateMicroMission({
    required Activity activity,
  }) async {
    return MicroMissionService.buildLocalPlan(activity);
  }
}

void main() {
  late AppDatabase testDb;

  setUp(() async {
    testDb = AppDatabase(NativeDatabase.memory());
    await testDb.settingsDao.setSetting(guestModeSettingKey, 'true');
  });

  tearDown(() async {
    await testDb.close();
  });

  Future<void> flushDriftDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets(
      'input suara menampilkan preview parser lokal sebelum disimpan ke daftar',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          speechInputServiceProvider.overrideWithValue(
            _FakeSpeechInputService('Belajar Dart 40 menit besok malam'),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('empty_add_activity_button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('voice_input_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('voice_input_sheet')), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice_record_button')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('voice_parse_button')));
    await tester.tap(find.byKey(const Key('voice_parse_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('voice_preview_card')), findsOneWidget);
    expect(find.text('Parser lokal'), findsOneWidget);
    expect(find.byKey(const Key('voice_fallback_notice')), findsOneWidget);
    expect(find.text('Belajar Dart'), findsOneWidget);
    expect(find.text('40'), findsOneWidget);

    // Belum tersimpan sebelum dikonfirmasi user.
    expect(await testDb.activityDao.getAllActivities(), isEmpty);

    await tester.ensureVisible(find.byKey(const Key('voice_confirm_save_button')));
    await tester.tap(find.byKey(const Key('voice_confirm_save_button')));
    await tester.pumpAndSettle();

    final saved = await testDb.activityDao.getAllActivities();
    expect(saved.length, 1);
    expect(saved.first.name, 'Belajar Dart');
    expect(saved.first.durationMinutes, 40);

    await flushDriftDispose(tester);
  });

  testWidgets('kartu Retrospektif Mingguan menampilkan ringkasan lokal dan AI',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final now = DateTime.now();
    await repo.addActivity(
      Activity(
        id: 'coach-1',
        name: 'Fokus Desain',
        durationMinutes: 45,
        actualDurationMinutes: 45,
        status: ActivityStatus.done,
        createdAt: now,
        updatedAt: now.toUtc(),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          aiAssistantRepositoryProvider.overrideWithValue(
            _FakeAiAssistantRepository(),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('analytics_button')));
    await tester.pumpAndSettle();

    final buttonFinder = find.byKey(const Key('generate_ai_retrospective_button'));
    await tester.scrollUntilVisible(
      buttonFinder,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(buttonFinder),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('weekly_retrospective_card')), findsOneWidget);
    expect(find.text('Ringkasan lokal'), findsOneWidget);

    await tester.tap(buttonFinder);
    await tester.pumpAndSettle();

    expect(find.text('AI Coach'), findsOneWidget);
    expect(find.text('Konsistensi minggu ini sangat baik.'), findsOneWidget);

    await flushDriftDispose(tester);
  });
}
