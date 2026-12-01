import 'package:flutter/material.dart';

/// Sleek modern morphing pill-and-dot progress indicator used across
/// Onboarding slides and the interactive Dashboard spotlight tour.
class OnboardingProgressDots extends StatelessWidget {
  final int count;
  final int currentIndex;
  final Color activeColor;
  final Color? inactiveColor;

  const OnboardingProgressDots({
    super.key,
    required this.count,
    required this.currentIndex,
    required this.activeColor,
    this.inactiveColor,
  });

  @override
  Widget build(BuildContext context) {
    final muted = inactiveColor ?? Colors.white.withValues(alpha: 0.22);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (index) {
        final isActive = index == currentIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3.5),
          width: isActive ? 24 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive ? activeColor : muted,
            borderRadius: BorderRadius.circular(999),
          ),
        );
      }),
    );
  }
}
