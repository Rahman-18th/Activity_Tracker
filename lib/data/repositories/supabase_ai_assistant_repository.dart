import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import '../../domain/entities/activity.dart';
import '../../domain/repositories/ai_assistant_repository.dart';
import '../../domain/services/ai_coach_service.dart';
import '../../domain/services/micro_mission_service.dart';
import '../../domain/services/voice_activity_parser.dart';

class SupabaseAiAssistantRepository implements AiAssistantRepository {
  static const String functionName = 'ai-activity-assistant';

  final SupabaseClient _client;

  SupabaseAiAssistantRepository(this._client);

  Future<Map<String, dynamic>> _invoke(Map<String, dynamic> body) async {
    if (_client.auth.currentSession == null) {
      throw const AiAssistantException(
        AiFailureReason.unauthenticated,
        'Masuk ke akun Supabase untuk memakai bantuan AI.',
      );
    }

    try {
      final response = await _client.functions.invoke(
        functionName,
        body: body,
      );

      final raw = response.data;
      final decoded = raw is String ? jsonDecode(raw) : raw;
      if (decoded is! Map<String, dynamic>) {
        throw const AiAssistantException(
          AiFailureReason.invalidResponse,
          'Format respons AI tidak valid.',
        );
      }

      if (response.status == 429 || decoded['error'] == 'rate_limited') {
        throw AiAssistantException(
          AiFailureReason.rateLimited,
          (decoded['message'] as String?) ??
              'Batas permintaan AI per jam tercapai.',
        );
      }
      if (response.status == 401) {
        throw const AiAssistantException(
          AiFailureReason.unauthenticated,
          'Sesi login berakhir. Masuk kembali untuk memakai AI.',
        );
      }
      if (response.status < 200 || response.status >= 300) {
        throw AiAssistantException(
          AiFailureReason.unavailable,
          (decoded['message'] as String?) ?? 'Layanan AI sedang tidak tersedia.',
        );
      }

      final data = decoded['data'];
      if (data is! Map<String, dynamic>) {
        throw const AiAssistantException(
          AiFailureReason.invalidResponse,
          'Data respons AI kosong.',
        );
      }
      return data;
    } on AiAssistantException {
      rethrow;
    } on FunctionException catch (e) {
      if (e.status == 429) {
        throw const AiAssistantException(
          AiFailureReason.rateLimited,
          'Batas permintaan AI per jam tercapai.',
        );
      }
      if (e.status == 401) {
        throw const AiAssistantException(
          AiFailureReason.unauthenticated,
          'Masuk ke akun Supabase untuk memakai bantuan AI.',
        );
      }
      throw AiAssistantException(
        AiFailureReason.unavailable,
        'Layanan AI belum tersedia (${e.status}).',
      );
    } catch (_) {
      throw const AiAssistantException(
        AiFailureReason.unavailable,
        'Tidak dapat terhubung ke layanan AI.',
      );
    }
  }

  @override
  Future<ParsedActivityDraft> parseActivity({
    required String transcript,
    required DateTime now,
  }) async {
    final data = await _invoke({
      'action': 'parse_activity',
      'transcript': transcript,
      'nowIso': now.toUtc().toIso8601String(),
      'timezoneOffsetMinutes': now.timeZoneOffset.inMinutes,
    });

    final rawName = (data['name'] as String?)?.trim() ?? '';
    if (rawName.isEmpty) {
      throw const AiAssistantException(
        AiFailureReason.invalidResponse,
        'Nama aktivitas dari AI kosong.',
      );
    }
    final safeName = rawName.length > Activity.maxNameLength
        ? rawName.substring(0, Activity.maxNameLength).trim()
        : rawName;
    final rawDuration = data['durationMinutes'];
    final duration = rawDuration is num
        ? rawDuration.round().clamp(1, Activity.maxDurationMinutes)
        : VoiceActivityParser.defaultDurationMinutes;

    final rawSchedule = data['scheduledAtIso'] as String?;
    final parsedSchedule =
        rawSchedule == null ? null : DateTime.tryParse(rawSchedule)?.toLocal();
    final hourlyReminder =
        parsedSchedule != null && ((data['hourlyReminder'] as bool?) ?? false);

    return ParsedActivityDraft(
      name: safeName,
      durationMinutes: duration,
      energyLevel:
          EnergyLevel.fromNameOrFallback(data['energyLevel'] as String?),
      scheduledAt: parsedSchedule,
      hourlyReminder: hourlyReminder,
      originalTranscript: transcript.trim(),
      source: VoiceParseSource.ai,
    );
  }

  @override
  Future<WeeklyRetrospective> generateWeeklyRetrospective({
    required WeeklyRetrospectiveInput input,
  }) async {
    final data = await _invoke({
      'action': 'weekly_retrospective',
      'summary': input.toJson(),
    });

    final headline = (data['headline'] as String?)?.trim() ?? '';
    final suggestion = (data['suggestion'] as String?)?.trim() ?? '';
    final rawHighlights = data['highlights'];
    final highlights = rawHighlights is List
        ? rawHighlights
            .whereType<String>()
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .take(3)
            .toList()
        : const <String>[];

    if (headline.isEmpty || suggestion.isEmpty) {
      throw const AiAssistantException(
        AiFailureReason.invalidResponse,
        'Ringkasan AI tidak lengkap.',
      );
    }

    return WeeklyRetrospective(
      headline: headline,
      highlights: highlights,
      suggestion: suggestion,
      source: RetrospectiveSource.ai,
    );
  }

  @override
  Future<MicroMissionPlan> generateMicroMission({
    required Activity activity,
  }) async {
    final data = await _invoke({
      'action': 'shrink_activity',
      'activityName': activity.name,
      'durationMinutes': activity.durationMinutes,
    });

    final rawSteps = data['steps'];
    if (rawSteps is! List || rawSteps.isEmpty) {
      throw const AiAssistantException(
        AiFailureReason.invalidResponse,
        'Daftar langkah mikro AI kosong.',
      );
    }

    final steps = <MicroMissionStep>[];
    for (final entry in rawSteps.take(3)) {
      if (entry is! Map<String, dynamic>) {
        continue;
      }
      final title = (entry['title'] as String?)?.trim() ?? '';
      final instruction = (entry['instruction'] as String?)?.trim() ?? '';
      if (title.isEmpty || instruction.isEmpty) {
        continue;
      }
      steps.add(
        MicroMissionStep(
          title: title,
          instruction: instruction,
          durationMinutes: MicroMissionService.microDurationMinutes,
        ),
      );
    }

    if (steps.isEmpty) {
      throw const AiAssistantException(
        AiFailureReason.invalidResponse,
        'Format langkah mikro AI tidak valid.',
      );
    }

    return MicroMissionPlan(
      activityId: activity.id,
      sourceName: activity.name,
      steps: steps,
      isAiGenerated: true,
    );
  }
}
