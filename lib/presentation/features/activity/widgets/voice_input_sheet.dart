import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/repositories/speech_input_service.dart';
import '../../../../domain/services/voice_activity_parser.dart';
import '../../ai/providers/ai_assistant_notifier.dart';
import '../providers/activity_notifier.dart';

Future<void> showVoiceInputSheet(BuildContext context) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _VoiceInputSheet(),
  );
}

class _VoiceInputSheet extends ConsumerStatefulWidget {
  const _VoiceInputSheet();

  @override
  ConsumerState<_VoiceInputSheet> createState() => _VoiceInputSheetState();
}

class _VoiceInputSheetState extends ConsumerState<_VoiceInputSheet> {
  final TextEditingController _transcriptController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _durationController = TextEditingController();

  late final SpeechInputService _speechService;
  bool _isListening = false;
  bool _isParsing = false;
  bool _isSaving = false;
  String? _speechError;
  ParsedActivityDraft? _draft;
  EnergyLevel _energyLevel = EnergyLevel.medium;
  DateTime? _scheduledAt;
  bool _hourlyReminder = false;

  @override
  void initState() {
    super.initState();
    _speechService = ref.read(speechInputServiceProvider);
  }

  @override
  void dispose() {
    _speechService.cancel();
    _transcriptController.dispose();
    _nameController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _speechService.stopListening();
      if (mounted) {
        setState(() => _isListening = false);
      }
      return;
    }

    setState(() {
      _speechError = null;
      _isListening = true;
    });

    await _speechService.startListening(
      onResult: (transcript, isFinal) {
        if (!mounted) {
          return;
        }
        setState(() {
          _transcriptController.text = transcript;
          _transcriptController.selection = TextSelection.fromPosition(
            TextPosition(offset: transcript.length),
          );
          if (isFinal) {
            _isListening = false;
          }
        });
      },
      onError: (message) {
        if (!mounted) {
          return;
        }
        setState(() {
          _isListening = false;
          _speechError = message;
        });
      },
    );
  }

  Future<void> _parseTranscript() async {
    final text = _transcriptController.text.trim();
    if (text.isEmpty || _isParsing) {
      setState(() {
        _speechError = 'Ucapkan atau ketik aktivitas terlebih dahulu.';
      });
      return;
    }

    if (_isListening) {
      await _speechService.stopListening();
    }

    setState(() {
      _isListening = false;
      _isParsing = true;
      _speechError = null;
    });

    final parsed = await ref
        .read(aiAssistantCoordinatorProvider)
        .parseActivity(transcript: text);

    if (!mounted) {
      return;
    }
    setState(() {
      _isParsing = false;
      _draft = parsed;
      _nameController.text = parsed.name;
      _durationController.text = parsed.durationMinutes.toString();
      _energyLevel = parsed.energyLevel;
      _scheduledAt = parsed.scheduledAt;
      _hourlyReminder = parsed.hourlyReminder;
    });
  }

  Future<void> _confirmAndSave() async {
    if (_isSaving || _draft == null) {
      return;
    }
    final name = _nameController.text.trim();
    final duration = int.tryParse(_durationController.text.trim());
    if (name.isEmpty || name.length > Activity.maxNameLength) {
      setState(() {
        _speechError =
            'Nama aktivitas wajib diisi (1 sampai ${Activity.maxNameLength} karakter).';
      });
      return;
    }
    if (duration == null ||
        duration <= 0 ||
        duration > Activity.maxDurationMinutes) {
      setState(() {
        _speechError =
            'Durasi harus antara 1 dan ${Activity.maxDurationMinutes} menit.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _speechError = null;
    });

    final ok = await ref.read(activityNotifierProvider.notifier).addActivity(
          name,
          duration,
          energyLevel: _energyLevel,
          scheduledAt: _scheduledAt,
          hourlyReminder: _scheduledAt != null && _hourlyReminder,
        );

    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() {
        _isSaving = false;
        _speechError = 'Gagal menyimpan aktivitas. Silakan coba lagi.';
      });
      return;
    }

    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(content: Text('Aktivitas "$name" ditambahkan ($duration mnt)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        key: const Key('voice_input_sheet'),
        decoration: BoxDecoration(
          color: AppTheme.cardSurface(brightness),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: AppTheme.cardBorder(brightness))),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.cardBorder(brightness),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Input Suara & AI',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  'Contoh: "Belajar Flutter 45 menit besok malam"',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('voice_transcript_field'),
                  controller: _transcriptController,
                  maxLines: 3,
                  minLines: 2,
                  maxLength: 500,
                  decoration: InputDecoration(
                    labelText: 'Transkrip aktivitas',
                    hintText: 'Tekan mikrofon atau ketik kalimat natural',
                    suffixIcon: IconButton(
                      key: const Key('voice_record_button'),
                      tooltip: _isListening ? 'Berhenti merekam' : 'Rekam suara',
                      onPressed: _toggleListening,
                      icon: Icon(
                        _isListening ? Icons.stop_circle_rounded : Icons.mic_rounded,
                        color: _isListening
                            ? colorScheme.error
                            : colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                if (_isListening) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Mendengarkan ucapan...',
                    key: const Key('voice_listening_status'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (_speechError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _speechError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton.icon(
                  key: const Key('voice_parse_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: _isParsing ? null : _parseTranscript,
                  icon: _isParsing
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.auto_awesome_outlined),
                  label: Text(
                    _isParsing ? 'Memproses...' : 'Susun Aktivitas',
                  ),
                ),
                if (_draft != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    key: const Key('voice_preview_card'),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.canvasSurface(brightness),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppTheme.cardBorder(brightness),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Preview sebelum disimpan',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.trackSurface(brightness),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                _draft!.source == VoiceParseSource.ai
                                    ? 'AI'
                                    : 'Parser lokal',
                                key: const Key('voice_parse_source_badge'),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_draft!.fallbackNotice != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _draft!.fallbackNotice!,
                            key: const Key('voice_fallback_notice'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('voice_preview_name_field'),
                          controller: _nameController,
                          maxLength: Activity.maxNameLength,
                          decoration: const InputDecoration(
                            labelText: 'Nama Aktivitas',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          key: const Key('voice_preview_duration_field'),
                          controller: _durationController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Durasi (menit)',
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: EnergyLevel.values.map((level) {
                            return ChoiceChip(
                              label: Text('Energi ${level.label}'),
                              selected: _energyLevel == level,
                              onSelected: (_) =>
                                  setState(() => _energyLevel = level),
                            );
                          }).toList(),
                        ),
                        if (_scheduledAt != null) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Icon(
                                Icons.event_outlined,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Jadwal: ${formatActivitySchedule(_scheduledAt!)}${_hourlyReminder ? ' (pengingat tiap jam)' : ''}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus jadwal',
                                icon: const Icon(Icons.close, size: 16),
                                onPressed: () => setState(() {
                                  _scheduledAt = null;
                                  _hourlyReminder = false;
                                }),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('voice_confirm_save_button'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                          onPressed: _isSaving ? null : _confirmAndSave,
                          icon: const Icon(Icons.check_rounded),
                          label: Text(
                            _isSaving ? 'Menyimpan...' : 'Simpan Aktivitas',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
