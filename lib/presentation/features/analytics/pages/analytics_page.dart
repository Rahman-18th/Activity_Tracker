import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/services/ai_coach_service.dart';
import '../../../../domain/services/analytics_service.dart';
import '../../../../domain/services/gamification_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../ai/providers/ai_assistant_notifier.dart';
import '../providers/analytics_notifier.dart';

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activitiesAsync = ref.watch(activityNotifierProvider);
    final brightness = Theme.of(context).brightness;

    return Scaffold(
      backgroundColor: AppTheme.canvasSurface(brightness),
      appBar: AppBar(title: const Text('Analitik & Streak')),
      body: activitiesAsync.when(
        loading: () => const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 12),
              Text('Memuat ringkasan aktivitas...'),
            ],
          ),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 36),
                const SizedBox(height: 12),
                Text(
                  'Data analitik gagal dimuat: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => ref.invalidate(activityNotifierProvider),
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          ),
        ),
        data: (_) {
          final summary = ref.watch(analyticsSummaryProvider);
          final stats = ref.watch(gamificationStatsProvider);
          final series = ref.watch(analyticsSeriesProvider);
          final selectedRange = ref.watch(analyticsRangeProvider);
          final selectedMetric = ref.watch(analyticsMetricProvider);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _ActivityChartSheet(
                series: series,
                selectedRange: selectedRange,
                selectedMetric: selectedMetric,
                onRangeChanged: (range) => ref
                    .read(analyticsRangeProvider.notifier)
                    .setRange(range),
                onMetricChanged: (metric) => ref
                    .read(analyticsMetricProvider.notifier)
                    .setMetric(metric),
              ),
              const SizedBox(height: 20),
              _SummaryStrip(summary: summary, stats: stats),
              const SizedBox(height: 20),
              const _WeeklyRetrospectiveCard(),
              const SizedBox(height: 24),
              Text(
                'Konsistensi 4 minggu',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
              ),
              const SizedBox(height: 10),
              _FourWeekHeatmap(days: summary.last28Days),
              const SizedBox(height: 24),
              Text(
                'Lencana pencapaian',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
              ),
              const SizedBox(height: 8),
              _BadgesList(badges: stats.badges),
            ],
          );
        },
      ),
    );
  }
}

class _WeeklyRetrospectiveCard extends ConsumerWidget {
  const _WeeklyRetrospectiveCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final localSummary = ref.watch(localWeeklyRetrospectiveProvider);
    final aiState = ref.watch(aiRetrospectiveControllerProvider);
    final activeSummary = aiState.aiResult ?? localSummary;
    final isAi = activeSummary.source == RetrospectiveSource.ai;

