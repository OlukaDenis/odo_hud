import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';
import '../../models/route_point.dart';

class _SpeedSample {
  final int elapsedSeconds;
  final double speedDisplay;
  final double speedKmh;

  const _SpeedSample({
    required this.elapsedSeconds,
    required this.speedDisplay,
    required this.speedKmh,
  });
}

/// Interactive touch-scrubbable Speed-over-Time line chart for [TripDetailScreen].
///
/// Plots speed across elapsed trip time from recorded [RoutePoint] samples,
/// with gradient fill, peak speed marker, faint gridlines, and drag-to-scrub readout.
class TripSpeedChartCard extends StatefulWidget {
  final TripRecord trip;
  final HudTheme theme;
  final bool isMetric;

  const TripSpeedChartCard({
    super.key,
    required this.trip,
    required this.theme,
    required this.isMetric,
  });

  @override
  State<TripSpeedChartCard> createState() => _TripSpeedChartCardState();
}

class _TripSpeedChartCardState extends State<TripSpeedChartCard> {
  int? _scrubIndex;

  List<_SpeedSample> _buildSamples() {
    final points = widget.trip.routePoints;
    if (points.length < 2) return const [];

    final startMs = points.first.timestampMs;
    final raw = points.map((p) {
      final elapsedSec = math.max(0, ((p.timestampMs - startMs) / 1000).round());
      final speedDisp = widget.isMetric
          ? p.speedKmh
          : UnitConverter.kmhToMph(p.speedKmh);
      return _SpeedSample(
        elapsedSeconds: elapsedSec,
        speedDisplay: speedDisp,
        speedKmh: p.speedKmh,
      );
    }).toList();

    // Downsample to <= 84 buckets while preserving local peak speed per bucket
    const maxBuckets = 84;
    if (raw.length <= maxBuckets) return raw;

    final sampled = <_SpeedSample>[];
    final bucketSize = raw.length / maxBuckets;
    for (int i = 0; i < maxBuckets; i++) {
      final start = (i * bucketSize).floor();
      final end = math.min(raw.length, ((i + 1) * bucketSize).ceil());
      if (start >= end) continue;
      _SpeedSample peak = raw[start];
      for (int j = start + 1; j < end; j++) {
        if (raw[j].speedKmh > peak.speedKmh) peak = raw[j];
      }
      sampled.add(peak);
    }
    return sampled;
  }

