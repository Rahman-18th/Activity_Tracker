import 'dart:async';

import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/domain/entities/tracking_session.dart';
import 'package:activity_tracker/domain/repositories/location_service.dart';
import 'package:activity_tracker/domain/repositories/step_counter_service.dart';
import 'package:activity_tracker/main.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/auth/providers/auth_notifier.dart';
import 'package:activity_tracker/presentation/features/tracking/pages/tracking_page.dart';
import 'package:activity_tracker/presentation/features/tracking/providers/tracking_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocationService implements LocationService {
  final StreamController<RoutePoint> controller =
      StreamController<RoutePoint>.broadcast();
  LocationAccessStatus permissionStatus = LocationAccessStatus.granted;
  RoutePoint? initialPoint;

  @override
  Future<LocationAccessStatus> ensurePermission() async => permissionStatus;

  @override
  Future<RoutePoint?> getCurrentPoint() async => initialPoint;

  @override
  Stream<RoutePoint> watchPosition({int distanceFilterMeters = 5}) =>
      controller.stream;

  Future<void> dispose() => controller.close();
}

class _FakeStepCounterService implements StepCounterService {
  final StreamController<int> controller = StreamController<int>.broadcast();

  @override
  Stream<int> watchTotalSteps() => controller.stream;

  Future<void> dispose() => controller.close();
}

void main() {
  late AppDatabase testDb;
  late _FakeLocationService fakeLocation;
  late _FakeStepCounterService fakeSteps;

  setUp(() async {
    testDb = AppDatabase(NativeDatabase.memory());
    await testDb.settingsDao.setSetting(guestModeSettingKey, 'true');
    fakeLocation = _FakeLocationService();
    fakeSteps = _FakeStepCounterService();
  });

  tearDown(() async {
    await fakeLocation.dispose();
    await fakeSteps.dispose();
    await testDb.close();
  });

  Future<void> flushDriftDispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 1));
  }

  Future<void> pumpToTracking(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          locationServiceProvider.overrideWithValue(fakeLocation),
          stepCounterServiceProvider.overrideWithValue(fakeSteps),
          activityRecognitionRequesterProvider.overrideWithValue(() async {}),
          trackingMapBuilderProvider.overrideWithValue(
            (context, points, controller) => Container(
              key: const Key('fake_map'),
              alignment: Alignment.center,
              child: Text('Titik: ${points.length}'),
            ),
          ),
        ],
        child: const MyApp(),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tracking_button')));
    await tester.pumpAndSettle();
  }

  testWidgets('tracking merekam rute, langkah, jeda, lanjutkan, dan simpan sesi',
      (tester) async {
    final t0 = DateTime.utc(2026, 12, 26, 7, 0);
    fakeLocation.initialPoint = RoutePoint(
      latitude: -6.2000,
      longitude: 106.8000,
      accuracyMeters: 5,
      timestamp: t0,
    );

    await pumpToTracking(tester);

    expect(find.text('Tracking Rute'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('tracking_empty_history')),
      200,
    );
    expect(find.byKey(const Key('tracking_empty_history')), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('tracking_start_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracking_start_button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('tracking_title_field')),
      'Jalan Pagi',
    );
    await tester.tap(find.byKey(const Key('confirm_start_tracking_button')));
    await tester.pumpAndSettle();

    expect(find.text('Titik: 1'), findsOneWidget);

    fakeLocation.controller.add(
      RoutePoint(
        latitude: -6.2010,
        longitude: 106.8000,
        accuracyMeters: 5,
        timestamp: t0.add(const Duration(seconds: 15)),
      ),
    );
    fakeSteps.controller.add(500);
    fakeSteps.controller.add(640);
    await tester.pumpAndSettle();

    expect(find.text('Titik: 2'), findsOneWidget);
    expect(find.text('111 m'), findsOneWidget);
    expect(find.text('140'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('tracking_pause_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracking_pause_button')));
    await tester.pumpAndSettle();
    expect(find.text('Dijeda'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tracking_resume_button')));
    await tester.pumpAndSettle();
    expect(find.text('Aktif'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tracking_finish_button')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Jalan Pagi'),
      200,
    );
    expect(find.text('Jalan Pagi'), findsOneWidget);

    await flushDriftDispose(tester);
  });

  testWidgets('tracking menampilkan pesan jelas jika izin lokasi ditolak',
      (tester) async {
    fakeLocation.permissionStatus = LocationAccessStatus.denied;
    await pumpToTracking(tester);

    await tester.ensureVisible(find.byKey(const Key('tracking_start_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tracking_start_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_start_tracking_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tracking_error_banner')), findsOneWidget);
    expect(
      find.textContaining('Izin lokasi ditolak'),
      findsOneWidget,
    );

    await flushDriftDispose(tester);
  });
}
