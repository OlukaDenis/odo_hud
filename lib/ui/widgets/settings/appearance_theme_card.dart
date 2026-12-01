import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../providers/floating_hud_provider.dart';
import '../../../providers/map_theme_provider.dart';
import '../../../providers/speed_font_size_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/native_hud_service.dart';
import '../speed_skin_selection_sheet.dart';
import 'color_customization_sheet.dart';
import 'font_selection_sheet.dart';
import 'map_theme_selection_sheet.dart';
import 'settings_section_primitives.dart';
import 'speed_font_size_sheet.dart';
import 'theme_selection_sheet.dart';

class AppearanceThemeCard extends ConsumerWidget {
  const AppearanceThemeCard({super.key});

  Future<void> _onToggleFloatingHud(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    final notifier = ref.read(floatingHudProvider.notifier);
    if (!enabled) {
      await notifier.setEnabled(false);
      await NativeHudService.instance.hideOverlay();
      return;
    }

    final hasPerm = await NativeHudService.instance.hasOverlayPermission();
    if (hasPerm) {
      await notifier.setEnabled(true);
      return;
    }

    await NativeHudService.instance.requestOverlayPermission();
    await notifier.setEnabled(true);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF1E1E1E),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          ),
          content: const Text(
            'Allow "Display over other apps" for OdoHUD to activate Floating HUD.',
            style: TextStyle(color: Colors.white, fontSize: 13),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final config = ref.watch(themeConfigProvider);
    final mapTheme = ref.watch(mapThemeProvider);
    final fontScale = ref.watch(speedFontScaleProvider);
    final scaleNotifier = ref.read(speedFontScaleProvider.notifier);
    final floatingHudEnabled = ref.watch(floatingHudProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'Display', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.speed_rounded,
              title: 'Speedometer Skin',
              valueText: theme.speedSkin.label,
              onTap: () => SpeedSkinSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: mapTheme.icon,
              title: 'Map Theme',
              valueText: mapTheme.label,
              onTap: () => MapThemeSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: theme.isDarkMode
                  ? Icons.dark_mode_outlined
                  : Icons.light_mode_outlined,
              title: 'Appearance',
              valueText: theme.isDarkMode ? 'Dark' : 'Light',
              onTap: () => ThemeSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.text_fields_rounded,
              title: 'Speed Font',
              valueText: config.speedFontFamily,
              onTap: () => FontSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.format_size_rounded,
              title: 'Font Size',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: fontScale > SpeedFontScaleConfig.minScale
                        ? () {
                            HapticFeedback.selectionClick();
                            scaleNotifier.decrease();
                          }
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.remove_circle_outline_rounded,
                        size: 18,
                        color: fontScale > SpeedFontScaleConfig.minScale
                            ? theme.textColor.withValues(alpha: 0.85)
                            : theme.subtitleColor.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      '${(fontScale * 100).round()}%',
                      style: TextStyle(
                        color: theme.subtitleColor,
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: fontScale < SpeedFontScaleConfig.maxScale
                        ? () {
                            HapticFeedback.selectionClick();
                            scaleNotifier.increase();
                          }
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.add_circle_outline_rounded,
                        size: 18,
                        color: fontScale < SpeedFontScaleConfig.maxScale
                            ? theme.textColor.withValues(alpha: 0.85)
                            : theme.subtitleColor.withValues(alpha: 0.3),
                      ),
                    ),
                  ),
                ],
              ),
              onTap: () => SpeedFontSizeSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.palette_outlined,
              title: 'Colors',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _colorDot(theme.speedNormal),
                  const SizedBox(width: 5),
                  _colorDot(theme.speedWarning),
                  const SizedBox(width: 5),
                  _colorDot(theme.speedCritical),
                ],
              ),
              onTap: () => ColorCustomizationSheet.show(context),
            ),
            SettingsToggleRow(
              theme: theme,
              icon: Icons.picture_in_picture_alt_rounded,
              title: 'Floating HUD',
              subtitle: 'Show speed over other apps during rides',
              value: floatingHudEnabled,
              onChanged: (val) => _onToggleFloatingHud(context, ref, val),
            ),
          ],
        ),
      ],
    );
  }

  Widget _colorDot(Color color) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white24, width: 0.8),
      ),
    );
  }
}
