import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../core/utils/unit_converter.dart';
import '../../../providers/telemetry_provider.dart';
import '../../../providers/theme_provider.dart';
import 'compass_dial.dart';

class CompassBottomSheet extends ConsumerWidget {
  const CompassBottomSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const CompassBottomSheet(),
    );
  }

  void _copyCoordinates(BuildContext context, double lat, double lon) {
    final coordText = UnitConverter.formatCoordinates(lat, lon);
    Clipboard.setData(ClipboardData(text: coordText));
    HapticFeedback.lightImpact();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1E1E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        ),
        duration: const Duration(seconds: 2),
        content: Text(
          'Copied: $coordText',
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final telemetry = ref.watch(telemetryProvider);
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;

    final headingDeg = telemetry.headingDegrees;
    final cardinal = telemetry.cardinalDirection;
    final cardinalFullName =
        UnitConverter.degreesToCardinalFullName(headingDeg);
    final altitudeStr =
        UnitConverter.formatAltitude(telemetry.altitudeMeters, isMetric);
    final coordsStr =
        UnitConverter.formatCoordinates(telemetry.latitude, telemetry.longitude);
    final accuracyStr = telemetry.isGpsLocked
        ? '±${telemetry.gpsAccuracyMeters.toStringAsFixed(0)} m'
        : 'Searching';
    final isMoving = telemetry.currentSpeedKmh > 1.5;
    final sensorSource = isMoving ? 'GPS Course' : 'Magnetic';

    final sheetBg =
        theme.isDarkMode ? const Color(0xFF11141B) : const Color(0xFFFFFFFF);
    final dividerColor = theme.textColor.withValues(
      alpha: theme.isDarkMode ? 0.08 : 0.07,
    );

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(
            top: BorderSide(color: theme.cardBorderColor, width: 0.9),
          ),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag Handle
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 14),

              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Compass',
                          style: theme.getTelemetryTextStyle(
                            fontSize: 19,
                            color: theme.textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sensorSource,
                          style: TextStyle(
                            color: theme.subtitleColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      color: theme.subtitleColor,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Precision Compass Dial
              SizedBox(
                width: 210,
                height: 210,
                child: CompassDial(
                  headingDegrees: headingDeg,
                  theme: theme,
                  size: 210,
                ),
              ),
              const SizedBox(height: 14),

              // Heading Readout
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '${headingDeg.round().toString().padLeft(3, '0')}°',
                    style: theme
                        .getTelemetryTextStyle(
                          fontSize: 32,
                          color: theme.textColor,
                          fontWeight: FontWeight.w700,
                        )
                        .copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '$cardinal · $cardinalFullName',
                    style: TextStyle(
                      color: theme.subtitleColor,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Altitude | GPS Accuracy Strip
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _metricCell(
                          label: 'ALTITUDE',
                          value: altitudeStr,
                          theme: theme,
                        ),
                      ),
                      Container(width: 0.7, color: dividerColor),
                      Expanded(
                        child: _metricCell(
                          label: 'GPS ACCURACY',
                          value: accuracyStr,
                          theme: theme,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Copyable Coordinates Row
              Material(
                color: theme.cardBackgroundColor,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  side: theme.cardBorderSide,
                ),
                child: InkWell(
                  onTap: () => _copyCoordinates(
                    context,
                    telemetry.latitude,
                    telemetry.longitude,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.my_location_rounded,
                          size: 17,
                          color: theme.subtitleColor,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            coordsStr,
                            style: TextStyle(
                              color: theme.textColor,
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        Icon(
                          Icons.copy_rounded,
                          size: 16,
                          color: theme.subtitleColor.withValues(alpha: 0.7),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricCell({
    required String label,
    required String value,
    required HudTheme theme,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            color: theme.subtitleColor.withValues(alpha: 0.75),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: theme.textColor,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
