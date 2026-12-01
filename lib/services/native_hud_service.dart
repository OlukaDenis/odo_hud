import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform-safe bridge to Android's native HUD services:
/// - Floating draggable HUD overlay (`HudOverlayService`)
/// - 4x2 Home-Screen Launcher Widget (`OdoHudWidgetProvider`)
/// - Sleek custom vector-icon foreground trip notification & job notifications (`HudNotificationHelper`)
/// - MediaStore CSV download export (`Downloads/OdoHUD/`)
class NativeHudService {
  NativeHudService._();
  static final NativeHudService instance = NativeHudService._();

  static const MethodChannel _channel =
      MethodChannel('com.dennytech.odohud/native_hud');

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Future<String> getAppVersion() async {
    if (!_isAndroid) return '1.0.14';
    try {
      final version = await _channel.invokeMethod<String>('getAppVersion');
      if (version != null && version.isNotEmpty) return version;
    } catch (_) {}
    return '1.0.14';
  }

  Future<bool> hasOverlayPermission() async {
    if (!_isAndroid) return false;
    try {
      final result = await _channel.invokeMethod<bool>('hasOverlayPermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestOverlayPermission() async {
    if (!_isAndroid) return false;
    try {
      final result =
          await _channel.invokeMethod<bool>('requestOverlayPermission');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> showOverlay({
    required String speed,
    required String unit,
    required String time,
    required String mode,
    required int speedColor,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('showOverlay', {
        'speed': speed,
        'unit': unit,
        'time': time,
        'mode': mode,
        'speedColor': speedColor,
      });
    } catch (_) {}
  }

  Future<void> updateOverlay({
    required String speed,
    required String unit,
    required String time,
    required String mode,
    required int speedColor,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('updateOverlay', {
        'speed': speed,
        'unit': unit,
        'time': time,
        'mode': mode,
        'speedColor': speedColor,
      });
    } catch (_) {}
  }

  Future<void> hideOverlay() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('hideOverlay');
    } catch (_) {}
  }

  Future<void> updateHomeWidget({
    required bool isRecording,
    required bool isPaused,
    required String rideMode,
    required String primaryValue,
    required String primaryUnit,
    required String metricLeft,
    required String metricRight,
    required int speedColor,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('updateHomeWidget', {
        'isRecording': isRecording,
        'isPaused': isPaused,
        'rideMode': rideMode,
        'primaryValue': primaryValue,
        'primaryUnit': primaryUnit,
        'metricLeft': metricLeft,
        'metricRight': metricRight,
        'speedColor': speedColor,
      });
    } catch (_) {}
  }

  Future<void> showTripNotification({
    required String speedText,
    required String distanceText,
    required String timeText,
    required String rideMode,
    required bool isPaused,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('showTripNotification', {
        'speedText': speedText,
        'distanceText': distanceText,
        'timeText': timeText,
        'rideMode': rideMode,
        'isPaused': isPaused,
      });
    } catch (_) {}
  }

  Future<void> cancelTripNotification() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('cancelTripNotification');
    } catch (_) {}
  }

  Future<void> showJobProgressNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('showJobProgressNotification', {
        'id': id,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  Future<void> showJobCompleteNotification({
    required int id,
    required String title,
    required String body,
    String? filePath,
    String? contentUri,
  }) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('showJobCompleteNotification', {
        'id': id,
        'title': title,
        'body': body,
        'filePath': filePath,
        'contentUri': contentUri,
      });
    } catch (_) {}
  }

  /// Saves CSV content to `Downloads/OdoHUD/<fileName>` via Android MediaStore
  /// (API 29+) or app-scoped external storage fallback.
  /// Returns a map with `displayPath`, `contentUri`, and `filePath`, or null on non-Android.
  Future<Map<String, String>?> saveCsvToDownloads({
    required String fileName,
    required String csvContent,
  }) async {
    if (!_isAndroid) return null;
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveCsvToDownloads',
        {
          'fileName': fileName,
          'csvContent': csvContent,
        },
      );
      if (result == null) return null;
      return result.map((k, v) => MapEntry(k, v?.toString() ?? ''));
    } catch (e) {
      debugPrint('NativeHudService.saveCsvToDownloads failed: $e');
      return null;
    }
  }

  /// Saves PNG bytes into `Pictures/OdoHUD/<fileName>` via Android MediaStore.
  Future<Map<String, String>?> saveImageToGallery({
    required String fileName,
    required Uint8List pngBytes,
  }) async {
    if (!_isAndroid) return null;
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'saveImageToGallery',
        {
          'fileName': fileName,
          'pngBytes': pngBytes,
        },
      );
      if (result == null) return null;
      return result.map((k, v) => MapEntry(k, v?.toString() ?? ''));
    } catch (e) {
      debugPrint('NativeHudService.saveImageToGallery failed: $e');
      return null;
    }
  }
}
