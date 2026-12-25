import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../domain/services/activity_backup_service.dart';
import '../../activity/providers/activity_notifier.dart';
import '../../auth/providers/auth_notifier.dart';
import '../../sync/providers/sync_notifier.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeModeAsync = ref.watch(themeModeProvider);
    final currentMode = themeModeAsync.value ?? ThemeMode.system;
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
        ],
      ),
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
