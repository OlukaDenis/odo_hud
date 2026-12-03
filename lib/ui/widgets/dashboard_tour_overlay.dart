import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/hud_theme.dart';
import 'onboarding_progress_dots.dart';

class TourSpotlightStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;
  final double borderRadius;

  const TourSpotlightStep({
    required this.targetKey,
    required this.title,
    required this.description,
    required this.icon,
    this.borderRadius = 12.0,
  });
}

/// Modern interactive spotlight coach-mark overlay with frosted-blur backdrop,
/// faint hairline spotlight outline, smooth morphing transitions, and a
/// glassmorphic coach card with directional pointer arrow.
class DashboardTourOverlay extends StatefulWidget {
  final List<TourSpotlightStep> steps;
  final int currentStep;
  final HudTheme theme;
  final VoidCallback onNext;
  final VoidCallback? onPrevious;
  final VoidCallback onSkip;

  const DashboardTourOverlay({
    super.key,
    required this.steps,
    required this.currentStep,
    required this.theme,
    required this.onNext,
    this.onPrevious,
    required this.onSkip,
  });

  @override
  State<DashboardTourOverlay> createState() => _DashboardTourOverlayState();
}

class _DashboardTourOverlayState extends State<DashboardTourOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morphController;
  late final Animation<double> _morphCurve;

  Rect? _fromRect;
  Rect? _toRect;
  double _fromRadius = 12.0;
  double _toRadius = 12.0;
  Size? _lastScreenSize;
  EdgeInsets? _lastSafePadding;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
    _morphCurve = CurvedAnimation(
      parent: _morphController,
      curve: Curves.easeOutCubic,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTargetRect(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant DashboardTourOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentStep != widget.currentStep ||
        oldWidget.steps.length != widget.steps.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncTargetRect(animate: true);
      });
    }
  }

  @override
  void dispose() {
    _morphController.dispose();
    super.dispose();
  }

  Rect? _resolveTargetRect(GlobalKey key) {
    final targetContext = key.currentContext;
    if (targetContext == null) return null;
    final targetBox = targetContext.findRenderObject();
    if (targetBox is! RenderBox || !targetBox.hasSize) return null;

    final overlayBox = context.findRenderObject();
    final Offset topLeft;
    if (overlayBox is RenderBox && overlayBox.hasSize) {
      topLeft = targetBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    } else {
      topLeft = targetBox.localToGlobal(Offset.zero);
    }

    final size = MediaQuery.sizeOf(context);
    final raw = (topLeft & targetBox.size).inflate(6);
    return Rect.fromLTRB(
      raw.left.clamp(4.0, size.width - 4.0),
      raw.top.clamp(4.0, size.height - 4.0),
      raw.right.clamp(4.0, size.width - 4.0),
      raw.bottom.clamp(4.0, size.height - 4.0),
    );
  }

  void _syncTargetRect({required bool animate}) {
    if (widget.steps.isEmpty) return;
    final safeIndex = widget.currentStep.clamp(0, widget.steps.length - 1);
    final step = widget.steps[safeIndex];
    final nextRect = _resolveTargetRect(step.targetKey);
    final nextRadius = step.borderRadius;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final currentAnimatedRect = _interpolatedRect;
    final currentAnimatedRadius = _interpolatedRadius;

    setState(() {
      _fromRect = currentAnimatedRect ?? nextRect;
      _toRect = nextRect;
      _fromRadius = currentAnimatedRadius;
      _toRadius = nextRadius;
    });

    if (animate && !reduceMotion && _fromRect != null && _toRect != null) {
      _morphController.forward(from: 0.0);
    } else {
      _morphController.value = 1.0;
    }
  }

  Rect? get _interpolatedRect {
    if (_toRect == null) return null;
    if (_fromRect == null) return _toRect;
    return Rect.lerp(_fromRect, _toRect, _morphCurve.value);
  }

  double get _interpolatedRadius {
    return lerpDouble(_fromRadius, _toRadius, _morphCurve.value) ?? _toRadius;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.steps.isEmpty) return const SizedBox.shrink();

    final screenSize = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    if ((_lastScreenSize != null && _lastScreenSize != screenSize) ||
        (_lastSafePadding != null && _lastSafePadding != safePadding)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncTargetRect(animate: false);
      });
    }
    _lastScreenSize = screenSize;
    _lastSafePadding = safePadding;

    final safeIndex = widget.currentStep.clamp(0, widget.steps.length - 1);
    final step = widget.steps[safeIndex];
    final isLast = safeIndex == widget.steps.length - 1;
    final hasBack = safeIndex > 0 && widget.onPrevious != null;

    return Material(
      color: Colors.transparent,
      child: AnimatedBuilder(
        animation: _morphCurve,
        builder: (context, _) {
          final activeRect = _interpolatedRect ?? _resolveTargetRect(step.targetKey);
          final activeRadius = _interpolatedRadius;

          final bool placeBelow = activeRect == null
              ? true
              : activeRect.center.dy < screenSize.height * 0.50;

          const double cardHorizontalMargin = 20.0;
          const double arrowHeight = 8.0;
          const double arrowGap = 10.0;
          final double cardWidth =
              (screenSize.width - cardHorizontalMargin * 2).clamp(220.0, 440.0);
          final double cardLeft = (screenSize.width - cardWidth) / 2;

          double? cardTop;
          double? cardBottom;
          if (activeRect == null) {
            cardBottom = safePadding.bottom + 36;
          } else if (placeBelow) {
            cardTop = (activeRect.bottom + arrowGap).clamp(
              safePadding.top + 16.0,
              (screenSize.height - 230.0).clamp(safePadding.top + 16.0, screenSize.height),
            );
          } else {
            cardBottom = (screenSize.height - activeRect.top + arrowGap).clamp(
              safePadding.bottom + 16.0,
              (screenSize.height - 230.0).clamp(safePadding.bottom + 16.0, screenSize.height),
            );
          }

          final double? arrowCenterX = activeRect == null
              ? null
              : (activeRect.center.dx - cardLeft).clamp(24.0, cardWidth - 24.0);

          return Stack(
            children: [
              // 1. Blurred + dimmed backdrop outside the highlighted widget
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onNext();
                  },
                  child: ClipPath(
                    clipper: _InvertedRRectClipper(
                      targetRect: activeRect,
                      borderRadius: activeRadius,
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 7.0, sigmaY: 7.0),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.54),
                      ),
                    ),
                  ),
                ),
              ),

              // 2. Faint hairline outline + subtle ambient glow around highlighted widget
              if (activeRect != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _SpotlightHairlinePainter(
                        targetRect: activeRect,
                        borderRadius: activeRadius,
                        accentColor: widget.theme.speedNormal,
                      ),
                    ),
                  ),
                ),

              // 3. Glassmorphic Coach Card with directional pointer arrow
              Positioned(
                left: cardLeft,
                width: cardWidth,
                top: cardTop,
                bottom: cardBottom,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (arrowCenterX != null && placeBelow)
                      SizedBox(
                        height: arrowHeight,
                        child: CustomPaint(
                          painter: _PointerArrowPainter(
                            centerX: arrowCenterX,
                            pointUp: true,
                            fillColor: const Color(0xE0141922),
                            borderColor: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                          decoration: BoxDecoration(
                            color: const Color(0xE0141922),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                              width: 0.85,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 28,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: _buildCardBody(
                              key: ValueKey<int>(safeIndex),
                              step: step,
                              safeIndex: safeIndex,
                              isLast: isLast,
                              hasBack: hasBack,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (arrowCenterX != null && !placeBelow)
                      SizedBox(
                        height: arrowHeight,
                        child: CustomPaint(
                          painter: _PointerArrowPainter(
                            centerX: arrowCenterX,
                            pointUp: false,
                            fillColor: const Color(0xE0141922),
                            borderColor: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCardBody({
    required Key key,
    required TourSpotlightStep step,
    required int safeIndex,
    required bool isLast,
    required bool hasBack,
  }) {
    final accent = widget.theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;

    return Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: accent.withValues(alpha: 0.25),
                  width: 0.7,
                ),
              ),
              child: Icon(step.icon, color: accent, size: 17),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                step.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.15,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${safeIndex + 1}/${widget.steps.length}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.65),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          step.description,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 13.5,
            height: 1.48,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            OnboardingProgressDots(
              count: widget.steps.length,
              currentIndex: safeIndex,
              activeColor: accent,
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.onSkip();
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.white60,
                minimumSize: const Size(44, 38),
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              child: const Text(
                'Skip',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
            if (hasBack) ...[
              const SizedBox(width: 4),
              OutlinedButton(
                onPressed: () {
                  HapticFeedback.selectionClick();
                  widget.onPrevious?.call();
                },
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white.withValues(alpha: 0.85),
                  side: BorderSide(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 0.85,
                  ),
                  minimumSize: const Size(44, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Back',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
            ],
            const SizedBox(width: 6),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                elevation: 0,
                minimumSize: const Size(56, 38),
                padding: const EdgeInsets.symmetric(horizontal: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.onNext();
              },
              child: Text(
                isLast ? 'Done' : 'Next',
                style: TextStyle(
                  color: onAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Clips everything EXCEPT the rounded target rect using even-odd fill,
/// allowing BackdropFilter to blur only the area around the highlighted widget.
class _InvertedRRectClipper extends CustomClipper<Path> {
  final Rect? targetRect;
  final double borderRadius;

  const _InvertedRRectClipper({
    required this.targetRect,
    required this.borderRadius,
  });

  @override
  Path getClip(Size size) {
    final fullRect = Offset.zero & size;
    final path = Path()..addRect(fullRect);
    if (targetRect != null) {
      path.addRRect(
        RRect.fromRectAndRadius(targetRect!, Radius.circular(borderRadius)),
      );
      path.fillType = PathFillType.evenOdd;
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _InvertedRRectClipper oldClipper) {
    return oldClipper.targetRect != targetRect ||
        oldClipper.borderRadius != borderRadius;
  }
}

/// Draws a delicate, faint hairline border with a soft ambient outer halo
/// around the spotlight cutout (replacing the old bold opaque outline).
class _SpotlightHairlinePainter extends CustomPainter {
  final Rect targetRect;
  final double borderRadius;
  final Color accentColor;

  const _SpotlightHairlinePainter({
    required this.targetRect,
    required this.borderRadius,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      targetRect,
      Radius.circular(borderRadius),
    );

    // Subtle soft ambient outer halo
    final glowPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.outer, 6.0);
    canvas.drawRRect(rrect, glowPaint);

    // Faint crisp hairline border
    final hairlinePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawRRect(rrect, hairlinePaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightHairlinePainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.accentColor != accentColor;
  }
}

/// Draws a sleek directional pointer caret connecting the coach card
/// toward the horizontal center of the highlighted widget.
class _PointerArrowPainter extends CustomPainter {
  final double centerX;
  final bool pointUp;
  final Color fillColor;
  final Color borderColor;

  const _PointerArrowPainter({
    required this.centerX,
    required this.pointUp,
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const double halfWidth = 8.0;
    final path = Path();
    if (pointUp) {
      path.moveTo(centerX - halfWidth, size.height);
      path.lineTo(centerX, 0);
      path.lineTo(centerX + halfWidth, size.height);
      path.close();
    } else {
      path.moveTo(centerX - halfWidth, 0);
      path.lineTo(centerX, size.height);
      path.lineTo(centerX + halfWidth, 0);
      path.close();
    }

    canvas.drawPath(path, Paint()..color = fillColor);

    final edgePath = Path();
    if (pointUp) {
      edgePath.moveTo(centerX - halfWidth, size.height);
      edgePath.lineTo(centerX, 0);
      edgePath.lineTo(centerX + halfWidth, size.height);
    } else {
      edgePath.moveTo(centerX - halfWidth, 0);
      edgePath.lineTo(centerX, size.height);
      edgePath.lineTo(centerX + halfWidth, 0);
    }
    canvas.drawPath(
      edgePath,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85,
    );
  }

  @override
  bool shouldRepaint(covariant _PointerArrowPainter oldDelegate) {
    return oldDelegate.centerX != centerX ||
        oldDelegate.pointUp != pointUp ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.borderColor != borderColor;
  }
}
