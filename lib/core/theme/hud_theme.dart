import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/models/theme_config_record.dart';
import '../../models/ride_mode.dart';
import '../../models/speed_display_skin.dart';

class HudTheme {
  final ThemeConfigRecord config;
  final double speedFontScale;
  final RideModeProfile? rideModeProfile;

  HudTheme(
    this.config, {
    this.speedFontScale = 1.0,
    this.rideModeProfile,
  });

  Color get backgroundColor => Color(config.backgroundColorValue);
  Color get speedNormal => Color(config.speedColorNormal);
  /// The app's global primary theme accent, user-configurable from speedNormal
  Color get primaryColor => speedNormal;
  Color get speedWarning => Color(config.speedColorWarning);
  Color get speedCritical => Color(config.speedColorCritical);

  Color get cardBackgroundColor => Color(config.cardBackgroundColor);
  Color get cardBorderColor => Color(config.cardBorderColor);
  Color get cardLabelColor => Color(config.cardLabelColor);
  Color get cardValueColor => Color(config.cardValueColor);

  double get warningThresholdKmh =>
      rideModeProfile?.warningThresholdKmh ?? config.warningThresholdKmh;
  double get criticalThresholdKmh =>
      rideModeProfile?.criticalThresholdKmh ?? config.criticalThresholdKmh;
  bool get isMetric => config.isMetric;
  String get distanceUnit => config.distanceUnit;
  bool get isDistanceKm => config.distanceUnit == 'km';

  SpeedDisplaySkin get speedSkin =>
      SpeedDisplaySkin.fromString(config.speedSkin);
  double get maxSpeedKmh {
    final val = rideModeProfile?.maxSpeedKmh ?? config.maxSpeedKmh;
    return val > 0 ? val : 180.0;
  }

  double get maxSpeedMph {
    final val = rideModeProfile?.maxSpeedMph ?? config.maxSpeedMph;
    return val > 0 ? val : 120.0;
  }

  double get activeMaxGaugeSpeed => isMetric ? maxSpeedKmh : maxSpeedMph;

  bool get isDarkMode =>
      config.backgroundColorValue == 0xFF000000 ||
      ThemeData.estimateBrightnessForColor(backgroundColor) == Brightness.dark;

  Color get textColor => isDarkMode ? Colors.white : const Color(0xFF111111);
  Color get subtitleColor =>
      isDarkMode ? Colors.white60 : const Color(0xFF666666);
  Color get dividerColor =>
      isDarkMode ? Colors.white12 : const Color(0x1F000000);

  /// Standardized card corner radius across the entire app (8px)
  static const double cardRadius = 8.0;

  /// Smooth, subtle card border color replacing harsh solid borders
  Color get smoothCardBorderColor => isDarkMode
      ? Colors.white.withValues(alpha: 0.08)
      : Colors.black.withValues(alpha: 0.08);

  BorderSide get cardBorderSide => BorderSide(
        color: smoothCardBorderColor,
        width: 0.0, // Remove the solide border
      );

  String get activeFontFamily => config.speedFontFamily;

  Color getSpeedColor(double speedKmh) {
    if (speedKmh >= criticalThresholdKmh) {
      return speedCritical;
    } else if (speedKmh >= warningThresholdKmh) {
      return speedWarning;
    } else {
      return speedNormal;
    }
  }

  /// Resolves the app-wide fontFamily string using the chosen non-mono font
  String get fontFamily {
    switch (activeFontFamily) {
      case 'Orbitron':
        return GoogleFonts.orbitron().fontFamily ?? 'Orbitron';
      case 'Montserrat':
        return GoogleFonts.montserrat().fontFamily ?? 'Montserrat';
      case 'Outfit':
        return GoogleFonts.outfit().fontFamily ?? 'Outfit';
      case 'Poppins':
        return GoogleFonts.poppins().fontFamily ?? 'Poppins';
      case 'Bebas Neue':
        return GoogleFonts.bebasNeue().fontFamily ?? 'Bebas Neue';
      case 'Inter':
      default:
        return GoogleFonts.inter().fontFamily ?? 'Inter';
    }
  }

  TextStyle getSpeedTextStyle({
    required num fontSize,
    required Color color,
  }) {
    final size = fontSize.toDouble();
    TextStyle baseStyle;
    switch (activeFontFamily) {
      case 'Orbitron':
        baseStyle = GoogleFonts.orbitron(fontSize: size, fontWeight: FontWeight.w900, color: color);
        break;
      case 'Montserrat':
        baseStyle = GoogleFonts.montserrat(fontSize: size, fontWeight: FontWeight.w900, color: color);
        break;
      case 'Outfit':
        baseStyle = GoogleFonts.outfit(fontSize: size, fontWeight: FontWeight.w900, color: color);
        break;
      case 'Poppins':
        baseStyle = GoogleFonts.poppins(fontSize: size, fontWeight: FontWeight.w900, color: color);
        break;
      case 'Bebas Neue':
        baseStyle = GoogleFonts.bebasNeue(fontSize: size, fontWeight: FontWeight.normal, color: color);
        break;
      case 'Inter':
      default:
        baseStyle = GoogleFonts.inter(fontSize: size, fontWeight: FontWeight.w900, color: color);
        break;
    }

    return baseStyle.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      letterSpacing: 2.0,
    );
  }

  TextStyle getTelemetryTextStyle({
    required num fontSize,
    required Color color,
    FontWeight fontWeight = FontWeight.w600,
    double? letterSpacing,
    double? height,
  }) {
    final size = fontSize.toDouble();
    TextStyle baseStyle;
    switch (activeFontFamily) {
      case 'Orbitron':
        baseStyle = GoogleFonts.orbitron(fontSize: size, fontWeight: fontWeight, color: color);
        break;
      case 'Montserrat':
        baseStyle = GoogleFonts.montserrat(fontSize: size, fontWeight: fontWeight, color: color);
        break;
      case 'Outfit':
        baseStyle = GoogleFonts.outfit(fontSize: size, fontWeight: fontWeight, color: color);
        break;
      case 'Poppins':
        baseStyle = GoogleFonts.poppins(fontSize: size, fontWeight: fontWeight, color: color);
        break;
      case 'Bebas Neue':
        baseStyle = GoogleFonts.bebasNeue(fontSize: size, fontWeight: fontWeight, color: color);
        break;
      case 'Inter':
      default:
        baseStyle = GoogleFonts.inter(fontSize: size, fontWeight: fontWeight, color: color);
        break;
    }

    return baseStyle.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
      letterSpacing: letterSpacing,
      height: height,
    );
  }
}
