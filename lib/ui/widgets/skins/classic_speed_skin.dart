import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../core/utils/unit_converter.dart';

class ClassicSpeedSkin extends StatelessWidget {
  final double currentSpeed;
  final double speedKmh;
  final bool isMetric;
  final HudTheme theme;
  final double maxSpeed;

  const ClassicSpeedSkin({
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
            final availableSize = math.min(
              constraints.maxWidth,
              constraints.maxHeight,
            );
            final dialSize = availableSize.clamp(140.0, 480.0);

            return Center(
              child: SizedBox(
                width: dialSize,
                height: dialSize,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Canvas dial, ticks, needle and gauge track
                    CustomPaint(
                      size: Size(dialSize, dialSize),
                      painter: ClassicSpeedometerPainter(
                        currentSpeed: animatedSpeed,
                        maxSpeed: effectiveMax,
                        speedColor: speedColor,
                        isMetric: isMetric,
                        theme: theme,
                      ),
                    ),

                    // Center Hub Digital Readout
                    Container(
                      width: dialSize * 0.38,
                      height: dialSize * 0.38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: theme.isDarkMode
                            ? const Color(0xFF0F1115)
                            : const Color(0xFFF7F8FA),
                        border: Border.all(
                          color: speedColor.withValues(alpha: 0.35),
                          width: 2.0,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.4),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: speedColor.withValues(alpha: 0.15),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                              ),
                              child: Text(
                                speedText,
                                style: theme
                                    .getSpeedTextStyle(
                                      fontSize: (dialSize * 0.14).clamp(
                                        20.0,
                                        64.0,
                                      ),
                                      color: speedColor,
                                    )
                                    .copyWith(height: 1.0),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            unitText,
                            style: theme.getTelemetryTextStyle(
                              fontSize: (dialSize * 0.038).clamp(9.0, 13.0),
                              color: theme.textColor.withValues(alpha: 0.7),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ClassicSpeedometerPainter extends CustomPainter {
  final double currentSpeed;
  final double maxSpeed;
  final Color speedColor;
  final bool isMetric;
  final HudTheme theme;

  // 260 degree sweep: from 140° to 400°
  static const double startAngle = 140 * math.pi / 180;
  static const double totalSweep = 260 * math.pi / 180;

  ClassicSpeedometerPainter({
    required this.currentSpeed,
    required this.maxSpeed,
    required this.speedColor,
    required this.isMetric,
    required this.theme,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final isDark = theme.isDarkMode;

    final warningThreshold = isMetric
        ? theme.warningThresholdKmh
        : UnitConverter.kmhToMph(theme.warningThresholdKmh);
    final criticalThreshold = isMetric
        ? theme.criticalThresholdKmh
        : UnitConverter.kmhToMph(theme.criticalThresholdKmh);

    // 1. Background Arc Track
    final trackRadius = radius * 0.88;
    final trackPaint = Paint()
      ..color = isDark ? const Color(0xFF1E2129) : const Color(0xFFE2E5EB)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: trackRadius),
      startAngle,
      totalSweep,
      false,
      trackPaint,
    );

    // 2. Threshold Warning/Critical Zones
    _drawThresholdZones(
      canvas,
      center,
      trackRadius,
      warningThreshold,
      criticalThreshold,
    );

    // 3. Active Progress Arc
    final clampedSpeed = currentSpeed.clamp(0.0, maxSpeed);
    final speedFraction = maxSpeed > 0 ? (clampedSpeed / maxSpeed) : 0.0;
    final activeSweep = totalSweep * speedFraction;

    if (activeSweep > 0.005) {
      final activePaint = Paint()
        ..color = speedColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round;

      // Outer glow for active arc
      final glowPaint = Paint()
        ..color = speedColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10.0
        ..strokeCap = StrokeCap.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackRadius),
        startAngle,
        activeSweep,
        false,
        glowPaint,
      );

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackRadius),
        startAngle,
        activeSweep,
        false,
        activePaint,
      );
    }

    // 4. Dial Ticks and Numerical Labels
    _drawTicksAndLabels(canvas, center, radius);

    // 5. Classic Needle
    _drawNeedle(canvas, center, radius, speedFraction);
  }

  void _drawThresholdZones(
    Canvas canvas,
    Offset center,
    double trackRadius,
    double warningVal,
    double criticalVal,
  ) {
    if (maxSpeed <= 0) return;

    final warningFraction = (warningVal / maxSpeed).clamp(0.0, 1.0);
    final criticalFraction = (criticalVal / maxSpeed).clamp(0.0, 1.0);

    // Warning zone: from warning to critical
    if (warningFraction < criticalFraction) {
      final wStart = startAngle + totalSweep * warningFraction;
      final wSweep = totalSweep * (criticalFraction - warningFraction);
      final warningPaint = Paint()
        ..color = theme.speedWarning.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackRadius),
        wStart,
        wSweep,
        false,
        warningPaint,
      );
    }

    // Critical zone: from critical to max
    if (criticalFraction < 1.0) {
      final cStart = startAngle + totalSweep * criticalFraction;
      final cSweep = totalSweep * (1.0 - criticalFraction);
      final criticalPaint = Paint()
        ..color = theme.speedCritical.withValues(alpha: 0.70)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: trackRadius),
        cStart,
        cSweep,
        false,
        criticalPaint,
      );
    }
  }

  void _drawTicksAndLabels(Canvas canvas, Offset center, double radius) {
    final isDark = theme.isDarkMode;
    final tickColor = isDark
        ? Colors.white.withValues(alpha: 0.6)
        : Colors.black.withValues(alpha: 0.6);
    final majorTickColor = isDark ? Colors.white : Colors.black87;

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
    final outerTickRadius = radius * 0.82;
    final majorTickLength = radius * 0.09;
    final minorTickLength = radius * 0.05;
    final labelRadius = radius * 0.64;

    final majorPaint = Paint()
      ..color = majorTickColor
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final minorPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.0
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i <= totalTicks; i++) {
      final value = (i * step).clamp(0.0, maxSpeed);
      final fraction = value / maxSpeed;
      final angle = startAngle + totalSweep * fraction;

      final cosA = math.cos(angle);
      final sinA = math.sin(angle);

      // Major tick mark
      final tickStart = Offset(
        center.dx + (outerTickRadius - majorTickLength) * cosA,
        center.dy + (outerTickRadius - majorTickLength) * sinA,
      );
      final tickEnd = Offset(
        center.dx + outerTickRadius * cosA,
        center.dy + outerTickRadius * sinA,
      );
      canvas.drawLine(tickStart, tickEnd, majorPaint);

      // Label text
      final textSpan = TextSpan(
        text: value.toInt().toString(),
        style: TextStyle(
          color: isDark ? Colors.white70 : Colors.black87,
          fontSize: (radius * 0.082).clamp(8.0, 13.0),
          fontWeight: FontWeight.w700,
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      final labelOffset = Offset(
        center.dx + labelRadius * cosA - (textPainter.width / 2),
        center.dy + labelRadius * sinA - (textPainter.height / 2),
      );
      textPainter.paint(canvas, labelOffset);

      // Draw minor ticks between major ticks
      if (i < totalTicks) {
        final subdivisions = 2;
        for (int sub = 1; sub < subdivisions; sub++) {
          final subVal = value + (step / subdivisions) * sub;
          if (subVal > maxSpeed) break;
          final subFraction = subVal / maxSpeed;
          final subAngle = startAngle + totalSweep * subFraction;
          final subCos = math.cos(subAngle);
          final subSin = math.sin(subAngle);

          final minStart = Offset(
            center.dx + (outerTickRadius - minorTickLength) * subCos,
            center.dy + (outerTickRadius - minorTickLength) * subSin,
          );
          final minEnd = Offset(
            center.dx + outerTickRadius * subCos,
            center.dy + outerTickRadius * subSin,
          );
          canvas.drawLine(minStart, minEnd, minorPaint);
        }
      }
    }
  }

  void _drawNeedle(
    Canvas canvas,
    Offset center,
    double radius,
    double speedFraction,
  ) {
    final angle = startAngle + totalSweep * speedFraction;
    final needleLength = radius * 0.78;
    final tailLength = radius * 0.16;
    final baseWidth = (radius * 0.045).clamp(3.0, 6.0);

    final needlePaint = Paint()
      ..color = speedColor
      ..style = PaintingStyle.fill;

    final glowPaint = Paint()
      ..color = speedColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.fill
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);

    final cosA = math.cos(angle);
    final sinA = math.sin(angle);
    final perpCos = math.cos(angle + math.pi / 2);
    final perpSin = math.sin(angle + math.pi / 2);

    final tip = Offset(
      center.dx + needleLength * cosA,
      center.dy + needleLength * sinA,
    );
    final tail = Offset(
      center.dx - tailLength * cosA,
      center.dy - tailLength * sinA,
    );
    final rightBase = Offset(
      center.dx + baseWidth * perpCos,
      center.dy + baseWidth * perpSin,
    );
    final leftBase = Offset(
      center.dx - baseWidth * perpCos,
      center.dy - baseWidth * perpSin,
    );

    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(rightBase.dx, rightBase.dy)
      ..lineTo(tail.dx, tail.dy)
      ..lineTo(leftBase.dx, leftBase.dy)
      ..close();

    canvas.drawPath(path, glowPaint);
    canvas.drawPath(path, needlePaint);

    // Needle pivot center cap
    final pivotPaint = Paint()
      ..color = theme.isDarkMode ? Colors.white : Colors.black87
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.035, pivotPaint);
  }

  @override
  bool shouldRepaint(covariant ClassicSpeedometerPainter oldDelegate) {
    return oldDelegate.currentSpeed != currentSpeed ||
        oldDelegate.maxSpeed != maxSpeed ||
        oldDelegate.speedColor != speedColor ||
        oldDelegate.theme != theme;
  }
}