    return Container(
      key: const Key('weekly_retrospective_card'),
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
            children: [
              Expanded(
                child: Text(
                  'Retrospektif Mingguan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.trackSurface(brightness),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isAi ? 'AI Coach' : 'Ringkasan lokal',
                  key: const Key('retrospective_source_badge'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            activeSummary.headline,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...activeSummary.highlights.map(
            (point) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '- ',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      point,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Saran: ${activeSummary.suggestion}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (activeSummary.fallbackNotice != null) ...[
            const SizedBox(height: 6),
            Text(
              activeSummary.fallbackNotice!,
              key: const Key('retrospective_fallback_notice'),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('generate_ai_retrospective_button'),
            onPressed: aiState.isLoading
                ? null
                : () => ref
                    .read(aiRetrospectiveControllerProvider.notifier)
                    .requestRetrospective(),
            icon: aiState.isLoading
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome_outlined, size: 18),
            label: Text(
              aiState.isLoading ? 'Menganalisis...' : 'Analisis AI',
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityChartSheet extends StatelessWidget {
  final AnalyticsSeries series;
  final AnalyticsRange selectedRange;
  final AnalyticsMetric selectedMetric;
  final ValueChanged<AnalyticsRange> onRangeChanged;
  final ValueChanged<AnalyticsMetric> onMetricChanged;

  const _ActivityChartSheet({
    required this.series,
    required this.selectedRange,
    required this.selectedMetric,
    required this.onRangeChanged,
    required this.onMetricChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final totalValue = series.totalNumericFor(selectedMetric);
    final headlineText = series.formattedTotalFor(selectedMetric);
    final subCaption = switch (selectedMetric) {
      AnalyticsMetric.focusMinutes =>
        '${series.totalFocusHours.toStringAsFixed(1)} jam pada rentang ${selectedRange.shortLabel}',
      AnalyticsMetric.completedCount =>
        '${series.totalFocusMinutes} menit fokus pada rentang ${selectedRange.shortLabel}',
      AnalyticsMetric.distanceKm =>
        '${series.totalSteps} langkah pada rentang ${selectedRange.shortLabel}',
      AnalyticsMetric.steps =>
        '${(series.totalDistanceMeters / 1000.0).toStringAsFixed(2)} km pada rentang ${selectedRange.shortLabel}',
      AnalyticsMetric.elevationGain =>
        '${(series.totalDistanceMeters / 1000.0).toStringAsFixed(2)} km pada rentang ${selectedRange.shortLabel}',
    };
    final emptyMessage = selectedMetric.isTrackingMetric
        ? 'Belum ada sesi tracking selesai pada rentang ${selectedRange.shortLabel}.'
        : 'Belum ada aktivitas selesai pada rentang ${selectedRange.shortLabel}.';
    final emptyHint = selectedMetric.isTrackingMetric
        ? 'Buka menu Tracking dan selesaikan satu sesi rute untuk mengisi grafik.'
        : 'Selesaikan satu aktivitas dari daftar untuk mengisi grafik.';

    return Container(
      key: const Key('analytics_chart_sheet'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _RangeSelector(
            selectedRange: selectedRange,
            onSelected: onRangeChanged,
          ),
          const SizedBox(height: 14),
          _MetricToggle(
            selectedMetric: selectedMetric,
            onSelected: onMetricChanged,
          ),
          const SizedBox(height: 14),
          Text(
            headlineText,
            key: const Key('chart_headline_value'),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: AppTheme.inkColor(brightness),
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subCaption,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            series.questionTitle(selectedMetric),
            key: const Key('chart_question_title'),
            style: theme.textTheme.labelLarge?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 14),
          if (totalValue <= 0)
            Container(
              key: const Key('chart_empty_state'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
              decoration: BoxDecoration(
                color: AppTheme.trackSurface(brightness).withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    size: 32,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    emptyHint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            _ResponsiveBarChart(
              buckets: series.buckets,
              range: selectedRange,
              metric: selectedMetric,
            ),
        ],
      ),
    );
  }
}

class _RangeSelector extends StatelessWidget {
  final AnalyticsRange selectedRange;
  final ValueChanged<AnalyticsRange> onSelected;

  const _RangeSelector({
    required this.selectedRange,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;

    return Container(
      key: const Key('analytics_range_selector'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.trackSurface(brightness),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: AnalyticsRange.values.map((range) {
          final isSelected = range == selectedRange;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: 'Rentang ${range.shortLabel}',
              child: InkWell(
                key: Key('range_${range.name}'),
                borderRadius: BorderRadius.circular(9),
                onTap: () => onSelected(range),
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 44),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.cardSurface(brightness)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                    border: isSelected
                        ? Border.all(color: AppTheme.cardBorder(brightness))
                        : null,
                  ),
                  child: Text(
                    range.shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MetricToggle extends StatelessWidget {
  final AnalyticsMetric selectedMetric;
  final ValueChanged<AnalyticsMetric> onSelected;

  const _MetricToggle({
    required this.selectedMetric,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: AnalyticsMetric.values.map((metric) {
          final isSelected = metric == selectedMetric;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              button: true,
              selected: isSelected,
              label: 'Tampilkan metrik ${metric.label}',
              child: InkWell(
                key: Key('metric_${metric.name}'),
                borderRadius: BorderRadius.circular(10),
                onTap: () => onSelected(metric),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? colorScheme.primary
                        : AppTheme.trackSurface(brightness),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    metric.chipLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? colorScheme.onPrimary
                              : colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _ResponsiveBarChart extends StatelessWidget {
  final List<AnalyticsBucket> buckets;
  final AnalyticsRange range;
  final AnalyticsMetric metric;

  const _ResponsiveBarChart({
    required this.buckets,
    required this.range,
    required this.metric,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final colorScheme = theme.colorScheme;
    final maxValue = buckets.fold<double>(
      1.0,
      (best, b) => b.numericValueFor(metric) > best
          ? b.numericValueFor(metric)
          : best,
    );
    final chartMaxY = maxValue * 1.2;
    final gridInterval = (chartMaxY / 4).clamp(0.25, double.infinity);

    final needsHorizontalScroll =
        range == AnalyticsRange.oneDay || buckets.length > 12;
    final barWidth = switch (range) {
      AnalyticsRange.oneDay => 10.0,
      AnalyticsRange.threeDays => 14.0,
      AnalyticsRange.sevenDays => 24.0,
      AnalyticsRange.lifetime => 22.0,
    };
    final minContentWidth = buckets.length * (barWidth + 18.0) + 40.0;

    final chartWidget = SizedBox(
      height: 210,
      child: BarChart(
        BarChartData(
          maxY: chartMaxY,
          minY: 0,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: gridInterval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: AppTheme.cardBorder(brightness),
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => brightness == Brightness.dark
                  ? const Color(0xFF25293A)
                  : const Color(0xFF11131C),
              tooltipBorderRadius: BorderRadius.circular(10),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final bucket = buckets[group.x];
                return BarTooltipItem(
                  '${bucket.tooltipLabel}\n${bucket.formattedValueFor(metric)}',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                );
              },
            ),
          ),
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
                reservedSize: 34,
                interval: gridInterval,
                getTitlesWidget: (value, meta) {
                  if (value == meta.max && (value - meta.min) % gridInterval != 0) {
                    return const SizedBox.shrink();
                  }
                  return Text(
                    metric == AnalyticsMetric.distanceKm
                        ? value.toStringAsFixed(1)
                        : value.round().toString(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= buckets.length) {
                    return const SizedBox.shrink();
                  }
                  if (range == AnalyticsRange.oneDay && index % 3 != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      buckets[index].label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        color: colorScheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: List.generate(buckets.length, (index) {
            final value = buckets[index].numericValueFor(metric);
            final isZero = value <= 0;
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: value,
                  width: barWidth,
                  color: isZero
                      ? AppTheme.trackSurface(brightness)
                      : colorScheme.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(6),
                  ),
                ),
              ],
            );
          }),
        ),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
      ),
    );

    if (!needsHorizontalScroll) {
      return chartWidget;
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: minContentWidth,
        child: chartWidget,
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  final AnalyticsSummary summary;
  final GamificationStats stats;

  const _SummaryStrip({
    required this.summary,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final ratePercent = '${(summary.completionRate * 100).round()}%';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StripMetric(
                metricKey: const Key('kpi_completion_rate'),
                label: 'Penyelesaian',
                value: ratePercent,
                caption:
                    '${summary.totalCompletedCount}/${summary.totalActivitiesCount} selesai',
              ),
            ),
            VerticalDivider(
              width: 16,
              color: AppTheme.cardBorder(brightness),
            ),
            Expanded(
              child: _StripMetric(
                metricKey: const Key('kpi_streak'),
                label: 'Streak',
                value: '${stats.currentStreakDays} hari',
                caption: 'Rekor ${stats.longestStreakDays} hari',
              ),
            ),
            VerticalDivider(
              width: 16,
              color: AppTheme.cardBorder(brightness),
            ),
            Expanded(
              child: _StripMetric(
                metricKey: const Key('kpi_points'),
                label: 'Poin',
                value: '${stats.totalPoints} pts',
                caption: '${summary.totalFocusHours.toStringAsFixed(1)} jam total',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StripMetric extends StatelessWidget {
  final Key metricKey;
  final String label;
  final String value;
  final String caption;

  const _StripMetric({
    required this.metricKey,
    required this.label,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      key: metricKey,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          caption,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

Color _heatColor(
  Brightness brightness,
  ColorScheme colorScheme,
  int completedCount,
) {
  if (completedCount <= 0) {
    return AppTheme.trackSurface(brightness);
  }
  if (completedCount == 1) {
    return colorScheme.primary.withValues(alpha: 0.35);
  }
  if (completedCount == 2) {
    return colorScheme.primary.withValues(alpha: 0.68);
  }
  return colorScheme.primary;
}

class _FourWeekHeatmap extends StatelessWidget {
  final List<DailyActivitySummary> days;

  const _FourWeekHeatmap({required this.days});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      key: const Key('monthly_heatmap_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: days.map((day) {
          return Tooltip(
            message:
                '${day.date.day}/${day.date.month}: ${day.completedCount} selesai (${day.focusMinutes} mnt)',
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: _heatColor(brightness, colorScheme, day.completedCount),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _BadgesList extends StatelessWidget {
  final List<AchievementBadge> badges;

  const _BadgesList({required this.badges});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Column(
        children: List.generate(badges.length, (index) {
          final badge = badges[index];
          return Column(
            children: [
              ListTile(
                key: Key('badge_${badge.id}'),
                leading: Icon(
                  badge.unlocked
                      ? Icons.emoji_events_outlined
                      : Icons.lock_outline,
                  color: badge.unlocked
                      ? colorScheme.primary
                      : colorScheme.outline,
                ),
                title: Text(
                  badge.title,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(badge.description),
                trailing: badge.unlocked
                    ? Text(
                        'Diraih',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                            ),
                      )
                    : null,
              ),
              if (index < badges.length - 1)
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
  }
}
