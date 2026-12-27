import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/services/micro_mission_service.dart';
import '../../ai/providers/ai_assistant_notifier.dart';
import '../providers/activity_notifier.dart';

/// Provider opsional untuk generator misi mikro AI (terhubung ke Edge Function M3.3 bila login).
final microMissionAiGeneratorProvider =
    Provider<MicroMissionAiGenerator?>((ref) {
  final remote = ref.watch(aiAssistantRepositoryProvider);
  if (remote == null) {
    return null;
  }
  return ref.watch(aiAssistantCoordinatorProvider);
});

Future<void> showMicroMissionSheet(
  BuildContext context, {
  required Activity activity,
}) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _MicroMissionSheet(activity: activity),
  );
}

class _MicroMissionSheet extends ConsumerStatefulWidget {
  final Activity activity;

  const _MicroMissionSheet({required this.activity});

  @override
  ConsumerState<_MicroMissionSheet> createState() => _MicroMissionSheetState();
}

class _MicroMissionSheetState extends ConsumerState<_MicroMissionSheet> {
  late MicroMissionPlan _plan;
  int _selectedIndex = 0;
  bool _isStarting = false;
  bool _isGeneratingAi = false;
  String? _aiNotice;

  @override
  void initState() {
    super.initState();
    _plan = MicroMissionService.buildLocalPlan(widget.activity);
  }

  Future<void> _tryGenerateWithAi() async {
    final generator = ref.read(microMissionAiGeneratorProvider);
    if (generator == null || _isGeneratingAi) {
      return;
    }
    setState(() {
      _isGeneratingAi = true;
      _aiNotice = null;
    });
    try {
      final result = await generator.generatePlan(widget.activity);
      if (!mounted) {
        return;
      }
      if (result != null && result.steps.isNotEmpty) {
        setState(() {
          _plan = result;
          _selectedIndex = 0;
        });
      } else {
        setState(() {
          _aiNotice = 'Bantuan AI tidak tersedia, memakai template lokal.';
        });
      }
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _aiNotice = 'Koneksi AI gagal, memakai template lokal.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isGeneratingAi = false;
        });
      }
    }
  }

  Future<void> _startMicroMission() async {
    if (_isStarting) {
      return;
    }
    setState(() => _isStarting = true);

    final selectedStep = _plan.steps[_selectedIndex];
    final ok = await ref
        .read(activityNotifierProvider.notifier)
        .startActivity(widget.activity);

    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() => _isStarting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gagal memulai timer misi 2 menit. Coba lagi.'),
        ),
      );
      return;
    }

    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    final encodedStep = Uri.encodeQueryComponent(selectedStep.title);
    router.push('/timer/${widget.activity.id}?micro=1&step=$encodedStep');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = theme.brightness;
    final hasAiGenerator = ref.watch(microMissionAiGeneratorProvider) != null;
    final isOverdue = MicroMissionService.isOverdue(widget.activity);

    String hintText;
    if (widget.activity.deferCount > 0 && isOverdue) {
      hintText =
          'Sudah ditunda ${widget.activity.deferCount}x dan melewati jadwal. Pecah jadi langkah 2 menit.';
    } else if (widget.activity.deferCount > 0) {
      hintText =
          'Sudah ditunda ${widget.activity.deferCount}x. Mulai ringan selama 2 menit.';
    } else if (isOverdue) {
      hintText = 'Sudah melewati jadwal. Mulai dari langkah paling kecil.';
    } else {
      hintText = 'Turunkan hambatan awal dengan satu langkah 2 menit.';
    }

    return Container(
      key: const Key('micro_mission_sheet'),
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
            crossAxisAlignment: CrossAxisAlignment.start,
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
                      'Mulai 2 Menit',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.trackSurface(brightness),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _plan.isAiGenerated ? 'Saran AI' : 'Template lokal',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.activity.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                hintText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              if (hasAiGenerator) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('micro_mission_ai_button'),
                  onPressed: _isGeneratingAi ? null : _tryGenerateWithAi,
                  icon: _isGeneratingAi
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(
                    _isGeneratingAi ? 'Menyusun saran...' : 'Buat ulang AI',
                  ),
                ),
              ],
              if (_aiNotice != null) ...[
                const SizedBox(height: 8),
                Text(
                  _aiNotice!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ...List.generate(_plan.steps.length, (index) {
                final step = _plan.steps[index];
                final isSelected = index == _selectedIndex;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index < _plan.steps.length - 1 ? 8 : 0,
                  ),
                  child: InkWell(
                    key: Key('micro_step_$index'),
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _selectedIndex = index),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 56),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colorScheme.primary.withValues(alpha: 0.08)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? colorScheme.primary
                              : AppTheme.cardBorder(brightness),
                          width: isSelected ? 1.4 : 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 20,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  step.instruction,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${step.durationMinutes} mnt',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const Key('start_micro_mission_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  onPressed: _isStarting ? null : _startMicroMission,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    _isStarting ? 'Memulai...' : 'Mulai Timer 2 Menit',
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
