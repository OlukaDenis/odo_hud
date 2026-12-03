import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/telemetry_record.dart';
import '../models/theme_config_record.dart';
import '../models/trip_record.dart';

class IsarService {
  static IsarService? _instance;
  static IsarService get instance => _instance ??= IsarService._();

  IsarService._();

  Isar? _isar;
  Completer<Isar>? _initCompleter;

  Future<Isar> get isar async {
    final existing = Isar.getInstance();
    if (existing != null && existing.isOpen) {
      _isar = existing;
      return existing;
    }
    if (_isar != null && _isar!.isOpen) {
      return _isar!;
    }
    if (_initCompleter != null) {
      return _initCompleter!.future;
    }

    _initCompleter = Completer<Isar>();
    try {
      final db = await _initDb();
      _isar = db;
      _initCompleter!.complete(db);
      return db;
    } catch (e, st) {
      _initCompleter!.completeError(e, st);
      _initCompleter = null;
      rethrow;
    }
  }

  Future<Isar> _initDb() async {
    final existing = Isar.getInstance();
    if (existing != null && existing.isOpen) {
      return existing;
    }

    final dir = await getApplicationDocumentsDirectory();
    Isar db;
    try {
      db = Isar.getInstance() ??
          await Isar.open(
            [TelemetryRecordSchema, ThemeConfigRecordSchema, TripRecordSchema],
            directory: dir.path,
            inspector: false,
          );
    } catch (e) {
      final fallback = Isar.getInstance();
      if (fallback != null && fallback.isOpen) {
        db = fallback;
      } else {
        rethrow;
      }
    }

    // Seed TelemetryRecord singleton (id = 1) if not exists
    final existingTelemetry = await db.telemetryRecords.get(1);
    if (existingTelemetry == null) {
      await db.writeTxn(() async {
        final initialTelemetry = TelemetryRecord()..id = 1;
        await db.telemetryRecords.put(initialTelemetry);
      });
    }

    // Seed ThemeConfigRecord singleton (id = 1) if not exists
    final existingTheme = await db.themeConfigRecords.get(1);
    if (existingTheme == null) {
      await db.writeTxn(() async {
        final initialTheme = ThemeConfigRecord()..id = 1;
        await db.themeConfigRecords.put(initialTheme);
      });
    }

    return db;
  }

  Future<void> _writeQueue = Future.value();

  Future<T> _enqueueWrite<T>(Future<T> Function(Isar db) action) {
    final completer = Completer<T>();
    _writeQueue = _writeQueue.then((_) async {
      try {
        final db = await isar;
        final result = await db.writeTxn(() => action(db));
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    }).catchError((_) {});
    return completer.future;
  }

  Future<TelemetryRecord> getTelemetryRecord() async {
    final db = await isar;
    final record = await db.telemetryRecords.get(1);
    return record ?? (TelemetryRecord()..id = 1);
  }

  Future<void> saveTelemetryRecord(TelemetryRecord record) {
    return _enqueueWrite((db) async {
      record.id = 1;
      record.lastSavedTimestamp = DateTime.now();
      await db.telemetryRecords.put(record);
    });
  }

  Future<void> resetTrip() {
    return _enqueueWrite((db) async {
      final record =
          await db.telemetryRecords.get(1) ?? (TelemetryRecord()..id = 1);
      record.activeTripMeters = 0.0;
      record.activeTripMovingSeconds = 0;
      record.maxSpeedKmh = 0.0;
      record.activeRoutePointsJson = null;
      record.lastSavedTimestamp = DateTime.now();
      await db.telemetryRecords.put(record);
    });
  }

  Future<ThemeConfigRecord> getThemeConfig() async {
    final db = await isar;
    final config = await db.themeConfigRecords.get(1);
    final theme = config ?? (ThemeConfigRecord()..id = 1);
    if (theme.speedFontFamily.isEmpty || theme.speedFontFamily == 'Bebas Neue') {
      theme.speedFontFamily = 'Inter';
    }
    return theme;
  }

  Stream<ThemeConfigRecord?> watchThemeConfig() async* {
    final db = await isar;
    yield* db.themeConfigRecords.watchObject(1, fireImmediately: true);
  }

  Future<void> saveThemeConfig(ThemeConfigRecord config) {
    return _enqueueWrite((db) async {
      config.id = 1;
      await db.themeConfigRecords.put(config);
    });
  }

  Future<bool> isOnboardingCompleted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.containsKey('onboarding_completed')) {
        return prefs.getBool('onboarding_completed') ?? false;
      }
    } catch (_) {}

    try {
      final config = await getThemeConfig();
      return config.onboardingCompleted;
    } catch (_) {
      return false;
    }
  }

  Future<void> setOnboardingCompleted(bool completed) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('onboarding_completed', completed);
    } catch (e) {
      debugPrint('Error saving onboarding in SharedPreferences: $e');
    }

    try {
      await _enqueueWrite((db) async {
        final config = await getThemeConfig();
        config.onboardingCompleted = completed;
        await db.themeConfigRecords.put(config);
      });
    } catch (e) {
      debugPrint('Error setting onboarding completed: $e');
    }
  }

  // --- Trip Records ---

  static const _uuid = Uuid();

  Future<Id> saveTrip(TripRecord trip) {
    if (trip.syncUuid == null || trip.syncUuid!.isEmpty) {
      trip.syncUuid = _uuid.v4();
    }
    return _enqueueWrite((db) async {
      return await db.tripRecords.put(trip);
    });
  }

  Future<TripRecord?> getTripBySyncUuid(String syncUuid) async {
    final db = await isar;
    return db.tripRecords.filter().syncUuidEqualTo(syncUuid).findFirst();
  }

  Future<List<TripRecord>> getAllTripsWithSyncUuids() async {
    final trips = await getAllTrips();
    final missing = trips.where((t) => t.syncUuid == null || t.syncUuid!.isEmpty).toList();
    if (missing.isNotEmpty) {
      await _enqueueWrite((db) async {
        for (final t in missing) {
          t.syncUuid = _uuid.v4();
          await db.tripRecords.put(t);
        }
      });
    }
    return trips;
  }

  Future<List<TripRecord>> getAllTrips() async {
    final db = await isar;
    return await db.tripRecords.where().sortByStartTimeDesc().findAll();
  }

  Stream<List<TripRecord>> watchAllTrips() async* {
    final db = await isar;
    yield* db.tripRecords.where().sortByStartTimeDesc().watch(fireImmediately: true);
  }

  Future<bool> deleteTrip(Id id) {
    return _enqueueWrite((db) async {
      return await db.tripRecords.delete(id);
    });
  }

  Future<void> clearAllTrips() {
    return _enqueueWrite((db) async {
      await db.tripRecords.clear();
    });
  }
}
