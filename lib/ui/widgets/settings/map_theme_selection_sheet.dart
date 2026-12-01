import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../models/map_theme_option.dart';
import '../../../providers/map_theme_provider.dart';
import '../../../providers/theme_provider.dart';

class MapThemeSelectionSheet extends ConsumerWidget {
  const MapThemeSelectionSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => const MapThemeSelectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final selected = ref.watch(mapThemeProvider);
    final notifier = ref.read(mapThemeProvider.notifier);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      decoration: BoxDecoration(
        color: theme.isDarkMode
            ? const Color(0xFF16181E)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.isDarkMode ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: theme.speedNormal.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                      ),
                      child: Icon(
                        Icons.map_rounded,
                        color: theme.speedNormal,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'MAP THEME',
                      style: theme
                          .getTelemetryTextStyle(
                            fontSize: 15,
                            color: theme.textColor,
                            fontWeight: FontWeight.bold,
                          )
                          .copyWith(letterSpacing: 0.8),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: theme.subtitleColor),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 3-Column Grid (Icon + Name)
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.05,
              children: MapThemeOption.values.map((option) {
                final isSelected = selected == option;
                return _buildThemeTile(
                  context: context,
                  option: option,
                  isSelected: isSelected,
                  theme: theme,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    notifier.setMapTheme(option);
                    Navigator.of(context).pop();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeTile({
    required BuildContext context,
    required MapThemeOption option,
    required bool isSelected,
    required HudTheme theme,
    required VoidCallback onTap,
  }) {
    final displayName =
        option == MapThemeOption.dark ? 'Dark' : option.label;

    return Material(
      color: isSelected
          ? theme.speedNormal.withValues(alpha: 0.14)
          : theme.cardBackgroundColor,
      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            border: isSelected
                ? Border.all(
                    color: theme.speedNormal.withValues(alpha: 0.75),
                    width: 1.3,
                  )
                : Border.fromBorderSide(theme.cardBorderSide),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isSelected
                      ? theme.speedNormal.withValues(alpha: 0.22)
                      : (theme.isDarkMode
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.05)),
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
                child: Icon(
                  option.icon,
                  size: 21,
                  color: isSelected ? theme.speedNormal : theme.subtitleColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? theme.textColor : theme.subtitleColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
