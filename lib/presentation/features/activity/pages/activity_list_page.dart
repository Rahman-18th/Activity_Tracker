import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/activity_filter.dart';
import '../providers/activity_notifier.dart';

class ActivityListPage extends ConsumerWidget {
  const ActivityListPage({super.key});

  void _showActivityForm(
    BuildContext context,
    WidgetRef ref, {
    Activity? activityToEdit,
  }) {
    final formKey = GlobalKey<FormState>();
    String name = activityToEdit?.name ?? '';
    int duration = activityToEdit?.durationMinutes ?? 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(
            activityToEdit == null ? 'Tambah Aktivitas' : 'Edit Aktivitas',
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(labelText: 'Nama Aktivitas'),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama tidak boleh kosong';
                    }
                    if (value.trim().length > Activity.maxNameLength) {
                      return 'Nama maksimal ${Activity.maxNameLength} karakter';
                    }
                    return null;
                  },
                  onSaved: (value) {
                    name = value!.trim();
                  },
                ),
                TextFormField(
                  initialValue: duration > 0 ? duration.toString() : '',
                  decoration:
                      const InputDecoration(labelText: 'Durasi (menit)'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Durasi tidak boleh kosong';
                    }
                    final parsed = int.tryParse(value.trim());
                    if (parsed == null ||
                        parsed <= 0 ||
                        parsed > Activity.maxDurationMinutes) {
                      return 'Durasi harus antara 1 dan ${Activity.maxDurationMinutes}';
                    }
                    return null;
                  },
                  onSaved: (value) {
                    duration = int.parse(value!.trim());
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  formKey.currentState!.save();
                  if (activityToEdit == null) {
                    ref
                        .read(activityNotifierProvider.notifier)
                        .addActivity(name, duration);
                  } else {
                    ref
                        .read(activityNotifierProvider.notifier)
                        .updateActivity(
                          activityToEdit.copyWith(
                            name: name,
                            durationMinutes: duration,
                          ),
                        );
                  }
                  Navigator.pop(context);
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }

  void _toggleDone(WidgetRef ref, Activity activity, bool nextDone) {
    final notifier = ref.read(activityNotifierProvider.notifier);
    if (nextDone) {
      if (activity.status == ActivityStatus.inProgress ||
          activity.status == ActivityStatus.paused) {
        notifier.finishActivity(activity);
      } else {
        notifier.updateActivity(activity.copyWith(isDone: true));
      }
    } else {
      notifier.updateActivity(activity.copyWith(isDone: false));
    }
  }

  void _deleteActivity(BuildContext context, WidgetRef ref, Activity activity) {
    ref.read(activityNotifierProvider.notifier).deleteActivity(activity.id);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Aktivitas "${activity.name}" dihapus'),
        action: SnackBarAction(
          label: 'Batal',
          onPressed: () {
            ref
                .read(activityNotifierProvider.notifier)
                .restoreActivity(activity);
          },
        ),
      ),
    );
  }

  String _emptyMessage(ActivityFilter filter, bool hasAnyActivity) {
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

  String _buildSubtitle(Activity activity) {
    final parts = <String>['${activity.durationMinutes} menit'];
    if (activity.status == ActivityStatus.inProgress ||
        activity.status == ActivityStatus.paused ||
        activity.status == ActivityStatus.cancelled) {
      parts.add(activity.status.label);
    }
    if (activity.actualDurationMinutes != null) {
      parts.add('Aktual: ${activity.actualDurationMinutes} menit');
    }
    return parts.join(' • ');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activitiesAsync = ref.watch(activityNotifierProvider);
    final selectedFilter = ref.watch(activityFilterProvider);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Jadwal Aktivitas'),
        actions: [
          IconButton(
            key: const Key('analytics_button'),
            icon: const Icon(Icons.analytics_outlined),
            tooltip: 'Analitik & Streak',
            onPressed: () => context.push('/analytics'),
          ),
          IconButton(
            key: const Key('settings_button'),
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Pengaturan',
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: ActivityFilter.values.map((filter) {
                final isSelected = selectedFilter == filter;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('filter_${filter.name}'),
                    label: Text(filter.label),
                    selected: isSelected,
                    onSelected: (_) {
                      ref
                          .read(activityFilterProvider.notifier)
                          .setFilter(filter);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: activitiesAsync.when(
              data: (allActivities) {
                final filtered =
                    allActivities.where(selectedFilter.matches).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      _emptyMessage(selectedFilter, allActivities.isNotEmpty),
                    ),
                  );
                }

                final groups = groupActivitiesByDate(filtered);
                final entries = <Object>[];
                for (final group in groups) {
                  entries.add(group.date);
                  entries.addAll(group.activities);
                }

                return ListView.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    if (entry is DateTime) {
                      return Padding(
                        key: Key(
                          'date_header_${entry.year}_${entry.month}_${entry.day}',
                        ),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                        child: Text(
                          formatActivityDateHeader(entry),
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      );
                    }

                    final activity = entry as Activity;
                    final isStruck = activity.isDone ||
                        activity.status == ActivityStatus.cancelled;

                    return Dismissible(
                      key: Key(activity.id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        color: Colors.red,
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (direction) {
                        _deleteActivity(context, ref, activity);
                      },
                      child: ListTile(
                        key: Key('tile_${activity.id}'),
                        leading: Checkbox(
                          value: activity.isDone,
                          onChanged: (value) {
                            _toggleDone(ref, activity, value ?? false);
                          },
                        ),
                        title: Text(
                          activity.name,
                          style: isStruck
                              ? const TextStyle(
                                  decoration: TextDecoration.lineThrough,
                                )
                              : null,
                        ),
                        subtitle: Text(_buildSubtitle(activity)),
                        onTap: () {
                          _toggleDone(ref, activity, !activity.isDone);
                        },
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('timer_${activity.id}'),
                              icon: Icon(
                                activity.status == ActivityStatus.inProgress
                                    ? Icons.timer
                                    : Icons.timer_outlined,
                                color: activity.status ==
                                        ActivityStatus.inProgress
                                    ? colorScheme.primary
                                    : null,
                              ),
                              tooltip: 'Timer',
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  context.push('/timer/${activity.id}'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit),
                              tooltip: 'Edit',
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _showActivityForm(
                                context,
                                ref,
                                activityToEdit: activity,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              tooltip: 'Hapus',
                              visualDensity: VisualDensity.compact,
                              onPressed: () =>
                                  _deleteActivity(context, ref, activity),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) =>
                  Center(child: Text('Terjadi kesalahan: $err')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_activity_fab'),
        onPressed: () => _showActivityForm(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}
