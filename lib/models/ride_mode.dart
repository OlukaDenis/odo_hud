import 'package:flutter/material.dart';

/// Vehicle ride mode supporting independent speed alert thresholds
/// and max speedometer gauge scales. Defaults to [RideMode.car].
enum RideMode {
  car,
  motorbike;

  String get label {
    switch (this) {
      case RideMode.car:
        return 'Car';
      case RideMode.motorbike:
        return 'Motorbike';
    }
  }

  String get shortLabel {
    switch (this) {
      case RideMode.car:
        return 'Car';
      case RideMode.motorbike:
        return 'Bike';
    }
  }

  IconData get icon {
    switch (this) {
      case RideMode.car:
        return Icons.directions_car_rounded;
      case RideMode.motorbike:
        return Icons.two_wheeler_rounded;
    }
  }

  static RideMode fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'motorbike':
      case 'bike':
        return RideMode.motorbike;
      case 'car':
      default:
        return RideMode.car;
    }
  }
}

/// Speed alert thresholds and max gauge scale scoped to a specific [RideMode].
class RideModeProfile {
  final double warningThresholdKmh;
  final double criticalThresholdKmh;
  final double maxSpeedKmh;
  final double maxSpeedMph;

  const RideModeProfile({
    this.warningThresholdKmh = 100.0,
    this.criticalThresholdKmh = 130.0,
    this.maxSpeedKmh = 180.0,
    this.maxSpeedMph = 120.0,
  });

  static const RideModeProfile defaultProfile = RideModeProfile();

  RideModeProfile copyWith({
    double? warningThresholdKmh,
    double? criticalThresholdKmh,
    double? maxSpeedKmh,
    double? maxSpeedMph,
  }) {
    return RideModeProfile(
      warningThresholdKmh: warningThresholdKmh ?? this.warningThresholdKmh,
      criticalThresholdKmh: criticalThresholdKmh ?? this.criticalThresholdKmh,
      maxSpeedKmh: maxSpeedKmh ?? this.maxSpeedKmh,
      maxSpeedMph: maxSpeedMph ?? this.maxSpeedMph,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RideModeProfile &&
          runtimeType == other.runtimeType &&
          warningThresholdKmh == other.warningThresholdKmh &&
          criticalThresholdKmh == other.criticalThresholdKmh &&
          maxSpeedKmh == other.maxSpeedKmh &&
          maxSpeedMph == other.maxSpeedMph;

  @override
  int get hashCode =>
      warningThresholdKmh.hashCode ^
      criticalThresholdKmh.hashCode ^
      maxSpeedKmh.hashCode ^
      maxSpeedMph.hashCode;
}

class RideModeState {
  final RideMode activeMode;
  final RideModeProfile carProfile;
  final RideModeProfile motorbikeProfile;

  const RideModeState({
    this.activeMode = RideMode.car,
    this.carProfile = RideModeProfile.defaultProfile,
    this.motorbikeProfile = RideModeProfile.defaultProfile,
  });

  RideModeProfile get activeProfile => profileFor(activeMode);

  RideModeProfile profileFor(RideMode mode) {
    switch (mode) {
      case RideMode.car:
        return carProfile;
      case RideMode.motorbike:
        return motorbikeProfile;
    }
  }

  RideModeState copyWith({
    RideMode? activeMode,
    RideModeProfile? carProfile,
    RideModeProfile? motorbikeProfile,
  }) {
    return RideModeState(
      activeMode: activeMode ?? this.activeMode,
      carProfile: carProfile ?? this.carProfile,
      motorbikeProfile: motorbikeProfile ?? this.motorbikeProfile,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RideModeState &&
          runtimeType == other.runtimeType &&
          activeMode == other.activeMode &&
          carProfile == other.carProfile &&
          motorbikeProfile == other.motorbikeProfile;

  @override
  int get hashCode =>
      activeMode.hashCode ^ carProfile.hashCode ^ motorbikeProfile.hashCode;
}
