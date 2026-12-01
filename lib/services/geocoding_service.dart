import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';

/// Native OS reverse geocoding service (Android Geocoder / iOS CLGeocoder).
/// Free (no Google Cloud billing), cached in-memory, and completely offline-safe.
class GeocodingService {
  static final GeocodingService instance = GeocodingService._();
  GeocodingService._();

  final Map<String, String> _cache = {};

  /// Resolves a concise human-readable street & locality address for `(lat, lng)`.
  /// Returns `null` safely if offline, on unsupported platforms, or if lookup fails.
  Future<String?> reverseGeocode(
    double latitude,
    double longitude, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    if (kIsWeb) return null;
    if (latitude == 0.0 && longitude == 0.0) return null;

    final cacheKey =
        '${latitude.toStringAsFixed(4)},${longitude.toStringAsFixed(4)}';
    final cached = _cache[cacheKey];
    if (cached != null) return cached;

    try {
      final placemarks = await placemarkFromCoordinates(latitude, longitude)
          .timeout(timeout);
      if (placemarks.isEmpty) return null;

      final formatted = formatPlacemark(placemarks.first);
      if (formatted != null && formatted.isNotEmpty) {
        _cache[cacheKey] = formatted;
        return formatted;
      }
    } catch (e) {
      debugPrint('Reverse geocoding skipped/failed: $e');
    }
    return null;
  }

  /// Formats a [Placemark] into a crisp, deduplicated street + area label
  /// (e.g. "Kenyatta Ave, Nairobi").
  static String? formatPlacemark(Placemark place) {
    final parts = <String>[];

    void addUnique(String? raw) {
      final cleaned = raw?.trim();
      if (cleaned == null || cleaned.isEmpty) return;
      // Skip pure plus-codes if we can get better street/locality names
      if (cleaned.contains('+') && parts.isNotEmpty) return;
      final lower = cleaned.toLowerCase();
      if (!parts.any((p) => p.toLowerCase() == lower)) {
        parts.add(cleaned);
      }
    }

    // Prefer street/thoroughfare + subLocality/locality
    final street = (place.thoroughfare != null && place.thoroughfare!.isNotEmpty)
        ? place.thoroughfare
        : place.street;
    addUnique(street);
    addUnique(place.subLocality);
    addUnique(place.locality);

    if (parts.isEmpty) {
      addUnique(place.subAdministrativeArea);
      addUnique(place.administrativeArea);
    }

    if (parts.isEmpty) return null;
    return parts.take(2).join(', ');
  }
}
