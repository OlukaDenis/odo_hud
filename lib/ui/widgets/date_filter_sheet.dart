import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/hud_theme.dart';
import '../../models/trip_date_filter.dart';

/// Bottom sheet allowing users to pick any of the 8 date presets
/// or a custom start & end date range.
class DateFilterSheet extends StatelessWidget {
  final TripDateFilter current;
  final HudTheme theme;

  const DateFilterSheet({
    super.key,
    required this.current,
    required this.theme,
  });

  static Future<TripDateFilter?> show(
    BuildContext context, {
    required TripDateFilter current,
    required HudTheme theme,
  }) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet<TripDateFilter>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DateFilterSheet(current: current, theme: theme),
    );
  }

  Future<void> _pickCustomRange(BuildContext context) async {
    final now = DateTime.now();
    final initialRange = current.preset == TripDatePreset.custom &&
            current.customStart != null &&
            current.customEnd != null
        ? DateTimeRange(start: current.customStart!, end: current.customEnd!)
        : DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: now,
      initialDateRange: initialRange,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: theme.isDarkMode
                ? ColorScheme.dark(
                    primary: theme.speedNormal,
                    onPrimary:
                        ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                                Brightness.dark
                            ? Colors.white
                            : Colors.black,
                    surface: const Color(0xFF16181E),
                    onSurface: Colors.white,
                  )
                : ColorScheme.light(
                    primary: theme.speedNormal.computeLuminance() > 0.78
                        ? const Color(0xFF028AC4)
                        : theme.speedNormal,
                    surface: Colors.white,
                    onSurface: const Color(0xFF111111),
                  ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && context.mounted) {
      Navigator.of(context).pop(
        TripDateFilter(
          preset: TripDatePreset.custom,
          customStart: picked.start,
          customEnd: picked.end,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final presets = [
      TripDatePreset.allTime,
      TripDatePreset.thisWeek,
      TripDatePreset.lastWeek,
      TripDatePreset.thisMonth,
      TripDatePreset.lastMonth,
      TripDatePreset.last3Months,
      TripDatePreset.last6Months,
      TripDatePreset.lastYear,
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      decoration: BoxDecoration(
        color: theme.isDarkMode
            ? const Color(0xFF16181E)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.isDarkMode ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'DATE RANGE',
                  style: theme
                      .getTelemetryTextStyle(
                        fontSize: 15,
                        color: theme.textColor,
                        fontWeight: FontWeight.bold,
                      )
                      .copyWith(letterSpacing: 0.8),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: theme.subtitleColor),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 2-Column Preset Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 3.2,
              children: presets.map((preset) {
                final isSelected = current.preset == preset;
                final activeFg = ThemeData.estimateBrightnessForColor(
                            theme.speedNormal) ==
                        Brightness.dark
                    ? Colors.white
                    : Colors.black;

                return Material(
                  color: isSelected
                      ? theme.speedNormal
                      : theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop(TripDateFilter(preset: preset));
                    },
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius:
                            BorderRadius.circular(HudTheme.cardRadius),
                        border: isSelected
                            ? Border.all(color: theme.speedNormal, width: 0.8)
                            : Border.fromBorderSide(theme.cardBorderSide),
                      ),
                      child: Text(
                        preset.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? activeFg : theme.textColor,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 10),

            // Custom Date Range Row
            Material(
              color: current.preset == TripDatePreset.custom
                  ? theme.speedNormal.withValues(alpha: 0.14)
                  : theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                onTap: () => _pickCustomRange(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                    border: current.preset == TripDatePreset.custom
                        ? Border.all(
                            color: theme.speedNormal.withValues(alpha: 0.7),
                            width: 1.0,
                          )
                        : Border.fromBorderSide(theme.cardBorderSide),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.date_range_rounded,
                        size: 18,
                        color: current.preset == TripDatePreset.custom
                            ? theme.speedNormal
                            : theme.subtitleColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          current.preset == TripDatePreset.custom
                              ? 'Custom: ${current.displayLabel}'
                              : 'Custom Start & End Date...',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: theme.subtitleColor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
