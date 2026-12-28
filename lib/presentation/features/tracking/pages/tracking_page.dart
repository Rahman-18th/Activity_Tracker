import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/tracking_session.dart';
import '../../../../domain/repositories/location_service.dart';
import '../../../../domain/services/activity_timer.dart';
import '../../../../domain/services/elevation_service.dart';
import '../../../../domain/services/tracking_metrics_service.dart';
import '../providers/tracking_notifier.dart';

typedef TrackingMapBuilder = Widget Function(
  BuildContext context,
  List<RoutePoint> points,
  MapController mapController,
);

/// Override di widget test agar tidak memanggil tile server eksternal.
final trackingMapBuilderProvider = Provider<TrackingMapBuilder?>((ref) => null);

class TrackingPage extends ConsumerStatefulWidget {
  const TrackingPage({super.key});

  @override
  ConsumerState<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends ConsumerState<TrackingPage>
    with WidgetsBindingObserver {
  static const LatLng _defaultCenter = LatLng(-6.2088, 106.8456);

  final MapController _mapController = MapController();
  Timer? _ticker;
  int _lastPointCount = 0;
  RoutePoint? _userLocation;
  bool _isLocatingUser = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(trackingMapBuilderProvider) == null) {
        _locateUser(showFeedback: false);
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() {});
    }
  }

  void _syncTicker(bool shouldTick) {
    if (shouldTick) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  Future<void> _showStartDialog() async {
    final title = await showDialog<String>(
      context: context,
      builder: (_) => const _StartTrackingDialog(),
    );
    if (title == null || !mounted) {
      return;
    }
    await ref
        .read(activeTrackingControllerProvider.notifier)
        .startSession(title: title);
  }

  Future<void> _locateUser({required bool showFeedback}) async {
    if (_isLocatingUser) {
      return;
    }
    setState(() => _isLocatingUser = true);
    try {
      final locationService = ref.read(locationServiceProvider);
      final status = await locationService.ensurePermission();
      if (!mounted) {
        return;
      }
      if (status != LocationAccessStatus.granted) {
        if (showFeedback) {
          final message = switch (status) {
            LocationAccessStatus.serviceDisabled =>
              'GPS perangkat mati. Aktifkan layanan lokasi dulu.',
            LocationAccessStatus.denied =>
              'Izin lokasi ditolak. Izinkan akses lokasi agar peta mengikuti HP kamu.',
            LocationAccessStatus.deniedForever =>
              'Izin lokasi ditolak permanen. Aktifkan lewat Pengaturan aplikasi.',
            LocationAccessStatus.granted => '',
          };
          if (message.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(message)),
            );
          }
        }
        return;
      }

      final point = await locationService.getCurrentPoint();
      if (!mounted) {
        return;
      }
      if (point == null) {
        if (showFeedback) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Sinyal GPS belum terbaca. Coba di area terbuka lalu tekan target lagi.',
              ),
            ),
          );
        }
        return;
      }

      setState(() => _userLocation = point);
      _mapController.move(
        LatLng(point.latitude, point.longitude),
        16,
      );
    } finally {
      if (mounted) {
        setState(() => _isLocatingUser = false);
      }
    }
  }

  void _recenterMap(List<RoutePoint> points) {
    if (points.isNotEmpty) {
      final latest = points.last;
      _mapController.move(
        LatLng(latest.latitude, latest.longitude),
        _mapController.camera.zoom < 15 ? 16 : _mapController.camera.zoom,
      );
      return;
    }
    _locateUser(showFeedback: true);
  }

  Future<void> _finishSession() async {
    final completed =
        await ref.read(activeTrackingControllerProvider.notifier).finishSession();
    if (!mounted || completed == null) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Sesi "${completed.title}" disimpan (${TrackingMetricsService.formatDistanceKm(completed.distanceMeters)})',
        ),
        action: SnackBarAction(
          label: 'Lihat Hasil',
          onPressed: () {
            if (mounted) {
              context.push('/tracking/${completed.id}');
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeState = ref.watch(activeTrackingControllerProvider);
    final sessionsAsync = ref.watch(trackingSessionsProvider);
    final customMapBuilder = ref.watch(trackingMapBuilderProvider);
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;

    _syncTicker(activeState.isActive);

    final liveSession = activeState.session;
    final livePoints = liveSession?.points ?? const <RoutePoint>[];
    if (customMapBuilder == null &&
        livePoints.isNotEmpty &&
        livePoints.length != _lastPointCount) {
      _lastPointCount = livePoints.length;
      final latest = livePoints.last;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _mapController.move(
            LatLng(latest.latitude, latest.longitude),
            _mapController.camera.zoom < 15 ? 16 : _mapController.camera.zoom,
          );
        }
      });
    } else if (livePoints.isEmpty) {
      _lastPointCount = 0;
    }

    final elapsedSeconds = activeState.currentElapsedSeconds();
    final distanceMeters = liveSession?.distanceMeters ?? 0.0;
    final steps = liveSession?.steps ?? 0;
    final elevationGainMeters = liveSession?.elevationGainMeters ?? 0.0;
    final pace = TrackingMetricsService.computePaceSecondsPerKm(
      distanceMeters: distanceMeters,
      elapsedSeconds: elapsedSeconds,
    );
    final elevationProfile = ElevationGainTracker.buildElevationProfile(
      livePoints,
    );

    return Scaffold(
      backgroundColor: AppTheme.canvasSurface(brightness),
      appBar: AppBar(
        title: const Text('Tracking Rute'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 270,
              decoration: BoxDecoration(
                color: AppTheme.trackSurface(brightness),
                border: Border.all(color: AppTheme.cardBorder(brightness)),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: customMapBuilder != null
                        ? customMapBuilder(context, livePoints, _mapController)
                        : _OpenStreetMapView(
                            points: livePoints,
                            userLocation: _userLocation,
                            mapController: _mapController,
                            defaultCenter: _defaultCenter,
                          ),
                  ),
                  if (livePoints.isEmpty)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.cardSurface(brightness)
                              .withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: AppTheme.cardBorder(brightness),
                          ),
                        ),
                        child: Text(
                          activeState.isActive
                              ? 'Menunggu sinyal GPS...'
                              : 'Siap merekam rute',
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  if (customMapBuilder == null)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Material(
                        color: AppTheme.cardSurface(brightness),
                        shape: const CircleBorder(),
                        elevation: 2,
                        child: IconButton(
                          key: const Key('tracking_recenter_button'),
                          tooltip: 'Pusatkan ke lokasi HP',
                          icon: _isLocatingUser
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded),
                          onPressed: _isLocatingUser
                              ? null
                              : () => _recenterMap(livePoints),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (activeState.errorMessage != null)
            Container(
              key: const Key('tracking_error_banner'),
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.location_off_outlined,
                    size: 20,
                    color: colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      activeState.errorMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                          ),
                    ),
                  ),
                ],
              ),
            ),
          _TelemetryPanel(
            distanceText: TrackingMetricsService.formatDistanceKm(distanceMeters),
            durationText: ActivityTimerLogic.formatDuration(
              Duration(seconds: elapsedSeconds),
            ),
            stepsText: '$steps',
            paceText: TrackingMetricsService.formatPace(pace),
            elevationText:
                ElevationGainTracker.formatElevationGain(elevationGainMeters),
            statusLabel: liveSession?.status.label ?? 'Siap',
          ),
          if (elevationProfile.length >= 2) ...[
            const SizedBox(height: 14),
            _ElevationProfileCard(profile: elevationProfile),
          ],
          const SizedBox(height: 14),
          _TrackingControls(
            state: activeState,
            onStart: _showStartDialog,
            onPause: () =>
                ref.read(activeTrackingControllerProvider.notifier).pauseSession(),
            onResume: () => ref
                .read(activeTrackingControllerProvider.notifier)
                .resumeSession(),
            onFinish: _finishSession,
          ),
          const SizedBox(height: 28),
          Text(
            'Riwayat perjalanan',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
          ),
          const SizedBox(height: 10),
          sessionsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardSurface(brightness),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.cardBorder(brightness)),
              ),
              child: Text('Gagal memuat riwayat tracking: $err'),
            ),
            data: (sessions) {
              if (sessions.isEmpty) {
                return Container(
                  key: const Key('tracking_empty_history'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.cardSurface(brightness),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.cardBorder(brightness)),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.route_outlined,
                        size: 28,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Belum ada sesi tracking tersimpan.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tekan Mulai Tracking untuk merekam rute, jarak, dan langkah pertamamu.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                );
              }

              return Material(
                color: AppTheme.cardSurface(brightness),
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: AppTheme.cardBorder(brightness)),
                ),
                child: Column(
                  children: List.generate(sessions.length, (index) {
                    final session = sessions[index];
                    final dateHeader = formatActivityDateHeader(
                      session.startedAt.toLocal(),
                    );
                    final distanceText =
                        TrackingMetricsService.formatDistanceKm(
                      session.distanceMeters,
                    );
                    final durationText = ActivityTimerLogic.formatDuration(
                      Duration(seconds: session.elapsedSeconds),
                    );
                    return Column(
                      children: [
                        ListTile(
                          key: Key('tracking_session_${session.id}'),
                          onTap: () => context.push('/tracking/${session.id}'),
                          leading: Icon(
                            Icons.route_rounded,
                            color: colorScheme.primary,
                          ),
                          title: Text(
                            session.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '$dateHeader, $distanceText, $durationText, ${session.steps} langkah, ${ElevationGainTracker.formatElevationGain(session.elevationGainMeters)}',
                            style: const TextStyle(
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chevron_right_rounded, size: 20),
                              IconButton(
                                tooltip: 'Hapus sesi',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => ref
                                    .read(
                                      activeTrackingControllerProvider.notifier,
                                    )
                                    .deleteSession(session.id),
                              ),
                            ],
                          ),
                        ),
                        if (index < sessions.length - 1)
                          Divider(
                            height: 1,
                            indent: 56,
                            color: AppTheme.cardBorder(brightness),
                          ),
                      ],
                    );
                  }),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _OpenStreetMapView extends StatelessWidget {
  final List<RoutePoint> points;
  final RoutePoint? userLocation;
  final MapController mapController;
  final LatLng defaultCenter;

  const _OpenStreetMapView({
    required this.points,
    required this.userLocation,
    required this.mapController,
    required this.defaultCenter,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final routeCoords =
        points.map((p) => LatLng(p.latitude, p.longitude)).toList();
    final center = routeCoords.isNotEmpty
        ? routeCoords.last
        : (userLocation != null
            ? LatLng(userLocation!.latitude, userLocation!.longitude)
            : defaultCenter);

    return FlutterMap(
      mapController: mapController,
      options: MapOptions(
        initialCenter: center,
        initialZoom: (routeCoords.isEmpty && userLocation == null) ? 13 : 16,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.rahman18th.activity_tracker',
        ),
        SimpleAttributionLayer.singleLink(
          text: '© OpenStreetMap contributors',
          alignment: Alignment.bottomLeft,
        ),
        if (routeCoords.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: routeCoords,
                strokeWidth: 5,
                color: colorScheme.primary,
              ),
            ],
          ),
        if (routeCoords.isEmpty && userLocation != null)
          MarkerLayer(
            markers: [
              Marker(
                point: LatLng(userLocation!.latitude, userLocation!.longitude),
                width: 22,
                height: 22,
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            ],
          ),
        if (routeCoords.isNotEmpty)
          MarkerLayer(
            markers: [
              Marker(
                point: routeCoords.first,
                width: 16,
                height: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.doneAccent(Theme.of(context).brightness),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                ),
              ),
              Marker(
                point: routeCoords.last,
                width: 20,
                height: 20,
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _TelemetryPanel extends StatelessWidget {
  final String distanceText;
  final String durationText;
  final String stepsText;
  final String paceText;
  final String elevationText;
  final String statusLabel;

  const _TelemetryPanel({
    required this.distanceText,
    required this.durationText,
    required this.stepsText,
    required this.paceText,
    required this.elevationText,
    required this.statusLabel,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: const Key('tracking_telemetry_panel'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                distanceText,
                key: const Key('tracking_distance_value'),
                style: theme.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: AppTheme.inkColor(brightness),
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const Spacer(),
              Text(
                statusLabel,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppTheme.cardBorder(brightness)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TelemetryCell(
                  label: 'Durasi',
                  value: durationText,
                  valueKey: const Key('tracking_duration_value'),
                ),
              ),
              Container(
                width: 1,
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: AppTheme.cardBorder(brightness),
              ),
              Expanded(
                child: _TelemetryCell(
                  label: 'Langkah',
                  value: stepsText,
                  valueKey: const Key('tracking_steps_value'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppTheme.cardBorder(brightness)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TelemetryCell(
                  label: 'Pace /km',
                  value: paceText,
                  valueKey: const Key('tracking_pace_value'),
                ),
              ),
              Container(
                width: 1,
                height: 36,
                margin: const EdgeInsets.symmetric(horizontal: 12),
                color: AppTheme.cardBorder(brightness),
              ),
              Expanded(
                child: _TelemetryCell(
                  label: 'Elevasi',
                  value: elevationText,
                  valueKey: const Key('tracking_elevation_value'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ElevationProfileCard extends StatelessWidget {
  final List<ElevationProfilePoint> profile;

  const _ElevationProfileCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final spots = profile
        .map((p) => FlSpot(p.distanceMeters / 1000.0, p.elevationMeters))
        .toList();
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) - 2;
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) + 2;

    return Container(
      key: const Key('elevation_profile_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profil elevasi rute (meter terhadap km)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 120,
            child: LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: AppTheme.cardBorder(brightness),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 38,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.round()}m',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      getTitlesWidget: (value, meta) => Text(
                        '${value.toStringAsFixed(1)}k',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: colorScheme.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    preventCurveOverShooting: true,
                    color: colorScheme.primary,
                    barWidth: 2.5,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: colorScheme.primary.withValues(alpha: 0.14),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TelemetryCell extends StatelessWidget {
  final String label;
  final String value;
  final Key valueKey;

  const _TelemetryCell({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          key: valueKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _TrackingControls extends StatelessWidget {
  final ActiveTrackingState state;
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onFinish;

  const _TrackingControls({
    required this.state,
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    if (!state.hasLiveSession) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          key: const Key('tracking_start_button'),
          onPressed: state.isBusy ? null : onStart,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Mulai Tracking'),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: state.isActive
              ? OutlinedButton.icon(
                  key: const Key('tracking_pause_button'),
                  onPressed: onPause,
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Jeda'),
                )
              : FilledButton.icon(
                  key: const Key('tracking_resume_button'),
                  onPressed: onResume,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text('Lanjutkan'),
                ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            key: const Key('tracking_finish_button'),
            onPressed: onFinish,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Selesai & Simpan'),
          ),
        ),
      ],
    );
  }
}

class _StartTrackingDialog extends StatefulWidget {
  const _StartTrackingDialog();

  @override
  State<_StartTrackingDialog> createState() => _StartTrackingDialogState();
}

class _StartTrackingDialogState extends State<_StartTrackingDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mulai Sesi Tracking'),
      content: TextField(
        key: const Key('tracking_title_field'),
        controller: _controller,
        maxLength: TrackingSession.maxTitleLength,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Nama sesi',
          hintText: 'Mis. Lari pagi, Jalan sore',
        ),
        onSubmitted: (value) => Navigator.pop(context, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('confirm_start_tracking_button'),
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Mulai'),
        ),
      ],
    );
  }
}
