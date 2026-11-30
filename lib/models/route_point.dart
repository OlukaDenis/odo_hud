import 'dart:convert';

/// Compact immutable GPS breadcrumb recorded during an active trip.
///
/// Uses short JSON keys (`la`, `lo`, `s`, `t`, `g`) to keep serialized Isar
/// payloads small (~55 bytes/point) even on multi-hour rides.
class RoutePoint {
  final double latitude;
  final double longitude;
  final double speedKmh;
  final int timestampMs;

  /// Segment index incremented on pause->resume or GPS signal gaps (> 15s)
  /// so polylines break cleanly instead of drawing straight teleport lines.
  final int segmentIndex;

  const RoutePoint({
    required this.latitude,
    required this.longitude,
    required this.speedKmh,
    required this.timestampMs,
    this.segmentIndex = 0,
  });

  DateTime get timestamp => DateTime.fromMillisecondsSinceEpoch(timestampMs);

  Map<String, dynamic> toJson() => {
        'la': double.parse(latitude.toStringAsFixed(6)),
        'lo': double.parse(longitude.toStringAsFixed(6)),
        's': double.parse(speedKmh.toStringAsFixed(1)),
        't': timestampMs,
        if (segmentIndex != 0) 'g': segmentIndex,
      };

  factory RoutePoint.fromJson(Map<String, dynamic> json) => RoutePoint(
        latitude: (json['la'] as num).toDouble(),
        longitude: (json['lo'] as num).toDouble(),
        speedKmh: (json['s'] as num?)?.toDouble() ?? 0.0,
        timestampMs: (json['t'] as num).toInt(),
        segmentIndex: (json['g'] as num?)?.toInt() ?? 0,
      );

  static String encodeList(List<RoutePoint> points) {
    if (points.isEmpty) return '';
    return jsonEncode(points.map((p) => p.toJson()).toList());
  }

  static List<RoutePoint> decodeList(String? rawJson) {
    if (rawJson == null || rawJson.isEmpty) return [];
    try {
      final list = jsonDecode(rawJson) as List<dynamic>;
      return list
          .map((e) => RoutePoint.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RoutePoint &&
          runtimeType == other.runtimeType &&
          latitude == other.latitude &&
          longitude == other.longitude &&
          speedKmh == other.speedKmh &&
          timestampMs == other.timestampMs &&
          segmentIndex == other.segmentIndex;

  @override
  int get hashCode =>
      latitude.hashCode ^
      longitude.hashCode ^
      speedKmh.hashCode ^
      timestampMs.hashCode ^
      segmentIndex.hashCode;
}
