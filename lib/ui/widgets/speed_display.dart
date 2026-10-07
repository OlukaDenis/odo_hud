import 'package:flutter/material.dart';

import '../../core/theme/hud_theme.dart';
import '../../models/speed_display_skin.dart';
import 'skins/classic_speed_skin.dart';
import 'skins/cockpit_speed_skin.dart';
import 'skins/digital_speed_skin.dart';

class SpeedDisplay extends StatelessWidget {
  final double currentSpeed;
  final double speedKmh;
  final bool isMetric;
  final HudTheme theme;
  final double? customFontSize;
  final VoidCallback? onTap;

  const SpeedDisplay({
    super.key,
    required this.currentSpeed,
    required this.speedKmh,
    required this.isMetric,
    required this.theme,
    this.customFontSize,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget content;

    switch (theme.speedSkin) {
      case SpeedDisplaySkin.classic:
        content = ClassicSpeedSkin(
          currentSpeed: currentSpeed,
          speedKmh: speedKmh,
          isMetric: isMetric,
          theme: theme,
          maxSpeed: theme.activeMaxGaugeSpeed,
        );
        break;
      case SpeedDisplaySkin.cockpit:
        content = CockpitSpeedSkin(
          currentSpeed: currentSpeed,
          speedKmh: speedKmh,
          isMetric: isMetric,
          theme: theme,
          maxSpeed: theme.activeMaxGaugeSpeed,
        );
        break;
      case SpeedDisplaySkin.digital:
        content = DigitalSpeedSkin(
          currentSpeed: currentSpeed,
          speedKmh: speedKmh,
          isMetric: isMetric,
          theme: theme,
          customFontSize: customFontSize,
        );
        break;
    }

    if (onTap != null) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: content,
      );
    }

    return content;
  }
}
