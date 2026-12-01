import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/hud_theme.dart';
import 'onboarding_progress_dots.dart';

class TourSpotlightStep {
  final GlobalKey targetKey;
  final String title;
  final String description;
  final IconData icon;

  const TourSpotlightStep({
    required this.targetKey,
    required this.title,
    required this.description,
    required this.icon,
  });
}

/// Interactive spotlight coach-mark overlay highlighting key controls on the
/// live Dashboard after first-time onboarding (or when replayed from About).
class DashboardTourOverlay extends StatelessWidget {
  final List<TourSpotlightStep> steps;
  final int currentStep;
  final HudTheme theme;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  const DashboardTourOverlay({
    super.key,
    required this.steps,
    required this.currentStep,
    required this.theme,
    required this.onNext,
    required this.onSkip,
  });

  Rect? _resolveTargetRect(GlobalKey key) {
    final context = key.currentContext;
    if (context == null) return null;
    final renderObj = context.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize) return null;
    final topLeft = renderObj.localToGlobal(Offset.zero);
    return (topLeft & renderObj.size).inflate(6);
  }

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final safeIndex = currentStep.clamp(0, steps.length - 1);
    final step = steps[safeIndex];
    final targetRect = _resolveTargetRect(step.targetKey);
    final screenSize = MediaQuery.sizeOf(context);
    final safePadding = MediaQuery.paddingOf(context);
    final isLast = safeIndex == steps.length - 1;

    // Decide whether to position tooltip card below or above the spotlight rect
    final bool placeBelow = targetRect == null
        ? true
        : targetRect.center.dy < screenSize.height * 0.52;

    double? cardTop;
    double? cardBottom;
    if (targetRect == null) {
      cardBottom = safePadding.bottom + 36;
    } else if (placeBelow) {
      cardTop = (targetRect.bottom + 14)
          .clamp(safePadding.top + 16, screenSize.height - 220);
    } else {
      cardBottom = (screenSize.height - targetRect.top + 14)
          .clamp(safePadding.bottom + 16, screenSize.height - 220);
    }

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Dimmed scrim with rounded spotlight cutout
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                HapticFeedback.selectionClick();
                onNext();
              },
              child: CustomPaint(
                painter: _SpotlightScrimPainter(
                  targetRect: targetRect,
                  accentColor: theme.speedNormal,
                ),
              ),
            ),
          ),

          // Floating editorial coach card
          Positioned(
            left: 20,
            right: 20,
            top: cardTop,
            bottom: cardBottom,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Container(
                key: ValueKey<int>(safeIndex),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF141820),
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius + 2),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                    width: 0.9,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: theme.speedNormal.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Icon(
                            step.icon,
                            color: theme.speedNormal,
                            size: 16,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            step.title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${safeIndex + 1}/${steps.length}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.45),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      step.description,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.74),
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        OnboardingProgressDots(
                          count: steps.length,
                          currentIndex: safeIndex,
                          activeColor: theme.speedNormal,
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            onSkip();
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white60,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(fontSize: 13),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Builder(
                          builder: (_) {
                            final onAccent =
                                theme.speedNormal.computeLuminance() > 0.5
                                    ? Colors.black
                                    : Colors.white;
                            return ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.speedNormal,
                                foregroundColor: onAccent,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    HudTheme.cardRadius,
                                  ),
                                ),
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                onNext();
                              },
                              child: Text(
                                isLast ? 'Done' : 'Next',
                                style: TextStyle(
                                  color: onAccent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpotlightScrimPainter extends CustomPainter {
  final Rect? targetRect;
  final Color accentColor;

  _SpotlightScrimPainter({
    required this.targetRect,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final fullRect = Offset.zero & size;
    final scrimPaint = Paint()..color = Colors.black.withValues(alpha: 0.78);

    if (targetRect == null) {
      canvas.drawRect(fullRect, scrimPaint);
      return;
    }

    final cutoutRRect = RRect.fromRectAndRadius(
      targetRect!,
      const Radius.circular(10),
    );
    final path = Path.combine(
      PathOperation.difference,
      Path()..addRect(fullRect),
      Path()..addRRect(cutoutRRect),
    );
    canvas.drawPath(path, scrimPaint);

    // Subtle crisp accent outline around spotlight target
    final borderPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(cutoutRRect, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.targetRect != targetRect ||
        oldDelegate.accentColor != accentColor;
  }
}
