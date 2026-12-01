import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/models/trip_date_filter.dart';

void main() {
  group('TripDateFilter Tests', () {
    // Tuesday, December 1, 2026
    final fixedNow = DateTime(2026, 12, 1, 14, 0);

    test('allTime matches any date', () {
      expect(
        TripDateFilter.allTime.matches(DateTime(2020, 1, 1), now: fixedNow),
        isTrue,
      );
      expect(TripDateFilter.allTime.resolveRange(fixedNow), isNull);
    });

    test('thisWeek matches Monday-to-today and excludes previous week', () {
      const filter = TripDateFilter(preset: TripDatePreset.thisWeek);
      // Nov 30, 2026 is Monday
      expect(filter.matches(DateTime(2026, 11, 30, 8, 0), now: fixedNow), isTrue);
      expect(filter.matches(DateTime(2026, 12, 1, 10, 0), now: fixedNow), isTrue);
      // Nov 29, 2026 is Sunday (last week)
      expect(filter.matches(DateTime(2026, 11, 29, 23, 0), now: fixedNow), isFalse);
    });

    test('lastWeek matches prior Monday through Sunday', () {
      const filter = TripDateFilter(preset: TripDatePreset.lastWeek);
      expect(filter.matches(DateTime(2026, 11, 23, 0, 0), now: fixedNow), isTrue);
      expect(filter.matches(DateTime(2026, 11, 29, 22, 0), now: fixedNow), isTrue);
      expect(filter.matches(DateTime(2026, 11, 30, 1, 0), now: fixedNow), isFalse);
    });

    test('thisMonth and lastMonth respect exact calendar boundaries', () {
      const thisMonth = TripDateFilter(preset: TripDatePreset.thisMonth);
      const lastMonth = TripDateFilter(preset: TripDatePreset.lastMonth);

      expect(thisMonth.matches(DateTime(2026, 12, 1, 0, 1), now: fixedNow), isTrue);
      expect(thisMonth.matches(DateTime(2026, 11, 30, 23, 59), now: fixedNow), isFalse);

      expect(lastMonth.matches(DateTime(2026, 11, 15, 12, 0), now: fixedNow), isTrue);
      expect(lastMonth.matches(DateTime(2026, 10, 31, 23, 59), now: fixedNow), isFalse);
    });

    test('last3Months, last6Months, and lastYear filter correctly', () {
      const m3 = TripDateFilter(preset: TripDatePreset.last3Months);
      const m6 = TripDateFilter(preset: TripDatePreset.last6Months);
      const y1 = TripDateFilter(preset: TripDatePreset.lastYear);

      expect(m3.matches(DateTime(2026, 10, 1), now: fixedNow), isTrue);
      expect(m3.matches(DateTime(2026, 8, 1), now: fixedNow), isFalse);

      expect(m6.matches(DateTime(2026, 7, 1), now: fixedNow), isTrue);
      expect(m6.matches(DateTime(2026, 5, 1), now: fixedNow), isFalse);

      expect(y1.matches(DateTime(2026, 1, 15), now: fixedNow), isTrue);
      expect(y1.matches(DateTime(2025, 11, 1), now: fixedNow), isFalse);
    });

    test('custom range is inclusive of both start and end dates', () {
      final filter = TripDateFilter(
        preset: TripDatePreset.custom,
        customStart: DateTime(2026, 11, 10),
        customEnd: DateTime(2026, 11, 20),
      );
      expect(filter.matches(DateTime(2026, 11, 10, 0, 0)), isTrue);
      expect(filter.matches(DateTime(2026, 11, 20, 23, 59)), isTrue);
      expect(filter.matches(DateTime(2026, 11, 9, 23, 59)), isFalse);
      expect(filter.matches(DateTime(2026, 11, 21, 0, 0)), isFalse);
    });
  });
}
