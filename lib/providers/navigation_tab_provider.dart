import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Active tab index in [MainShellScreen]:
/// 0 = HUD (Speedometer / Map Skin), 1 = Trips (Summary), 2 = Settings.
final mainTabProvider = StateProvider<int>((ref) => 0);
