import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../data/database/isar_service.dart';
import '../data/models/trip_record.dart';
import 'native_hud_service.dart';
import 'trip_csv_service.dart';

enum AppJobType { exportCsv, importCsv, custom }

enum AppJobStatus { queued, running, completed, failed }

class AppJobEvent {
  final int id;
  final AppJobType type;
  final AppJobStatus status;
  final String title;
  final String message;
  final DateTime timestamp;

  const AppJobEvent({
    required this.id,
    required this.type,
    required this.status,
    required this.title,
    required this.message,
    required this.timestamp,
  });
}

class JobQueueState {
  final AppJobEvent? activeJob;
  final int pendingCount;
  final AppJobEvent? lastCompleted;

  const JobQueueState({
    this.activeJob,
    this.pendingCount = 0,
    this.lastCompleted,
  });

  bool get isBusy => activeJob != null || pendingCount > 0;

  JobQueueState copyWith({
    AppJobEvent? activeJob,
    bool clearActiveJob = false,
    int? pendingCount,
    AppJobEvent? lastCompleted,
  }) {
    return JobQueueState(
      activeJob: clearActiveJob ? null : (activeJob ?? this.activeJob),
      pendingCount: pendingCount ?? this.pendingCount,
      lastCompleted: lastCompleted ?? this.lastCompleted,
    );
  }
}

class _QueuedJob {
  final int id;
  final AppJobType type;
  final String title;
  final Future<String> Function() runner;
  final Completer<String> completer;

  _QueuedJob({
    required this.id,
    required this.type,
    required this.title,
    required this.runner,
    required this.completer,
  });
}

/// Top-level isolate worker: encodes plain DTO maps into RFC-4180 CSV.
String _encodeTripDtosInIsolate(List<Map<String, dynamic>> dtos) {
  final trips = dtos.map(_tripFromDto).toList(growable: false);
  return TripCsvService.encodeTripsToCsv(trips);
}

/// Top-level isolate worker: parses RFC-4180 CSV into plain DTO maps.
List<Map<String, dynamic>> _parseCsvToDtosInIsolate(String csvContent) {
  final trips = TripCsvService.parseTripsFromCsv(csvContent);
  return trips.map(_tripToDto).toList(growable: false);
}

Map<String, dynamic> _tripToDto(TripRecord trip) {
  return {
    'title': trip.title,
    'rideMode': trip.resolvedRideMode.name,
    'startTime': trip.startTime.toIso8601String(),
    'endTime': trip.endTime?.toIso8601String(),
    'distanceKm': trip.distanceKm,
    'durationSeconds': trip.durationSeconds,
    'movingDurationSeconds': trip.movingDurationSeconds,
    'pauseDurationSeconds': trip.pauseDurationSeconds,
    'avgSpeedKmh': trip.avgSpeedKmh,
    'topSpeedKmh': trip.topSpeedKmh,
    'isCompleted': trip.isCompleted,
    'eventsJson': trip.eventsJson,
    'routePointsJson': trip.routePointsJson,
  };
}

TripRecord _tripFromDto(Map<String, dynamic> dto) {
  return TripRecord()
    ..title = (dto['title'] as String?) ?? ''
    ..rideMode = (dto['rideMode'] as String?) ?? 'car'
    ..startTime = DateTime.parse(dto['startTime'] as String)
    ..endTime = dto['endTime'] != null
        ? DateTime.tryParse(dto['endTime'] as String)
        : null
    ..distanceKm = (dto['distanceKm'] as num?)?.toDouble() ?? 0.0
    ..durationSeconds = (dto['durationSeconds'] as num?)?.toInt() ?? 0
    ..movingDurationSeconds =
        (dto['movingDurationSeconds'] as num?)?.toInt() ?? 0
    ..pauseDurationSeconds =
        (dto['pauseDurationSeconds'] as num?)?.toInt() ?? 0
    ..avgSpeedKmh = (dto['avgSpeedKmh'] as num?)?.toDouble() ?? 0.0
    ..topSpeedKmh = (dto['topSpeedKmh'] as num?)?.toDouble() ?? 0.0
    ..isCompleted = (dto['isCompleted'] as bool?) ?? true
    ..eventsJson = dto['eventsJson'] as String?
    ..routePointsJson = dto['routePointsJson'] as String?;
}

