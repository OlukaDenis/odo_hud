import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/route_point_filter.dart';
import '../core/utils/unit_converter.dart';
import '../data/database/isar_service.dart';
import '../data/models/telemetry_record.dart';
import '../data/models/trip_record.dart';
import '../models/ride_mode.dart';
import '../models/route_point.dart';
import '../models/speed_calibration_config.dart';
import '../models/telemetry_state.dart';
import '../services/foreground_service.dart';
import '../services/location_service.dart';
import '../services/sensor_service.dart';
import 'ride_mode_provider.dart';
import 'speed_calibration_provider.dart';

final isarServiceProvider = Provider<IsarService>((ref) {
  return IsarService.instance;
});

final telemetryProvider =
    StateNotifierProvider<TelemetryNotifier, TelemetryState>((ref) {
  final isar = ref.watch(isarServiceProvider);
  final notifier = TelemetryNotifier(isar);

  final initialCalib = ref.read(speedCalibrationProvider);
  notifier.updateCalibration(initialCalib);

  ref.listen<SpeedCalibrationConfig>(speedCalibrationProvider, (prev, next) {
    notifier.updateCalibration(next);
  });

  final initialRideMode = ref.read(rideModeProvider);
  notifier.updateRideMode(initialRideMode);
  ref.listen<RideModeState>(rideModeProvider, (prev, next) {
    notifier.updateRideMode(next);
  });

  return notifier;
});

class TelemetryNotifier extends StateNotifier<TelemetryState> {
  final IsarService _isar;

  StreamSubscription<LocationUpdate>? _locationSubscription;
  StreamSubscription<int>? _batterySubscription;
  StreamSubscription<double>? _compassSubscription;

  Timer? _persistenceTimer;
  Timer? _movingSecondTimer;
  Timer? _watchdogTimer;

  DateTime? _lastGpsTimestamp;
  double _lifetimeOdometerMeters = 0.0;
  double _activeTripMeters = 0.0;
  int _activeTripMovingSeconds = 0;
  double _maxSpeedKmh = 0.0;
  bool _isMoving = false;

  // Active Trip Recording Session
  DateTime? _recordingStartTime;
  double _recordedTripMeters = 0.0;
  int _recordedTripSeconds = 0; // Elapsed total seconds
  int _recordedTripMovingSeconds = 0; // Active moving seconds
  int _recordedTripPauseSeconds = 0; // Paused / idle seconds
  double _recordedTripMaxSpeedKmh = 0.0;
  final List<TripEvent> _tripEvents = [];
  final List<RoutePoint> _activeRoutePoints = [];
  int _currentSegmentIndex = 0;
  int _routeRevision = 0;

  double _warningThresholdKmh = 100.0;
  double _criticalThresholdKmh = 130.0;
  RideMode _activeRideMode = RideMode.car;

  SpeedCalibrationConfig _calibration = SpeedCalibrationConfig.gpsTrue;

  TelemetryNotifier(this._isar) : super(const TelemetryState()) {
    _initialize();
  }

  void updateRideMode(RideModeState rideModeState) {
    _activeRideMode = rideModeState.activeMode;
    _warningThresholdKmh = rideModeState.activeProfile.warningThresholdKmh;
    _criticalThresholdKmh = rideModeState.activeProfile.criticalThresholdKmh;
  }

  void updateSpeedThresholds({
    required double warningKmh,
    required double criticalKmh,
  }) {
    _warningThresholdKmh = warningKmh;
    _criticalThresholdKmh = criticalKmh;
  }

  void updateCalibration(SpeedCalibrationConfig config) {
    _calibration = config;
    final displayKmh = _calibration.apply(state.currentSpeedKmh);
    final displayMph = UnitConverter.kmhToMph(displayKmh);
    state = state.copyWith(
      displaySpeedKmh: displayKmh,
      displaySpeedMph: displayMph,
    );
    _updateForegroundNotification();
  }

