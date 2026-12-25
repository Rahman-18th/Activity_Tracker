import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase testDb;

  setUp(() async {
    testDb = AppDatabase(NativeDatabase.memory());
    await testDb.settingsDao.setSetting(guestModeSettingKey, 'true');
  });

  tearDown(() async {
    await testDb.close();
  });

  testWidgets('halaman Analitik & Streak menampilkan KPI, heatmap, dan lencana',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final now = DateTime.now();
    await repo.addActivity(
      Activity(
        id: 'an-1',
        name: 'Fokus Pagi',
        durationMinutes: 60,
        actualDurationMinutes: 60,
        status: ActivityStatus.done,
        createdAt: now,
        updatedAt: now.toUtc(),
      ),
    );
    await repo.addActivity(
      Activity(
        id: 'an-2',
        name: 'Rencana Sore',
        durationMinutes: 30,
        status: ActivityStatus.planned,
        createdAt: now,
        updatedAt: now.toUtc(),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('analytics_button')));
    await tester.pumpAndSettle();

    expect(find.text('Analitik & Streak'), findsOneWidget);
    expect(find.byKey(const Key('kpi_focus_hours')), findsOneWidget);
    expect(find.byKey(const Key('kpi_completion_rate')), findsOneWidget);
    expect(find.byKey(const Key('kpi_streak')), findsOneWidget);
    expect(find.byKey(const Key('kpi_points')), findsOneWidget);
    expect(find.text('1.0 jam'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('1 hari'), findsOneWidget);
    expect(find.text('22 pts'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('badge_first_step')),
      200,
    );
    expect(find.text('Langkah Pertama'), findsOneWidget);
    expect(find.text('Diraih'), findsOneWidget);
  });
}
