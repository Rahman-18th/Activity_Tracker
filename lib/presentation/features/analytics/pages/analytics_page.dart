import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/services/analytics_service.dart';
import '../../../../domain/services/gamification_service.dart';
import '../providers/analytics_notifier.dart';

const List<String> _weekdayLabels = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

class AnalyticsPage extends ConsumerWidget {
  const AnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(analyticsSummaryProvider);
    final stats = ref.watch(gamificationStatsProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Analitik & Streak')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _KpiGrid(summary: summary, stats: stats),
          const SizedBox(height: 24),
          Text(
            'Heatmap 7 Hari Terakhir',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _WeeklyHeatmapCard(days: summary.last7Days),
          const SizedBox(height: 24),
          Text(
            'Konsistensi 4 Minggu',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _FourWeekHeatmap(days: summary.last28Days),
          const SizedBox(height: 24),
          Text(
            'Lencana Pencapaian',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...stats.badges.map((badge) {
            return Card(
              key: Key('badge_${badge.id}'),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(
                  badge.unlocked
                      ? Icons.emoji_events
                      : Icons.lock_outline,
                  color: badge.unlocked
                      ? colorScheme.primary
                      : colorScheme.outline,
                ),
                title: Text(badge.title),
                subtitle: Text(badge.description),
                trailing: badge.unlocked
                    ? Chip(
                        label: const Text('Diraih'),
                        backgroundColor: colorScheme.primaryContainer,
                      )
                    : null,
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _KpiGrid extends StatelessWidget {
  final AnalyticsSummary summary;
  final GamificationStats stats;

  const _KpiGrid({
    required this.summary,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    final hoursLabel = '${summary.totalFocusHours.toStringAsFixed(1)} jam';
    final ratePercent = '${(summary.completionRate * 100).round()}%';

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _StatCard(
              cardKey: const Key('kpi_focus_hours'),
              width: itemWidth,
              icon: Icons.timer_outlined,
              label: 'Total Jam Fokus',
              value: hoursLabel,
              caption: '${summary.totalFocusMinutes} menit selesai',
            ),
            _StatCard(
              cardKey: const Key('kpi_completion_rate'),
              width: itemWidth,
              icon: Icons.check_circle_outline,
              label: 'Penyelesaian',
              value: ratePercent,
              caption:
                  '${summary.totalCompletedCount}/${summary.totalActivitiesCount} aktivitas',
            ),
            _StatCard(
              cardKey: const Key('kpi_streak'),
              width: itemWidth,
              icon: Icons.local_fire_department_outlined,
              label: 'Streak Aktif',
              value: '${stats.currentStreakDays} hari',
              caption: 'Terpanjang: ${stats.longestStreakDays} hari',
            ),
            _StatCard(
              cardKey: const Key('kpi_points'),
              width: itemWidth,
              icon: Icons.stars_outlined,
              label: 'Total Poin',
              value: '${stats.totalPoints} pts',
              caption: '${stats.activeDaysCount} hari aktif',
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final Key cardKey;
  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String caption;

  const _StatCard({
    required this.cardKey,
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Card(
        key: cardKey,
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: colorScheme.primary, size: 22),
              const SizedBox(height: 8),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _heatColor(ColorScheme colorScheme, int completedCount) {
  if (completedCount <= 0) {
    return colorScheme.surfaceContainerHighest;
  }
  if (completedCount == 1) {
    return colorScheme.primary.withValues(alpha: 0.35);
  }
  if (completedCount == 2) {
    return colorScheme.primary.withValues(alpha: 0.65);
  }
  return colorScheme.primary;
}

class _WeeklyHeatmapCard extends StatelessWidget {
  final List<DailyActivitySummary> days;

  const _WeeklyHeatmapCard({required this.days});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final maxMinutes = days.fold<int>(
      1,
      (best, d) => d.focusMinutes > best ? d.focusMinutes : best,
    );

    return Card(
      key: const Key('weekly_heatmap_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: days.map((day) {
            final label = _weekdayLabels[day.date.weekday - 1];
            final barHeight = day.focusMinutes == 0
                ? 8.0
                : (day.focusMinutes / maxMinutes) * 64.0 + 12.0;

            return Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${day.completedCount}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 24,
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: _heatColor(colorScheme, day.completedCount),
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _FourWeekHeatmap extends StatelessWidget {
  final List<DailyActivitySummary> days;

  const _FourWeekHeatmap({required this.days});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Card(
      key: const Key('monthly_heatmap_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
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
                  color: _heatColor(colorScheme, day.completedCount),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