  void _updateScrub(Offset localPosition, double chartWidth, int count) {
    if (count < 2 || chartWidth <= 0) return;
    const leftPad = 34.0;
    const rightPad = 10.0;
    final usable = math.max(1.0, chartWidth - leftPad - rightPad);
    final t = ((localPosition.dx - leftPad) / usable).clamp(0.0, 1.0);
    final idx = (t * (count - 1)).round().clamp(0, count - 1);
    if (idx != _scrubIndex) {
      HapticFeedback.selectionClick();
      setState(() => _scrubIndex = idx);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final unit = widget.isMetric ? 'km/h' : 'mph';
    final samples = _buildSamples();

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: samples.length < 2
          ? Row(
              children: [
                Icon(
                  Icons.show_chart_rounded,
                  size: 18,
                  color: theme.subtitleColor.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Speed timeline unavailable for trips without GPS breadcrumbs.',
                    style: TextStyle(
                      color: theme.subtitleColor,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            )
          : _buildChartContent(samples, theme, unit),
    );
  }

  Widget _buildChartContent(
    List<_SpeedSample> samples,
    HudTheme theme,
    String unit,
  ) {
    double maxSpeed = 10.0;
    int peakIndex = 0;
    for (int i = 0; i < samples.length; i++) {
      if (samples[i].speedDisplay > maxSpeed) {
        maxSpeed = samples[i].speedDisplay;
        peakIndex = i;
      }
    }
    final activeSample =
        _scrubIndex != null ? samples[_scrubIndex!] : null;

    final avgDisp = widget.isMetric
        ? widget.trip.avgSpeedKmh
        : UnitConverter.kmhToMph(widget.trip.avgSpeedKmh);
    final peakDisp = samples[peakIndex].speedDisplay;

    final lineColor = theme.speedNormal == Colors.white
        ? const Color(0xFF38BDF8)
        : theme.speedNormal;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header: live scrub readout or Peak / Avg summary
        Row(
          children: [
            Expanded(
              child: Text(
                activeSample != null
                    ? '${activeSample.speedDisplay.toStringAsFixed(0)} $unit'
                    : 'Peak ${peakDisp.toStringAsFixed(0)} $unit',
                style: TextStyle(
                  color: theme.textColor,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Text(
              activeSample != null
                  ? 'at ${UnitConverter.formatCompactTime(activeSample.elapsedSeconds)}'
                  : 'Avg ${avgDisp.toStringAsFixed(0)} $unit · Drag to inspect',
              style: TextStyle(
                color: theme.subtitleColor,
                fontSize: 11.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Interactive line chart canvas
        LayoutBuilder(
          builder: (context, constraints) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth, samples.length),
              onHorizontalDragStart: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth, samples.length),
              onHorizontalDragUpdate: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth, samples.length),
              onHorizontalDragEnd: (_) => setState(() => _scrubIndex = null),
              onTapUp: (_) => setState(() => _scrubIndex = null),
              child: SizedBox(
                width: double.infinity,
                height: 152,
                child: CustomPaint(
                  painter: _TripSpeedLinePainter(
                    samples: samples,
                    maxSpeed: maxSpeed,
                    peakIndex: peakIndex,
                    scrubIndex: _scrubIndex,
                    lineColor: lineColor,
                    textColor: theme.textColor,
                    subtitleColor: theme.subtitleColor,
                    isDark: theme.isDarkMode,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TripSpeedLinePainter extends CustomPainter {
  final List<_SpeedSample> samples;
  final double maxSpeed;
  final int peakIndex;
  final int? scrubIndex;
  final Color lineColor;
  final Color textColor;
  final Color subtitleColor;
  final bool isDark;

  _TripSpeedLinePainter({
    required this.samples,
    required this.maxSpeed,
    required this.peakIndex,
    required this.scrubIndex,
    required this.lineColor,
    required this.textColor,
    required this.subtitleColor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftPad = 34.0;
    const rightPad = 10.0;
    const topPad = 10.0;
    const bottomPad = 22.0;

    final chartW = math.max(1.0, size.width - leftPad - rightPad);
    final chartH = math.max(1.0, size.height - topPad - bottomPad);
    final ceiling = (maxSpeed * 1.15).clamp(20.0, 400.0);
    final totalDuration = math.max(1, samples.last.elapsedSeconds);

    // 1. Faint horizontal gridlines & Y-axis speed ticks (0, mid, peak)
    final gridPaint = Paint()
      ..color = textColor.withValues(alpha: isDark ? 0.08 : 0.07)
      ..strokeWidth = 0.7;

    for (final frac in const [0.0, 0.5, 1.0]) {
      final y = topPad + chartH * (1.0 - frac);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(leftPad + chartW, y),
        gridPaint,
      );

      final labelVal = (ceiling * frac).round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: labelVal,
          style: TextStyle(
            color: subtitleColor.withValues(alpha: 0.75),
            fontSize: 10,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(leftPad - tp.width - 6, y - tp.height * 0.5));
    }

    // 2. Compute points
    final pts = <Offset>[];
    for (int i = 0; i < samples.length; i++) {
      final t = samples.length > 1 ? i / (samples.length - 1) : 0.0;
      final x = leftPad + t * chartW;
      final y = topPad +
          chartH * (1.0 - (samples[i].speedDisplay / ceiling).clamp(0.0, 1.0));
      pts.add(Offset(x, y));
    }

    // 3. Build smooth line path & gradient fill
    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final curr = pts[i];
      final midX = (prev.dx + curr.dx) * 0.5;
      linePath.cubicTo(midX, prev.dy, midX, curr.dy, curr.dx, curr.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(pts.last.dx, topPad + chartH)
      ..lineTo(pts.first.dx, topPad + chartH)
      ..close();

    final fillPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, topPad),
        Offset(0, topPad + chartH),
        [
          lineColor.withValues(alpha: isDark ? 0.26 : 0.18),
          lineColor.withValues(alpha: 0.0),
        ],
      );
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, strokePaint);

    // 4. Peak dot (when not scrubbing) or interactive scrub crosshair
    if (scrubIndex != null && scrubIndex! < pts.length) {
      final pt = pts[scrubIndex!];
      final crossPaint = Paint()
        ..color = textColor.withValues(alpha: 0.35)
        ..strokeWidth = 1.0;
      canvas.drawLine(
        Offset(pt.dx, topPad),
        Offset(pt.dx, topPad + chartH),
        crossPaint,
      );
      canvas.drawCircle(pt, 5.5, Paint()..color = lineColor.withValues(alpha: 0.28));
      canvas.drawCircle(pt, 3.5, Paint()..color = lineColor);
    } else if (peakIndex < pts.length) {
      final pk = pts[peakIndex];
      canvas.drawCircle(pk, 3.2, Paint()..color = lineColor);
    }

    // 5. X-axis time ticks (00:00, midpoint, end)
    final timeLabels = [
      (0.0, '00:00'),
      (0.5, UnitConverter.formatCompactTime(totalDuration ~/ 2)),
      (1.0, UnitConverter.formatCompactTime(totalDuration)),
    ];
    for (final (frac, label) in timeLabels) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: subtitleColor.withValues(alpha: 0.72),
            fontSize: 10,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      double x = leftPad + chartW * frac - tp.width * frac;
      x = x.clamp(leftPad, leftPad + chartW - tp.width);
      tp.paint(canvas, Offset(x, topPad + chartH + 6));
    }
  }

  @override
  bool shouldRepaint(covariant _TripSpeedLinePainter oldDelegate) {
    return oldDelegate.scrubIndex != scrubIndex ||
        oldDelegate.samples != samples ||
        oldDelegate.lineColor != lineColor;
  }
}
