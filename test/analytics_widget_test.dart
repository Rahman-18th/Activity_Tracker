import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_activity_repository.dart';
import 'package:activity_tracker/data/repositories/drift_tracking_repository.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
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

  Future<void> flushDriftDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpAnalytics(WidgetTester tester) async {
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
  }

  testWidgets(
      'halaman Analitik & Streak menampilkan chart 1D/3D/7D/Lifetime, metrik tracking, dan lencana',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final trackingRepo = DriftTrackingRepository(testDb);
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
    await repo.addActivity(
      Activity(
        id: 'an-old',
        name: 'Fokus Bulan Lalu',
        durationMinutes: 45,
        actualDurationMinutes: 45,
        status: ActivityStatus.done,
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now.subtract(const Duration(days: 40)).toUtc(),
      ),
    );
    await trackingRepo.saveSession(
      TrackingSession(
        id: 'trk-an-1',
        title: 'Lari Sore',
        status: TrackingStatus.completed,
        startedAt: now.toUtc(),
        endedAt: now.toUtc(),
        elapsedSeconds: 1800,
        distanceMeters: 3500,
        steps: 4200,
        elevationGainMeters: 32,
        updatedAt: now.toUtc(),
      ),
    );

    await pumpAnalytics(tester);

    expect(find.text('Analitik & Streak'), findsOneWidget);
    expect(find.byKey(const Key('analytics_chart_sheet')), findsOneWidget);
    expect(find.text('Menit fokus per hari, 7 hari terakhir'), findsOneWidget);
    expect(find.text('60 mnt'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range_oneDay')));
    await tester.pumpAndSettle();
    expect(find.text('Menit fokus per jam, 24 jam terakhir'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range_threeDays')));
    await tester.pumpAndSettle();
    expect(find.text('Menit fokus per 6 jam, 3 hari terakhir'), findsOneWidget);

    await tester.tap(find.byKey(const Key('range_lifetime')));
    await tester.pumpAndSettle();
    expect(
      find.text('Menit fokus per bulan, sepanjang waktu'),
      findsOneWidget,
    );
    expect(find.text('105 mnt'), findsOneWidget);

    await tester.tap(find.byKey(const Key('metric_completedCount')));
    await tester.pumpAndSettle();
    expect(find.text('2 aktivitas'), findsOneWidget);

    await tester.tap(find.byKey(const Key('metric_distanceKm')));
    await tester.pumpAndSettle();
    expect(find.text('3.50 km'), findsOneWidget);

    await tester.tap(find.byKey(const Key('metric_steps')));
    await tester.pumpAndSettle();
    expect(find.text('4200 langkah'), findsOneWidget);

    await tester.tap(find.byKey(const Key('metric_elevationGain')));
    await tester.pumpAndSettle();
    expect(find.text('+32 m'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('badge_first_step')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Langkah Pertama'), findsOneWidget);
    expect(find.text('Diraih'), findsOneWidget);

    await flushDriftDispose(tester);
  });

  testWidgets(
      'halaman Analitik menampilkan empty state grafik saat belum ada selesai',
      (tester) async {
    await pumpAnalytics(tester);

    expect(find.byKey(const Key('chart_empty_state')), findsOneWidget);
    expect(
      find.text('Belum ada aktivitas selesai pada rentang 7D.'),
      findsOneWidget,
    );

    await flushDriftDispose(tester);
  });
}
