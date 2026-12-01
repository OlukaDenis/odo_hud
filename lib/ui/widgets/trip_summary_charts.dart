import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';

/// Clean, editorial distance bar chart for the last 7 rides.
class DistanceBarChartCard extends StatelessWidget {
  final List<TripRecord> trips;
  final HudTheme theme;
  final bool isMetric;

  const DistanceBarChartCard({
    super.key,
    required this.trips,
    required this.theme,
    required this.isMetric,
  });

  @override
  Widget build(BuildContext context) {
    // Take last 7 rides in chronological order (oldest -> newest)
    final recent = trips.take(7).toList().reversed.toList();
    final values = recent
        .map((t) => isMetric ? t.distanceKm : UnitConverter.kmToMiles(t.distanceKm))
        .toList();
    final labels =
        recent.map((t) => DateFormat('E').format(t.startTime).substring(0, 2)).toList();
    final maxVal = values.fold<double>(0.0, math.max);
    final unit = isMetric ? 'km' : 'mi';

    final accentColor = _chartAccentColor(theme);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Distance (Last ${recent.length})',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              Text(
                'Peak ${maxVal.toStringAsFixed(1)} $unit',
                style: theme.getTelemetryTextStyle(
                  fontSize: 11.5,
                  color: theme.subtitleColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 112,
            width: double.infinity,
            child: CustomPaint(
              painter: _DistanceBarPainter(
                values: values,
                labels: labels,
                maxVal: maxVal > 0 ? maxVal : 1.0,
                accentColor: accentColor,
                barMutedColor: theme.isDarkMode
                    ? Colors.white.withValues(alpha: 0.22)
                    : Colors.black.withValues(alpha: 0.16),
                gridColor: theme.isDarkMode
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.06),
                labelColor: theme.subtitleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Dual-series telemetry trend line chart comparing Avg Speed vs. Peak Speed.
class SpeedTrendChartCard extends StatelessWidget {
  final List<TripRecord> trips;
  final HudTheme theme;
  final bool isMetric;

  const SpeedTrendChartCard({
    super.key,
    required this.trips,
    required this.theme,
    required this.isMetric,
  });

  @override
  Widget build(BuildContext context) {
    final recent = trips.take(7).toList().reversed.toList();
    final avgValues = recent
        .map((t) => isMetric ? t.avgSpeedKmh : UnitConverter.kmhToMph(t.avgSpeedKmh))
        .toList();
    final peakValues = recent
        .map((t) => isMetric ? t.topSpeedKmh : UnitConverter.kmhToMph(t.topSpeedKmh))
        .toList();
    final labels =
        recent.map((t) => DateFormat('d/M').format(t.startTime)).toList();

    final maxPeak = peakValues.fold<double>(0.0, math.max);
    final unit = isMetric ? 'km/h' : 'mph';
    final accentColor = _chartAccentColor(theme);
    final avgLineColor = theme.isDarkMode
        ? Colors.white.withValues(alpha: 0.45)
        : Colors.black.withValues(alpha: 0.42);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Speed Trend ($unit)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _legendItem(accentColor, 'Peak', theme.subtitleColor),
                  const SizedBox(width: 10),
                  _legendItem(avgLineColor, 'Avg', theme.subtitleColor),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 112,
            width: double.infinity,
            child: CustomPaint(
              painter: _SpeedTrendPainter(
                avgValues: avgValues,
                peakValues: peakValues,
                labels: labels,
                maxVal: maxPeak > 0 ? maxPeak : 10.0,
                peakColor: accentColor,
                avgColor: avgLineColor,
                gridColor: theme.isDarkMode
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.06),
                labelColor: theme.subtitleColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendItem(Color color, String label, Color textColor) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 2.5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: textColor,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

Color _chartAccentColor(HudTheme theme) {
  if (!theme.isDarkMode && theme.speedNormal.computeLuminance() > 0.78) {
    return const Color(0xFF028AC4);
  }
  return theme.speedNormal;
}

class _DistanceBarPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final double maxVal;
  final Color accentColor;
  final Color barMutedColor;
  final Color gridColor;
  final Color labelColor;

  _DistanceBarPainter({
    required this.values,
    required this.labels,
    required this.maxVal,
    required this.accentColor,
    required this.barMutedColor,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;

    const bottomLabelHeight = 18.0;
    final chartHeight = size.height - bottomLabelHeight;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    // 3 subtle horizontal hairlines
    for (int i = 0; i <= 2; i++) {
      final y = chartHeight * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final slotWidth = size.width / values.length;
    final barWidth = (slotWidth * 0.44).clamp(10.0, 26.0);

    for (int i = 0; i < values.length; i++) {
      final frac = (values[i] / maxVal).clamp(0.0, 1.0);
      final barHeight = math.max(3.0, chartHeight * frac);
      final isPeak = (values[i] - maxVal).abs() < 0.001 && maxVal > 0;

      final left = slotWidth * i + (slotWidth - barWidth) / 2;
      final top = chartHeight - barHeight;

      final rrect = RRect.fromRectAndCorners(
        Rect.fromLTWH(left, top, barWidth, barHeight),
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );

      final paint = Paint()
        ..color = isPeak ? accentColor : barMutedColor
        ..style = PaintingStyle.fill;
      canvas.drawRRect(rrect, paint);

      // X-axis label
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            color: labelColor,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(
          slotWidth * i + (slotWidth - tp.width) / 2,
          chartHeight + 5,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DistanceBarPainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.maxVal != maxVal ||
        oldDelegate.accentColor != accentColor;
  }
}

class _SpeedTrendPainter extends CustomPainter {
  final List<double> avgValues;
  final List<double> peakValues;
  final List<String> labels;
  final double maxVal;
  final Color peakColor;
  final Color avgColor;
  final Color gridColor;
  final Color labelColor;

  _SpeedTrendPainter({
    required this.avgValues,
    required this.peakValues,
    required this.labels,
    required this.maxVal,
    required this.peakColor,
    required this.avgColor,
    required this.gridColor,
    required this.labelColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (peakValues.length < 2) return;

    const bottomLabelHeight = 18.0;
    const topPad = 6.0;
    final chartHeight = size.height - bottomLabelHeight - topPad;

    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1.0;

    for (int i = 0; i <= 2; i++) {
      final y = topPad + chartHeight * (i / 2);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final stepX = size.width / (peakValues.length - 1);

    List<Offset> toPoints(List<double> vals) {
      return List.generate(vals.length, (i) {
        final frac = (vals[i] / maxVal).clamp(0.0, 1.0);
        return Offset(stepX * i, topPad + chartHeight * (1.0 - frac));
      });
    }

    final peakPts = toPoints(peakValues);
    final avgPts = toPoints(avgValues);

    // Subtle vertical fill under peak curve
    final fillPath = Path()..moveTo(peakPts.first.dx, topPad + chartHeight);
    for (final pt in peakPts) {
      fillPath.lineTo(pt.dx, pt.dy);
    }
    fillPath
      ..lineTo(peakPts.last.dx, topPad + chartHeight)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          peakColor.withValues(alpha: 0.16),
          peakColor.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, topPad, size.width, chartHeight));
    canvas.drawPath(fillPath, fillPaint);

    // Average speed line
    final avgPath = Path()..moveTo(avgPts.first.dx, avgPts.first.dy);
    for (int i = 1; i < avgPts.length; i++) {
      avgPath.lineTo(avgPts[i].dx, avgPts[i].dy);
    }
    canvas.drawPath(
      avgPath,
      Paint()
        ..color = avgColor
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Peak speed line
    final peakPath = Path()..moveTo(peakPts.first.dx, peakPts.first.dy);
    for (int i = 1; i < peakPts.length; i++) {
      peakPath.lineTo(peakPts[i].dx, peakPts[i].dy);
    }
    canvas.drawPath(
      peakPath,
      Paint()
        ..color = peakColor
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    // Subtle data nodes on peak line
    final dotPaint = Paint()..color = peakColor;
    for (final pt in peakPts) {
      canvas.drawCircle(pt, 2.8, dotPaint);
    }

    // X-axis labels (first, middle, last to avoid crowding)
    final labelIndices = <int>{0, peakValues.length ~/ 2, peakValues.length - 1};
    for (final idx in labelIndices) {
      final tp = TextPainter(
        text: TextSpan(
          text: labels[idx],
          style: TextStyle(
            color: labelColor,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final x = (stepX * idx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, topPad + chartHeight + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _SpeedTrendPainter oldDelegate) {
    return oldDelegate.peakValues != peakValues ||
        oldDelegate.avgValues != avgValues ||
        oldDelegate.peakColor != peakColor;
  }
}
