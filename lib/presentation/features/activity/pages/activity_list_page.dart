import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/activity_filter.dart';
import '../../../../domain/services/activity_timer.dart';
import '../../../../domain/services/energy_sync_service.dart';
import '../../../../domain/services/micro_mission_service.dart';
import '../../settings/providers/energy_profile_notifier.dart';
import '../providers/activity_notifier.dart';
import '../widgets/animated_hourglass.dart';
import '../widgets/micro_mission_sheet.dart';
import '../widgets/voice_input_sheet.dart';

enum _ActivityMenuAction { shrink, defer, edit, delete }

class _DurationPreset {
  final int minutes;
  final String label;
  final IconData icon;

  const _DurationPreset({
    required this.minutes,
    required this.label,
    required this.icon,
  });
}

const List<_DurationPreset> _durationPresets = [
  _DurationPreset(minutes: 15, label: 'Cepat', icon: Icons.bolt_rounded),
  _DurationPreset(minutes: 25, label: 'Pomodoro', icon: Icons.timer_outlined),
  _DurationPreset(minutes: 30, label: 'Standar', icon: Icons.schedule_rounded),
  _DurationPreset(
    minutes: 45,
    label: 'Fokus',
    icon: Icons.track_changes_rounded,
  ),
  _DurationPreset(
    minutes: 60,
    label: 'Deep',
    icon: Icons.psychology_outlined,
  ),
  _DurationPreset(
    minutes: 90,
    label: 'Sprint',
    icon: Icons.rocket_launch_outlined,
  ),
];

class _DateHeaderEntry {
  final DateTime date;
  final int totalCount;
  final int doneCount;

  const _DateHeaderEntry({
    required this.date,
    required this.totalCount,
    required this.doneCount,
  });
}

class _HeroMetrics {
  final int focusMinutes;
  final int remainingMinutes;
  final int totalTargetMinutes;
  final int activeCount;
  final int doneCount;
  final int totalCount;
  final int percent;

  const _HeroMetrics({
    required this.focusMinutes,
    required this.remainingMinutes,
    required this.totalTargetMinutes,
    required this.activeCount,
    required this.doneCount,
    required this.totalCount,
    required this.percent,
  });

  factory _HeroMetrics.from(List<Activity> activities) {
    final now = DateTime.now().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final todayItems = activities.where((a) {
      final anchor = (a.scheduledAt ?? a.createdAt).toLocal();
      return anchor.year == today.year &&
          anchor.month == today.month &&
          anchor.day == today.day;
    }).toList();

    final source = todayItems.isNotEmpty ? todayItems : activities;
    final counted =
        source.where((a) => a.status != ActivityStatus.cancelled).toList();
    final doneItems = counted.where((a) => a.isDone).toList();
    final activeItems = counted.where((a) => a.isActive).toList();

    final focusMinutes = doneItems.fold<int>(
      0,
      (sum, a) => sum + (a.actualDurationMinutes ?? a.durationMinutes),
    );
    final remainingMinutes = activeItems.fold<int>(
      0,
      (sum, a) => sum + a.durationMinutes,
    );
    final totalTargetMinutes = counted.fold<int>(
      0,
      (sum, a) => sum + a.durationMinutes,
    );
    final totalCount = counted.length;
    final doneCount = doneItems.length;
    final percent =
        totalCount == 0 ? 0 : ((doneCount / totalCount) * 100).round();

    return _HeroMetrics(
      focusMinutes: focusMinutes,
      remainingMinutes: remainingMinutes,
      totalTargetMinutes: totalTargetMinutes,
      activeCount: activeItems.length,
      doneCount: doneCount,
      totalCount: totalCount,
      percent: percent,
    );
  }
}

class ActivityListPage extends ConsumerStatefulWidget {
  const ActivityListPage({super.key});

  @override
  ConsumerState<ActivityListPage> createState() => _ActivityListPageState();
}

class _ActivityListPageState extends ConsumerState<ActivityListPage> {
  static const Duration _idleHideDuration = Duration(seconds: 3);

