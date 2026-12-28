import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/ringtone_settings.dart';
import '../../../../domain/services/activity_backup_service.dart';
import '../../../../domain/services/energy_sync_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../auth/providers/auth_notifier.dart';
import '../../sync/providers/sync_notifier.dart';
import '../providers/energy_profile_notifier.dart';
import '../providers/ringtone_notifier.dart';
import '../providers/settings_notifier.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _showExportDialog(BuildContext context, WidgetRef ref) async {
    final activities =
        ref.read(activityNotifierProvider).value ?? const [];
    final themeMode =
        ref.read(themeModeProvider).value ?? ThemeMode.system;

    final jsonOutput = ActivityBackupService.exportToJson(
      activities: activities,
      themeMode: serializeThemeMode(themeMode),
    );

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Ekspor Cadangan JSON'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: SelectableText(
                jsonOutput,
                key: const Key('export_json_text'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
            FilledButton.icon(
              key: const Key('copy_json_button'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: jsonOutput));
                if (dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Cadangan JSON disalin ke clipboard'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Salin JSON'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showImportDialog(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _ImportJsonDialog(
        onImport: (payload) async {
          await ref
              .read(activityNotifierProvider.notifier)
              .importActivities(payload.activities);
          if (payload.themeMode != null) {
            await ref
                .read(themeModeProvider.notifier)
                .setThemeMode(parseThemeMode(payload.themeMode));
          }
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${payload.activities.length} aktivitas berhasil diimpor',
                ),
              ),
            );
          }
        },
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Hapus Akun Permanen?'),
          content: const Text(
            'Akun Supabase beserta seluruh aktivitas, profil, dan riwayat tracking yang tersinkron di cloud akan dihapus permanen. Data lokal di perangkat tetap tersimpan sampai aplikasi dihapus.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('confirm_delete_account_button'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Hapus Akun'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final ok = await ref.read(authStateProvider.notifier).deleteAccount();
    if (!context.mounted) {
      return;
    }
    if (!ok) {
      final error = ref.read(authStateProvider).errorMessage ??
          'Gagal menghapus akun. Silakan coba lagi.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Akun cloud berhasil dihapus.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeModeAsync = ref.watch(themeModeProvider);
    final currentMode = themeModeAsync.value ?? ThemeMode.system;
    final energyProfile = ref.watch(energyProfileProvider).value ??
        EnergyProfile.preset(EnergyProfileType.morningLark);
    final smartReorderEnabled =
        ref.watch(smartReorderEnabledProvider).value ?? false;
    final authState = ref.watch(authStateProvider);
    final syncState = ref.watch(syncControllerProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Akun',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (authState.isAuthenticated) ...[
            ListTile(
              key: const Key('account_status_tile'),
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(authState.user!.displayName ?? authState.user!.email),
              subtitle: Text(authState.user!.email),
              trailing: TextButton(
                key: const Key('sign_out_button'),
                onPressed: authState.isSubmitting
                    ? null
                    : () => ref.read(authStateProvider.notifier).signOut(),
                child: const Text('Keluar'),
              ),
            ),
            ListTile(
              key: const Key('sync_status_tile'),
              leading: const Icon(Icons.sync),
              title: Text(
                syncState.isSyncing
                    ? 'Menyinkronkan...'
                    : 'Sinkronisasi Cloud',
              ),
              subtitle: Text(
                syncState.errorMessage ??
                    syncState.statusMessage ??
                    '${syncState.pendingCount} perubahan menunggu sync',
              ),
              trailing: TextButton(
                key: const Key('sync_now_button'),
                onPressed: syncState.isSyncing
                    ? null
                    : () => ref.read(syncControllerProvider.notifier).syncNow(),
                child: const Text('Sinkron'),
              ),
            ),
            ListTile(
              key: const Key('delete_account_tile'),
              leading: Icon(
                Icons.delete_forever_outlined,
                color: Theme.of(context).colorScheme.error,
              ),
              title: Text(
                'Hapus Akun',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              subtitle: const Text(
                'Hapus akun Supabase dan seluruh data cloud secara permanen',
              ),
              onTap: authState.isSubmitting
                  ? null
                  : () => _confirmDeleteAccount(context, ref),
            ),
          ] else
            ListTile(
              key: const Key('account_status_tile'),
              leading: const Icon(Icons.offline_bolt_outlined),
              title: const Text('Mode Tamu (Offline)'),
              subtitle: const Text('Masuk atau daftar untuk sinkronisasi cloud'),
              trailing: TextButton(
                key: const Key('open_auth_button'),
                onPressed: () => context.push('/auth'),
                child: const Text('Masuk'),
              ),
            ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'Tampilan',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          SegmentedButton<ThemeMode>(
            key: const Key('theme_mode_selector'),
            segments: const [
              ButtonSegment<ThemeMode>(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto),
                label: Text('Sistem'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode),
                label: Text('Terang'),
              ),
              ButtonSegment<ThemeMode>(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode),
                label: Text('Gelap'),
              ),
            ],
            selected: {currentMode},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(selection.first);
              }
            },
          ),
          const SizedBox(height: 24),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'Cadangan Data',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ListTile(
            key: const Key('export_json_tile'),
            leading: const Icon(Icons.upload_file_outlined),
            title: const Text('Ekspor JSON'),
            subtitle: const Text('Lihat dan salin seluruh data ke format JSON'),
            onTap: () => _showExportDialog(context, ref),
          ),
          ListTile(
            key: const Key('import_json_tile'),
            leading: const Icon(Icons.download_outlined),
            title: const Text('Impor JSON'),
            subtitle: const Text('Pulihkan aktivitas dari teks cadangan JSON'),
            onTap: () => _showImportDialog(context, ref),
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text(
            'Profil Energi',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            energyProfile.type.description,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<EnergyProfileType>(
            key: const Key('energy_profile_selector'),
            segments: const [
              ButtonSegment<EnergyProfileType>(
                value: EnergyProfileType.morningLark,
                label: Text('Morning Lark'),
              ),
              ButtonSegment<EnergyProfileType>(
                value: EnergyProfileType.nightOwl,
                label: Text('Night Owl'),
              ),
              ButtonSegment<EnergyProfileType>(
                value: EnergyProfileType.custom,
                label: Text('Kustom'),
              ),
            ],
            selected: {energyProfile.type},
            onSelectionChanged: (selection) {
              if (selection.isNotEmpty) {
                ref
                    .read(energyProfileProvider.notifier)
                    .setProfileType(selection.first);
              }
            },
          ),
          if (energyProfile.type == EnergyProfileType.custom) ...[
            const SizedBox(height: 12),
            ...energyProfile.slots.map((slot) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${slot.label} (${slot.rangeLabel})',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    SegmentedButton<EnergyLevel>(
                      key: Key('custom_slot_${slot.id}'),
                      segments: const [
                        ButtonSegment(
                          value: EnergyLevel.low,
                          label: Text('Rendah'),
                        ),
                        ButtonSegment(
                          value: EnergyLevel.medium,
                          label: Text('Sedang'),
                        ),
                        ButtonSegment(
                          value: EnergyLevel.high,
                          label: Text('Tinggi'),
                        ),
                      ],
                      selected: {slot.energyLevel},
                      onSelectionChanged: (selection) {
                        if (selection.isNotEmpty) {
                          ref
                              .read(energyProfileProvider.notifier)
                              .updateSlotEnergy(slot.id, selection.first);
                        }
                      },
                    ),
                  ],
                ),
              );
            }),
          ],
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('smart_reorder_switch'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Smart Reorder Energi'),
            subtitle: const Text(
              'Urutkan otomatis aktivitas rencana agar cocok dengan energi saat ini',
            ),
            value: smartReorderEnabled,
            onChanged: (value) {
              ref
                  .read(smartReorderEnabledProvider.notifier)
                  .setEnabled(value);
            },
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          const _RingtoneSettingsSection(),
        ],
      ),
    );
  }
}

