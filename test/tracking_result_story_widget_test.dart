import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/repositories/drift_tracking_repository.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:activity_tracker/presentation/features/tracking/pages/tracking_page.dart';
import 'package:activity_tracker/presentation/features/tracking/pages/tracking_share_page.dart';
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

  testWidgets(
      'mengetuk riwayat membuka Hasil Aktivitas dan layar Bagikan ke Story',
      (tester) async {
    final repo = DriftTrackingRepository(testDb);
    final t0 = DateTime.utc(2026, 12, 27, 6, 30);
    await repo.saveSession(
      TrackingSession(
        id: 'run-3k',
        title: 'Lari Pagi 3K',
        status: TrackingStatus.completed,
        startedAt: t0,
        endedAt: t0.add(const Duration(seconds: 1455)),
        elapsedSeconds: 1455,
        distanceMeters: 3120,
        steps: 4210,
        elevationGainMeters: 18,
        updatedAt: t0.add(const Duration(seconds: 1455)),
      ),
    );
    await repo.addRoutePoint(
      'run-3k',
      RoutePoint(
        latitude: -6.2000,
        longitude: 106.8000,
        altitudeMeters: 20,
        timestamp: t0,
      ),
    );
    await repo.addRoutePoint(
      'run-3k',
      RoutePoint(
        latitude: -6.2050,
        longitude: 106.8030,
        altitudeMeters: 38,
        timestamp: t0.add(const Duration(minutes: 10)),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          trackingMapBuilderProvider.overrideWithValue(
            (context, points, controller) => Container(
              key: const Key('detail_fake_map'),
              alignment: Alignment.center,
              child: Text('Peta ${points.length} titik'),
            ),
          ),
          shareStoryImageProvider.overrideWithValue((_, _) async {}),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tracking_button')));
    await tester.pumpAndSettle();

    final sessionTile = find.byKey(const Key('tracking_session_run-3k'));
    await tester.scrollUntilVisible(sessionTile, 200);
    await Scrollable.ensureVisible(
      tester.element(sessionTile),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(sessionTile);
    await tester.pumpAndSettle();

    expect(find.text('Hasil Aktivitas'), findsOneWidget);
    expect(find.byKey(const Key('detail_session_title')), findsOneWidget);
    expect(find.text('3.12 km'), findsOneWidget);
    expect(find.text('24:15'), findsOneWidget);
    expect(find.text('4210'), findsOneWidget);
    expect(find.text('+18 m'), findsOneWidget);

    final shareBtn = find.byKey(const Key('open_story_share_button'));
    await tester.scrollUntilVisible(shareBtn, 200);
    await Scrollable.ensureVisible(tester.element(shareBtn), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(shareBtn);
    await tester.pumpAndSettle();

    expect(find.text('Bagikan Aktivitas'), findsOneWidget);
    expect(find.text('TRANSPARAN'), findsOneWidget);
    expect(find.text('3.12 km'), findsOneWidget);
    expect(find.text('+18 m'), findsOneWidget);
    expect(find.text('24m 15s'), findsOneWidget);
    expect(find.text('ACTIVITY TRACKER'), findsOneWidget);

    // Ganti warna aksen dan geser ke template Gelap.
    await tester.tap(find.byKey(const Key('story_accent_1')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(find.text('Kartu Story gelap siap unggah'), findsOneWidget);

    await flushDriftDispose(tester);
  });
}