  bool _navVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(_idleHideDuration, () {
      if (mounted && _navVisible) {
        setState(() {
          _navVisible = false;
        });
      }
    });
  }

  void _wakeNavbar() {
    if (!_navVisible && mounted) {
      setState(() {
        _navVisible = true;
      });
    }
    _scheduleHide();
  }

  void _showActivityForm(
    BuildContext context, {
    Activity? activityToEdit,
  }) {
    HapticFeedback.lightImpact();
    _wakeNavbar();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: false,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return _ActivityFormSheet(
          activityToEdit: activityToEdit,
          onOpenVoiceInput: activityToEdit == null
              ? () {
                  Navigator.of(context).pop();
                  showVoiceInputSheet(context);
                }
              : null,
          onSave: (
            name,
            duration,
            energyLevel,
            scheduledAt,
            hourlyReminder,
          ) async {
            final notifier = ref.read(activityNotifierProvider.notifier);
            if (activityToEdit == null) {
              return notifier.addActivity(
                name,
                duration,
                energyLevel: energyLevel,
                scheduledAt: scheduledAt,
                hourlyReminder: hourlyReminder,
              );
            }
            final edited = activityToEdit.copyWith(
              name: name,
              durationMinutes: duration,
              energyLevel: energyLevel,
              scheduledAt: scheduledAt,
              clearScheduledAt: scheduledAt == null,
              hourlyReminder: scheduledAt != null && hourlyReminder,
            );
            final adjusted = MicroMissionService.deferIfRescheduledLater(
              original: activityToEdit,
              edited: edited,
            );
            return notifier.updateActivity(adjusted);
          },
        );
      },
    );
  }

  void _showErrorSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _deferActivity(
    BuildContext context,
    Activity activity,
  ) async {
    final deferred = MicroMissionService.defer(activity);
    final ok = await ref
        .read(activityNotifierProvider.notifier)
        .updateActivity(deferred);
    if (!context.mounted) {
      return;
    }
    if (!ok) {
      _showErrorSnackBar(
        context,
        'Gagal menunda aktivitas. Silakan coba lagi.',
      );
      return;
    }

    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Ditunda 1 jam (total ditunda ${deferred.deferCount}x)',
        ),
        action: deferred.deferCount >=
                MicroMissionService.deferSuggestionThreshold
            ? SnackBarAction(
                label: 'Mulai 2 Menit',
                onPressed: () {
                  if (context.mounted) {
                    showMicroMissionSheet(context, activity: deferred);
                  }
                },
              )
            : null,
      ),
    );
  }

  Future<bool> _confirmFinishActiveTimer(
    BuildContext context,
    Activity activity,
  ) async {
    final statusText = activity.status == ActivityStatus.inProgress
        ? 'masih berjalan'
        : 'sedang dijeda';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Selesaikan Aktivitas?'),
          content: Text(
            'Timer untuk "${activity.name}" $statusText. '
            'Hentikan timer dan tandai selesai?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Selesaikan'),
            ),
          ],
        );
      },
    );
    return confirmed ?? false;
  }

  Future<void> _toggleDone(
    BuildContext context,
    Activity activity,
    bool nextDone,
  ) async {
    final notifier = ref.read(activityNotifierProvider.notifier);
    final bool ok;
    if (nextDone) {
      if (activity.status == ActivityStatus.inProgress ||
          activity.status == ActivityStatus.paused) {
        final confirmed = await _confirmFinishActiveTimer(context, activity);
        if (!confirmed || !context.mounted) {
          return;
        }
        ok = await notifier.finishActivity(activity);
      } else {
        ok = await notifier.updateActivity(activity.copyWith(isDone: true));
      }
      if (ok) {
        HapticFeedback.mediumImpact();
      }
    } else {
      ok = await notifier.updateActivity(activity.copyWith(isDone: false));
      if (ok) {
        HapticFeedback.selectionClick();
      }
    }

    if (!ok && context.mounted) {
      _showErrorSnackBar(
        context,
        'Gagal memperbarui status aktivitas. Silakan coba lagi.',
      );
    }
  }

  Future<bool> _deleteActivity(
    BuildContext context,
    Activity activity,
  ) async {
    final ok = await ref
        .read(activityNotifierProvider.notifier)
        .deleteActivity(activity.id);

    if (!context.mounted) {
      return ok;
    }

    if (!ok) {
      _showErrorSnackBar(
        context,
        'Gagal menghapus aktivitas. Silakan coba lagi.',
      );
      return false;
    }

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Aktivitas "${activity.name}" dihapus'),
        action: SnackBarAction(
          label: 'Batal',
          onPressed: () async {
            final restored = await ref
                .read(activityNotifierProvider.notifier)
                .restoreActivity(activity);
            if (!restored && context.mounted) {
              _showErrorSnackBar(
                context,
                'Gagal memulihkan aktivitas. Silakan coba lagi.',
              );
            }
          },
        ),
      ),
    );
    return true;
  }

  Activity? _findActiveTimerActivity(List<Activity> activities) {
    for (final activity in activities) {
      if (activity.status == ActivityStatus.inProgress) {
        return activity;
      }
    }
    for (final activity in activities) {
      if (activity.status == ActivityStatus.paused) {
        return activity;
      }
    }
    return null;
  }

  String _emptyTitle(ActivityFilter filter, bool hasAnyActivity) {
    if (!hasAnyActivity) {
      return 'Belum ada aktivitas';
    }
    switch (filter) {
      case ActivityFilter.all:
        return 'Belum ada aktivitas';
      case ActivityFilter.active:
        return 'Tidak ada aktivitas aktif';
      case ActivityFilter.done:
        return 'Belum ada aktivitas selesai';
    }
  }

  String _emptyDescription(ActivityFilter filter, bool hasAnyActivity) {
    if (!hasAnyActivity) {
      return 'Tambahkan aktivitas dan mulai sesi fokus pertamamu.';
    }
    switch (filter) {
      case ActivityFilter.all:
        return 'Tambahkan aktivitas dan mulai sesi fokus pertamamu.';
      case ActivityFilter.active:
        return 'Semua aktivitas sudah selesai atau dibatalkan.';
      case ActivityFilter.done:
        return 'Selesaikan satu aktivitas untuk melihat progres di sini.';
    }
  }

  String _formatTodayPill() {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final now = DateTime.now().toLocal();
    return '${now.day} ${months[now.month - 1]} ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    final activitiesAsync = ref.watch(activityNotifierProvider);
    final selectedFilter = ref.watch(activityFilterProvider);
    final energyProfile = ref.watch(energyProfileProvider).value ??
        EnergyProfile.preset(EnergyProfileType.morningLark);
    final smartReorderEnabled =
        ref.watch(smartReorderEnabledProvider).value ?? false;
    final currentEnergy = EnergySyncService.currentEnergyLevel(energyProfile);
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final pageContext = context;
    final allActivities = activitiesAsync.value ?? const <Activity>[];
    final activeTimer = _findActiveTimerActivity(allActivities);
    final metrics = _HeroMetrics.from(allActivities);

    return Scaffold(
      backgroundColor: AppTheme.canvasSurface(brightness),
      body: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => _wakeNavbar(),
        onPointerMove: (_) => _wakeNavbar(),
        onPointerHover: (_) => _wakeNavbar(),
        child: NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _wakeNavbar();
            return false;
          },
          child: Stack(
            children: [
              // Perpaduan hero indigo (Ref 1) + dot-grid & lengkungan horizon (Ref 2)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 300,
                child: _HeroBackdrop(brightness: brightness),
              ),
              Column(
                children: [
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
                      child: Column(
                        children: [
                          // Bar judul & tanggal lebih tegas & padat
                          Row(
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Jadwal Aktivitas',
                                    style:
                                        theme.textTheme.titleMedium?.copyWith(
                                      fontSize: 18,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.4,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.17),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Text(
                                  _formatTodayPill(),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Metrik hero lebih besar & berisi
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Progres Hari Ini',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontSize: 12,
                                        color: Colors.white
                                            .withValues(alpha: 0.84),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.baseline,
                                      textBaseline: TextBaseline.alphabetic,
                                      children: [
                                        TweenAnimationBuilder<double>(
                                          tween: Tween<double>(
                                            end: metrics.focusMinutes
                                                .toDouble(),
                                          ),
                                          duration: MediaQuery
                                                  .disableAnimationsOf(context)
                                              ? Duration.zero
                                              : const Duration(
                                                  milliseconds: 420,
                                                ),
                                          curve: Curves.easeOutCubic,
                                          builder: (context, value, _) {
                                            return Text(
                                              '${value.round()}',
                                              key: const Key(
                                                'hero_focus_minutes',
                                              ),
                                              style: theme
                                                  .textTheme.displaySmall
                                                  ?.copyWith(
                                                fontSize: 36,
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontFamily: 'monospace',
                                                letterSpacing: -1.2,
                                                height: 1.05,
                                              ),
                                            );
                                          },
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'mnt',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            color: Colors.white
                                                .withValues(alpha: 0.88),
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.22),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween<double>(
                                        end: metrics.percent.toDouble(),
                                      ),
                                      duration: MediaQuery.disableAnimationsOf(
                                        context,
                                      )
                                          ? Duration.zero
                                          : const Duration(milliseconds: 420),
                                      curve: Curves.easeOutCubic,
                                      builder: (context, value, _) {
                                        return Text(
                                          '${value.round()}% selesai',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontSize: 12,
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'monospace',
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Sisa ${metrics.remainingMinutes} mnt',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 11.5,
                                      color:
                                          Colors.white.withValues(alpha: 0.86),
                                      fontWeight: FontWeight.w500,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _HeroStatStrip(metrics: metrics),
                        ],
                      ),
                    ),
                  ),
                  // Sheet utama memenuhi seluruh area bawah (navbar melayang di atasnya)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppTheme.canvasSurface(brightness),
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(24),
                        ),
                        border: brightness == Brightness.dark
                            ? Border(
                                top: BorderSide(
                                  color: AppTheme.cardBorder(brightness),
                                ),
                              )
                            : null,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                            child: _SegmentedFilterBar(
                              selectedFilter: selectedFilter,
                              onSelected: (filter) {
                                _wakeNavbar();
                                ref
                                    .read(activityFilterProvider.notifier)
                                    .setFilter(filter);
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                            child: Row(
                              children: [
                                Icon(
                                  currentEnergy == EnergyLevel.high
                                      ? Icons.bolt_rounded
                                      : (currentEnergy == EnergyLevel.low
                                          ? Icons.bedtime_outlined
                                          : Icons.balance_rounded),
                                  size: 14,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Energi: ${currentEnergy.label} • ${energyProfile.type.label}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 11,
                                      color:
                                          theme.colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  key: const Key('smart_reorder_toggle_chip'),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    _wakeNavbar();
                                    ref
                                        .read(
                                          smartReorderEnabledProvider.notifier,
                                        )
                                        .toggle();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: smartReorderEnabled
                                          ? theme.colorScheme.primary
                                          : AppTheme.trackSurface(brightness),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      smartReorderEnabled
                                          ? 'Smart Urut ✓'
                                          : 'Smart Urut',
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: smartReorderEnabled
                                            ? Colors.white
                                            : theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: activitiesAsync.when(
                              data: (loadedActivities) {
                                final filtered = loadedActivities
                                    .where(selectedFilter.matches)
                                    .toList();

                                if (filtered.isEmpty) {
                                  return _EmptyStateView(
                                    hasAnyActivity: loadedActivities.isNotEmpty,
                                    title: _emptyTitle(
                                      selectedFilter,
                                      loadedActivities.isNotEmpty,
                                    ),
                                    description: _emptyDescription(
                                      selectedFilter,
                                      loadedActivities.isNotEmpty,
                                    ),
                                    onPrimaryAction: loadedActivities.isEmpty
                                        ? () => _showActivityForm(pageContext)
                                        : () {
                                            _wakeNavbar();
                                            ref
                                                .read(
                                                  activityFilterProvider
                                                      .notifier,
                                                )
                                                .setFilter(ActivityFilter.all);
                                          },
                                  );
                                }

                                final groups = groupActivitiesByDate(filtered);
                                final entries = <Object>[];
                                if (activeTimer != null) {
                                  entries.add(
                                    _ActiveTimerBanner(
                                      activity: activeTimer,
                                      onTap: () => context
                                          .push('/timer/${activeTimer.id}'),
                                    ),
                                  );
                                }
                                for (final group in groups) {
                                  final doneCount = group.activities
                                      .where((a) => a.isDone)
                                      .length;
                                  final orderedItems = smartReorderEnabled
                                      ? EnergySyncService.smartReorder(
                                          group.activities,
                                          energyProfile,
                                        )
                                      : group.activities;
                                  entries.add(
                                    _DateHeaderEntry(
                                      date: group.date,
                                      totalCount: group.activities.length,
                                      doneCount: doneCount,
                                    ),
                                  );
                                  entries.addAll(orderedItems);
                                }

                                return ListView.builder(
                                  padding: const EdgeInsets.only(bottom: 88),
                                  itemCount: entries.length,
                                  itemBuilder: (context, index) {
                                    final entry = entries[index];
                                    if (entry is Widget) {
                                      return entry;
                                    }
                                    if (entry is _DateHeaderEntry) {
                                      final date = entry.date;
                                      return Padding(
                                        key: Key(
                                          'date_header_${date.year}_${date.month}_${date.day}',
                                        ),
                                        padding: const EdgeInsets.fromLTRB(
                                          14,
                                          10,
                                          14,
                                          4,
                                        ),
                                        child: Row(
                                          children: [
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: AppTheme.inkColor(
                                                  brightness,
                                                ),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            const SizedBox(width: 7),
                                            Text(
                                              formatActivityDateHeader(date),
                                              style: theme.textTheme.titleSmall
                                                  ?.copyWith(
                                                fontSize: 14,
                                                color: AppTheme.inkColor(
                                                  brightness,
                                                ),
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            const Spacer(),
                                            Text(
                                              '${entry.doneCount}/${entry.totalCount} selesai',
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                fontSize: 11.5,
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                                fontWeight: FontWeight.w700,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }

                                    final activity = entry as Activity;
                                    final isClosed = activity.isDone ||
                                        activity.status ==
                                            ActivityStatus.cancelled;

                                    return _StaggerEntrance(
                                      key: ValueKey(
                                        'stagger_${selectedFilter.name}_${activity.id}',
                                      ),
                                      index: index,
                                      child: Dismissible(
                                        key: Key(activity.id),
                                        direction: DismissDirection.endToStart,
                                        background: Container(
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.red,
                                            borderRadius:
                                                BorderRadius.circular(16),
                                          ),
                                          alignment: Alignment.centerRight,
                                          padding:
                                              const EdgeInsets.only(right: 22),
                                          child: const Icon(
                                            Icons.delete,
                                            color: Colors.white,
                                          ),
                                        ),
                                        confirmDismiss: (direction) =>
                                            _deleteActivity(
                                          pageContext,
                                          activity,
                                        ),
                                        child: _ActivityCard(
                                          activity: activity,
                                          onTap: isClosed
                                              ? null
                                              : () => context.push(
                                                    '/timer/${activity.id}',
                                                  ),
                                          onToggleDone: (value) => _toggleDone(
                                            pageContext,
                                            activity,
                                            value,
                                          ),
                                          onOpenTimer: () => context.push(
                                            '/timer/${activity.id}',
                                          ),
                                          onShrink: () => showMicroMissionSheet(
                                            pageContext,
                                            activity: activity,
                                          ),
                                          onDefer: () => _deferActivity(
                                            pageContext,
                                            activity,
                                          ),
                                          onEdit: () => _showActivityForm(
                                            pageContext,
                                            activityToEdit: activity,
                                          ),
                                          onDelete: () => _deleteActivity(
                                            pageContext,
                                            activity,
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                              loading: () => const Center(
                                child: CircularProgressIndicator(),
                              ),
                              error: (err, stack) => Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'Gagal memuat daftar aktivitas. Silakan coba lagi.',
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      ElevatedButton(
                                        key: const Key(
                                          'retry_load_activities_button',
                                        ),
                                        onPressed: () => ref.invalidate(
                                          activityNotifierProvider,
                                        ),
                                        child: const Text('Coba Lagi'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // Floating rounded pill navbar (auto-hide setelah 3 detik idle)
              Positioned(
                left: 14,
                right: 14,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: IgnorePointer(
                      ignoring: !_navVisible,
                      child: AnimatedSlide(
                        key: const Key('floating_navbar_slide'),
                        offset: _navVisible
                            ? Offset.zero
                            : const Offset(0, 1.7),
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        child: AnimatedOpacity(
                          key: const Key('floating_navbar_opacity'),
                          opacity: _navVisible ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOut,
                          child: _FloatingPillNavbar(
                            isHomeActive:
                                selectedFilter != ActivityFilter.active,
                            isActiveShortcutSelected:
                                selectedFilter == ActivityFilter.active,
                            onTapHome: () {
                              _wakeNavbar();
                              ref
                                  .read(activityFilterProvider.notifier)
                                  .setFilter(ActivityFilter.all);
                            },
                            onTapAnalytics: () {
                              _wakeNavbar();
                              context.push('/analytics');
                            },
                            onTapAdd: () => _showActivityForm(pageContext),
                            onTapActive: () {
                              _wakeNavbar();
                              context.push('/tracking');
                            },
                            onTapSettings: () {
                              _wakeNavbar();
                              context.push('/settings');
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBackdrop extends StatelessWidget {
  final Brightness brightness;

  const _HeroBackdrop({required this.brightness});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: AppTheme.heroGradient(brightness),
      ),
      child: CustomPaint(
        painter: _HeroDotHorizonPainter(brightness: brightness),
      ),
    );
  }
}

/// Melukis tekstur dot-grid halus dan lengkungan horizon geometris (inspirasi Ref 2)
class _HeroDotHorizonPainter extends CustomPainter {
  final Brightness brightness;

  const _HeroDotHorizonPainter({required this.brightness});

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = brightness == Brightness.dark;

    final arcPaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.08 : 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(
      Offset(size.width * 0.86, size.height * 0.28),
      size.width * 0.34,
      arcPaint,
    );

    final wavePath = Path()
      ..moveTo(0, size.height * 0.62)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.48,
        size.width * 0.56,
        size.height * 0.66,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 0.82,
        size.width,
        size.height * 0.58,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      wavePath,
      Paint()
        ..color = Colors.white.withValues(alpha: isDark ? 0.05 : 0.09)
        ..style = PaintingStyle.fill,
    );

    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.14 : 0.18);
    const spacing = 14.0;
    for (double y = 12; y < size.height * 0.72; y += spacing) {
      for (double x = 12; x < size.width; x += spacing) {
        if ((x > size.width * 0.52) || y < size.height * 0.32) {
          canvas.drawCircle(Offset(x, y), 1.15, dotPaint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HeroDotHorizonPainter oldDelegate) =>
      oldDelegate.brightness != brightness;
}

class _HeroStatStrip extends StatelessWidget {
  final _HeroMetrics metrics;

  const _HeroStatStrip({required this.metrics});

  @override
  Widget build(BuildContext context) {
    final progress =
        metrics.totalCount == 0 ? 0.0 : metrics.doneCount / metrics.totalCount;

    return Container(
      key: const Key('daily_summary_card'),
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _HeroStatCell(
                  label: 'Aktif',
                  value: '${metrics.activeCount}',
                ),
              ),
              Container(
                width: 1,
                height: 22,
                color: Colors.white.withValues(alpha: 0.2),
              ),
              Expanded(
                child: _HeroStatCell(
                  label: 'Selesai',
                  value: '${metrics.doneCount}/${metrics.totalCount}',
                ),
              ),
              Container(
                width: 1,
                height: 22,
                color: Colors.white.withValues(alpha: 0.2),
              ),
              Expanded(
                child: _HeroStatCell(
                  label: 'Target',
                  value: '${metrics.totalTargetMinutes}m',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _DotMatrixBar(
            progress: progress,
            activeColor: Colors.white,
            inactiveColor: Colors.white.withValues(alpha: 0.26),
            dotCount: 28,
            dotRadius: 2.1,
          ),
        ],
      ),
    );
  }
}

class _HeroStatCell extends StatelessWidget {
  final String label;
  final String value;

  const _HeroStatCell({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.82),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          value,
          style: textTheme.titleSmall?.copyWith(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            fontFamily: 'monospace',
          ),
        ),
      ],
    );
  }
}

/// Wrapper animasi masuk bertahap (fade + slide naik ringan) tanpa package tambahan
class _StaggerEntrance extends StatelessWidget {
  final int index;
  final Widget child;

  const _StaggerEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }
    final capped = index.clamp(0, 6);
    final totalMs = 240 + capped * 45;
    final delayFraction = (capped * 45) / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayFraction, 1.0, curve: Curves.easeOutCubic),
      builder: (context, t, child) {
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 14),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

/// Indikator progres bergaya dot-matrix (signature Ref 2) dengan transisi mulus
class _DotMatrixBar extends StatelessWidget {
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final int dotCount;
  final double dotRadius;

  const _DotMatrixBar({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    this.dotCount = 24,
    this.dotRadius = 2.0,
  });

  @override
  Widget build(BuildContext context) {
    final target = progress.clamp(0.0, 1.0);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 420);

    return SizedBox(
      height: dotRadius * 2 + 2,
      width: double.infinity,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: target),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (context, animatedProgress, _) {
            return CustomPaint(
              painter: _DotMatrixBarPainter(
                progress: animatedProgress,
                activeColor: activeColor,
                inactiveColor: inactiveColor,
                dotCount: dotCount,
                dotRadius: dotRadius,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DotMatrixBarPainter extends CustomPainter {
  final double progress;
  final Color activeColor;
  final Color inactiveColor;
  final int dotCount;
  final double dotRadius;

  const _DotMatrixBarPainter({
    required this.progress,
    required this.activeColor,
    required this.inactiveColor,
    required this.dotCount,
    required this.dotRadius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (dotCount <= 1) return;
    final activeDots = (progress * dotCount).round();
    final step = (size.width - dotRadius * 2) / (dotCount - 1);
    final cy = size.height / 2;

    final activePaint = Paint()..color = activeColor;
    final inactivePaint = Paint()..color = inactiveColor;

    for (var i = 0; i < dotCount; i++) {
      final cx = dotRadius + i * step;
      canvas.drawCircle(
        Offset(cx, cy),
        dotRadius,
        i < activeDots ? activePaint : inactivePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DotMatrixBarPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.inactiveColor != inactiveColor ||
      oldDelegate.dotCount != dotCount ||
      oldDelegate.dotRadius != dotRadius;
}

/// Segmented filter rounded pill kontras hitam/putih
class _SegmentedFilterBar extends StatelessWidget {
  final ActivityFilter selectedFilter;
  final ValueChanged<ActivityFilter> onSelected;

  const _SegmentedFilterBar({
    required this.selectedFilter,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final ink = AppTheme.inkColor(brightness);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.cardBorder(brightness)),
      ),
      child: Row(
        children: ActivityFilter.values.map((filter) {
          final isSelected = selectedFilter == filter;
          return Expanded(
            child: GestureDetector(
              key: Key('filter_${filter.name}'),
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onSelected(filter);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 170),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? Colors.white : ink)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  filter.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontSize: 13.5,
                    color: isSelected
                        ? (isDark ? const Color(0xFF0A0B0F) : Colors.white)
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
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

class _ActiveTimerBanner extends StatefulWidget {
  final Activity activity;
  final VoidCallback onTap;

  const _ActiveTimerBanner({
    required this.activity,
    required this.onTap,
  });

  @override
  State<_ActiveTimerBanner> createState() => _ActiveTimerBannerState();
}

class _ActiveTimerBannerState extends State<_ActiveTimerBanner> {
  Timer? _ticker;
  bool _pulseOn = false;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant _ActiveTimerBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTicker();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker() {
    if (widget.activity.status == ActivityStatus.inProgress) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() {
            _pulseOn = !_pulseOn;
          });
        }
      });
    } else {
      _ticker?.cancel();
      _ticker = null;
      _pulseOn = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final activity = widget.activity;
    final isRunning = activity.status == ActivityStatus.inProgress;
    final accent =
        isRunning ? colorScheme.primary : AppTheme.pausedAccent(brightness);

    final now = DateTime.now();
    final isOvertime = ActivityTimerLogic.isOvertime(activity, now: now);
    final displayTime = isOvertime
        ? '+${ActivityTimerLogic.formatDuration(ActivityTimerLogic.overtime(activity, now: now))}'
        : ActivityTimerLogic.formatDuration(
            ActivityTimerLogic.remaining(activity, now: now),
          );
    final progress = ActivityTimerLogic.progress(activity, now: now);
    final timeColor = isOvertime ? colorScheme.error : accent;

    return Container(
      key: const Key('active_timer_banner'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.48), width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    AnimatedScale(
                      scale: isRunning && _pulseOn ? 1.1 : 1.0,
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 360),
                      curve: Curves.easeOutBack,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 360),
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: accent.withValues(
                            alpha: isDark
                                ? (_pulseOn ? 0.36 : 0.22)
                                : (_pulseOn ? 0.22 : 0.13),
                          ),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: isRunning && _pulseOn
                              ? [
                                  BoxShadow(
                                    color: accent.withValues(alpha: 0.36),
                                    blurRadius: 12,
                                    spreadRadius: 1,
                                  ),
                                ]
                              : null,
                        ),
                        child: Center(
                          child: AnimatedHourglass(
                            key: const Key('banner_hourglass'),
                            size: 26,
                            color: isRunning ? timeColor : accent,
                            isRunning: isRunning,
                            isPaused: !isRunning,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRunning ? 'Timer Berjalan' : 'Timer Dijeda',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                          Text(
                            activity.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.inkColor(brightness),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: timeColor.withValues(alpha: isDark ? 0.2 : 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        displayTime,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontSize: 13.5,
                          color: timeColor,
                          fontWeight: FontWeight.w800,
                          fontFamily: 'monospace',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _DotMatrixBar(
                  progress: progress,
                  activeColor: timeColor,
                  inactiveColor: AppTheme.trackSurface(brightness),
                  dotCount: 28,
                  dotRadius: 2.0,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  final Activity activity;
  final VoidCallback? onTap;
  final ValueChanged<bool> onToggleDone;
  final VoidCallback onOpenTimer;
  final VoidCallback onShrink;
  final VoidCallback onDefer;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ActivityCard({
    required this.activity,
    required this.onTap,
    required this.onToggleDone,
    required this.onOpenTimer,
    required this.onShrink,
    required this.onDefer,
    required this.onEdit,
    required this.onDelete,
  });

  Color _accentFor(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    switch (activity.status) {
      case ActivityStatus.inProgress:
        return Theme.of(context).colorScheme.primary;
      case ActivityStatus.paused:
        return AppTheme.pausedAccent(brightness);
      case ActivityStatus.done:
        return AppTheme.doneAccent(brightness);
      case ActivityStatus.cancelled:
        return Theme.of(context).colorScheme.error;
      case ActivityStatus.planned:
        return AppTheme.accentOrange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final accent = _accentFor(context);

    final isRunning = activity.status == ActivityStatus.inProgress;
    final isPaused = activity.status == ActivityStatus.paused;
    final isCancelled = activity.status == ActivityStatus.cancelled;
    final isDone = activity.isDone;
    final isOverdue = MicroMissionService.isOverdue(activity);
    final suggestShrink = MicroMissionService.shouldSuggestShrink(activity);

    final titleColor = (isDone || isCancelled)
        ? colorScheme.onSurfaceVariant
        : AppTheme.inkColor(brightness);

    final progressValue = isDone
        ? 1.0
        : ((isRunning || isPaused)
            ? ActivityTimerLogic.progress(activity)
            : 0.0);

    return Container(
      key: Key('tile_${activity.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: (isRunning || isPaused)
              ? accent.withValues(alpha: 0.55)
              : AppTheme.cardBorder(brightness),
          width: (isRunning || isPaused) ? 1.25 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 9, 4, 9),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: isDone ? 1.14 : 1.05,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Checkbox(
                    value: isDone,
                    activeColor: AppTheme.doneAccent(brightness),
                    onChanged: (value) => onToggleDone(value ?? false),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Hero(
                        tag: 'activity_title_${activity.id}',
                        child: Material(
                          type: MaterialType.transparency,
                          child: Text(
                            activity.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontSize: 15.5,
                              fontWeight:
                                  isDone ? FontWeight.w500 : FontWeight.w700,
                              letterSpacing: -0.2,
                              color: titleColor,
                              decoration:
                                  isDone ? TextDecoration.lineThrough : null,
                              decorationColor: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${activity.durationMinutes} menit',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          if (isRunning || isPaused)
                            _StatusBadge(
                              label: activity.status.label,
                              foreground: accent,
                              background: accent
                                  .withValues(alpha: isDark ? 0.22 : 0.13),
                            )
                          else if (isCancelled)
                            _StatusBadge(
                              label: activity.status.label,
                              foreground: colorScheme.onErrorContainer,
                              background: colorScheme.errorContainer,
                            ),
                          if (activity.scheduledAt != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primary
                                    .withValues(alpha: isDark ? 0.2 : 0.1),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    activity.hourlyReminder
                                        ? Icons.notifications_active_outlined
                                        : Icons.event_outlined,
                                    size: 11,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    formatActivitySchedule(
                                      activity.scheduledAt!,
                                    ),
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: colorScheme.primary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          if (activity.energyLevel != EnergyLevel.medium)
                            _StatusBadge(
                              label: 'Energi ${activity.energyLevel.label}',
                              foreground:
                                  activity.energyLevel == EnergyLevel.high
                                      ? colorScheme.primary
                                      : AppTheme.doneAccent(brightness),
                              background:
                                  (activity.energyLevel == EnergyLevel.high
                                          ? colorScheme.primary
                                          : AppTheme.doneAccent(brightness))
                                      .withValues(alpha: isDark ? 0.2 : 0.11),
                            ),
                          if (activity.isActive && activity.deferCount > 0)
                            _StatusBadge(
                              key: Key('defer_badge_${activity.id}'),
                              label: 'Ditunda ${activity.deferCount}x',
                              foreground: AppTheme.accentOrange,
                              background: AppTheme.accentOrange
                                  .withValues(alpha: isDark ? 0.22 : 0.13),
                            )
                          else if (isOverdue)
                            _StatusBadge(
                              key: Key('overdue_badge_${activity.id}'),
                              label: 'Terlewat',
                              foreground: colorScheme.onErrorContainer,
                              background: colorScheme.errorContainer,
                            ),
                          if (activity.actualDurationMinutes != null)
                            Text(
                              'Aktual: ${activity.actualDurationMinutes} mnt',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDone
                                    ? AppTheme.doneAccent(brightness)
                                    : colorScheme.onSurfaceVariant,
                                fontWeight:
                                    isDone ? FontWeight.w700 : FontWeight.w500,
                                fontFamily: 'monospace',
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                      if (suggestShrink) ...[
                        const SizedBox(height: 6),
                        InkWell(
                          key: Key('shrink_chip_${activity.id}'),
                          borderRadius: BorderRadius.circular(999),
                          onTap: onShrink,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.primary
                                  .withValues(alpha: isDark ? 0.22 : 0.11),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.primary
                                    .withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.bolt_rounded,
                                  size: 13,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Mulai 2 Menit',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (isRunning || isPaused || isDone) ...[
                        const SizedBox(height: 6),
                        _DotMatrixBar(
                          progress: progressValue,
                          activeColor: accent,
                          inactiveColor: AppTheme.trackSurface(brightness),
                          dotCount: 24,
                          dotRadius: 1.9,
                        ),
                      ],
                    ],
                  ),
                ),
                if (isRunning || isPaused)
                  Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding: const EdgeInsets.only(left: 7),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.11),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        GestureDetector(
                          onTap: onOpenTimer,
                          child: AnimatedHourglass(
                            key: Key('card_hourglass_${activity.id}'),
                            size: 21,
                            color: accent,
                            isRunning: isRunning,
                            isPaused: isPaused,
                          ),
                        ),
                        IconButton(
                          key: Key('timer_${activity.id}'),
                          icon: Icon(
                            isRunning ? Icons.timer : Icons.timer_outlined,
                            size: 22,
                            color: accent,
                          ),
                          tooltip: 'Timer',
                          constraints: const BoxConstraints(
                            minWidth: 38,
                            minHeight: 38,
                          ),
                          padding: const EdgeInsets.all(6),
                          onPressed: onOpenTimer,
                        ),
                      ],
                    ),
                  )
                else
                  IconButton(
                    key: Key('timer_${activity.id}'),
                    icon: Icon(
                      Icons.timer_outlined,
                      size: 23,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    tooltip: 'Timer',
                    onPressed: onOpenTimer,
                  ),
                PopupMenuButton<_ActivityMenuAction>(
                  key: Key('menu_${activity.id}'),
                  tooltip: 'Aksi lainnya',
                  icon: Icon(
                    Icons.more_vert_rounded,
                    size: 23,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case _ActivityMenuAction.shrink:
                        onShrink();
                      case _ActivityMenuAction.defer:
                        onDefer();
                      case _ActivityMenuAction.edit:
                        onEdit();
                      case _ActivityMenuAction.delete:
                        onDelete();
                    }
                  },
                  itemBuilder: (context) => [
                    if (!isDone && !isCancelled) ...[
                      const PopupMenuItem(
                        value: _ActivityMenuAction.shrink,
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, size: 20),
                            SizedBox(width: 12),
                            Text('Mulai 2 Menit'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: _ActivityMenuAction.defer,
                        child: Row(
                          children: [
                            Icon(Icons.schedule_send_outlined, size: 20),
                            SizedBox(width: 12),
                            Text('Tunda (+1 jam)'),
                          ],
                        ),
                      ),
                    ],
                    const PopupMenuItem(
                      value: _ActivityMenuAction.edit,
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 20),
                          SizedBox(width: 12),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _ActivityMenuAction.delete,
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 20,
                            color: colorScheme.error,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Hapus',
                            style: TextStyle(color: colorScheme.error),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String label;
  final Color foreground;
  final Color background;

  const _StatusBadge({
    super.key,
    required this.label,
    required this.foreground,
    required this.background,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
      ),
    );
  }
}

/// Floating rounded capsule navbar dengan efek membesar & shadow saat disorot/aktif
class _FloatingPillNavbar extends StatefulWidget {
  final bool isHomeActive;
  final bool isActiveShortcutSelected;
  final VoidCallback onTapHome;
  final VoidCallback onTapAnalytics;
  final VoidCallback onTapAdd;
  final VoidCallback onTapActive;
  final VoidCallback onTapSettings;

  const _FloatingPillNavbar({
    required this.isHomeActive,
    required this.isActiveShortcutSelected,
    required this.onTapHome,
    required this.onTapAnalytics,
    required this.onTapAdd,
    required this.onTapActive,
    required this.onTapSettings,
  });

  @override
  State<_FloatingPillNavbar> createState() => _FloatingPillNavbarState();
}

class _FloatingPillNavbarState extends State<_FloatingPillNavbar> {
  bool _addHovered = false;
  bool _addPressed = false;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final addHighlighted = _addHovered || _addPressed;

    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface(brightness)
            .withValues(alpha: isDark ? 0.96 : 0.97),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: AppTheme.cardBorder(brightness)
              .withValues(alpha: isDark ? 0.95 : 0.85),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.45)
                : const Color(0x1F181C42),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _PillNavItem(
              icon: Icons.home_rounded,
              label: 'Beranda',
              selected: widget.isHomeActive,
              onTap: widget.onTapHome,
            ),
          ),
          Expanded(
            child: _PillNavItem(
              buttonKey: const Key('analytics_button'),
              icon: Icons.analytics_outlined,
              label: 'Analitik',
              selected: false,
              onTap: widget.onTapAnalytics,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: MouseRegion(
              onEnter: (_) => setState(() => _addHovered = true),
              onExit: (_) => setState(() => _addHovered = false),
              child: GestureDetector(
                onTapDown: (_) => setState(() => _addPressed = true),
                onTapUp: (_) => setState(() => _addPressed = false),
                onTapCancel: () => setState(() => _addPressed = false),
                child: AnimatedScale(
                  scale: addHighlighted ? 1.14 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.heroPrimary.withValues(
                            alpha: addHighlighted ? 0.62 : 0.38,
                          ),
                          blurRadius: addHighlighted ? 20 : 12,
                          spreadRadius: addHighlighted ? 1.5 : 0,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: FloatingActionButton(
                        key: const Key('add_activity_fab'),
                        elevation: 0,
                        highlightElevation: 0,
                        onPressed: widget.onTapAdd,
                        child: const Icon(Icons.add_rounded, size: 28),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _PillNavItem(
              buttonKey: const Key('tracking_button'),
              icon: Icons.route_outlined,
              label: 'Tracking',
              selected: false,
              onTap: widget.onTapActive,
            ),
          ),
          Expanded(
            child: _PillNavItem(
              buttonKey: const Key('settings_button'),
              icon: Icons.settings_outlined,
              label: 'Pengaturan',
              selected: false,
              onTap: widget.onTapSettings,
            ),
          ),
        ],
      ),
    );
  }
}

class _PillNavItem extends StatefulWidget {
  final Key? buttonKey;
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PillNavItem({
    this.buttonKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_PillNavItem> createState() => _PillNavItemState();
}

class _PillNavItemState extends State<_PillNavItem> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final ink = AppTheme.inkColor(brightness);
    final highlighted = _hovered || _pressed;
    final activeOrHover = widget.selected || highlighted;

    final Color bgColor;
    final Color fgColor;
    if (widget.selected) {
      bgColor = isDark ? Colors.white : ink;
      fgColor = isDark ? const Color(0xFF0A0B0F) : Colors.white;
    } else if (highlighted) {
      bgColor = theme.colorScheme.primary.withValues(
        alpha: isDark ? 0.28 : 0.14,
      );
      fgColor = theme.colorScheme.primary;
    } else {
      bgColor = Colors.transparent;
      fgColor = theme.colorScheme.onSurfaceVariant;
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: InkWell(
        key: widget.buttonKey,
        onTap: widget.onTap,
        onHighlightChanged: (value) => setState(() => _pressed = value),
        borderRadius: BorderRadius.circular(999),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(999),
              boxShadow: activeOrHover
                  ? [
                      BoxShadow(
                        color: (widget.selected
                                ? (isDark ? Colors.white : AppTheme.heroPrimary)
                                : AppTheme.heroPrimary)
                            .withValues(
                          alpha: highlighted ? 0.42 : 0.24,
                        ),
                        blurRadius: highlighted ? 14 : 10,
                        spreadRadius: highlighted ? 1 : 0,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: highlighted
                      ? 1.24
                      : (widget.selected ? 1.12 : 1.0),
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    widget.icon,
                    size: 21,
                    color: fgColor,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 9.5,
                    color: fgColor,
                    fontWeight:
                        activeOrHover ? FontWeight.w700 : FontWeight.w500,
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

class _EmptyStateView extends StatelessWidget {
  final bool hasAnyActivity;
  final String title;
  final String description;
  final VoidCallback onPrimaryAction;

  const _EmptyStateView({
    required this.hasAnyActivity,
    required this.title,
    required this.description,
    required this.onPrimaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 66,
              height: 66,
              decoration: BoxDecoration(
                color: colorScheme.primary
                    .withValues(alpha: isDark ? 0.22 : 0.11),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.24),
                ),
              ),
              child: Icon(
                hasAnyActivity
                    ? Icons.filter_list_off_rounded
                    : Icons.task_alt_rounded,
                size: 32,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkColor(brightness),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 13.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            if (hasAnyActivity)
              OutlinedButton(
                key: const Key('empty_show_all_button'),
                onPressed: onPrimaryAction,
                child: const Text('Lihat Semua'),
              )
            else
              FilledButton.icon(
                key: const Key('empty_add_activity_button'),
                onPressed: onPrimaryAction,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Aktivitas Baru'),
              ),
          ],
        ),
      ),
    );
  }
}

class _ActivityFormSheet extends StatefulWidget {
  final Activity? activityToEdit;
  final VoidCallback? onOpenVoiceInput;
  final Future<bool> Function(
    String name,
    int durationMinutes,
    EnergyLevel energyLevel,
    DateTime? scheduledAt,
    bool hourlyReminder,
  ) onSave;

  const _ActivityFormSheet({
    required this.activityToEdit,
    this.onOpenVoiceInput,
    required this.onSave,
  });

  @override
  State<_ActivityFormSheet> createState() => _ActivityFormSheetState();
}

class _ActivityFormSheetState extends State<_ActivityFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _sheetMessengerKey = GlobalKey<ScaffoldMessengerState>();
  late final TextEditingController _nameController;
  late final TextEditingController _durationController;
  late EnergyLevel _energyLevel;
  DateTime? _scheduledAt;
  bool _hourlyReminder = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.activityToEdit?.name ?? '',
    );
    final initialDuration = widget.activityToEdit?.durationMinutes ?? 0;
    _durationController = TextEditingController(
      text: initialDuration > 0 ? initialDuration.toString() : '',
    );
    _energyLevel = widget.activityToEdit?.energyLevel ?? EnergyLevel.medium;
    _scheduledAt = widget.activityToEdit?.scheduledAt;
    _hourlyReminder = widget.activityToEdit?.hourlyReminder ?? false;
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final initial = _scheduledAt ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;

    HapticFeedback.selectionClick();
    setState(() {
      _scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }
    setState(() {
      _isSaving = true;
    });
    final ok = await widget.onSave(
      _nameController.text.trim(),
      int.parse(_durationController.text.trim()),
      _energyLevel,
      _scheduledAt,
      _scheduledAt != null && _hourlyReminder,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() {
        _isSaving = false;
      });
      _sheetMessengerKey.currentState?.clearSnackBars();
      _sheetMessengerKey.currentState?.showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
          content: Text(
            widget.activityToEdit == null
                ? 'Gagal menambahkan aktivitas. Silakan coba lagi.'
                : 'Gagal menyimpan perubahan aktivitas. Silakan coba lagi.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final isDark = brightness == Brightness.dark;
    final isEdit = widget.activityToEdit != null;
    final selectedDuration = int.tryParse(_durationController.text.trim());
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    final ink = AppTheme.inkColor(brightness);

    return ScaffoldMessenger(
      key: _sheetMessengerKey,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _isSaving ? null : () => Navigator.pop(context),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    maxHeight: maxHeight,
                  ),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(26),
                    ),
                    child: Material(
                      color: AppTheme.cardSurface(brightness),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(
                            height: 112,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                _HeroBackdrop(brightness: brightness),
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    10,
                                    12,
                                    12,
                                  ),
                                  child: Column(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          IconButton(
                                            onPressed: _isSaving
                                                ? null
                                                : () => Navigator.pop(context),
                                            style: IconButton.styleFrom(
                                              backgroundColor: Colors.white
                                                  .withValues(alpha: 0.18),
                                              foregroundColor: Colors.white,
                                              minimumSize: const Size(38, 38),
                                              padding: EdgeInsets.zero,
                                            ),
                                            icon: const Icon(
                                              Icons.chevron_left_rounded,
                                            ),
                                            tooltip: 'Tutup',
                                          ),
                                          Expanded(
                                            child: Text(
                                              isEdit
                                                  ? 'Edit Aktivitas'
                                                  : 'Tambah Aktivitas',
                                              textAlign: TextAlign.center,
                                              style: theme
                                                  .textTheme.titleMedium
                                                  ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          if (widget.onOpenVoiceInput != null)
                                            IconButton(
                                              key: const Key(
                                                'voice_input_button',
                                              ),
                                              onPressed: _isSaving
                                                  ? null
                                                  : widget.onOpenVoiceInput,
                                              style: IconButton.styleFrom(
                                                backgroundColor: Colors.white
                                                    .withValues(alpha: 0.18),
                                                foregroundColor: Colors.white,
                                                minimumSize: const Size(38, 38),
                                                padding: EdgeInsets.zero,
                                              ),
                                              icon: const Icon(
                                                Icons.mic_rounded,
                                              ),
                                              tooltip: 'Input Suara',
                                            )
                                          else
                                            const SizedBox(width: 38),
                                        ],
                                      ),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.baseline,
                                        textBaseline: TextBaseline.alphabetic,
                                        children: [
                                          Text(
                                            selectedDuration != null &&
                                                    selectedDuration > 0
                                                ? '$selectedDuration'
                                                : '0',
                                            style: theme
                                                .textTheme.headlineMedium
                                                ?.copyWith(
                                              fontSize: 32,
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontFamily: 'monospace',
                                              letterSpacing: -0.8,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'mnt target',
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              color: Colors.white
                                                  .withValues(alpha: 0.86),
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Flexible(
                            child: SingleChildScrollView(
                              padding:
                                  const EdgeInsets.fromLTRB(18, 14, 18, 10),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Preset Durasi',
                                      style: theme.textTheme.labelLarge
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    GridView.builder(
                                      itemCount: _durationPresets.length,
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          const SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: 3,
                                        mainAxisSpacing: 8,
                                        crossAxisSpacing: 8,
                                        mainAxisExtent: 60,
                                      ),
                                      itemBuilder: (context, index) {
                                        final preset = _durationPresets[index];
                                        final selected =
                                            selectedDuration == preset.minutes;
                                        return InkWell(
                                          key: Key(
                                            'preset_${preset.minutes}_min',
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          onTap: () {
                                            HapticFeedback.selectionClick();
                                            setState(() {
                                              _durationController.text =
                                                  preset.minutes.toString();
                                            });
                                          },
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 150,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? (isDark
                                                      ? Colors.white
                                                      : ink)
                                                  : AppTheme.canvasSurface(
                                                      brightness,
                                                    ),
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              border: Border.all(
                                                color: selected
                                                    ? (isDark
                                                        ? Colors.white
                                                        : ink)
                                                    : AppTheme.cardBorder(
                                                        brightness,
                                                      ),
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Icon(
                                                  preset.icon,
                                                  size: 18,
                                                  color: selected
                                                      ? (isDark
                                                          ? const Color(
                                                              0xFF0A0B0F,
                                                            )
                                                          : Colors.white)
                                                      : colorScheme.primary,
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${preset.minutes} mnt',
                                                  style: theme
                                                      .textTheme.labelMedium
                                                      ?.copyWith(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    fontFamily: 'monospace',
                                                    color: selected
                                                        ? (isDark
                                                            ? const Color(
                                                                0xFF0A0B0F,
                                                              )
                                                            : Colors.white)
                                                        : ink,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _nameController,
                                      autofocus: !isEdit,
                                      textInputAction: TextInputAction.next,
                                      decoration: const InputDecoration(
                                        labelText: 'Nama Aktivitas',
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Nama tidak boleh kosong';
                                        }
                                        if (value.trim().length >
                                            Activity.maxNameLength) {
                                          return 'Nama maksimal ${Activity.maxNameLength} karakter';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    TextFormField(
                                      controller: _durationController,
                                      textInputAction: TextInputAction.done,
                                      keyboardType: TextInputType.number,
                                      onChanged: (_) => setState(() {}),
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: const InputDecoration(
                                        labelText: 'Durasi (menit)',
                                        helperText:
                                            'Rentang 1–${Activity.maxDurationMinutes} menit',
                                      ),
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Durasi tidak boleh kosong';
                                        }
                                        final parsed =
                                            int.tryParse(value.trim());
                                        if (parsed == null ||
                                            parsed <= 0 ||
                                            parsed >
                                                Activity.maxDurationMinutes) {
                                          return 'Durasi harus antara 1 dan ${Activity.maxDurationMinutes}';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      'Tingkat Energi',
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: EnergyLevel.values.map((level) {
                                        final selected = _energyLevel == level;
                                        return Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              right: level == EnergyLevel.high
                                                  ? 0
                                                  : 8,
                                            ),
                                            child: InkWell(
                                              key: Key(
                                                'energy_${level.name}',
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                setState(() {
                                                  _energyLevel = level;
                                                });
                                              },
                                              child: AnimatedContainer(
                                                duration: const Duration(
                                                  milliseconds: 140,
                                                ),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 7,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? (isDark
                                                          ? Colors.white
                                                          : ink)
                                                      : AppTheme.canvasSurface(
                                                          brightness,
                                                        ),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: selected
                                                        ? (isDark
                                                            ? Colors.white
                                                            : ink)
                                                        : AppTheme.cardBorder(
                                                            brightness,
                                                          ),
                                                  ),
                                                ),
                                                child: Text(
                                                  level.label,
                                                  textAlign: TextAlign.center,
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                    color: selected
                                                        ? (isDark
                                                            ? const Color(
                                                                0xFF0A0B0F,
                                                              )
                                                            : Colors.white)
                                                        : ink,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            key: const Key(
                                              'pick_schedule_button',
                                            ),
                                            onPressed: _isSaving
                                                ? null
                                                : _pickSchedule,
                                            icon: const Icon(
                                              Icons.calendar_today_outlined,
                                              size: 16,
                                            ),
                                            label: Text(
                                              _scheduledAt != null
                                                  ? formatActivitySchedule(
                                                      _scheduledAt!,
                                                    )
                                                  : 'Atur Jadwal (opsional)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                        if (_scheduledAt != null) ...[
                                          const SizedBox(width: 6),
                                          IconButton(
                                            key: const Key(
                                              'clear_schedule_button',
                                            ),
                                            tooltip: 'Hapus jadwal',
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              setState(() {
                                                _scheduledAt = null;
                                                _hourlyReminder = false;
                                              });
                                            },
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (_scheduledAt != null)
                                      SwitchListTile(
                                        key: const Key(
                                          'hourly_reminder_switch',
                                        ),
                                        contentPadding: EdgeInsets.zero,
                                        dense: true,
                                        title: Text(
                                          'Pengingat tiap jam',
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        value: _hourlyReminder,
                                        onChanged: (value) {
                                          setState(() {
                                            _hourlyReminder = value;
                                          });
                                        },
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                            decoration: BoxDecoration(
                              color: AppTheme.cardSurface(brightness),
                              border: Border(
                                top: BorderSide(
                                  color: AppTheme.cardBorder(brightness),
                                ),
                              ),
                            ),
                            child: SafeArea(
                              top: false,
                              child: Row(
                                children: [
                                  TextButton(
                                    onPressed: _isSaving
                                        ? null
                                        : () => Navigator.pop(context),
                                    child: const Text('Batal'),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: _isSaving ? null : _submit,
                                      child: const Text('Simpan'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
