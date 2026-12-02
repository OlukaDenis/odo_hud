import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/hud_theme.dart';
import '../../providers/dashboard_tour_provider.dart';
import '../../providers/navigation_tab_provider.dart';
import '../../providers/theme_provider.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'trip_history_screen.dart';

/// Root 3-tab navigation shell (`HUD` | `Trips` | `Settings`) with a sleek
/// hairline-bordered bottom bar. Automatically hides in Landscape (and is
/// never shown on the separate `/fullscreen-dashboard` route).
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  final GlobalKey _tripsTabTourKey = GlobalKey();

  void _selectTab(int index) {
    final current = ref.read(mainTabProvider);
    if (current == index) return;
    HapticFeedback.selectionClick();
    ref.read(mainTabProvider.notifier).state = index;
    if (index == 0) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = ref.watch(mainTabProvider);
    final theme = ref.watch(hudThemeProvider);
    final tourActive = ref.watch(dashboardTourProvider).isActive;

    return OrientationBuilder(
      builder: (context, orientation) {
        final isLandscape = orientation == Orientation.landscape;
        final showBottomBar = !isLandscape;

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          body: IndexedStack(
            index: activeTab,
            children: [
              DashboardScreen(
                embeddedInShell: true,
                tripsNavTourKey: _tripsTabTourKey,
              ),
              const TripHistoryScreen(embeddedInShell: true),
              const SettingsScreen(embeddedInShell: true),
            ],
          ),
          bottomNavigationBar: showBottomBar
              ? IgnorePointer(
                  ignoring: tourActive,
                  child: _buildBottomBar(theme, activeTab),
                )
              : null,
        );
      },
    );
  }

  Widget _buildBottomBar(HudTheme theme, int activeTab) {
    final borderColor = theme.textColor.withValues(
      alpha: theme.isDarkMode ? 0.08 : 0.07,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundColor,
        border: Border(top: BorderSide(color: borderColor, width: 0.7)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              Expanded(
                child: _buildNavItem(
                  theme: theme,
                  icon: Icons.speed_rounded,
                  label: 'HUD',
                  isSelected: activeTab == 0,
                  onTap: () => _selectTab(0),
                ),
              ),
              Expanded(
                child: KeyedSubtree(
                  key: _tripsTabTourKey,
                  child: _buildNavItem(
                    theme: theme,
                    icon: Icons.route_rounded,
                    label: 'Trips',
                    isSelected: activeTab == 1,
                    onTap: () => _selectTab(1),
                  ),
                ),
              ),
              Expanded(
                child: _buildNavItem(
                  theme: theme,
                  icon: Icons.settings_rounded,
                  label: 'Settings',
                  isSelected: activeTab == 2,
                  onTap: () => _selectTab(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required HudTheme theme,
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final color = isSelected
        ? theme.speedNormal
        : theme.subtitleColor.withValues(alpha: 0.65);

    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
            decoration: BoxDecoration(
              color: isSelected
                  ? theme.speedNormal.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
