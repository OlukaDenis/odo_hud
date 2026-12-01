import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../models/route_point.dart';

/// Reusable, zero-jank vector mini-map widget rendering a subtle cartographic
/// grid and the trip's speed-colored GPS route polyline with start/finish pins.
///
/// Used both at full-card height inside [MinimalTripCard] and as the crisp
/// vector map backdrop inside [TripShareScreen].
class MinimalRouteMapPreview extends StatelessWidget {
  final List<RoutePoint> routePoints;
  final HudTheme theme;
  final double? width;
  final double? height;
  final bool? forceDark;
  final Color? backgroundColor;
  final double strokeWidth;
  final double padding;
  final bool showGrid;
  final bool showEndpoints;

  const MinimalRouteMapPreview({
    super.key,
    required this.routePoints,
    required this.theme,
    this.width,
    this.height,
    this.forceDark,
    this.backgroundColor,
    this.strokeWidth = 2.4,
    this.padding = 10.0,
    this.showGrid = true,
    this.showEndpoints = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = forceDark ?? theme.isDarkMode;
    final bg = backgroundColor ??
        (isDark ? const Color(0xFF0C1018) : const Color(0xFFEEF2F7));

    return SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: bg,
        child: CustomPaint(
          painter: _MinimalRouteMapPainter(
            routePoints: routePoints,
            isDark: isDark,
            normalColor: theme.speedNormal == Colors.white && !isDark
                ? const Color(0xFF028AC4)
                : (theme.speedNormal == Colors.white
                    ? const Color(0xFF38BDF8)
                    : theme.speedNormal),
            warningColor: theme.speedWarning,
            criticalColor: theme.speedCritical,
            warningThresholdKmh: theme.warningThresholdKmh,
            criticalThresholdKmh: theme.criticalThresholdKmh,
            strokeWidth: strokeWidth,
            padding: padding,
            showGrid: showGrid,
            showEndpoints: showEndpoints,
          ),
          child: routePoints.length < 2
              ? Center(
                  child: Icon(
                    Icons.route_rounded,
                    size: (width != null && width! < 100) ? 20 : 34,
                    color: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.22),
                  ),
                )
              : null,
        ),
      ),
    );
  }
}

class _MinimalRouteMapPainter extends CustomPainter {
  final List<RoutePoint> routePoints;
  final bool isDark;
  final Color normalColor;
  final Color warningColor;
  final Color criticalColor;
  final double warningThresholdKmh;
  final double criticalThresholdKmh;
  final double strokeWidth;
  final double padding;
  final bool showGrid;
  final bool showEndpoints;

  _MinimalRouteMapPainter({
    required this.routePoints,
    required this.isDark,
    required this.normalColor,
    required this.warningColor,
    required this.criticalColor,
    required this.warningThresholdKmh,
    required this.criticalThresholdKmh,
    required this.strokeWidth,
    required this.padding,
    required this.showGrid,
    required this.showEndpoints,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // 1. Subtle cartographic street-grid lines
    if (showGrid) {
      final gridPaint = Paint()
        ..color = (isDark ? Colors.white : Colors.black).withValues(
          alpha: isDark ? 0.055 : 0.06,
        )
        ..strokeWidth = 0.7;

      final step = math.max(18.0, math.min(size.width, size.height) / 4.2);
      for (double x = step * 0.6; x < size.width; x += step) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = step * 0.6; y < size.height; y += step) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }

      // Subtle diagonal arterial roads for authentic map texture
      final roadPaint = Paint()
        ..color = (isDark ? Colors.white : Colors.black).withValues(
          alpha: isDark ? 0.04 : 0.045,
        )
        ..strokeWidth = 1.1;
      canvas.drawLine(
        Offset(0, size.height * 0.28),
        Offset(size.width, size.height * 0.68),
        roadPaint,
      );
      canvas.drawLine(
        Offset(size.width * 0.22, 0),
        Offset(size.width * 0.78, size.height),
        roadPaint,
      );
    }

    if (routePoints.length < 2) return;

    // 2. Compute geographic bounding box (adjusted for latitude cosine distortion)
    double minLat = routePoints.first.latitude;
    double maxLat = routePoints.first.latitude;
    double minLng = routePoints.first.longitude;
    double maxLng = routePoints.first.longitude;

    for (final p in routePoints) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final midLatRad = ((minLat + maxLat) * 0.5) * math.pi / 180.0;
    final cosLat = math.cos(midLatRad).abs().clamp(0.2, 1.0);
    final lngSpan = math.max((maxLng - minLng) * cosLat, 1e-5);
    final latSpan = math.max(maxLat - minLat, 1e-5);

    final availW = math.max(1.0, size.width - padding * 2);
    final availH = math.max(1.0, size.height - padding * 2);
    final scale = math.min(availW / lngSpan, availH / latSpan);

    final drawnW = lngSpan * scale;
    final drawnH = latSpan * scale;
    final offsetX = (size.width - drawnW) * 0.5;
    final offsetY = (size.height - drawnH) * 0.5;

    Offset project(RoutePoint p) {
      final x = offsetX + (p.longitude - minLng) * cosLat * scale;
      final y = offsetY + (maxLat - p.latitude) * scale;
      return Offset(x, y);
    }

    // 3. Soft route glow/halo for crisp contrast against grid
    final haloPaint = Paint()
      ..color = normalColor.withValues(alpha: isDark ? 0.22 : 0.16)
      ..strokeWidth = strokeWidth * 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final haloPath = Path();
    int? prevSeg;
    for (int i = 0; i < routePoints.length; i++) {
      final p = routePoints[i];
      final pt = project(p);
      if (prevSeg == null || p.segmentIndex != prevSeg) {
        haloPath.moveTo(pt.dx, pt.dy);
      } else {
        haloPath.lineTo(pt.dx, pt.dy);
      }
      prevSeg = p.segmentIndex;
    }
    canvas.drawPath(haloPath, haloPaint);

    // 4. Draw speed-tier colored route segments
    for (int i = 1; i < routePoints.length; i++) {
      final a = routePoints[i - 1];
      final b = routePoints[i];
      if (a.segmentIndex != b.segmentIndex) continue;

      final color = _colorForSpeed(b.speedKmh);
      final segPaint = Paint()
        ..color = color
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;

      canvas.drawLine(project(a), project(b), segPaint);
    }

    // 5. Start & Finish pins
    if (showEndpoints) {
      final startPt = project(routePoints.first);
      final endPt = project(routePoints.last);
      final dotRadius = math.max(2.6, strokeWidth * 1.15);

      // Start (emerald)
      canvas.drawCircle(
        startPt,
        dotRadius + 1.2,
        Paint()..color = isDark ? const Color(0xFF0C1018) : Colors.white,
      );
      canvas.drawCircle(
        startPt,
        dotRadius,
        Paint()..color = const Color(0xFF00C853),
      );

      // End (crisp accent/red)
      canvas.drawCircle(
        endPt,
        dotRadius + 1.2,
        Paint()..color = isDark ? const Color(0xFF0C1018) : Colors.white,
      );
      canvas.drawCircle(
        endPt,
        dotRadius,
        Paint()..color = AppColors.criticalRed,
      );
    }
  }

  Color _colorForSpeed(double speedKmh) {
    if (speedKmh >= criticalThresholdKmh) return criticalColor;
    if (speedKmh >= warningThresholdKmh) return warningColor;
    return normalColor;
  }

  @override
  bool shouldRepaint(covariant _MinimalRouteMapPainter oldDelegate) {
    return oldDelegate.routePoints != routePoints ||
        oldDelegate.isDark != isDark ||
        oldDelegate.normalColor != normalColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
