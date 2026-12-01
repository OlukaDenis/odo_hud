import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/hud_theme.dart';
import '../../models/oem_brand.dart';
import '../../providers/theme_provider.dart';
import '../../services/permission_service.dart';

class OemGuideModal extends ConsumerStatefulWidget {
  const OemGuideModal({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const OemGuideModal(),
    );
  }

  @override
  ConsumerState<OemGuideModal> createState() => _OemGuideModalState();
}

class _OemGuideModalState extends ConsumerState<OemGuideModal> {
  int _selectedBrandIndex = 0;

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final brand = OemBrand.supportedBrands[_selectedBrandIndex];
    final accent = theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;
    final sheetBg =
        theme.isDarkMode ? const Color(0xFF11141B) : const Color(0xFFFFFFFF);
    final dividerColor = theme.textColor.withValues(
      alpha: theme.isDarkMode ? 0.08 : 0.07,
    );

    return SafeArea(
      top: false,
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.78,
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(
            top: BorderSide(color: theme.cardBorderColor, width: 0.9),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 10),
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.textColor.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Background Tips',
                          style: theme.getTelemetryTextStyle(
                            fontSize: 19,
                            color: theme.textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Keep GPS tracking active during your trip',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: theme.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      color: theme.subtitleColor,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Brand Selector Pills
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: OemBrand.supportedBrands.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final isSelected = index == _selectedBrandIndex;
                  final b = OemBrand.supportedBrands[index];
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedBrandIndex = index);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? accent
                            : theme.cardBackgroundColor,
                        borderRadius:
                            BorderRadius.circular(HudTheme.cardRadius),
                        border: isSelected
                            ? null
                            : Border.fromBorderSide(theme.cardBorderSide),
                      ),
                      child: Center(
                        child: Text(
                          b.brandName.split(' ')[0],
                          style: TextStyle(
                            color: isSelected ? onAccent : theme.textColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),

            // Steps List
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  Text(
                    brand.brandName.toUpperCase(),
                    style: TextStyle(
                      color: theme.subtitleColor.withValues(alpha: 0.72),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.9,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.cardBackgroundColor,
                      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                      border: Border.fromBorderSide(theme.cardBorderSide),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < brand.steps.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 22,
                                  height: 22,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    brand.steps[i],
                                    style: TextStyle(
                                      color: theme.textColor,
                                      fontSize: 13.5,
                                      height: 1.45,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < brand.steps.length - 1)
                            Divider(
                              height: 1,
                              thickness: 0.7,
                              indent: 14,
                              endIndent: 14,
                              color: dividerColor,
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),

            // Bottom Action Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: onAccent,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                    ),
                  ),
                  icon: Icon(Icons.settings_outlined, size: 18, color: onAccent),
                  label: Text(
                    'Open App Settings',
                    style: TextStyle(
                      color: onAccent,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    PermissionService.instance.openAppSettingsPage();
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
