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
        border: Border.all(
          color: theme.smoothCardBorderColor,
          width: 0.8,
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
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
                          borderRadius: BorderRadius.circular(8),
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
              const SizedBox(height: 12),
              ...MapThemeOption.values.map((option) {
                final isSelected = selected == option;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: isSelected
                        ? theme.speedNormal.withValues(alpha: 0.12)
                        : theme.cardBackgroundColor,
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        notifier.setMapTheme(option);
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(HudTheme.cardRadius),
                          border: Border.all(
                            color: isSelected
                                ? theme.speedNormal.withValues(alpha: 0.65)
                                : theme.smoothCardBorderColor,
                            width: isSelected ? 1.2 : 0.8,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? theme.speedNormal.withValues(alpha: 0.20)
                                    : (theme.isDarkMode
                                        ? Colors.white.withValues(alpha: 0.06)
                                        : Colors.black.withValues(alpha: 0.05)),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                option.icon,
                                size: 19,
                                color: isSelected
                                    ? theme.speedNormal
                                    : theme.subtitleColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    option.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: theme.textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    option.description,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: theme.subtitleColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              Icon(
                                Icons.check_circle_rounded,
                                size: 20,
                                color: theme.speedNormal,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