class _RingtoneSettingsSection extends ConsumerStatefulWidget {
  const _RingtoneSettingsSection();

  @override
  ConsumerState<_RingtoneSettingsSection> createState() =>
      _RingtoneSettingsSectionState();
}

class _RingtoneSettingsSectionState
    extends ConsumerState<_RingtoneSettingsSection> {
  bool _isUploading = false;
  String? _errorMessage;

  Future<void> _pickAndImport() async {
    setState(() {
      _isUploading = true;
      _errorMessage = null;
    });
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: RingtoneSettings.allowedExtensions,
      );
      if (files.isEmpty) {
        return;
      }
      final file = files.first;
      final path = file.path;
      if (path == null || path.trim().isEmpty) {
        setState(() {
          _errorMessage = 'File audio tidak dapat diakses dari perangkat.';
        });
        return;
      }

      final fileSizeBytes = await File(path).length();
      final error = await ref
          .read(ringtoneSettingsProvider.notifier)
          .importCustomRingtone(
            sourcePath: path,
            fileName: file.name,
            fileSizeBytes: fileSizeBytes,
          );
      if (!mounted) return;
      if (error != null) {
        setState(() {
          _errorMessage = error;
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Nada dering "${file.name}" disimpan.')),
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Gagal membuka pemilih file audio.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  Future<void> _preview() async {
    final ok = await ref.read(ringtoneSettingsProvider.notifier).previewCurrent();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pratinjau suara hanya tersedia di perangkat Android.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings =
        ref.watch(ringtoneSettingsProvider).value ?? const RingtoneSettings();
    final colorScheme = Theme.of(context).colorScheme;
    final durationLabel = settings.customDurationMs != null
        ? '${(settings.customDurationMs! / 1000).toStringAsFixed(1)} dtk'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nada Dering Pengingat',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'Berfungsi 100% offline. Suara AI (M3.3 nanti) otomatis fallback ke sini saat offline.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<RingtoneSource>(
          key: const Key('ringtone_source_selector'),
          segments: const [
            ButtonSegment(
              value: RingtoneSource.systemDefault,
              label: Text('Default'),
            ),
            ButtonSegment(
              value: RingtoneSource.appChime,
              label: Text('Aplikasi'),
            ),
            ButtonSegment(
              value: RingtoneSource.customFile,
              label: Text('Upload'),
            ),
          ],
          selected: {settings.source},
          onSelectionChanged: (selection) async {
            if (selection.isEmpty) return;
            final next = selection.first;
            if (next == RingtoneSource.customFile && !settings.hasCustomFile) {
              await _pickAndImport();
              return;
            }
            setState(() {
              _errorMessage = null;
            });
            await ref.read(ringtoneSettingsProvider.notifier).setSource(next);
          },
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('preview_ringtone_button'),
              onPressed: _preview,
              icon: const Icon(Icons.volume_up_outlined),
              label: const Text('Uji Suara'),
            ),
            FilledButton.tonalIcon(
              key: const Key('upload_ringtone_button'),
              onPressed: _isUploading ? null : _pickAndImport,
              icon: const Icon(Icons.upload_file_outlined),
              label: Text(_isUploading ? 'Memeriksa...' : 'Upload Audio'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Batas upload: 1–15 detik • maks 2 MB • MP3, WAV, M4A, OGG.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        if (settings.hasCustomFile) ...[
          const SizedBox(height: 10),
          ListTile(
            key: const Key('custom_ringtone_tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.music_note_outlined),
            title: Text(settings.customFileName ?? 'Audio kustom'),
            subtitle: Text(
              durationLabel != null
                  ? 'Durasi: $durationLabel • tersimpan lokal'
                  : 'Tersimpan lokal di perangkat',
            ),
            trailing: IconButton(
              key: const Key('remove_custom_ringtone_button'),
              tooltip: 'Hapus nada dering kustom',
              icon: const Icon(Icons.delete_outline),
              onPressed: () {
                ref
                    .read(ringtoneSettingsProvider.notifier)
                    .removeCustomRingtone();
              },
            ),
          ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 6),
          Text(
            _errorMessage!,
            key: const Key('ringtone_error_text'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ],
    );
  }
}

class _ImportJsonDialog extends StatefulWidget {
  final Future<void> Function(BackupPayload payload) onImport;

  const _ImportJsonDialog({required this.onImport});

  @override
  State<_ImportJsonDialog> createState() => _ImportJsonDialogState();
}

class _ImportJsonDialogState extends State<_ImportJsonDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorMessage;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData('text/plain');
    if (!mounted || data?.text == null) return;
    setState(() {
      _controller.text = data!.text!;
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    final BackupPayload payload;
    try {
      payload = ActivityBackupService.importFromJson(_controller.text);
    } on FormatException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    await widget.onImport(payload);
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Impor Cadangan JSON'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('import_json_field'),
              controller: _controller,
              maxLines: 8,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
              ),
              decoration: InputDecoration(
                hintText: 'Tempel JSON cadangan di sini...',
                border: const OutlineInputBorder(),
                errorText: _errorMessage,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _isSubmitting ? null : _pasteFromClipboard,
                icon: const Icon(Icons.paste),
                label: const Text('Tempel dari Clipboard'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('confirm_import_button'),
          onPressed: _isSubmitting ? null : _submit,
          child: const Text('Impor'),
        ),
      ],
    );
  }
}
