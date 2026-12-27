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

  Future<void> flushDriftDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
      'aktivitas tertunda menampilkan badge, membuka sheet 2 menit, dan masuk ke timer mikro',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final now = DateTime.now();
    await repo.addActivity(
      Activity(
        id: 'shrink-1',
        name: 'Tulis laporan sprint',
        durationMinutes: 60,
        deferCount: 2,
        createdAt: now,
        updatedAt: now.toUtc(),
      ),
    );

    await pumpApp(tester);

    expect(find.byKey(const Key('defer_badge_shrink-1')), findsOneWidget);
    expect(find.text('Ditunda 2x'), findsOneWidget);
    expect(find.byKey(const Key('shrink_chip_shrink-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('shrink_chip_shrink-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('micro_mission_sheet')), findsOneWidget);
    expect(find.text('Template lokal'), findsOneWidget);
    expect(find.byKey(const Key('micro_step_0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('micro_step_1')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('start_micro_mission_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('timer_micro_chip')), findsOneWidget);
    expect(find.byKey(const Key('timer_micro_step_label')), findsOneWidget);
    expect(find.text('Tulis 3 poin kasar'), findsOneWidget);
    expect(find.text('Target misi: 2 menit (sesi penuh 60 mnt)'), findsOneWidget);

    // Beralih ke sesi penuh tanpa menghentikan timer.
    await tester.tap(find.byKey(const Key('micro_continue_full_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('timer_micro_chip')), findsNothing);
    expect(find.text('Target: 60 menit'), findsOneWidget);
    expect(find.byKey(const Key('timer_pause_button')), findsOneWidget);

    await flushDriftDispose(tester);
  });

  testWidgets('menu Tunda menambah deferCount dan memicu saran 2 menit',
      (tester) async {
    final repo = DriftActivityRepository(testDb);
    final now = DateTime.now();
    await repo.addActivity(
      Activity(
        id: 'defer-ui-1',
        name: 'Rapikan dokumen',
        durationMinutes: 40,
        deferCount: 1,
        createdAt: now,
        updatedAt: now.toUtc(),
      ),
    );

    await pumpApp(tester);

    expect(find.text('Ditunda 1x'), findsOneWidget);
    expect(find.byKey(const Key('shrink_chip_defer-ui-1')), findsNothing);

    await tester.tap(find.byKey(const Key('menu_defer-ui-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tunda (+1 jam)'));
    await tester.pumpAndSettle();

    expect(find.text('Ditunda 2x'), findsOneWidget);
    expect(find.byKey(const Key('shrink_chip_defer-ui-1')), findsOneWidget);
    expect(
      find.text('Ditunda 1 jam (total ditunda 2x)'),
      findsOneWidget,
    );

    await flushDriftDispose(tester);
  });
}
