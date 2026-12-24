import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../activity.dart';
import '../providers/activity_notifier.dart';

class ActivityListPage extends ConsumerWidget {
  const ActivityListPage({super.key});

  void _showActivityForm(BuildContext context, WidgetRef ref, {Activity? activityToEdit}) {
    final formKey = GlobalKey<FormState>();
    String name = activityToEdit?.name ?? '';
    int duration = activityToEdit?.durationMinutes ?? 0;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(activityToEdit == null ? 'Tambah Aktivitas' : 'Edit Aktivitas'),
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
                  decoration: const InputDecoration(labelText: 'Durasi (menit)'),
                  keyboardType: TextInputType.number,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Durasi tidak boleh kosong';
                    }
                    final parsed = int.tryParse(value.trim());
                    if (parsed == null || parsed <= 0 || parsed > Activity.maxDurationMinutes) {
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
                    ref.read(activityNotifierProvider.notifier).addActivity(name, duration);
                  } else {
                    ref.read(activityNotifierProvider.notifier).updateActivity(
                          activityToEdit.copyWith(name: name, durationMinutes: duration),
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activitiesAsync = ref.watch(activityNotifierProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Jadwal Aktivitas')),
      body: activitiesAsync.when(
        data: (activities) {
          if (activities.isEmpty) {
            return const Center(child: Text('Belum ada aktivitas'));
          }
          return ListView.builder(
            itemCount: activities.length,
            itemBuilder: (context, index) {
              final activity = activities[index];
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
                      ref.read(activityNotifierProvider.notifier).updateActivity(
                            activity.copyWith(isDone: value ?? false),
                          );
                    },
                  ),
                  title: Text(
                    activity.name,
                    style: activity.isDone
                        ? const TextStyle(decoration: TextDecoration.lineThrough)
                        : null,
                  ),
                  subtitle: Text('${activity.durationMinutes} menit'),
                  onTap: () {
                    ref.read(activityNotifierProvider.notifier).updateActivity(
                          activity.copyWith(isDone: !activity.isDone),
                        );
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        tooltip: 'Edit',
                        onPressed: () => _showActivityForm(
                          context,
                          ref,
                          activityToEdit: activity,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Hapus',
                        onPressed: () => _deleteActivity(context, ref, activity),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Terjadi kesalahan: $err')),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add_activity_fab'),
        onPressed: () => _showActivityForm(context, ref),
        child: const Icon(Icons.add),
      ),
    );
  }
}
