import 'dart:convert';
import 'package:isar/isar.dart';
import '../../models/ride_mode.dart';
import '../../models/route_point.dart';

part 'trip_record.g.dart';

class TripEvent {
  final String type; // 'start', 'pause', 'resume', 'stop'
  final DateTime timestamp;
  final double distanceKm;
  final double? speedKmh;
  final double? latitude;
  final double? longitude;
  final String? address;

  const TripEvent({
    required this.type,
    required this.timestamp,
    required this.distanceKm,
    this.speedKmh,
    this.latitude,
    this.longitude,
    this.address,
  });

  TripEvent copyWith({
    String? type,
    DateTime? timestamp,
    double? distanceKm,
    double? speedKmh,
    double? latitude,
    double? longitude,
    String? address,
  }) {
    return TripEvent(
      type: type ?? this.type,
      timestamp: timestamp ?? this.timestamp,
      distanceKm: distanceKm ?? this.distanceKm,
      speedKmh: speedKmh ?? this.speedKmh,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
    );
  }

  bool get hasCoordinates =>
      latitude != null &&
      longitude != null &&
      (latitude != 0.0 || longitude != 0.0);

  Map<String, dynamic> toJson() => {
        'type': type,
        'timestamp': timestamp.toIso8601String(),
        'distanceKm': distanceKm,
        if (speedKmh != null) 'speedKmh': speedKmh,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (address != null && address!.isNotEmpty) 'address': address,
      };

  factory TripEvent.fromJson(Map<String, dynamic> json) => TripEvent(
        type: json['type'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        distanceKm: (json['distanceKm'] as num).toDouble(),
        speedKmh: (json['speedKmh'] as num?)?.toDouble(),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        address: json['address'] as String?,
      );
}

@collection
class TripRecord {
  Id id = Isar.autoIncrement;

  @Index()
  String? syncUuid;

  late DateTime startTime;
  DateTime? endTime;

  double distanceKm = 0.0;
  double topSpeedKmh = 0.0;
  double avgSpeedKmh = 0.0;
  int durationSeconds = 0; // Total duration in seconds (elapsed)
  int movingDurationSeconds = 0; // Active moving seconds
  int pauseDurationSeconds = 0; // Paused/stopped seconds

  String title = '';
  bool isCompleted = true;

  String? eventsJson;
  String? routePointsJson;
  String? rideMode; // 'car' or 'motorbike' (defaults to 'car' for legacy rides)

  @ignore
  RideMode get resolvedRideMode => RideMode.fromString(rideMode);

  @ignore
  List<TripEvent> get events {
    if (eventsJson == null || eventsJson!.isEmpty) return [];
    try {
      final list = jsonDecode(eventsJson!) as List<dynamic>;
      return list
          .map((e) => TripEvent.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  set events(List<TripEvent> list) {
    eventsJson = jsonEncode(list.map((e) => e.toJson()).toList());
  }

  @ignore
  List<RoutePoint> get routePoints => RoutePoint.decodeList(routePointsJson);

  set routePoints(List<RoutePoint> list) {
    routePointsJson = list.isEmpty ? null : RoutePoint.encodeList(list);
  }
}
