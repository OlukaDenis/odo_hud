import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/ride_mode.dart';

final rideModeProvider =
    StateNotifierProvider<RideModeNotifier, RideModeState>((ref) {
  return RideModeNotifier();
});

class RideModeNotifier extends StateNotifier<RideModeState> {
  static const _keyActiveMode = 'ride_mode_active';
  static const _keyCarWarn = 'ride_mode_car_warn';
  static const _keyCarCrit = 'ride_mode_car_crit';
  static const _keyCarMaxKmh = 'ride_mode_car_max_kmh';
  static const _keyCarMaxMph = 'ride_mode_car_max_mph';
  static const _keyBikeWarn = 'ride_mode_bike_warn';
  static const _keyBikeCrit = 'ride_mode_bike_crit';
  static const _keyBikeMaxKmh = 'ride_mode_bike_max_kmh';
  static const _keyBikeMaxMph = 'ride_mode_bike_max_mph';

  Timer? _saveDebounceTimer;

  RideModeNotifier() : super(const RideModeState()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeMode = RideMode.fromString(prefs.getString(_keyActiveMode));

      final car = RideModeProfile(
        warningThresholdKmh: prefs.getDouble(_keyCarWarn) ?? 100.0,
        criticalThresholdKmh: prefs.getDouble(_keyCarCrit) ?? 130.0,
        maxSpeedKmh: prefs.getDouble(_keyCarMaxKmh) ?? 180.0,
        maxSpeedMph: prefs.getDouble(_keyCarMaxMph) ?? 120.0,
      );

      final bike = RideModeProfile(
        warningThresholdKmh: prefs.getDouble(_keyBikeWarn) ?? 100.0,
        criticalThresholdKmh: prefs.getDouble(_keyBikeCrit) ?? 130.0,
        maxSpeedKmh: prefs.getDouble(_keyBikeMaxKmh) ?? 180.0,
        maxSpeedMph: prefs.getDouble(_keyBikeMaxMph) ?? 120.0,
      );

      state = RideModeState(
        activeMode: activeMode,
        carProfile: car,
        motorbikeProfile: bike,
      );
    } catch (e) {
      debugPrint('Error loading ride mode preferences: $e');
    }
  }

  void _debounceSave() {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 180), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_keyActiveMode, state.activeMode.name);
        await prefs.setDouble(
          _keyCarWarn,
          state.carProfile.warningThresholdKmh,
        );
        await prefs.setDouble(
          _keyCarCrit,
          state.carProfile.criticalThresholdKmh,
        );
        await prefs.setDouble(_keyCarMaxKmh, state.carProfile.maxSpeedKmh);
        await prefs.setDouble(_keyCarMaxMph, state.carProfile.maxSpeedMph);
        await prefs.setDouble(
          _keyBikeWarn,
          state.motorbikeProfile.warningThresholdKmh,
        );
        await prefs.setDouble(
          _keyBikeCrit,
          state.motorbikeProfile.criticalThresholdKmh,
        );
        await prefs.setDouble(
          _keyBikeMaxKmh,
          state.motorbikeProfile.maxSpeedKmh,
        );
        await prefs.setDouble(
          _keyBikeMaxMph,
          state.motorbikeProfile.maxSpeedMph,
        );
      } catch (e) {
        debugPrint('Error saving ride mode preferences: $e');
      }
    });
  }

  void setActiveMode(RideMode mode) {
    if (state.activeMode == mode) return;
    state = state.copyWith(activeMode: mode);
    _debounceSave();
  }

  void updateSpeedThresholds({
    required RideMode mode,
    double? warningKmh,
    double? criticalKmh,
  }) {
    final current = state.profileFor(mode);
    final updated = current.copyWith(
      warningThresholdKmh: warningKmh,
      criticalThresholdKmh: criticalKmh,
    );
    state = mode == RideMode.car
        ? state.copyWith(carProfile: updated)
        : state.copyWith(motorbikeProfile: updated);
    _debounceSave();
  }

  void setMaxGaugeSpeed({
    required RideMode mode,
    required double maxSpeed,
    required bool isMetric,
  }) {
    final current = state.profileFor(mode);
    final updated = isMetric
        ? current.copyWith(maxSpeedKmh: maxSpeed)
        : current.copyWith(maxSpeedMph: maxSpeed);
    state = mode == RideMode.car
        ? state.copyWith(carProfile: updated)
        : state.copyWith(motorbikeProfile: updated);
    _debounceSave();
  }

  void convertThresholdsForUnitChange({required bool toMetric}) {
    RideModeProfile convert(RideModeProfile p) {
      if (!toMetric) {
        return p.copyWith(
          warningThresholdKmh:
              (p.warningThresholdKmh * 0.621371).roundToDouble(),
          criticalThresholdKmh:
              (p.criticalThresholdKmh * 0.621371).roundToDouble(),
        );
      } else {
        return p.copyWith(
          warningThresholdKmh:
              (p.warningThresholdKmh / 0.621371).roundToDouble(),
          criticalThresholdKmh:
              (p.criticalThresholdKmh / 0.621371).roundToDouble(),
        );
      }
    }

    state = state.copyWith(
      carProfile: convert(state.carProfile),
      motorbikeProfile: convert(state.motorbikeProfile),
    );
    _debounceSave();
  }

  @override
  void dispose() {
    _saveDebounceTimer?.cancel();
    super.dispose();
  }
}
