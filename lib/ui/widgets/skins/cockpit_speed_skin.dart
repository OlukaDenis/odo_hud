import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../core/utils/unit_converter.dart';

class CockpitSpeedSkin extends StatelessWidget {
  final double currentSpeed;
  final double speedKmh;
  final bool isMetric;
  final HudTheme theme;
  final double maxSpeed;

  const CockpitSpeedSkin({
    super.key,
    required this.currentSpeed,
    required this.speedKmh,
    required this.isMetric,
    required this.theme,
    required this.maxSpeed,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveMax = maxSpeed > 10 ? maxSpeed : (isMetric ? 180.0 : 120.0);
    final unitText = isMetric ? 'KM/H' : 'MPH';

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: currentSpeed, end: currentSpeed),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      builder: (context, animatedSpeed, child) {
        final speedColor = theme.getSpeedColor(speedKmh);
        final speedText = animatedSpeed.round().toString();

        return LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final h = constraints.maxHeight;

            // Compute geometric radius to utilize maximum horizontal space
            final leftPadding = (w * 0.08).clamp(32.0, 52.0);
            final rightPadding = (w * 0.06).clamp(20.0, 40.0);
            final topPadding = (h * 0.08).clamp(24.0, 44.0);
            final bottomPadding = (h * 0.06).clamp(16.0, 36.0);

            final maxRByWidth = w - leftPadding - rightPadding;
            final maxRByHeight = h - topPadding - bottomPadding;
            final radius = math
                .min(maxRByWidth, maxRByHeight)
                .clamp(120.0, 600.0);

            // Center horizontally within available width
            final extraW = (w - (radius + leftPadding + rightPadding)).clamp(
              0.0,
              double.infinity,
            );
            final startX = leftPadding + extraW / 2;
            final center = Offset(startX + radius, topPadding + radius);

            return SizedBox(
              width: w,
              height: h,
              child: Stack(
                children: [
                  // Strictly 90° Clockwise Tapered Cockpit Canvas
                  CustomPaint(
                    size: Size(w, h),
                    painter: CockpitSpeedometerPainter(
                      currentSpeed: animatedSpeed,
                      maxSpeed: effectiveMax,
                      speedColor: speedColor,
                      isMetric: isMetric,
                      theme: theme,
                      center: center,
                      radius: radius,
                    ),
                  ),

                  // Digital Speed Readout anchored at bottom-right
                  Positioned(
                    right: (w - center.dx + 4.0).clamp(12.0, w - 80.0),
                    bottom: (h - center.dy + 4.0).clamp(12.0, h - 80.0),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: (radius * 0.08).clamp(16.0, 28.0),
                        vertical: (radius * 0.038).clamp(10.0, 18.0),
                      ),
                      decoration: BoxDecoration(
                        color: theme.isDarkMode
                            ? const Color(0xFF0D0F14).withValues(alpha: 0.94)
                            : Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: speedColor.withValues(alpha: 0.45),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.40),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                          BoxShadow(
                            color: speedColor.withValues(alpha: 0.20),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Digital speed numeral
                          Text(
                            speedText,
                            style: theme
                                .getSpeedTextStyle(
                                  fontSize: (radius * 0.22).clamp(28.0, 76.0),
                                  color: speedColor,
                                )
                                .copyWith(
                                  height: 1.0,
                                  shadows: [
                                    Shadow(
                                      color: speedColor.withValues(alpha: 0.35),
                                      blurRadius: 10,
                                    ),
                                  ],
                                ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: speedColor,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                unitText,
                                style: theme.getTelemetryTextStyle(
                                  fontSize: (radius * 0.046).clamp(10.0, 14.0),
                                  color: theme.textColor.withValues(
                                    alpha: 0.75,
                                  ),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class CockpitSpeedometerPainter extends CustomPainter {
  final double currentSpeed;
  final double maxSpeed;
  final Color speedColor;
  final bool isMetric;
  final HudTheme theme;
  final Offset center;
  final double radius;

  // Strictly 90 degrees: from bottom-left (180° = π) clockwise to top-right (270° = 1.5π)
  static const double startAngle = math.pi; // 180° (Horizontal Left)
  static const double totalSweep =
      math.pi / 2; // +90° Clockwise to 270° (Vertical Up)

  CockpitSpeedometerPainter({
    required this.currentSpeed,
    required this.maxSpeed,
    required this.speedColor,
    required this.isMetric,
    required this.theme,
    required this.center,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = theme.isDarkMode;

    // Tapered width: thinner at 0 km/h (bottom-left), wider at max speed (top-right)
    final startWidth = (radius * 0.016).clamp(4.0, 7.0);
    final endWidth = (radius * 0.065).clamp(16.0, 26.0);

    final warningThreshold = isMetric
        ? theme.warningThresholdKmh
        : UnitConverter.kmhToMph(theme.warningThresholdKmh);
    final criticalThreshold = isMetric
        ? theme.criticalThresholdKmh
        : UnitConverter.kmhToMph(theme.criticalThresholdKmh);

    // 1. Background Tapered Track (Full 90° sweep)
    final bgPath = _buildTaperedPath(
      center: center,
      radius: radius,
      startAngle: startAngle,
      totalSweep: totalSweep,
      startWidth: startWidth,
      endWidth: endWidth,
      fromFraction: 0.0,
      toFraction: 1.0,
    );

    final trackPaint = Paint()
      ..color = isDark ? const Color(0xFF1B1E26) : const Color(0xFFE2E5EB)
      ..style = PaintingStyle.fill;
    canvas.drawPath(bgPath, trackPaint);

    // 2. Warning & Critical colored zones on the 90° tapered track
    _drawThresholdZones(
      canvas,
      center,
      radius,
      startWidth,
      endWidth,
      warningThreshold,
      criticalThreshold,
    );

    // 3. Active Progress Tapered Fill & Glow
    final clampedSpeed = currentSpeed.clamp(0.0, maxSpeed);
    final speedFraction = maxSpeed > 0 ? (clampedSpeed / maxSpeed) : 0.0;

    if (speedFraction > 0.005) {
      final activePath = _buildTaperedPath(
        center: center,
        radius: radius,
        startAngle: startAngle,
        totalSweep: totalSweep,
        startWidth: startWidth,
        endWidth: endWidth,
        fromFraction: 0.0,
        toFraction: speedFraction,
      );

      final glowPaint = Paint()
        ..color = speedColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
      canvas.drawPath(activePath, glowPaint);

      final activePaint = Paint()
        ..color = speedColor
        ..style = PaintingStyle.fill;
      canvas.drawPath(activePath, activePaint);
    }

    // 4. Graduated Ticks & Numbers (adapting outward from widening bar)
    _drawTicksAndLabels(canvas, center, radius, startWidth, endWidth, isDark);

    // 5. Clockwise Sweeping Needle Beam
    _drawNeedle(canvas, center, radius, startWidth, endWidth, speedFraction);
  }

  Path _buildTaperedPath({
    required Offset center,
    required double radius,
    required double startAngle,
    required double totalSweep,
    required double startWidth,
    required double endWidth,
    required double fromFraction,
    required double toFraction,
    int steps = 40,
  }) {
    final path = Path();
    if (toFraction <= fromFraction) return path;

    final innerPoints = <Offset>[];
    final outerPoints = <Offset>[];

    final effectiveSteps = (steps * (toFraction - fromFraction))
        .clamp(6, steps)
        .toInt();

    for (int i = 0; i <= effectiveSteps; i++) {
      final stepT = i / effectiveSteps;
      final globalT = fromFraction + (toFraction - fromFraction) * stepT;
      final angle = startAngle + totalSweep * globalT;

      final width = startWidth + (endWidth - startWidth) * globalT;
      final halfW = width / 2;

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      final innerR = radius - halfW;
      final outerR = radius + halfW;

      innerPoints.add(
        Offset(center.dx + innerR * cosA, center.dy + innerR * sinA),
      );
      outerPoints.add(
        Offset(center.dx + outerR * cosA, center.dy + outerR * sinA),
      );
    }

    // Build closed tapered wedge
    path.moveTo(innerPoints.first.dx, innerPoints.first.dy);
    for (int i = 1; i < innerPoints.length; i++) {
      path.lineTo(innerPoints[i].dx, innerPoints[i].dy);
    }
    for (int i = outerPoints.length - 1; i >= 0; i--) {
      path.lineTo(outerPoints[i].dx, outerPoints[i].dy);
    }
    path.close();

    return path;
  }

  void _drawThresholdZones(
    Canvas canvas,
    Offset center,
    double radius,
    double startWidth,
    double endWidth,
    double warningVal,
    double criticalVal,
  ) {
    if (maxSpeed <= 0) return;

    final warningFraction = (warningVal / maxSpeed).clamp(0.0, 1.0);
    final criticalFraction = (criticalVal / maxSpeed).clamp(0.0, 1.0);

    // Warning segment
    if (warningFraction < criticalFraction) {
      final warnPath = _buildTaperedPath(
        center: center,
        radius: radius,
        startAngle: startAngle,
        totalSweep: totalSweep,
        startWidth: startWidth,
        endWidth: endWidth,
        fromFraction: warningFraction,
        toFraction: criticalFraction,
      );

      final warnPaint = Paint()
        ..color = theme.speedWarning.withValues(alpha: 0.60)
        ..style = PaintingStyle.fill;
      canvas.drawPath(warnPath, warnPaint);
    }

    // Critical segment
    if (criticalFraction < 1.0) {
      final critPath = _buildTaperedPath(
        center: center,
        radius: radius,
        startAngle: startAngle,
        totalSweep: totalSweep,
        startWidth: startWidth,
        endWidth: endWidth,
        fromFraction: criticalFraction,
        toFraction: 1.0,
      );

      final critPaint = Paint()
        ..color = theme.speedCritical.withValues(alpha: 0.75)
        ..style = PaintingStyle.fill;
      canvas.drawPath(critPath, critPaint);
    }
  }

  void _drawTicksAndLabels(
    Canvas canvas,
    Offset center,
    double radius,
    double startWidth,
    double endWidth,
    bool isDark,
  ) {
    double step;
    if (maxSpeed <= 80) {
      step = 10;
    } else if (maxSpeed <= 160) {
      step = 20;
    } else if (maxSpeed <= 240) {
      step = 30;
    } else {
      step = 40;
    }

    final totalTicks = (maxSpeed / step).round();
    final majorTickPaint = Paint()
      ..color = isDark ? Colors.white : Colors.black87
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final minorTickPaint = Paint()
      ..color = isDark ? Colors.white38 : Colors.black38
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i <= totalTicks; i++) {
      final val = (i * step).clamp(0.0, maxSpeed);
      final frac = val / maxSpeed;
      final angle = startAngle + totalSweep * frac;

      final currentWidth = startWidth + (endWidth - startWidth) * frac;
      final halfW = currentWidth / 2;

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      // Major tick pointing outward beyond the tapered bar
      final p1 = Offset(
        center.dx + (radius + halfW + 2) * cosA,
        center.dy + (radius + halfW + 2) * sinA,
      );
      final p2 = Offset(
        center.dx + (radius + halfW + 11) * cosA,
        center.dy + (radius + halfW + 11) * sinA,
      );
      canvas.drawLine(p1, p2, majorTickPaint);

      // Value label placed outside the tick
      final textSpan = TextSpan(
        text: val.toInt().toString(),
        style: TextStyle(
          color: isDark ? Colors.white70 : Colors.black87,
          fontSize: (radius * 0.075).clamp(9.0, 13.0),
          fontWeight: FontWeight.w700,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final labelRadius = radius + halfW + 22;
      final labelOffset = Offset(
        center.dx + labelRadius * cosA - (textPainter.width / 2),
        center.dy + labelRadius * sinA - (textPainter.height / 2),
      );
      textPainter.paint(canvas, labelOffset);

      // Minor tick between majors
      if (i < totalTicks) {
        final subVal = val + (step / 2);
        if (subVal <= maxSpeed) {
          final subFrac = subVal / maxSpeed;
          final subAngle = startAngle + totalSweep * subFrac;
          final subWidth = startWidth + (endWidth - startWidth) * subFrac;
          final subHalfW = subWidth / 2;

          final sCos = math.cos(subAngle);
          final sSin = math.sin(subAngle);

          final sp1 = Offset(
            center.dx + (radius + subHalfW + 2) * sCos,
            center.dy + (radius + subHalfW + 2) * sSin,
          );
          final sp2 = Offset(
            center.dx + (radius + subHalfW + 7) * sCos,
            center.dy + (radius + subHalfW + 7) * sSin,
          );
          canvas.drawLine(sp1, sp2, minorTickPaint);
        }
      }
    }
  }

  void _drawNeedle(
    Canvas canvas,
    Offset center,
    double radius,
    double startWidth,
    double endWidth,
    double speedFraction,
  ) {
    final currentAngle = startAngle + totalSweep * speedFraction;
    final currentWidth = startWidth + (endWidth - startWidth) * speedFraction;
    final halfW = currentWidth / 2;

    final cosA = math.cos(currentAngle);
    final sinA = math.sin(currentAngle);

    final endR = radius + halfW + 7;
    // Half length extending inward from the speed marked bar (not touching the digital speed card)
    final cardClusterR = (radius * 0.22).clamp(24.0, 58.0);
    final startR = endR - ((endR - cardClusterR) * 0.3);

    final pStart = Offset(center.dx + startR * cosA, center.dy + startR * sinA);
    final pEnd = Offset(center.dx + endR * cosA, center.dy + endR * sinA);

    // Glowing needle beam line extending from the digital card across the track
    final glowPaint = Paint()
      ..color = speedColor.withValues(alpha: 0.45)
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);

    final needlePaint = Paint()
      ..color = speedColor
      ..strokeWidth = 3.0
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(pStart, pEnd, glowPaint);
    canvas.drawLine(pStart, pEnd, needlePaint);

    // Outer indicator bead on the edge of the tapered needle
    final beadPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pEnd, 3.5, beadPaint);
  }

  @override
  bool shouldRepaint(covariant CockpitSpeedometerPainter oldDelegate) {
    return oldDelegate.currentSpeed != currentSpeed ||
        oldDelegate.maxSpeed != maxSpeed ||
        oldDelegate.speedColor != speedColor ||
        oldDelegate.theme != theme ||
        oldDelegate.center != center ||
        oldDelegate.radius != radius;
  }
}