  Future<void> _initialize() async {
    // 1. Load lifetime odometer total from Isar (active trip starts at 0 until Start is tapped)
    final record = await _isar.getTelemetryRecord();
    _lifetimeOdometerMeters = record.lifetimeOdometerMeters;
    final odoKm = UnitConverter.metersToKm(_lifetimeOdometerMeters);

    state = state.copyWith(
      odometerKm: odoKm,
      tripDistanceKm: 0.0,
      tripDistanceMiles: 0.0,
      movingTimeSeconds: 0,
      averageSpeedKmh: 0.0,
      maxSpeedKmh: 0.0,
      currentSpeedKmh: 0.0,
      currentSpeedMph: 0.0,
      displaySpeedKmh: 0.0,
      displaySpeedMph: 0.0,
      isGpsLocked: false,
    );

    // 2. Keep lightweight sensors active (battery & compass for Compass sheet);
    // GPS location stream & foreground service stay paused until Start is tapped.
    _subscribeSensors();
  }

  Future<void> _startTrackingServices() async {
    await ForegroundServiceManager.instance.startService();

    _locationSubscription?.cancel();
    _subscribeLocation();

    _movingSecondTimer?.cancel();
    _movingSecondTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!state.isRecordingTrip) return;
      if (!state.isTripPaused) {
        _recordedTripSeconds++;
        if (_isMoving) {
          _activeTripMovingSeconds++;
          _recordedTripMovingSeconds++;
        }
        final curTripKm = UnitConverter.metersToKm(_recordedTripMeters);
        final curAvgSpeed = _recordedTripMovingSeconds > 0
            ? curTripKm / (_recordedTripMovingSeconds / 3600.0)
            : 0.0;

        state = state.copyWith(
          movingTimeSeconds: _activeTripMovingSeconds,
          recordedTripSeconds: _recordedTripSeconds,
          averageSpeedKmh: curAvgSpeed,
        );
      } else {
        _recordedTripPauseSeconds++;
      }
    });

    _persistenceTimer?.cancel();
    _persistenceTimer =
        Timer.periodic(AppConstants.persistenceFlushInterval, (_) {
      _flushToDatabase();
      _updateForegroundNotification();
    });

    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_lastGpsTimestamp != null) {
        final elapsed = DateTime.now().difference(_lastGpsTimestamp!).inSeconds;
        if (elapsed > AppConstants.gpsTimeoutSeconds && state.isGpsLocked) {
          state = state.copyWith(
            isGpsLocked: false,
            currentSpeedKmh: 0.0,
            currentSpeedMph: 0.0,
            displaySpeedKmh: 0.0,
            displaySpeedMph: 0.0,
          );
          _isMoving = false;
        }
      }
    });
  }

  Future<void> _stopTrackingServices() async {
    await _locationSubscription?.cancel();
    _locationSubscription = null;
    _movingSecondTimer?.cancel();
    _movingSecondTimer = null;
    _persistenceTimer?.cancel();
    _persistenceTimer = null;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _lastGpsTimestamp = null;
    _isMoving = false;
    await ForegroundServiceManager.instance.stopService();
  }

  void _subscribeLocation() {
    _locationSubscription =
        LocationService.instance.getPositionStream().listen(
      (update) {
        _lastGpsTimestamp = DateTime.now();

        final speedKmh = update.speedKmh;
        final speedMph = UnitConverter.kmhToMph(speedKmh);
        final displayKmh = _calibration.apply(speedKmh);
        final displayMph = UnitConverter.kmhToMph(displayKmh);

        _isMoving = speedKmh >= AppConstants.minMovingSpeedKmh;

        if (_isMoving) {
          _lifetimeOdometerMeters += update.distanceDeltaMeters;

          if (state.isRecordingTrip) {
            if (!state.isTripPaused) {
              _recordedTripMeters += update.distanceDeltaMeters;
              _activeTripMeters = _recordedTripMeters;
              if (speedKmh > _maxSpeedKmh) {
                _maxSpeedKmh = speedKmh;
              }
              if (speedKmh > _recordedTripMaxSpeedKmh) {
                _recordedTripMaxSpeedKmh = speedKmh;
              }
            }
          } else {
            _activeTripMeters += update.distanceDeltaMeters;
            if (speedKmh > _maxSpeedKmh) {
              _maxSpeedKmh = speedKmh;
            }
          }
        }

        final tripKm = UnitConverter.metersToKm(_activeTripMeters);
        final tripMiles = UnitConverter.kmToMiles(tripKm);
        final odoKm = UnitConverter.metersToKm(_lifetimeOdometerMeters);

        final activeMovingSecs = state.isRecordingTrip
            ? _recordedTripMovingSeconds
            : _activeTripMovingSeconds;
        final avgSpeedKmh = activeMovingSecs > 0
            ? tripKm / (activeMovingSecs / 3600.0)
            : 0.0;

        // Only use GPS course heading when vehicle is moving with valid course;
        // otherwise preserve the magnetic compass heading to prevent stationary jitter.
        final bool useGpsHeading = _isMoving && update.headingDegrees > 0;
        final effectiveHeading =
            useGpsHeading ? update.headingDegrees : state.headingDegrees;
        final cardinal = UnitConverter.degreesToCardinal(effectiveHeading);

        // Background GPS route breadcrumb recording whenever a trip is active
        // (runs regardless of whether Map skin is currently visible)
        bool routeUpdated = false;
        if (state.isRecordingTrip && !state.isTripPaused && update.isGpsLocked) {
          final decision = RoutePointFilter.evaluate(
            latitude: update.latitude,
            longitude: update.longitude,
            speedKmh: displayKmh,
            accuracyMeters: update.accuracyMeters,
            timestampMs: update.timestamp.millisecondsSinceEpoch,
            currentSegmentIndex: _currentSegmentIndex,
            lastPoint:
                _activeRoutePoints.isNotEmpty ? _activeRoutePoints.last : null,
            warningThresholdKmh: _warningThresholdKmh,
            criticalThresholdKmh: _criticalThresholdKmh,
          );
          if (decision.shouldRecord) {
            _currentSegmentIndex = decision.segmentIndex;
            _activeRoutePoints.add(
              RoutePoint(
                latitude: update.latitude,
                longitude: update.longitude,
                speedKmh: displayKmh,
                timestampMs: update.timestamp.millisecondsSinceEpoch,
                segmentIndex: _currentSegmentIndex,
              ),
            );
            _routeRevision++;
            routeUpdated = true;
          }
        }

        state = state.copyWith(
          currentSpeedKmh: speedKmh,
          currentSpeedMph: speedMph,
          displaySpeedKmh: displayKmh,
          displaySpeedMph: displayMph,
          tripDistanceKm: tripKm,
          tripDistanceMiles: tripMiles,
          odometerKm: odoKm,
          averageSpeedKmh: avgSpeedKmh,
          maxSpeedKmh: _maxSpeedKmh,
          headingDegrees: effectiveHeading,
          cardinalDirection: cardinal,
          gpsAccuracyMeters: update.accuracyMeters,
          isGpsLocked: update.isGpsLocked,
          recordedTripDistanceKm: UnitConverter.metersToKm(_recordedTripMeters),
          recordedTripMaxSpeedKmh: _recordedTripMaxSpeedKmh,
          altitudeMeters: update.altitudeMeters,
          latitude: update.latitude,
          longitude: update.longitude,
          activeRoutePoints: routeUpdated
              ? List<RoutePoint>.unmodifiable(_activeRoutePoints)
              : null,
          routeRevision: routeUpdated ? _routeRevision : null,
        );
      },
      onError: (e) {
        state = state.copyWith(isGpsLocked: false);
      },
    );
  }

  void _subscribeSensors() {
    _batterySubscription =
        SensorService.instance.batteryLevelStream.listen((percent) {
      state = state.copyWith(batteryPercent: percent);
    });

    _compassSubscription =
        SensorService.instance.compassHeadingStream.listen((heading) {
      // Use compass heading when device is stationary or moving below GPS threshold
      if (!_isMoving) {
        state = state.copyWith(
          headingDegrees: heading,
          cardinalDirection: UnitConverter.degreesToCardinal(heading),
        );
      }
    });
  }

  Future<void> _flushToDatabase() async {
    final record = TelemetryRecord()
      ..lifetimeOdometerMeters = _lifetimeOdometerMeters
      ..activeTripMeters = _activeTripMeters
      ..activeTripMovingSeconds = _activeTripMovingSeconds
      ..maxSpeedKmh = _maxSpeedKmh
      ..activeRoutePointsJson = state.isRecordingTrip && _activeRoutePoints.isNotEmpty
          ? RoutePoint.encodeList(_activeRoutePoints)
          : null;
    await _isar.saveTelemetryRecord(record);
  }

  void _updateForegroundNotification() {
    ForegroundServiceManager.instance.updateNotification(
      speedKmh: state.displaySpeedKmh,
      tripKm: state.tripDistanceKm,
      timeFormatted: UnitConverter.formatMovingTime(state.movingTimeSeconds),
      isMetric: true,
    );
  }

  void toggleHudMirror() {
    state = state.copyWith(isHudMirrored: !state.isHudMirrored);
  }

  Future<void> startTripRecording() async {
    _recordingStartTime = DateTime.now();
    _recordedTripMeters = 0.0;
    _recordedTripSeconds = 0;
    _recordedTripMovingSeconds = 0;
    _recordedTripPauseSeconds = 0;
    _recordedTripMaxSpeedKmh = state.currentSpeedKmh;

    // Reset dashboard active trip counts so they cleanly mirror the recorded ride
    _activeTripMeters = 0.0;
    _activeTripMovingSeconds = 0;
    _maxSpeedKmh = state.currentSpeedKmh;

    _tripEvents.clear();
    _activeRoutePoints.clear();
    _currentSegmentIndex = 0;
    if (state.isGpsLocked && (state.latitude != 0.0 || state.longitude != 0.0)) {
      _activeRoutePoints.add(
        RoutePoint(
          latitude: state.latitude,
          longitude: state.longitude,
          speedKmh: state.displaySpeedKmh,
          timestampMs: _recordingStartTime!.millisecondsSinceEpoch,
          segmentIndex: 0,
        ),
      );
    }
    _routeRevision++;
    _tripEvents.add(
      TripEvent(
        type: 'start',
        timestamp: _recordingStartTime!,
        distanceKm: 0.0,
        speedKmh: state.currentSpeedKmh,
      ),
    );

    LocationService.instance.resetLastPosition();
    await _isar.resetTrip();

    state = state.copyWith(
      isRecordingTrip: true,
      isTripPaused: false,
      recordingStartTime: _recordingStartTime,
      tripDistanceKm: 0.0,
      tripDistanceMiles: 0.0,
      movingTimeSeconds: 0,
      averageSpeedKmh: 0.0,
      maxSpeedKmh: _maxSpeedKmh,
      recordedTripDistanceKm: 0.0,
      recordedTripSeconds: 0,
      recordedTripMaxSpeedKmh: _recordedTripMaxSpeedKmh,
      activeRoutePoints: List<RoutePoint>.unmodifiable(_activeRoutePoints),
      routeRevision: _routeRevision,
    );

    await _startTrackingServices();
  }

  void togglePauseTripRecording() {
    if (!state.isRecordingTrip) return;
    final willBePaused = !state.isTripPaused;
    final now = DateTime.now();
    final currentDistKm = UnitConverter.metersToKm(_recordedTripMeters);

    if (!willBePaused && _activeRoutePoints.isNotEmpty) {
      // Break polyline cleanly when resuming so paused travel doesn't draw a teleport line
      _currentSegmentIndex++;
    }

    _tripEvents.add(
      TripEvent(
        type: willBePaused ? 'pause' : 'resume',
        timestamp: now,
        distanceKm: currentDistKm,
        speedKmh: state.currentSpeedKmh,
      ),
    );

    state = state.copyWith(isTripPaused: willBePaused);
  }

  Future<TripRecord?> stopTripRecording() async {
    if (!state.isRecordingTrip) return null;

    final start = _recordingStartTime ?? DateTime.now();
    final end = DateTime.now();
    final distanceKm = UnitConverter.metersToKm(_recordedTripMeters);
    final durationSec = _recordedTripSeconds > 0
        ? _recordedTripSeconds
        : end.difference(start).inSeconds;
    final movingSec = _recordedTripMovingSeconds;
    final pauseSec = _recordedTripPauseSeconds;
    final topSpeed = _recordedTripMaxSpeedKmh;
    final avgSpeed = movingSec > 0
        ? distanceKm / (movingSec / 3600.0)
        : (durationSec > 0 ? distanceKm / (durationSec / 3600.0) : 0.0);

    _tripEvents.add(
      TripEvent(
        type: 'stop',
        timestamp: end,
        distanceKm: distanceKm,
        speedKmh: state.currentSpeedKmh,
      ),
    );

    final trip = TripRecord()
      ..startTime = start
      ..endTime = end
      ..distanceKm = distanceKm
      ..durationSeconds = durationSec
      ..movingDurationSeconds = movingSec
      ..pauseDurationSeconds = pauseSec
      ..topSpeedKmh = topSpeed
      ..avgSpeedKmh = avgSpeed
      ..title = _generateHumanTripTitle(start)
      ..rideMode = _activeRideMode.name
      ..isCompleted = true;
    trip.events = List.from(_tripEvents);
    trip.routePoints = List.from(_activeRoutePoints);

    await _isar.saveTrip(trip);

    // Reset all dashboard counts back to 0.0 ready for the next ride
    _activeTripMeters = 0.0;
    _activeTripMovingSeconds = 0;
    _maxSpeedKmh = 0.0;
    _recordedTripMeters = 0.0;
    _recordedTripSeconds = 0;
    _recordedTripMovingSeconds = 0;
    _recordedTripPauseSeconds = 0;
    _recordingStartTime = null;
    _tripEvents.clear();
    _activeRoutePoints.clear();
    _currentSegmentIndex = 0;
    _routeRevision++;
    LocationService.instance.resetLastPosition();
    await _stopTrackingServices();
    await _isar.resetTrip();

    state = state.copyWith(
      isRecordingTrip: false,
      isTripPaused: false,
      isGpsLocked: false,
      currentSpeedKmh: 0.0,
      currentSpeedMph: 0.0,
      displaySpeedKmh: 0.0,
      displaySpeedMph: 0.0,
      recordingStartTime: null,
      tripDistanceKm: 0.0,
      tripDistanceMiles: 0.0,
      movingTimeSeconds: 0,
      averageSpeedKmh: 0.0,
      maxSpeedKmh: 0.0,
      recordedTripDistanceKm: 0.0,
      recordedTripSeconds: 0,
      recordedTripMaxSpeedKmh: 0.0,
      activeRoutePoints: const [],
      routeRevision: _routeRevision,
    );

    return trip;
  }

  Future<void> discardActiveTripRecording() async {
    _recordingStartTime = null;
    _recordedTripMeters = 0.0;
    _recordedTripSeconds = 0;
    _recordedTripMovingSeconds = 0;
    _recordedTripPauseSeconds = 0;
    _recordedTripMaxSpeedKmh = 0.0;
    _tripEvents.clear();
    _activeRoutePoints.clear();
    _currentSegmentIndex = 0;
    _routeRevision++;

    _activeTripMeters = 0.0;
    _activeTripMovingSeconds = 0;
    _maxSpeedKmh = 0.0;
    LocationService.instance.resetLastPosition();
    await _stopTrackingServices();
    await _isar.resetTrip();

    state = state.copyWith(
      isRecordingTrip: false,
      isTripPaused: false,
      isGpsLocked: false,
      currentSpeedKmh: 0.0,
      currentSpeedMph: 0.0,
      displaySpeedKmh: 0.0,
      displaySpeedMph: 0.0,
      recordingStartTime: null,
      tripDistanceKm: 0.0,
      tripDistanceMiles: 0.0,
      movingTimeSeconds: 0,
      averageSpeedKmh: 0.0,
      maxSpeedKmh: 0.0,
      recordedTripDistanceKm: 0.0,
      recordedTripSeconds: 0,
      recordedTripMaxSpeedKmh: 0.0,
      activeRoutePoints: const [],
      routeRevision: _routeRevision,
    );
  }

  String _generateHumanTripTitle(DateTime dt) {
    final hour = dt.hour;
    final weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    final day = weekdays[dt.weekday - 1];

    if (hour >= 5 && hour < 12) {
      return '$day Morning Ride';
    } else if (hour >= 12 && hour < 17) {
      return '$day Afternoon Ride';
    } else if (hour >= 17 && hour < 21) {
      return '$day Evening Cruise';
    } else {
      return '$day Night Ride';
    }
  }

  Future<void> resetTrip() async {
    if (state.isRecordingTrip) {
      await discardActiveTripRecording();
      return;
    }

    _activeTripMeters = 0.0;
    _activeTripMovingSeconds = 0;
    _maxSpeedKmh = 0.0;
    LocationService.instance.resetLastPosition();

    await _isar.resetTrip();

    state = state.copyWith(
      tripDistanceKm: 0.0,
      tripDistanceMiles: 0.0,
      movingTimeSeconds: 0,
      averageSpeedKmh: 0.0,
      maxSpeedKmh: 0.0,
    );
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _batterySubscription?.cancel();
    _compassSubscription?.cancel();
    _persistenceTimer?.cancel();
    _movingSecondTimer?.cancel();
    _watchdogTimer?.cancel();
    _flushToDatabase();
    ForegroundServiceManager.instance.stopService();
    super.dispose();
  }
}
