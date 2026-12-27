import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/tracking_session.dart';
import '../../../../domain/services/elevation_service.dart';
import '../../../../domain/services/tracking_metrics_service.dart';
import '../providers/tracking_notifier.dart';
import '../widgets/route_silhouette_painter.dart';

typedef StoryImageSharer = Future<void> Function(
  String filePath,
  String caption,
);

/// Override di widget test agar tidak memanggil native share sheet.
final shareStoryImageProvider = Provider<StoryImageSharer>((ref) {
  return (filePath, caption) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'image/png')],
        text: caption,
      ),
    );
  };
});

enum _StoryTemplate { transparent, dark, light }

class TrackingSharePage extends ConsumerStatefulWidget {
  final String sessionId;

  const TrackingSharePage({
    super.key,
    required this.sessionId,
  });

  @override
  ConsumerState<TrackingSharePage> createState() => _TrackingSharePageState();
}

class _TrackingSharePageState extends ConsumerState<TrackingSharePage> {
  static const List<({String label, Color color})> _accents = [
    (label: 'Indigo', color: AppTheme.heroPrimary),
    (label: 'Violet', color: AppTheme.heroAccent),
    (label: 'Monokrom', color: Colors.white),
  ];

  final PageController _pageController = PageController();
  final List<GlobalKey> _captureKeys = [
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
  ];

  int _activeIndex = 0;
  int _accentIndex = 0;
  bool _isExporting = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _exportAndShare(TrackingSession session) async {
    if (_isExporting) {
      return;
    }
    setState(() => _isExporting = true);
    try {
      final boundaryContext = _captureKeys[_activeIndex].currentContext;
      final boundary =
          boundaryContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError('Area gambar belum siap.');
      }

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError('Gagal membuat PNG.');
      }

      final tempDir = await getTemporaryDirectory();
      final outPath = p.join(
        tempDir.path,
        'activity_story_${session.id}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final file = File(outPath);
      await file.writeAsBytes(byteData.buffer.asUint8List());

      final distanceText =
          TrackingMetricsService.formatDistanceKm(session.distanceMeters);
      final durationText =
          TrackingMetricsService.formatStoryDuration(session.elapsedSeconds);
      final caption = '${session.title} - $distanceText dalam $durationText';

      await ref.read(shareStoryImageProvider)(outPath, caption);
    } catch (err) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membagikan story: $err')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(trackingSessionDetailProvider(widget.sessionId));
    const templates = _StoryTemplate.values;
    final selectedAccent = _accents[_accentIndex].color;
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final ink = AppTheme.inkColor(brightness);