/// FIFO background job queue for heavy I/O & CSV serialization tasks.
///
/// Offloads CSV encoding/parsing to Dart background [Isolate.run] workers and
/// notifies the user via native Android progress & completion notifications.
class AppJobQueue {
  AppJobQueue._();
  static final AppJobQueue instance = AppJobQueue._();

  /// Visible for unit testing isolated queue instances.
  AppJobQueue.forTesting();

  final Queue<_QueuedJob> _queue = Queue<_QueuedJob>();
  bool _isProcessing = false;
  int _nextJobId = 3100;

  final StreamController<JobQueueState> _stateController =
      StreamController<JobQueueState>.broadcast();
  JobQueueState _state = const JobQueueState();

  JobQueueState get state => _state;
  Stream<JobQueueState> get stateStream => _stateController.stream;

  void _emit(JobQueueState next) {
    _state = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  /// Pure helper for running CSV encoding in a background isolate.
  static Future<String> encodeTripsInBackground(List<TripRecord> trips) {
    final dtos = trips.map(_tripToDto).toList(growable: false);
    return Isolate.run(() => _encodeTripDtosInIsolate(dtos));
  }

  /// Pure helper for running CSV parsing in a background isolate.
  static Future<List<TripRecord>> parseCsvInBackground(String csvContent) async {
    final dtos = await Isolate.run(() => _parseCsvToDtosInIsolate(csvContent));
    return dtos.map(_tripFromDto).toList(growable: false);
  }

  /// Enqueues an arbitrary background job in strict FIFO order.
  Future<String> enqueueJob({
    required AppJobType type,
    required String title,
    required Future<String> Function() runner,
  }) {
    final id = _nextJobId++;
    final completer = Completer<String>();
    _queue.add(
      _QueuedJob(
        id: id,
        type: type,
        title: title,
        runner: runner,
        completer: completer,
      ),
    );
    _emit(_state.copyWith(pendingCount: _queue.length));
    _pump();
    return completer.future;
  }

  /// Enqueues a CSV export job on the background queue.
  /// Encodes in an isolate, saves to `Downloads/OdoHUD/`, and posts a completion
  /// notification whose tap opens the Android Share sheet.
  Future<String> enqueueExportCsv(
    List<TripRecord> trips, {
    String? filterLabel,
  }) {
    final count = trips.length;
    final tripWord = count == 1 ? 'trip' : 'trips';
    final jobId = _nextJobId;

    return enqueueJob(
      type: AppJobType.exportCsv,
      title: 'Exporting $count $tripWord',
      runner: () async {
        await NativeHudService.instance.showJobProgressNotification(
          id: jobId,
          title: 'Exporting Trips',
          body: 'Preparing $count $tripWord in background...',
        );

        final csv = await encodeTripsInBackground(trips);
        final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
        final fileName = 'odohud_trips_$stamp.csv';

        final saved = await NativeHudService.instance.saveCsvToDownloads(
          fileName: fileName,
          csvContent: csv,
        );

        String displayPath;
        String? filePath;
        String? contentUri;

        if (saved != null &&
            ((saved['contentUri']?.isNotEmpty ?? false) ||
                (saved['filePath']?.isNotEmpty ?? false))) {
          displayPath = saved['displayPath'] ?? 'Downloads/OdoHUD/$fileName';
          filePath = saved['filePath'];
          contentUri = saved['contentUri'];
        } else {
          final dir = await getApplicationDocumentsDirectory();
          final file = File('${dir.path}/$fileName');
          await file.writeAsString(csv, flush: true);
          displayPath = file.path;
          filePath = file.path;
        }

        final labelSuffix =
            (filterLabel != null && filterLabel.isNotEmpty) ? ' ($filterLabel)' : '';
        final message =
            'Exported $count $tripWord$labelSuffix to $displayPath • Tap to share';

        await NativeHudService.instance.showJobCompleteNotification(
          id: jobId,
          title: 'CSV Export Ready',
          body: message,
          filePath: filePath,
          contentUri: contentUri,
        );

        return message;
      },
    );
  }

  /// Enqueues a CSV import job on the background queue.
  /// Reads and parses the file in a background isolate, deduplicates against
  /// existing Isar records, saves new trips, and posts a completion notification.
  Future<String> enqueueImportCsv(String filePath) {
    final jobId = _nextJobId;

    return enqueueJob(
      type: AppJobType.importCsv,
      title: 'Importing Trips',
      runner: () async {
        await NativeHudService.instance.showJobProgressNotification(
          id: jobId,
          title: 'Importing Trips',
          body: 'Reading and validating CSV in background...',
        );

        final content = await File(filePath).readAsString();
        final parsedTrips = await parseCsvInBackground(content);

        if (parsedTrips.isEmpty) {
          const msg = 'No valid trip rows found in this CSV file.';
          await NativeHudService.instance.showJobCompleteNotification(
            id: jobId,
            title: 'CSV Import Finished',
            body: msg,
          );
          return msg;
        }

        final isar = IsarService.instance;
        final existingTrips = await isar.getAllTrips();
        final existingKeys = existingTrips
            .map((t) => _dedupeKey(t.startTime, t.distanceKm))
            .toSet();

        int imported = 0;
        int skipped = 0;
        for (final trip in parsedTrips) {
          final key = _dedupeKey(trip.startTime, trip.distanceKm);
          if (existingKeys.contains(key)) {
            skipped++;
            continue;
          }
          await isar.saveTrip(trip);
          existingKeys.add(key);
          imported++;
        }

        final message = skipped > 0
            ? 'Imported $imported ${imported == 1 ? 'trip' : 'trips'} ($skipped duplicates skipped)'
            : 'Imported $imported ${imported == 1 ? 'trip' : 'trips'}';

        await NativeHudService.instance.showJobCompleteNotification(
          id: jobId,
          title: 'CSV Import Complete',
          body: message,
        );

        return message;
      },
    );
  }

  static String _dedupeKey(DateTime startTime, double distanceKm) {
    return '${startTime.millisecondsSinceEpoch}_${distanceKm.toStringAsFixed(2)}';
  }

  Future<void> _pump() async {
    if (_isProcessing) return;
    _isProcessing = true;

    while (_queue.isNotEmpty) {
      final job = _queue.removeFirst();
      _emit(
        _state.copyWith(
          activeJob: AppJobEvent(
            id: job.id,
            type: job.type,
            status: AppJobStatus.running,
            title: job.title,
            message: 'Running...',
            timestamp: DateTime.now(),
          ),
          pendingCount: _queue.length,
        ),
      );

      try {
        final resultMessage = await job.runner();
        final completedEvent = AppJobEvent(
          id: job.id,
          type: job.type,
          status: AppJobStatus.completed,
          title: job.title,
          message: resultMessage,
          timestamp: DateTime.now(),
        );
        _emit(
          _state.copyWith(
            clearActiveJob: true,
            pendingCount: _queue.length,
            lastCompleted: completedEvent,
          ),
        );
        if (!job.completer.isCompleted) {
          job.completer.complete(resultMessage);
        }
      } catch (e, st) {
        debugPrint('AppJobQueue job ${job.id} (${job.title}) failed: $e');
        if (job.type == AppJobType.exportCsv ||
            job.type == AppJobType.importCsv) {
          await NativeHudService.instance.showJobCompleteNotification(
            id: job.id,
            title: '${job.title} Failed',
            body: e.toString(),
          );
        }
        final failedEvent = AppJobEvent(
          id: job.id,
          type: job.type,
          status: AppJobStatus.failed,
          title: job.title,
          message: e.toString(),
          timestamp: DateTime.now(),
        );
        _emit(
          _state.copyWith(
            clearActiveJob: true,
            pendingCount: _queue.length,
            lastCompleted: failedEvent,
          ),
        );
        if (!job.completer.isCompleted) {
          job.completer.completeError(e, st);
        }
      }
    }

    _isProcessing = false;
  }
}

final jobQueueProvider = StreamProvider<JobQueueState>((ref) async* {
  yield AppJobQueue.instance.state;
  yield* AppJobQueue.instance.stateStream;
});
