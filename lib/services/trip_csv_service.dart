import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/database/isar_service.dart';
import '../data/models/trip_record.dart';

class CsvImportResult {
  final int importedCount;
  final int skippedDuplicates;
  final bool cancelled;
  final String? errorMessage;

  const CsvImportResult({
    this.importedCount = 0,
    this.skippedDuplicates = 0,
    this.cancelled = false,
    this.errorMessage,
  });
}

/// Lossless RFC-4180 CSV exporter & importer for OdoHUD [TripRecord]s.
///
/// Opens cleanly in Excel/Google Sheets while preserving full `events_json`
/// (with lat/lng & street addresses) and `route_points_json` so rides can be
/// restored on a new device or uploaded to a future web portal for map replay.
class TripCsvService {
  TripCsvService._();

  static const List<String> headers = [
    'title',
    'ride_mode',
    'start_time',
    'end_time',
    'distance_km',
    'duration_seconds',
    'moving_duration_seconds',
    'pause_duration_seconds',
    'avg_speed_kmh',
    'top_speed_kmh',
    'start_address',
    'end_address',
    'events_json',
    'route_points_json',
  ];

  /// Escapes a single RFC-4180 CSV field.
  static String escapeField(String value) {
    final needsQuoting = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuoting) return value;
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Encodes a list of [TripRecord]s into an RFC-4180 CSV string.
  static String encodeTripsToCsv(List<TripRecord> trips) {
    final buffer = StringBuffer();
    buffer.writeln(headers.join(','));

    for (final trip in trips) {
      final events = trip.events;
      String startAddress = '';
      String endAddress = '';
      for (final e in events) {
        if (e.type == 'start' && (e.address?.isNotEmpty ?? false)) {
          startAddress = e.address!;
        } else if (e.type == 'stop' && (e.address?.isNotEmpty ?? false)) {
          endAddress = e.address!;
        }
      }

      final row = <String>[
        trip.title,
        trip.resolvedRideMode.name,
        trip.startTime.toIso8601String(),
        trip.endTime?.toIso8601String() ?? '',
        trip.distanceKm.toStringAsFixed(4),
        trip.durationSeconds.toString(),
        trip.movingDurationSeconds.toString(),
        trip.pauseDurationSeconds.toString(),
        trip.avgSpeedKmh.toStringAsFixed(2),
        trip.topSpeedKmh.toStringAsFixed(2),
        startAddress,
        endAddress,
        trip.eventsJson ?? '',
        trip.routePointsJson ?? '',
      ];
      buffer.writeln(row.map(escapeField).join(','));
    }

    return buffer.toString();
  }

  /// Parses an RFC-4180 CSV string back into [TripRecord] objects.
  static List<TripRecord> parseTripsFromCsv(String csvContent) {
    final rows = parseCsvRows(csvContent);
    if (rows.length < 2) return const [];

    final headerRow = rows.first.map((h) => h.trim().toLowerCase()).toList();
    int col(String name) => headerRow.indexOf(name);

    final idxTitle = col('title');
    final idxRideMode = col('ride_mode');
    final idxStartTime = col('start_time');
    final idxEndTime = col('end_time');
    final idxDist = col('distance_km');
    final idxDur = col('duration_seconds');
    final idxMoving = col('moving_duration_seconds');
    final idxPause = col('pause_duration_seconds');
    final idxAvg = col('avg_speed_kmh');
    final idxTop = col('top_speed_kmh');
    final idxEvents = col('events_json');
    final idxRoute = col('route_points_json');

    if (idxStartTime < 0 || idxDist < 0) {
      throw const FormatException(
        'Invalid OdoHUD CSV file: missing required start_time or distance_km columns.',
      );
    }

    String cell(List<String> row, int index) {
      if (index < 0 || index >= row.length) return '';
      return row[index];
    }

    final parsed = <TripRecord>[];
    for (int i = 1; i < rows.length; i++) {
      final row = rows[i];
      if (row.every((c) => c.trim().isEmpty)) continue;

      final startRaw = cell(row, idxStartTime).trim();
      final startTime = DateTime.tryParse(startRaw);
      if (startTime == null) continue;

      final endRaw = cell(row, idxEndTime).trim();
      final endTime = endRaw.isNotEmpty ? DateTime.tryParse(endRaw) : null;

      final eventsRaw = cell(row, idxEvents).trim();
      final routeRaw = cell(row, idxRoute).trim();

      final trip = TripRecord()
        ..title = cell(row, idxTitle).trim()
        ..rideMode = cell(row, idxRideMode).trim().isEmpty
            ? 'car'
            : cell(row, idxRideMode).trim().toLowerCase()
        ..startTime = startTime
        ..endTime = endTime
        ..distanceKm = double.tryParse(cell(row, idxDist).trim()) ?? 0.0
        ..durationSeconds = int.tryParse(cell(row, idxDur).trim()) ?? 0
        ..movingDurationSeconds = int.tryParse(cell(row, idxMoving).trim()) ?? 0
        ..pauseDurationSeconds = int.tryParse(cell(row, idxPause).trim()) ?? 0
        ..avgSpeedKmh = double.tryParse(cell(row, idxAvg).trim()) ?? 0.0
        ..topSpeedKmh = double.tryParse(cell(row, idxTop).trim()) ?? 0.0
        ..isCompleted = true
        ..eventsJson = eventsRaw.isEmpty ? null : eventsRaw
        ..routePointsJson = routeRaw.isEmpty ? null : routeRaw;

      parsed.add(trip);
    }

    return parsed;
  }

