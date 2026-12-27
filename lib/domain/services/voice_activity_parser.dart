import '../entities/activity.dart';

enum VoiceParseSource { ai, localFallback }

class ParsedActivityDraft {
  final String name;
  final int durationMinutes;
  final EnergyLevel energyLevel;
  final DateTime? scheduledAt;
  final bool hourlyReminder;
  final String originalTranscript;
  final VoiceParseSource source;
  final String? fallbackNotice;

  const ParsedActivityDraft({
    required this.name,
    required this.durationMinutes,
    this.energyLevel = EnergyLevel.medium,
    this.scheduledAt,
    this.hourlyReminder = false,
    required this.originalTranscript,
    this.source = VoiceParseSource.localFallback,
    this.fallbackNotice,
  });

  ParsedActivityDraft copyWith({
    String? name,
    int? durationMinutes,
    EnergyLevel? energyLevel,
    DateTime? scheduledAt,
    bool clearScheduledAt = false,
    bool? hourlyReminder,
    String? originalTranscript,
    VoiceParseSource? source,
    String? fallbackNotice,
    bool clearFallbackNotice = false,
  }) {
    return ParsedActivityDraft(
      name: name ?? this.name,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      energyLevel: energyLevel ?? this.energyLevel,
      scheduledAt: clearScheduledAt ? null : (scheduledAt ?? this.scheduledAt),
      hourlyReminder: hourlyReminder ?? this.hourlyReminder,
      originalTranscript: originalTranscript ?? this.originalTranscript,
      source: source ?? this.source,
      fallbackNotice: clearFallbackNotice
          ? null
          : (fallbackNotice ?? this.fallbackNotice),
    );
  }
}

class VoiceActivityParser {
  static const int defaultDurationMinutes = 25;

