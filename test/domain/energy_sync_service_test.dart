import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/energy_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final baseDate = DateTime(2026, 12, 25, 8, 0);

  Activity makeActivity({
    required String id,
    required String name,
    int durationMinutes = 30,
    EnergyLevel energyLevel = EnergyLevel.medium,
    ActivityStatus status = ActivityStatus.planned,
    int offsetMinutes = 0,
  }) {
    return Activity(
      id: id,
      name: name,
      durationMinutes: durationMinutes,
      energyLevel: energyLevel,
      status: status,
      createdAt: baseDate.add(Duration(minutes: offsetMinutes)),
    );
  }

  group('EnergyLevel & Activity serialization', () {
    test('default energyLevel adalah medium dan JSON round-trip akurat', () {
      final a = makeActivity(id: 'e-1', name: 'Deep Work', energyLevel: EnergyLevel.high);
      final json = a.toJson();
      expect(json['energyLevel'], 'high');

      final decoded = Activity.fromJson(json);
      expect(decoded.energyLevel, EnergyLevel.high);
      expect(decoded, equals(a));

      // Kompatibel mundur jika field energyLevel tidak ada pada JSON lama
      json.remove('energyLevel');
      expect(Activity.fromJson(json).energyLevel, EnergyLevel.medium);
      expect(EnergyLevel.fromNameOrFallback('unknown'), EnergyLevel.medium);
    });
  });

  group('EnergyProfile', () {
    test('Morning Lark dan Night Owl memetakan kurva jam sesuai karakter', () {
      final lark = EnergyProfile.preset(EnergyProfileType.morningLark);
      expect(lark.energyAtHour(8), EnergyLevel.high);
      expect(lark.energyAtHour(14), EnergyLevel.medium);
      expect(lark.energyAtHour(19), EnergyLevel.low);
      expect(lark.energyAtHour(2), EnergyLevel.low); // lewat tengah malam

      final owl = EnergyProfile.preset(EnergyProfileType.nightOwl);
      expect(owl.energyAtHour(8), EnergyLevel.low);
      expect(owl.energyAtHour(15), EnergyLevel.medium);
      expect(owl.energyAtHour(20), EnergyLevel.high);
      expect(owl.energyAtHour(1), EnergyLevel.medium);
    });

    test('profil kustom menyimpan perubahan slot dan round-trip JSON', () {
      final custom = EnergyProfile.preset(EnergyProfileType.custom)
          .updateSlotEnergy('morning', EnergyLevel.low)
          .updateSlotEnergy('evening', EnergyLevel.high);

      final restored = EnergyProfile.fromJson(custom.toJson());
      expect(restored.type, EnergyProfileType.custom);
      expect(restored.energyAtHour(8), EnergyLevel.low);
      expect(restored.energyAtHour(21), EnergyLevel.high);
    });
  });

  group('EnergySyncService', () {
    test('evaluate memberi skor 100/60/20 beserta saran slot yang tepat', () {
      final lark = EnergyProfile.preset(EnergyProfileType.morningLark);
      final morning = DateTime(2026, 12, 25, 9, 0);

      final highTask = makeActivity(
        id: 't-high',
        name: 'Arsitektur Sistem',
        energyLevel: EnergyLevel.high,
      );
      final medTask = makeActivity(
        id: 't-med',
        name: 'Review PR',
        energyLevel: EnergyLevel.medium,
      );
      final lowTask = makeActivity(
        id: 't-low',
        name: 'Rapikan Email',
        energyLevel: EnergyLevel.low,
      );

      final highRec = EnergySyncService.evaluate(highTask, lark, now: morning);
      expect(highRec.matchScore, 100);
      expect(highRec.quality, EnergyMatchQuality.ideal);

      final medRec = EnergySyncService.evaluate(medTask, lark, now: morning);
      expect(medRec.matchScore, 60);
      expect(medRec.quality, EnergyMatchQuality.acceptable);
      expect(medRec.suggestedSlot?.id, 'afternoon');

      final lowRec = EnergySyncService.evaluate(lowTask, lark, now: morning);
      expect(lowRec.matchScore, 20);
      expect(lowRec.quality, EnergyMatchQuality.mismatch);
      expect(lowRec.suggestedSlot?.energyLevel, EnergyLevel.low);
    });

    test('smartReorder menaruh timer aktif di atas, lalu kecocokan energi, lalu done', () {
      final lark = EnergyProfile.preset(EnergyProfileType.morningLark);
      final morning = DateTime(2026, 12, 25, 9, 0); // Energi: high

      final items = [
        makeActivity(
          id: 'done-1',
          name: 'Sudah Selesai',
          energyLevel: EnergyLevel.high,
          status: ActivityStatus.done,
          offsetMinutes: 0,
        ),
        makeActivity(
          id: 'low-1',
          name: 'Admin Ringan',
          energyLevel: EnergyLevel.low,
          durationMinutes: 15,
          offsetMinutes: 1,
        ),
        makeActivity(
          id: 'med-1',
          name: 'Balas Chat',
          energyLevel: EnergyLevel.medium,
          durationMinutes: 20,
          offsetMinutes: 2,
        ),
        makeActivity(
          id: 'high-1',
          name: 'Coding Inti',
          energyLevel: EnergyLevel.high,
          durationMinutes: 60,
          offsetMinutes: 3,
        ),
        makeActivity(
          id: 'run-1',
          name: 'Sedang Fokus',
          energyLevel: EnergyLevel.low,
          status: ActivityStatus.inProgress,
          offsetMinutes: 4,
        ),
      ];

      final reordered = EnergySyncService.smartReorder(
        items,
        lark,
        now: morning,
      );
      expect(
        reordered.map((a) => a.id).toList(),
        ['run-1', 'high-1', 'med-1', 'low-1', 'done-1'],
      );
    });

    test('saat energi rendah, tugas ringan durasi terpendek diprioritaskan', () {
      final owl = EnergyProfile.preset(EnergyProfileType.nightOwl);
      final morning = DateTime(2026, 12, 25, 9, 0); // Night Owl pagi = low

      final items = [
        makeActivity(
          id: 'high-long',
          name: 'Desain Arsitektur',
          energyLevel: EnergyLevel.high,
          durationMinutes: 90,
          offsetMinutes: 0,
        ),
        makeActivity(
          id: 'low-long',
          name: 'Arsip File',
          energyLevel: EnergyLevel.low,
          durationMinutes: 45,
          offsetMinutes: 1,
        ),
        makeActivity(
          id: 'low-short',
          name: 'Cek Agenda',
          energyLevel: EnergyLevel.low,
          durationMinutes: 10,
          offsetMinutes: 2,
        ),
        makeActivity(
          id: 'med-1',
          name: 'Sync Tim',
          energyLevel: EnergyLevel.medium,
          durationMinutes: 25,
          offsetMinutes: 3,
        ),
      ];

      final reordered = EnergySyncService.smartReorder(
        items,
        owl,
        now: morning,
      );
      expect(
        reordered.map((a) => a.id).toList(),
        ['low-short', 'low-long', 'med-1', 'high-long'],
      );

      final advice = EnergySyncService.adviseAll(items, owl, now: morning);
      expect(advice.length, 4);
      expect(advice.first.activity.id, 'low-short');
      expect(advice.first.quality, EnergyMatchQuality.ideal);
      expect(advice.last.quality, EnergyMatchQuality.mismatch);
    });
  });
}
