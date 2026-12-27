import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/geolocator_location_service.dart';
import '../../../../data/datasources/local/pedometer_step_counter_service.dart';
import '../../../../data/repositories/drift_tracking_repository.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/tracking_session.dart';
import '../../../../domain/repositories/location_service.dart';
import '../../../../domain/repositories/step_counter_service.dart';
import '../../../../domain/repositories/tracking_repository.dart';
import '../../../../domain/services/elevation_service.dart';
import '../../../../domain/services/tracking_metrics_service.dart';
import '../../activity/providers/activity_notifier.dart';

final trackingRepositoryProvider = Provider<TrackingRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftTrackingRepository(db);
});

final locationServiceProvider = Provider<LocationService>((ref) {
  return GeolocatorLocationService();
});

final stepCounterServiceProvider = Provider<StepCounterService>((ref) {
  return PedometerStepCounterService();
});

final activityRecognitionRequesterProvider =
    Provider<Future<void> Function()>((ref) {
  return () async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    try {
      await const MethodChannel('com.rahman18th.activity_tracker/permissions')
          .invokeMethod<bool>('requestActivityRecognition');
    } catch (_) {
      // Tetap lanjutkan GPS tracking bila izin langkah gagal/ditolak.
    }
  };
});

final trackingSessionsProvider = StreamProvider<List<TrackingSession>>((ref) {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.watchSessions();
});

final trackingSessionDetailProvider =
    FutureProvider.family<TrackingSession?, String>((ref, id) {
  final repo = ref.watch(trackingRepositoryProvider);
  return repo.getSessionWithPoints(id);
});

class ActiveTrackingState {
  final TrackingSession? session;
  final DateTime? segmentStartedAt;
  final int accumulatedSeconds;
  final bool isBusy;
  final String? errorMessage;

  const ActiveTrackingState({
    this.session,
    this.segmentStartedAt,
    this.accumulatedSeconds = 0,
    this.isBusy = false,
    this.errorMessage,
  });

  bool get isActive => session?.status == TrackingStatus.active;
  bool get isPaused => session?.status == TrackingStatus.paused;
  bool get hasLiveSession => isActive || isPaused;

  int currentElapsedSeconds({DateTime? now}) {
    final current = now ?? DateTime.now().toUtc();
    if (isActive && segmentStartedAt != null) {
      final delta = current.difference(segmentStartedAt!).inSeconds;
      return accumulatedSeconds + (delta > 0 ? delta : 0);
    }
    return accumulatedSeconds;
  }

