import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../core/constants/map_styles.dart';

/// Supported Google Maps themes selectable in Settings and on the live Map view.
/// Defaults to [MapThemeOption.light].
enum MapThemeOption {
  light,
  dark,
  standard,
  satellite,
  hybrid,
  terrain;

  String get label {
    switch (this) {
      case MapThemeOption.light:
        return 'Light';
      case MapThemeOption.dark:
        return 'Dark (AMOLED)';
      case MapThemeOption.standard:
        return 'Standard';
      case MapThemeOption.satellite:
        return 'Satellite';
      case MapThemeOption.hybrid:
        return 'Hybrid';
      case MapThemeOption.terrain:
        return 'Terrain';
    }
  }

  String get shortLabel {
    switch (this) {
      case MapThemeOption.light:
        return 'LIGHT';
      case MapThemeOption.dark:
        return 'DARK';
      case MapThemeOption.standard:
        return 'STD';
      case MapThemeOption.satellite:
        return 'SAT';
      case MapThemeOption.hybrid:
        return 'HYBRID';
      case MapThemeOption.terrain:
        return 'TERRAIN';
    }
  }

  String get description {
    switch (this) {
      case MapThemeOption.light:
        return 'Clean minimalist light road map (Default)';
      case MapThemeOption.dark:
        return 'High-contrast AMOLED dark night navigation';
      case MapThemeOption.standard:
        return 'Classic Google Maps with full landmarks & POIs';
      case MapThemeOption.satellite:
        return 'Pure aerial satellite imagery';
      case MapThemeOption.hybrid:
        return 'Satellite imagery with road & street labels';
      case MapThemeOption.terrain:
        return 'Topographic elevation, hills & contours';
    }
  }

  IconData get icon {
    switch (this) {
      case MapThemeOption.light:
        return Icons.light_mode_rounded;
      case MapThemeOption.dark:
        return Icons.dark_mode_rounded;
      case MapThemeOption.standard:
        return Icons.map_rounded;
      case MapThemeOption.satellite:
        return Icons.satellite_alt_rounded;
      case MapThemeOption.hybrid:
        return Icons.layers_rounded;
      case MapThemeOption.terrain:
        return Icons.terrain_rounded;
    }
  }

  MapType get mapType {
    switch (this) {
      case MapThemeOption.light:
      case MapThemeOption.dark:
      case MapThemeOption.standard:
        return MapType.normal;
      case MapThemeOption.satellite:
        return MapType.satellite;
      case MapThemeOption.hybrid:
        return MapType.hybrid;
      case MapThemeOption.terrain:
        return MapType.terrain;
    }
  }

  /// Custom Google Maps JSON style, or `null` when using native Google styling.
  String? get mapStyleJson {
    switch (this) {
      case MapThemeOption.light:
        return MapStyles.cleanLight;
      case MapThemeOption.dark:
        return MapStyles.amoledDark;
      case MapThemeOption.standard:
      case MapThemeOption.satellite:
      case MapThemeOption.hybrid:
      case MapThemeOption.terrain:
        return null;
    }
  }

  /// Whether this map background is predominantly light (used to keep white
  /// normal-speed polylines clearly visible).
  bool get isLightBackground {
    switch (this) {
      case MapThemeOption.light:
      case MapThemeOption.standard:
      case MapThemeOption.terrain:
        return true;
      case MapThemeOption.dark:
      case MapThemeOption.satellite:
      case MapThemeOption.hybrid:
        return false;
    }
  }

  static MapThemeOption fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'dark':
        return MapThemeOption.dark;
      case 'standard':
        return MapThemeOption.standard;
      case 'satellite':
        return MapThemeOption.satellite;
      case 'hybrid':
        return MapThemeOption.hybrid;
      case 'terrain':
        return MapThemeOption.terrain;
      case 'light':
      default:
        return MapThemeOption.light;
    }
  }
}