  /// Stateful RFC-4180 CSV parser supporting quoted commas, newlines, and `""`.
  static List<List<String>> parseCsvRows(String input) {
    final rows = <List<String>>[];
    if (input.isEmpty) return rows;

    // Strip UTF-8 BOM if present
    final content =
        input.startsWith('\uFEFF') ? input.substring(1) : input;

    final currentRow = <String>[];
    final currentField = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < content.length; i++) {
      final ch = content[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            currentField.write('"');
            i++; // consume escaped quote
          } else {
            inQuotes = false;
          }
        } else {
          currentField.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          currentRow.add(currentField.toString());
          currentField.clear();
        } else if (ch == '\r') {
          if (i + 1 < content.length && content[i + 1] == '\n') {
            i++;
          }
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(List<String>.from(currentRow));
          currentRow.clear();
        } else if (ch == '\n') {
          currentRow.add(currentField.toString());
          currentField.clear();
          rows.add(List<String>.from(currentRow));
          currentRow.clear();
        } else {
          currentField.write(ch);
        }
      }
    }

    if (currentField.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(currentField.toString());
      rows.add(List<String>.from(currentRow));
    }

    return rows;
  }

  /// Writes [trips] to a temporary `.csv` file and opens the native OS share sheet.
  static Future<void> exportAndShareTrips(
    List<TripRecord> trips, {
    String? filterLabel,
  }) async {
    final csv = encodeTripsToCsv(trips);
    final dir = await getTemporaryDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final fileName = 'odohud_trips_$stamp.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csv, flush: true);

    final summary = filterLabel != null && filterLabel.isNotEmpty
        ? 'OdoHUD Trips Export ($filterLabel • ${trips.length} ${trips.length == 1 ? 'trip' : 'trips'})'
        : 'OdoHUD Trips Export (${trips.length} ${trips.length == 1 ? 'trip' : 'trips'})';

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: summary,
        text: summary,
      ),
    );
  }

  /// Opens the native file picker for a `.csv` file, parses trips, deduplicates
  /// against existing Isar records, and imports new rides.
  static Future<CsvImportResult> pickAndImportTrips(IsarService isar) async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );

      if (files.isEmpty) {
        return const CsvImportResult(cancelled: true);
      }

      final path = files.first.path;
      if (path == null || path.isEmpty) {
        return const CsvImportResult(
          errorMessage: 'Unable to read selected file path.',
        );
      }

      final content = await File(path).readAsString();
      final parsedTrips = parseTripsFromCsv(content);
      if (parsedTrips.isEmpty) {
        return const CsvImportResult(
          errorMessage: 'No valid trip rows found in this CSV file.',
        );
      }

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

      return CsvImportResult(
        importedCount: imported,
        skippedDuplicates: skipped,
      );
    } catch (e) {
      return CsvImportResult(errorMessage: e.toString());
    }
  }

  static String _dedupeKey(DateTime startTime, double distanceKm) {
    return '${startTime.millisecondsSinceEpoch}_${distanceKm.toStringAsFixed(2)}';
  }
}