    return Scaffold(
      backgroundColor: AppTheme.canvasSurface(brightness),
      appBar: AppBar(
        leading: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: Text(
            'Tutup',
            style: TextStyle(color: ink, fontWeight: FontWeight.w600),
          ),
        ),
        leadingWidth: 76,
        title: const Text('Bagikan Aktivitas'),
        centerTitle: true,
      ),
      body: sessionAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Text(
            'Gagal memuat sesi: $err',
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ),
        data: (session) {
          if (session == null) {
            return Center(
              child: Text(
                'Sesi tracking tidak ditemukan.',
                style: TextStyle(color: colorScheme.onSurfaceVariant),
              ),
            );
          }

          return SafeArea(
            child: Column(
              children: [
                const SizedBox(height: 8),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: templates.length,
                    onPageChanged: (index) =>
                        setState(() => _activeIndex = index),
                    itemBuilder: (context, index) {
                      final template = templates[index];
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 8,
                          ),
                          child: AspectRatio(
                            aspectRatio: 3 / 4,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (template == _StoryTemplate.transparent)
                                    const CustomPaint(
                                      painter: CheckerboardPainter(),
                                    ),
                                  RepaintBoundary(
                                    key: _captureKeys[index],
                                    child: _StoryCardCanvas(
                                      session: session,
                                      template: template,
                                      accentColor: selectedAccent,
                                    ),
                                  ),
                                  if (template == _StoryTemplate.transparent)
                                    Positioned(
                                      left: 14,
                                      top: 14,
                                      child: IgnorePointer(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            border: Border.all(
                                              color: Colors.white70,
                                              width: 1,
                                            ),
                                          ),
                                          child: const Text(
                                            'TRANSPARAN',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(templates.length, (index) {
                    final selected = index == _activeIndex;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: selected ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: selected
                            ? colorScheme.primary
                            : AppTheme.cardBorder(brightness),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Text(
                  _activeIndex == 0
                      ? 'PNG transparan untuk ditempel ke foto Instagram / WhatsApp Story'
                      : (_activeIndex == 1
                          ? 'Kartu Story gelap siap unggah'
                          : 'Kartu Story terang siap unggah'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_accents.length, (index) {
                    final option = _accents[index];
                    final selected = index == _accentIndex;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: InkWell(
                        key: Key('story_accent_$index'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => setState(() => _accentIndex = index),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: option.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selected
                                  ? colorScheme.primary
                                  : (isDark ? Colors.white30 : AppTheme.cardBorder(brightness)),
                              width: selected ? 3 : 1.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 18),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('share_story_export_button'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: AppTheme.heroPrimary,
                        foregroundColor: Colors.white,
                      ),
                      onPressed:
                          _isExporting ? null : () => _exportAndShare(session),
                      icon: _isExporting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded),
                      label: Text(
                        _isExporting ? 'Membuat Gambar...' : 'Bagikan ke Story',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StoryCardCanvas extends StatelessWidget {
  final TrackingSession session;
  final _StoryTemplate template;
  final Color accentColor;

  const _StoryCardCanvas({
    required this.session,
    required this.template,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = template == _StoryTemplate.light;
    final bgColor = switch (template) {
      _StoryTemplate.transparent => Colors.transparent,
      _StoryTemplate.dark => const Color(0xFF0A0B0F),
      _StoryTemplate.light => const Color(0xFFFFFFFF),
    };
    final textColor = isLight ? const Color(0xFF0A0B0F) : Colors.white;
    final mutedColor =
        isLight ? const Color(0xFF5A6072) : Colors.white.withValues(alpha: 0.78);
    final routeColor =
        (isLight && accentColor == Colors.white)
            ? const Color(0xFF0A0B0F)
            : accentColor;

    final distanceText =
        TrackingMetricsService.formatDistanceKm(session.distanceMeters);
    final elevText = ElevationGainTracker.formatElevationGain(
      session.elevationGainMeters,
    );
    final timeText =
        TrackingMetricsService.formatStoryDuration(session.elapsedSeconds);
    final paceText = TrackingMetricsService.formatPace(
      TrackingMetricsService.computePaceSecondsPerKm(
        distanceMeters: session.distanceMeters,
        elapsedSeconds: session.elapsedSeconds,
      ),
    );

    return Container(
      color: bgColor,
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 360,
          height: 480,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (template != _StoryTemplate.transparent) ...[
                  Text(
                    session.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatActivitySchedule(session.startedAt.toLocal()),
                    style: TextStyle(
                      color: mutedColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                _StoryStatBlock(
                  label: 'Jarak',
                  value: distanceText,
                  labelColor: mutedColor,
                  valueColor: textColor,
                ),
                const SizedBox(height: 14),
                _StoryStatBlock(
                  label: 'Elev Gain',
                  value: elevText,
                  labelColor: mutedColor,
                  valueColor: textColor,
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _StoryStatBlock(
                        label: 'Waktu',
                        value: timeText,
                        labelColor: mutedColor,
                        valueColor: textColor,
                        compact: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _StoryStatBlock(
                        label: 'Pace',
                        value: '$paceText /km',
                        labelColor: mutedColor,
                        valueColor: textColor,
                        compact: true,
                      ),
                    ),
                  ],
                ),
                if (session.points.length >= 2) ...[
                  const SizedBox(height: 22),
                  Expanded(
                    child: SizedBox(
                      width: double.infinity,
                      child: CustomPaint(
                        painter: RouteSilhouettePainter(
                          points: session.points,
                          strokeColor: routeColor,
                          strokeWidth: 4.5,
                        ),
                      ),
                    ),
                  ),
                ] else
                  const SizedBox(height: 24),
                const SizedBox(height: 14),
                Text(
                  'ACTIVITY TRACKER',
                  style: TextStyle(
                    color: routeColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.8,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StoryStatBlock extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final bool compact;

  const _StoryStatBlock({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: labelColor,
            fontSize: compact ? 11.5 : 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: valueColor,
            fontSize: compact ? 22 : 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            height: 1.05,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