  ActiveTrackingState copyWith({
    TrackingSession? session,
    bool clearSession = false,
    DateTime? segmentStartedAt,
    bool clearSegmentStartedAt = false,
    int? accumulatedSeconds,
    bool? isBusy,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ActiveTrackingState(
      session: clearSession ? null : (session ?? this.session),
      segmentStartedAt: clearSegmentStartedAt
          ? null
          : (segmentStartedAt ?? this.segmentStartedAt),
      accumulatedSeconds: accumulatedSeconds ?? this.accumulatedSeconds,
      isBusy: isBusy ?? this.isBusy,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final activeTrackingControllerProvider =
    NotifierProvider<ActiveTrackingController, ActiveTrackingState>(
  ActiveTrackingController.new,
);

class ActiveTrackingController extends Notifier<ActiveTrackingState> {
  StreamSubscription<RoutePoint>? _locationSub;
  StreamSubscription<int>? _stepSub;
  final StepBaselineTracker _stepTracker = StepBaselineTracker();
  final ElevationGainTracker _elevationTracker = ElevationGainTracker();

  @override
  ActiveTrackingState build() {
    ref.onDispose(_cancelStreams);
    return const ActiveTrackingState();
  }

  void _cancelStreams() {
    _locationSub?.cancel();
    _locationSub = null;
    _stepSub?.cancel();
    _stepSub = null;
  }

  String _permissionErrorMessage(LocationAccessStatus status) {
    switch (status) {
      case LocationAccessStatus.serviceDisabled:
        return 'GPS perangkat sedang mati. Aktifkan layanan lokasi untuk merekam rute.';
      case LocationAccessStatus.denied:
        return 'Izin lokasi ditolak. Izinkan akses lokasi agar peta dan rute bisa direkam.';
      case LocationAccessStatus.deniedForever:
        return 'Izin lokasi ditolak permanen. Aktifkan lewat Pengaturan aplikasi.';
      case LocationAccessStatus.granted:
        return '';
    }
  }

  Future<void> _attachStreams() async {
    _cancelStreams();
    final locationService = ref.read(locationServiceProvider);
    final stepService = ref.read(stepCounterServiceProvider);

    _locationSub = locationService
        .watchPosition(distanceFilterMeters: 3)
        .listen(
          _onLocationPoint,
          onError: (_) {
            if (!ref.mounted) return;
            state = state.copyWith(
              errorMessage: 'Sinyal GPS terputus sementara.',
            );
          },
        );

    _stepSub = stepService.watchTotalSteps().listen(
      _onStepReading,
      onError: (_) {
        // Sensor langkah opsional (beberapa perangkat/emulator tidak memilikinya).
      },
    );
  }

  Future<void> _onLocationPoint(RoutePoint candidate) async {
    final currentSession = state.session;
    if (currentSession == null || !state.isActive) {
      return;
    }

    final previous =
        currentSession.points.isEmpty ? null : currentSession.points.last;
    if (!TrackingMetricsService.shouldAcceptPoint(
      previous: previous,
      candidate: candidate,
    )) {
      return;
    }

    final addedDistance = previous == null
        ? 0.0
        : TrackingMetricsService.haversineDistanceMeters(
            lat1: previous.latitude,
            lon1: previous.longitude,
            lat2: candidate.latitude,
            lon2: candidate.longitude,
          );

    var elevationGain = currentSession.elevationGainMeters;
    final alt = candidate.altitudeMeters;
    if (alt != null) {
      elevationGain = _elevationTracker.addAltitude(alt);
    }

    final updatedPoints = [...currentSession.points, candidate];
    final nowUtc = DateTime.now().toUtc();
    final updatedSession = currentSession.copyWith(
      points: updatedPoints,
      distanceMeters: currentSession.distanceMeters + addedDistance,
      elapsedSeconds: state.currentElapsedSeconds(now: nowUtc),
      elevationGainMeters: elevationGain,
      currentElevationMeters:
          _elevationTracker.smoothedElevationMeters ?? alt,
      updatedAt: nowUtc,
    );

    state = state.copyWith(session: updatedSession, clearError: true);
    final repo = ref.read(trackingRepositoryProvider);
    await repo.addRoutePoint(updatedSession.id, candidate);
    await repo.saveSession(updatedSession);
  }

  Future<void> _onStepReading(int totalSteps) async {
    final currentSession = state.session;
    if (currentSession == null || !state.isActive) {
      return;
    }

    final sessionSteps = _stepTracker.addReading(totalSteps);
    if (sessionSteps == currentSession.steps) {
      return;
    }

    final updated = currentSession.copyWith(
      steps: sessionSteps,
      updatedAt: DateTime.now().toUtc(),
    );
    state = state.copyWith(session: updated);
    await ref.read(trackingRepositoryProvider).saveSession(updated);
  }

  Future<bool> startSession({String title = 'Sesi Tracking'}) async {
    state = state.copyWith(isBusy: true, clearError: true);
    final locationService = ref.read(locationServiceProvider);
    final status = await locationService.ensurePermission();
    if (status != LocationAccessStatus.granted) {
      state = state.copyWith(
        isBusy: false,
        errorMessage: _permissionErrorMessage(status),
      );
      return false;
    }
    await ref.read(activityRecognitionRequesterProvider)();

    final nowUtc = DateTime.now().toUtc();
    final trimmedTitle = title.trim();
    final sessionId = 'trk_${nowUtc.microsecondsSinceEpoch}';
    final initialPoint = await locationService.getCurrentPoint();

    final session = TrackingSession(
      id: sessionId,
      title: trimmedTitle.isEmpty ? 'Sesi Tracking' : trimmedTitle,
      status: TrackingStatus.active,
      startedAt: nowUtc,
      elapsedSeconds: 0,
      distanceMeters: 0.0,
      steps: 0,
      currentElevationMeters: initialPoint?.altitudeMeters,
      points: initialPoint == null ? const [] : [initialPoint],
      syncStatus: SyncStatus.pendingCreate,
      updatedAt: nowUtc,
    );

    _stepTracker.reset();
    _elevationTracker.reset();
    if (initialPoint?.altitudeMeters != null) {
      _elevationTracker.addAltitude(initialPoint!.altitudeMeters!);
    }
    final repo = ref.read(trackingRepositoryProvider);
    await repo.saveSession(session);
    if (initialPoint != null) {
      await repo.addRoutePoint(sessionId, initialPoint);
    }

    state = ActiveTrackingState(
      session: session,
      segmentStartedAt: nowUtc,
      accumulatedSeconds: 0,
      isBusy: false,
    );
    await _attachStreams();
    return true;
  }

  Future<void> pauseSession() async {
    final currentSession = state.session;
    if (currentSession == null || !state.isActive) {
      return;
    }
    _cancelStreams();
    final nowUtc = DateTime.now().toUtc();
    final totalElapsed = state.currentElapsedSeconds(now: nowUtc);
    final paused = currentSession.copyWith(
      status: TrackingStatus.paused,
      elapsedSeconds: totalElapsed,
      updatedAt: nowUtc,
    );
    state = state.copyWith(
      session: paused,
      accumulatedSeconds: totalElapsed,
      clearSegmentStartedAt: true,
    );
    await ref.read(trackingRepositoryProvider).saveSession(paused);
  }

  Future<void> resumeSession() async {
    final currentSession = state.session;
    if (currentSession == null || !state.isPaused) {
      return;
    }
    final nowUtc = DateTime.now().toUtc();
    final resumed = currentSession.copyWith(
      status: TrackingStatus.active,
      updatedAt: nowUtc,
    );
    _stepTracker.reset(initialAccumulated: currentSession.steps);
    _elevationTracker.reset(
      initialGainMeters: currentSession.elevationGainMeters,
    );
    state = state.copyWith(
      session: resumed,
      segmentStartedAt: nowUtc,
      clearError: true,
    );
    await ref.read(trackingRepositoryProvider).saveSession(resumed);
    await _attachStreams();
  }

  Future<TrackingSession?> finishSession() async {
    final currentSession = state.session;
    if (currentSession == null) {
      return null;
    }
    _cancelStreams();
    final nowUtc = DateTime.now().toUtc();
    final totalElapsed = state.currentElapsedSeconds(now: nowUtc);
    final completed = currentSession.copyWith(
      status: TrackingStatus.completed,
      elapsedSeconds: totalElapsed,
      endedAt: nowUtc,
      updatedAt: nowUtc,
    );
    await ref.read(trackingRepositoryProvider).saveSession(completed);
    state = const ActiveTrackingState();
    return completed;
  }

  Future<void> deleteSession(String id) {
    return ref.read(trackingRepositoryProvider).deleteSession(id);
  }
}
