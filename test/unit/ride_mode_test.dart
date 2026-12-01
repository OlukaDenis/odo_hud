import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/ride_mode.dart';

void main() {
  group('RideMode & Profile Tests', () {
    test('defaults to Car mode with identical default profiles', () {
      const state = RideModeState();
      expect(state.activeMode, RideMode.car);
      expect(state.carProfile.warningThresholdKmh, 100.0);
      expect(state.carProfile.criticalThresholdKmh, 130.0);
      expect(state.carProfile.maxSpeedKmh, 180.0);
      expect(state.motorbikeProfile.warningThresholdKmh, 100.0);
      expect(state.motorbikeProfile.maxSpeedKmh, 180.0);
    });

    test('parses Car and Motorbike strings with safe legacy fallback', () {
      expect(RideMode.fromString('car'), RideMode.car);
      expect(RideMode.fromString('motorbike'), RideMode.motorbike);
      expect(RideMode.fromString('bike'), RideMode.motorbike);
      expect(RideMode.fromString(null), RideMode.car);
      expect(RideMode.fromString(''), RideMode.car);
    });

    test('TripRecord.resolvedRideMode defaults legacy rides to car', () {
      final legacy = TripRecord()..startTime = DateTime(2026, 1, 1);
      expect(legacy.resolvedRideMode, RideMode.car);

      final bike = TripRecord()
        ..startTime = DateTime(2026, 1, 2)
        ..rideMode = 'motorbike';
      expect(bike.resolvedRideMode, RideMode.motorbike);
    });
  });
}
