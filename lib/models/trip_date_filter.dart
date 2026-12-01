import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

enum TripDatePreset {
  allTime,
  thisWeek,
  lastWeek,
  thisMonth,
  lastMonth,
  last3Months,
  last6Months,
  lastYear,
  custom;

  String get label {
    switch (this) {
      case TripDatePreset.allTime:
        return 'All Time';
      case TripDatePreset.thisWeek:
        return 'This Week';
      case TripDatePreset.lastWeek:
        return 'Last Week';
      case TripDatePreset.thisMonth:
        return 'This Month';
      case TripDatePreset.lastMonth:
        return 'Last Month';
      case TripDatePreset.last3Months:
        return 'Last 3 Months';
      case TripDatePreset.last6Months:
        return 'Last 6 Months';
      case TripDatePreset.lastYear:
        return 'Last Year';
      case TripDatePreset.custom:
        return 'Custom Range';
    }
  }
}

/// Immutable date-range filter used by Ride Summary and All Rides screens.
class TripDateFilter {
  final TripDatePreset preset;
  final DateTime? customStart;
  final DateTime? customEnd;

  const TripDateFilter({
    this.preset = TripDatePreset.allTime,
    this.customStart,
    this.customEnd,
  });

  static const TripDateFilter allTime =
      TripDateFilter(preset: TripDatePreset.allTime);

  /// Resolves the inclusive `[start, end]` bounds for this filter at [now],
  /// or returns `null` for [TripDatePreset.allTime].
  DateTimeRange? resolveRange(DateTime now) {
    final startOfToday = DateTime(now.year, now.month, now.day);
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    switch (preset) {
      case TripDatePreset.allTime:
        return null;

      case TripDatePreset.thisWeek:
        // Monday-start calendar week
        final startOfWeek =
            startOfToday.subtract(Duration(days: now.weekday - 1));
        return DateTimeRange(start: startOfWeek, end: endOfToday);

      case TripDatePreset.lastWeek:
        final startOfThisWeek =
            startOfToday.subtract(Duration(days: now.weekday - 1));
        final startOfLastWeek =
            startOfThisWeek.subtract(const Duration(days: 7));
        final endOfLastWeek =
            startOfThisWeek.subtract(const Duration(milliseconds: 1));
        return DateTimeRange(start: startOfLastWeek, end: endOfLastWeek);

      case TripDatePreset.thisMonth:
        final startOfMonth = DateTime(now.year, now.month, 1);
        return DateTimeRange(start: startOfMonth, end: endOfToday);

      case TripDatePreset.lastMonth:
        final startOfThisMonth = DateTime(now.year, now.month, 1);
        final startOfLastMonth = DateTime(now.year, now.month - 1, 1);
        final endOfLastMonth =
            startOfThisMonth.subtract(const Duration(milliseconds: 1));
        return DateTimeRange(start: startOfLastMonth, end: endOfLastMonth);

      case TripDatePreset.last3Months:
        final start = DateTime(now.year, now.month - 3, now.day);
        return DateTimeRange(start: start, end: endOfToday);

      case TripDatePreset.last6Months:
        final start = DateTime(now.year, now.month - 6, now.day);
        return DateTimeRange(start: start, end: endOfToday);

      case TripDatePreset.lastYear:
        final start = DateTime(now.year - 1, now.month, now.day);
        return DateTimeRange(start: start, end: endOfToday);

      case TripDatePreset.custom:
        if (customStart == null || customEnd == null) return null;
        final s = DateTime(
          customStart!.year,
          customStart!.month,
          customStart!.day,
        );
        final e = DateTime(
          customEnd!.year,
          customEnd!.month,
          customEnd!.day,
          23,
          59,
          59,
          999,
        );
        return DateTimeRange(start: s, end: e);
    }
  }

  /// Returns whether [tripStartTime] falls within this date filter.
  bool matches(DateTime tripStartTime, {DateTime? now}) {
    final range = resolveRange(now ?? DateTime.now());
    if (range == null) return true;
    return !tripStartTime.isBefore(range.start) &&
        !tripStartTime.isAfter(range.end);
  }

  String get displayLabel {
    if (preset == TripDatePreset.custom &&
        customStart != null &&
        customEnd != null) {
      final fmt = DateFormat('MMM d');
      final sameYear = customStart!.year == customEnd!.year;
      if (sameYear && customStart!.year == DateTime.now().year) {
        return '${fmt.format(customStart!)} – ${fmt.format(customEnd!)}';
      }
      final fmtYear = DateFormat('MMM d, yy');
      return '${fmtYear.format(customStart!)} – ${fmtYear.format(customEnd!)}';
    }
    return preset.label;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TripDateFilter &&
          runtimeType == other.runtimeType &&
          preset == other.preset &&
          customStart == other.customStart &&
          customEnd == other.customEnd;

  @override
  int get hashCode =>
      preset.hashCode ^ customStart.hashCode ^ customEnd.hashCode;
}
