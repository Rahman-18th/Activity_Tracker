import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/services/energy_sync_service.dart';
import 'settings_notifier.dart';

const String energyProfileTypeSettingKey = 'energy_profile';
const String energyProfileConfigSettingKey = 'energy_profile_config';
const String smartReorderSettingKey = 'energy_smart_reorder_enabled';

final energyProfileProvider =
    AsyncNotifierProvider<EnergyProfileNotifier, EnergyProfile>(
  EnergyProfileNotifier.new,
);

class EnergyProfileNotifier extends AsyncNotifier<EnergyProfile> {
  @override
  Future<EnergyProfile> build() async {
    final repo = ref.watch(settingsRepositoryProvider);
    final rawConfig = await repo.getSetting(energyProfileConfigSettingKey);
    if (rawConfig != null && rawConfig.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawConfig);
        if (decoded is Map<String, dynamic>) {
          return EnergyProfile.fromJson(decoded);
        }
      } on FormatException {
        // Fallback ke key tipe profil di bawah bila JSON rusak.
      }
    }
    final rawType = await repo.getSetting(energyProfileTypeSettingKey);
    return EnergyProfile.preset(EnergyProfileType.fromKey(rawType));
  }

  Future<void> _persist(EnergyProfile profile) async {
    final repo = ref.read(settingsRepositoryProvider);
    await repo.setSetting(energyProfileTypeSettingKey, profile.type.key);
    await repo.setSetting(
      energyProfileConfigSettingKey,
      jsonEncode(profile.toJson()),
    );
  }

  Future<void> setProfileType(EnergyProfileType type) async {
    final current = state.value;
    final next = type == EnergyProfileType.custom &&
            current != null &&
            current.type == EnergyProfileType.custom
        ? current
        : EnergyProfile.preset(
            type,
            customSlots: current?.type == EnergyProfileType.custom
                ? current?.slots
                : null,
          );
    state = await AsyncValue.guard(() async {
      await _persist(next);
      return next;
    });
  }

  Future<void> updateSlotEnergy(String slotId, EnergyLevel level) async {
    final current = state.value ?? EnergyProfile.preset(EnergyProfileType.custom);
    final base = current.type == EnergyProfileType.custom
        ? current
        : EnergyProfile.preset(EnergyProfileType.custom);
    final updated = base.updateSlotEnergy(slotId, level);
    state = await AsyncValue.guard(() async {
      await _persist(updated);
      return updated;
    });
  }
}

final smartReorderEnabledProvider =
    AsyncNotifierProvider<SmartReorderNotifier, bool>(
  SmartReorderNotifier.new,
);

class SmartReorderNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final repo = ref.watch(settingsRepositoryProvider);
    final raw = await repo.getSetting(smartReorderSettingKey);
    return raw == 'true';
  }

  Future<void> setEnabled(bool enabled) async {
    final repo = ref.read(settingsRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await repo.setSetting(smartReorderSettingKey, enabled.toString());
      return enabled;
    });
  }

  Future<void> toggle() async {
    final current = state.value ?? false;
    await setEnabled(!current);
  }
}