  static ParsedActivityDraft parseLocal(
    String transcript, {
    DateTime? now,
    String? fallbackNotice,
  }) {
    final cleanedInput = transcript.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (cleanedInput.isEmpty) {
      throw ArgumentError.value(
        transcript,
        'transcript',
        'Transkrip tidak boleh kosong',
      );
    }

    final anchor = (now ?? DateTime.now()).toLocal();
    final lower = cleanedInput.toLowerCase();

    final durationResult = _extractDuration(lower);
    final scheduleResult = _extractSchedule(lower, anchor);
    final hourlyReminder = scheduleResult.scheduledAt != null &&
        _hasHourlyReminder(lower);
    final energyLevel = _inferEnergyLevel(lower);

    var name = _stripMatchedSpans(cleanedInput, [
      ...durationResult.spans,
      ...scheduleResult.spans,
      ..._hourlyReminderSpans(lower),
    ]);
    name = name
        .replaceAll(
          RegExp(
            r'\b(selama|untuk|pukul|jam|pada|di|nanti)\b',
            caseSensitive: false,
          ),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[,.\-–—:; ]+|[,.\-–—:; ]+$'), '')
        .trim();

    if (name.isEmpty) {
      name = cleanedInput;
    }
    if (name.length > Activity.maxNameLength) {
      name = name.substring(0, Activity.maxNameLength).trim();
    }
    name = _capitalizeFirst(name);

    return ParsedActivityDraft(
      name: name,
      durationMinutes: durationResult.minutes,
      energyLevel: energyLevel,
      scheduledAt: scheduleResult.scheduledAt,
      hourlyReminder: hourlyReminder,
      originalTranscript: cleanedInput,
      source: VoiceParseSource.localFallback,
      fallbackNotice: fallbackNotice,
    );
  }

  static _DurationMatch _extractDuration(String lower) {
    final spans = <_Span>[];
    var totalMinutes = 0;

    final halfHour = RegExp(r'\bsetengah\s+jam\b').firstMatch(lower);
    if (halfHour != null) {
      totalMinutes += 30;
      spans.add(_Span(halfHour.start, halfHour.end));
    }

    final hourMatches = RegExp(
      r'\b(\d+(?:[.,]\d+)?)\s*(?:jam|hr|hrs|hour|hours)\b',
    ).allMatches(lower);
    for (final match in hourMatches) {
      final raw = match.group(1)!.replaceAll(',', '.');
      final hours = double.tryParse(raw);
      if (hours != null && hours > 0) {
        totalMinutes += (hours * 60).round();
        spans.add(_Span(match.start, match.end));
      }
    }

    final minMatches = RegExp(
      r'\b(\d+)\s*(?:menit|mnt|min|mins|minute|minutes)\b',
    ).allMatches(lower);
    for (final match in minMatches) {
      final mins = int.tryParse(match.group(1)!);
      if (mins != null && mins > 0) {
        totalMinutes += mins;
        spans.add(_Span(match.start, match.end));
      }
    }

    if (totalMinutes <= 0) {
      return const _DurationMatch(minutes: defaultDurationMinutes, spans: []);
    }
    final clamped = totalMinutes.clamp(1, Activity.maxDurationMinutes);
    return _DurationMatch(minutes: clamped, spans: spans);
  }

  static _ScheduleMatch _extractSchedule(String lower, DateTime anchor) {
    final spans = <_Span>[];
    var dayOffset = 0;
    var hasDateHint = false;

    final lusa = RegExp(r'\blusa\b').firstMatch(lower);
    final besok = RegExp(r'\b(?:besok|tomorrow)\b').firstMatch(lower);
    final hariIni = RegExp(r'\b(?:hari\s+ini|today)\b').firstMatch(lower);

    if (lusa != null) {
      dayOffset = 2;
      hasDateHint = true;
      spans.add(_Span(lusa.start, lusa.end));
    } else if (besok != null) {
      dayOffset = 1;
      hasDateHint = true;
      spans.add(_Span(besok.start, besok.end));
    } else if (hariIni != null) {
      dayOffset = 0;
      hasDateHint = true;
      spans.add(_Span(hariIni.start, hariIni.end));
    }

    int? hour;
    var minute = 0;

    final timeOfDayMatch = RegExp(
      r'\b(?:nanti\s+)?(pagi|siang|sore|malam)\b',
    ).firstMatch(lower);
    final period = timeOfDayMatch?.group(1);

    final explicitTime = RegExp(
      r'\b(?:jam|pukul)\s*(\d{1,2})(?:[:.](\d{2}))?\b',
    ).firstMatch(lower);
    if (explicitTime != null) {
      final parsedHour = int.tryParse(explicitTime.group(1)!);
      final parsedMinute = int.tryParse(explicitTime.group(2) ?? '0') ?? 0;
      if (parsedHour != null &&
          parsedHour >= 0 &&
          parsedHour <= 23 &&
          parsedMinute >= 0 &&
          parsedMinute <= 59) {
        hour = parsedHour;
        minute = parsedMinute;
        spans.add(_Span(explicitTime.start, explicitTime.end));
        if (period != null && hour < 12) {
          if (period == 'malam' || period == 'sore') {
            hour += 12;
          } else if (period == 'siang' && hour < 6) {
            hour += 12;
          }
        }
      }
    }

    if (timeOfDayMatch != null) {
      spans.add(_Span(timeOfDayMatch.start, timeOfDayMatch.end));
      if (hour == null) {
        switch (period) {
          case 'pagi':
            hour = 8;
          case 'siang':
            hour = 13;
          case 'sore':
            hour = 16;
          case 'malam':
            hour = 20;
        }
      }
    }

    if (!hasDateHint && hour == null) {
      return const _ScheduleMatch(scheduledAt: null, spans: []);
    }

    final resolvedHour = hour ?? 9;
    var candidate = DateTime(
      anchor.year,
      anchor.month,
      anchor.day + dayOffset,
      resolvedHour,
      minute,
    );

    if (!hasDateHint && !candidate.isAfter(anchor)) {
      candidate = candidate.add(const Duration(days: 1));
    }

    return _ScheduleMatch(scheduledAt: candidate, spans: spans);
  }

  static bool _hasHourlyReminder(String lower) {
    return RegExp(r'\b(?:tiap|setiap)\s+jam\b|\bper\s+jam\b')
        .hasMatch(lower);
  }

  static List<_Span> _hourlyReminderSpans(String lower) {
    return RegExp(
      r'\b(?:ingatkan\s+)?(?:tiap|setiap)\s+jam\b|\b(?:ingatkan\s+)?per\s+jam\b',
    )
        .allMatches(lower)
        .map((m) => _Span(m.start, m.end))
        .toList();
  }

  static EnergyLevel _inferEnergyLevel(String lower) {
    if (RegExp(
      r'\b(deep|berat|fokus|coding|ngoding|flutter|skripsi|ujian|riset|debugging|refactor|matematika)\b',
    ).hasMatch(lower)) {
      return EnergyLevel.high;
    }
    if (RegExp(
      r'\b(ringan|santai|bersih|beres|email|rapikan|jalan|stretching|istirahat|baca\s+santai)\b',
    ).hasMatch(lower)) {
      return EnergyLevel.low;
    }
    return EnergyLevel.medium;
  }

  static String _stripMatchedSpans(String original, List<_Span> spans) {
    if (spans.isEmpty) {
      return original;
    }
    final merged = List<_Span>.from(spans)
      ..sort((a, b) => a.start.compareTo(b.start));
    final buffer = StringBuffer();
    var cursor = 0;
    for (final span in merged) {
      if (span.start < cursor) {
        if (span.end > cursor) {
          cursor = span.end;
        }
        continue;
      }
      buffer.write(original.substring(cursor, span.start));
      buffer.write(' ');
      cursor = span.end;
    }
    if (cursor < original.length) {
      buffer.write(original.substring(cursor));
    }
    return buffer.toString();
  }

  static String _capitalizeFirst(String text) {
    if (text.isEmpty) {
      return text;
    }
    return text[0].toUpperCase() + text.substring(1);
  }
}

class _Span {
  final int start;
  final int end;

  const _Span(this.start, this.end);
}

class _DurationMatch {
  final int minutes;
  final List<_Span> spans;

  const _DurationMatch({required this.minutes, required this.spans});
}

class _ScheduleMatch {
  final DateTime? scheduledAt;
  final List<_Span> spans;

  const _ScheduleMatch({required this.scheduledAt, required this.spans});
}
