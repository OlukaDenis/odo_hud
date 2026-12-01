import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/map_theme_option.dart';

final mapThemeProvider =
    StateNotifierProvider<MapThemeNotifier, MapThemeOption>((ref) {
  return MapThemeNotifier();
});

class MapThemeNotifier extends StateNotifier<MapThemeOption> {
  static const String _prefKey = 'map_theme_option';

  MapThemeNotifier() : super(MapThemeOption.light) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      if (saved != null) {
        state = MapThemeOption.fromString(saved);
      }
    } catch (e) {
      debugPrint('Error loading map theme preference: $e');
    }
  }

  Future<void> setMapTheme(MapThemeOption option) async {
    if (state == option) return;
    state = option;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefKey, option.name);
    } catch (e) {
      debugPrint('Error saving map theme preference: $e');
    }
  }
}
