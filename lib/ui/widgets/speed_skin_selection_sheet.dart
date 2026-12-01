import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/hud_theme.dart';
import '../../models/speed_display_skin.dart';
import '../../providers/theme_provider.dart';

class SpeedSkinSelectionSheet extends ConsumerWidget {
  const SpeedSkinSelectionSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const SpeedSkinSelectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveTheme = ref.watch(hudThemeProvider);
    final notifier = ref.read(themeConfigProvider.notifier);
    final currentSkin = liveTheme.speedSkin;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      decoration: BoxDecoration(
        color: liveTheme.isDarkMode
            ? const Color(0xFF16181E)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: liveTheme.isDarkMode
              ? const Color(0xFF353945)
              : const Color(0xFFE5E5EA),
          width: 1.2,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Grab Handle Bar
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: liveTheme.isDarkMode ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 2. Title & Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: liveTheme.speedNormal.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.speed_rounded,
                        color: liveTheme.speedNormal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'SPEEDOMETER SKIN',
                      style: liveTheme
                          .getTelemetryTextStyle(
                            fontSize: 16,
                            color: liveTheme.textColor,
                            fontWeight: FontWeight.bold,
                          )
                          .copyWith(letterSpacing: 0.8),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: liveTheme.subtitleColor,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // 3. Responsive 2×2 Skin Grid (Digital, Classic, Cockpit, Map)
            Row(
              children: [
                Expanded(
                  child: _buildSkinChip(
                    skin: SpeedDisplaySkin.digital,
                    title: 'Digital',
                    icon: Icons.numbers_rounded,
                    isSelected: currentSkin == SpeedDisplaySkin.digital,
                    theme: liveTheme,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.setSpeedSkin('digital');
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSkinChip(
                    skin: SpeedDisplaySkin.classic,
                    title: 'Classic',
                    icon: Icons.timelapse_rounded,
                    isSelected: currentSkin == SpeedDisplaySkin.classic,
                    theme: liveTheme,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.setSpeedSkin('classic');
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildSkinChip(
                    skin: SpeedDisplaySkin.cockpit,
                    title: 'Cockpit',
                    icon: Icons.navigation_rounded,
                    isSelected: currentSkin == SpeedDisplaySkin.cockpit,
                    theme: liveTheme,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.setSpeedSkin('cockpit');
                      Navigator.of(context).pop();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildSkinChip(
                    skin: SpeedDisplaySkin.map,
                    title: 'Map',
                    icon: Icons.map_rounded,
                    isSelected: currentSkin == SpeedDisplaySkin.map,
                    theme: liveTheme,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      notifier.setSpeedSkin('map');
                      Navigator.of(context).pop();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkinChip({
    required SpeedDisplaySkin skin,
    required String title,
    required IconData icon,
    required bool isSelected,
    required HudTheme theme,
    required VoidCallback onTap,
  }) {
    final activeBg = theme.speedNormal.withValues(alpha: 0.14);
    final inactiveBg = theme.isDarkMode
        ? const Color(0xFF1E2129)
        : const Color(0xFFF6F7F9);
    final borderColor = isSelected
        ? theme.speedNormal
        : (theme.isDarkMode
              ? const Color(0xFF323642)
              : const Color(0xFFE5E5EA));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : inactiveBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: isSelected ? 2.0 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: theme.speedNormal.withValues(alpha: 0.20),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon Badge
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.speedNormal.withValues(alpha: 0.22)
                      : (theme.isDarkMode ? Colors.black38 : Colors.black12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    icon,
                    color: isSelected ? theme.speedNormal : theme.subtitleColor,
                    size: 26,
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // Skin Name
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? theme.textColor : theme.subtitleColor,
                ),
              ),

              const SizedBox(height: 6),

              // Selected pill indicator
              Container(
                width: 14,
                height: 4,
                decoration: BoxDecoration(
                  color: isSelected ? theme.speedNormal : Colors.transparent,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
