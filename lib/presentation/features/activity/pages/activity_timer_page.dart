import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/services/activity_timer.dart';
import '../../../../domain/services/micro_mission_service.dart';
import '../../notifications/providers/notification_notifier.dart';
import '../providers/activity_notifier.dart';
import '../widgets/animated_hourglass.dart';
import '../widgets/micro_mission_sheet.dart';

class ActivityTimerPage extends ConsumerStatefulWidget {
  final String activityId;
  final bool initialMicroMode;
  final String? microStepTitle;

  const ActivityTimerPage({
    super.key,
    required this.activityId,
    this.initialMicroMode = false,
    this.microStepTitle,
  });

  @override
  ConsumerState<ActivityTimerPage> createState() => _ActivityTimerPageState();
}

class _ActivityTimerPageState extends ConsumerState<ActivityTimerPage>
    with WidgetsBindingObserver {
  Timer? _ticker;
  late bool _microMode;

  @override
  void initState() {
    super.initState();
    _microMode = widget.initialMicroMode;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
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

  Activity? _findActivity(List<Activity> activities) {
    for (final activity in activities) {
      if (activity.id == widget.activityId) {
        return activity;
      }
    }
    return null;
  }

  Future<void> _pickReminder(BuildContext context, Activity activity) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null || !context.mounted) {
      return;
    }
    final now = DateTime.now();
    var scheduledAt = DateTime(
      now.year,
      now.month,
      now.day,
      picked.hour,
      picked.minute,
    );
    if (!scheduledAt.isAfter(now)) {
      scheduledAt = scheduledAt.add(const Duration(days: 1));
    }

    final ok = await ref
        .read(notificationControllerProvider)
        .scheduleReminder(activity: activity, scheduledAt: scheduledAt);
    if (!context.mounted) {
      return;
    }
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Pengingat dijadwalkan pukul $hh:$mm'
              : 'Izin notifikasi belum diaktifkan',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activitiesAsync = ref.watch(activityNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Timer Aktivitas')),
      body: activitiesAsync.when(
        data: (activities) {
          final activity = _findActivity(activities);
          if (activity == null) {
            _syncTicker(false);
            return const Center(child: Text('Aktivitas tidak ditemukan'));
          }

          final isRunning = activity.status == ActivityStatus.inProgress;
          _syncTicker(isRunning);

          final now = DateTime.now();
          final targetOverride = _microMode
              ? MicroMissionService.microDurationMinutes
              : null;
          final elapsed = ActivityTimerLogic.elapsed(activity, now: now);
          final remaining = ActivityTimerLogic.remaining(
            activity,
            now: now,
            targetMinutesOverride: targetOverride,
          );
          final isOvertime = ActivityTimerLogic.isOvertime(
            activity,
            now: now,
            targetMinutesOverride: targetOverride,
          );
          final overtime = ActivityTimerLogic.overtime(
            activity,
            now: now,
            targetMinutesOverride: targetOverride,
          );
          final progress = ActivityTimerLogic.progress(
            activity,
            now: now,
            targetMinutesOverride: targetOverride,
          );

          final displayText = isOvertime
              ? '+${ActivityTimerLogic.formatDuration(overtime)}'
              : ActivityTimerLogic.formatDuration(remaining);

          final colorScheme = Theme.of(context).colorScheme;
          final ringColor =
              isOvertime ? colorScheme.error : colorScheme.primary;
          final notifier = ref.read(activityNotifierProvider.notifier);

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Hero(
                    tag: 'activity_title_${activity.id}',
                    child: Material(
                      type: MaterialType.transparency,
                      child: Text(
                        activity.name,
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.center,
                    children: [
                      Chip(
                        key: const Key('timer_status_chip'),
                        label: Text(activity.status.label),
                      ),
                      if (_microMode)
                        const Chip(
                          key: Key('timer_micro_chip'),
                          avatar: Icon(Icons.bolt_rounded, size: 16),
                          label: Text('Misi 2 Menit'),
                        ),
                    ],
                  ),
                  if (_microMode &&
                      widget.microStepTitle != null &&
                      widget.microStepTitle!.trim().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      widget.microStepTitle!.trim(),
                      key: const Key('timer_micro_step_label'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 10,
                          color: ringColor,
                          backgroundColor: colorScheme.surfaceContainerHighest,
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AnimatedHourglass(
                                key: const Key('timer_hourglass'),
                                size: 54,
                                color: ringColor,
                                isRunning: isRunning,
                                isPaused:
                                    activity.status == ActivityStatus.paused,
                                staticFill: (isRunning ||
                                        activity.status ==
                                            ActivityStatus.paused)
                                    ? null
                                    : progress,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isOvertime ? 'Melewati Target' : 'Sisa Waktu',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                displayText,
                                key: const Key('timer_display'),
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(
                                      color: ringColor,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 24,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      Text(
                        _microMode
                            ? 'Target misi: ${MicroMissionService.microDurationMinutes} menit (sesi penuh ${activity.durationMinutes} mnt)'
                            : 'Target: ${activity.durationMinutes} menit',
                      ),
                      Text(
                        'Berjalan: ${ActivityTimerLogic.formatDuration(elapsed)}',
                      ),
                      if (activity.actualDurationMinutes != null)
                        Text(
                          'Aktual: ${activity.actualDurationMinutes} menit',
                        ),
                    ],
                  ),
                  if (isRunning && !isOvertime) ...[
                    const SizedBox(height: 12),
                    Builder(
                      builder: (context) {
                        final endAt = now.add(remaining).toLocal();
                        final hh = endAt.hour.toString().padLeft(2, '0');
                        final mm = endAt.minute.toString().padLeft(2, '0');
                        return Text(
                          'Alarm selesai otomatis pukul $hh:$mm',
                          key: const Key('auto_alarm_hint'),
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        );
                      },
                    ),
                  ] else if (activity.status == ActivityStatus.paused) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Timer dijeda • alarm selesai dijeda',
                      key: const Key('auto_alarm_hint'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                  if (_microMode && isOvertime) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Misi 2 menit tercapai. Lanjutkan sesi penuh atau selesai sekarang.',
                      key: const Key('micro_completed_hint'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      if (_microMode && !activity.isDone)
                        isOvertime
                            ? FilledButton.icon(
                                key: const Key('micro_continue_full_button'),
                                onPressed: () =>
                                    setState(() => _microMode = false),
                                icon: const Icon(Icons.open_in_full_rounded),
                                label: const Text('Lanjut Sesi Penuh'),
                              )
                            : OutlinedButton.icon(
                                key: const Key('micro_continue_full_button'),
                                onPressed: () =>
                                    setState(() => _microMode = false),
                                icon: const Icon(Icons.open_in_full_rounded),
                                label: const Text('Lanjut Sesi Penuh'),
                              ),
                      if (activity.status == ActivityStatus.planned ||
                          activity.status == ActivityStatus.cancelled)
                        FilledButton.icon(
                          key: const Key('timer_start_button'),
                          onPressed: () => notifier.startActivity(activity),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Mulai'),
                        ),
                      if (activity.status == ActivityStatus.inProgress)
                        FilledButton.icon(
                          key: const Key('timer_pause_button'),
                          onPressed: () => notifier.pauseActivity(activity),
                          icon: const Icon(Icons.pause),
                          label: const Text('Jeda'),
                        ),
                      if (activity.status == ActivityStatus.paused)
                        FilledButton.icon(
                          key: const Key('timer_resume_button'),
                          onPressed: () => notifier.resumeActivity(activity),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Lanjutkan'),
                        ),
                      if (activity.status == ActivityStatus.inProgress ||
                          activity.status == ActivityStatus.paused)
                        FilledButton.tonalIcon(
                          key: const Key('timer_finish_button'),
                          onPressed: () => notifier.finishActivity(activity),
                          icon: const Icon(Icons.check),
                          label: const Text('Selesai'),
                        ),
                      if (!_microMode &&
                          !activity.isDone &&
                          activity.durationMinutes >
                              MicroMissionService.microDurationMinutes)
                        OutlinedButton.icon(
                          key: const Key('timer_shrink_button'),
                          onPressed: () => showMicroMissionSheet(
                            context,
                            activity: activity,
                          ),
                          icon: const Icon(Icons.bolt_rounded),
                          label: const Text('Mulai 2 Menit'),
                        ),
                      if (activity.status != ActivityStatus.planned ||
                          activity.elapsedSeconds > 0)
                        OutlinedButton.icon(
                          key: const Key('timer_reset_button'),
                          onPressed: () => notifier.resetActivity(activity),
                          icon: const Icon(Icons.replay),
                          label: const Text('Reset'),
                        ),
                      if (!activity.isDone)
                        OutlinedButton.icon(
                          key: const Key('timer_reminder_button'),
                          onPressed: () => _pickReminder(context, activity),
                          icon: const Icon(Icons.notifications_outlined),
                          label: const Text('Pengingat'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Terjadi kesalahan: $err')),
      ),
    );
  }
}
