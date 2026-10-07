enum SpeedDisplaySkin {
  digital,
  classic,
  cockpit;

  String get label {
    switch (this) {
      case SpeedDisplaySkin.digital:
        return 'Digital';
      case SpeedDisplaySkin.classic:
        return 'Classic';
      case SpeedDisplaySkin.cockpit:
        return 'Cockpit';
    }
  }

  String get description {
    switch (this) {
      case SpeedDisplaySkin.digital:
        return 'Minimalist HUD numerals with high contrast';
      case SpeedDisplaySkin.classic:
        return 'Circular clock-like analog speedometer dial';
      case SpeedDisplaySkin.cockpit:
        return 'Clockwise tapered 90° arc from bottom-left to top-right';
    }
  }

  static SpeedDisplaySkin fromString(String? value) {
    switch (value?.toLowerCase()) {
      case 'classic':
        return SpeedDisplaySkin.classic;
      case 'cockpit':
        return SpeedDisplaySkin.cockpit;
      case 'digital':
      default:
        return SpeedDisplaySkin.digital;
    }
  }
}
