import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/tracking_session.dart';
import '../../../../domain/services/activity_timer.dart';
import '../../../../domain/services/elevation_service.dart';
import '../../../../domain/services/tracking_metrics_service.dart';
import '../providers/tracking_notifier.dart';
import '../widgets/route_silhouette_painter.dart';
import 'tracking_page.dart';

class TrackingDetailPage extends ConsumerWidget {
  final String sessionId;

  const TrackingDetailPage({
    super.key,
    required this.sessionId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(trackingSessionDetailProvider(sessionId));
    final customMapBuilder = ref.watch(trackingMapBuilderProvider);
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: AppTheme.canvasSurface(brightness),
      appBar: AppBar(
        title: const Text('Hasil Aktivitas'),
        actions: [
          if (sessionAsync.value != null)
            IconButton(
              key: const Key('detail_share_button'),
              tooltip: 'Bagikan ke Story',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => context.push('/tracking/$sessionId/share'),
            ),
        ],
      ),
      body: sessionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Gagal memuat hasil aktivitas: $err'),
          ),
        ),
        data: (session) {
          if (session == null) {
            return const Center(child: Text('Sesi tracking tidak ditemukan.'));
          }

          final pace = TrackingMetricsService.computePaceSecondsPerKm(
            distanceMeters: session.distanceMeters,
            elapsedSeconds: session.elapsedSeconds,
          );
          final speed = TrackingMetricsService.computeAverageSpeedKmh(
            distanceMeters: session.distanceMeters,
            elapsedSeconds: session.elapsedSeconds,
          );
          final elevationProfile = ElevationGainTracker.buildElevationProfile(
            session.points,
          );
          final dateText = formatActivitySchedule(session.startedAt.toLocal());

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                session.title,
                key: const Key('detail_session_title'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    Icons.directions_run_rounded,
                    size: 16,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    dateText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  height: 250,
                  decoration: BoxDecoration(
                    color: AppTheme.cardSurface(brightness),
                    border: Border.all(color: AppTheme.cardBorder(brightness)),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: customMapBuilder != null
                      ? customMapBuilder(
                          context,
                          session.points,
                          MapController(),
                        )
                      : (session.points.length >= 2
                          ? _FittedRouteMap(points: session.points)
                          : _RouteFallbackPreview(points: session.points)),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                key: const Key('detail_metrics_grid'),
                decoration: BoxDecoration(
                  color: AppTheme.cardSurface(brightness),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppTheme.cardBorder(brightness)),
                ),
                child: Column(
                  children: [
                    _MetricPairRow(
                      leftLabel: 'Jarak',
                      leftValue: TrackingMetricsService.formatDistanceKm(
                        session.distanceMeters,
                      ),
                      rightLabel: 'Waktu',
                      rightValue: ActivityTimerLogic.formatDuration(
                        Duration(seconds: session.elapsedSeconds),
                      ),
                    ),
                    Divider(height: 1, color: AppTheme.cardBorder(brightness)),
                    _MetricPairRow(
                      leftLabel: 'Pace /km',
                      leftValue: TrackingMetricsService.formatPace(pace),
                      rightLabel: 'Langkah',
                      rightValue: '${session.steps}',
                    ),
                    Divider(height: 1, color: AppTheme.cardBorder(brightness)),
                    _MetricPairRow(
                      leftLabel: 'Elevasi',
                      leftValue: ElevationGainTracker.formatElevationGain(
                        session.elevationGainMeters,
                      ),
                      rightLabel: 'Kecepatan',
                      rightValue: TrackingMetricsService.formatSpeedKmh(speed),
                    ),
                  ],
                ),
              ),
              if (elevationProfile.length >= 2) ...[
                const SizedBox(height: 16),
                _DetailElevationChart(profile: elevationProfile),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('open_story_share_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    backgroundColor: AppTheme.heroPrimary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => context.push('/tracking/${session.id}/share'),
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('Bagikan ke Story'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FittedRouteMap extends StatelessWidget {
  final List<RoutePoint> points;

  const _FittedRouteMap({required this.points});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final coords = points.map((p) => LatLng(p.latitude, p.longitude)).toList();
    final bounds = LatLngBounds.fromPoints(coords);
    final isSinglePoint = bounds.north == bounds.south &&
        bounds.east == bounds.west;

    return FlutterMap(
      options: MapOptions(
        initialCenter: bounds.center,
        initialZoom: 16,
        initialCameraFit: isSinglePoint
            ? null
            : CameraFit.bounds(
                bounds: bounds,
                padding: const EdgeInsets.all(32),
              ),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.pinchZoom | InteractiveFlag.drag,
        ),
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
        PolylineLayer(
          polylines: [
            Polyline(
              points: coords,
              strokeWidth: 4.5,
              color: colorScheme.primary,
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: coords.first,
              width: 14,
              height: 14,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.doneAccent(brightness),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
              ),
            ),
            Marker(
              point: coords.last,
              width: 16,
              height: 16,
              child: Container(
                decoration: BoxDecoration(
                  color: colorScheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RouteFallbackPreview extends StatelessWidget {
  final List<RoutePoint> points;

  const _RouteFallbackPreview({required this.points});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (points.length >= 2) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: CustomPaint(
          painter: RouteSilhouettePainter(
            points: points,
            strokeColor: colorScheme.primary,
            strokeWidth: 4,
            showEndpoints: true,
          ),
          size: Size.infinite,
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.route_outlined,
              size: 32,
              color: colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 8),
            Text(
              'Titik rute tidak tersedia untuk sesi ini.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricPairRow extends StatelessWidget {
  final String leftLabel;
  final String leftValue;
  final String rightLabel;
  final String rightValue;

  const _MetricPairRow({
    required this.leftLabel,
    required this.leftValue,
    required this.rightLabel,
    required this.rightValue,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return IntrinsicHeight(
      child: Row(
        children: [
          Expanded(
            child: _MetricTile(label: leftLabel, value: leftValue),
          ),
          VerticalDivider(width: 1, color: AppTheme.cardBorder(brightness)),
          Expanded(
            child: _MetricTile(label: rightLabel, value: rightValue),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailElevationChart extends StatelessWidget {
  final List<ElevationProfilePoint> profile;

  const _DetailElevationChart({required this.profile});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final spots = profile
        .map((p) => FlSpot(p.distanceMeters / 1000.0, p.elevationMeters))
        .toList();
    final minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b) - 2;
    final maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b) + 2;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profil elevasi (meter terhadap km)',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 130,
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
