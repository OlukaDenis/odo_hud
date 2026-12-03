import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/hud_theme.dart';
import '../../providers/dashboard_tour_provider.dart';
import '../../providers/navigation_tab_provider.dart';
import '../../providers/theme_provider.dart';
import '../widgets/dashboard_tour_overlay.dart';
import 'dashboard_screen.dart';
import 'settings_screen.dart';
import 'trip_history_screen.dart';

/// Root 3-tab navigation shell (`HUD` | `Trips` | `Settings`) with a sleek
/// hairline-bordered bottom bar. Automatically hides in Landscape (and is
/// never shown on the separate `/fullscreen-dashboard` route).
///
/// Hosts the full-screen [DashboardTourOverlay] above both the tab body and
/// the bottom navigation bar so spotlight cutouts and blur span the entire app.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  // Dashboard spotlight keys
  final GlobalKey _speedTourKey = GlobalKey();
  final GlobalKey _rideModeTourKey = GlobalKey();
  final GlobalKey _actionBarTourKey = GlobalKey();
  final GlobalKey _telemetryGridTourKey = GlobalKey();
  final GlobalKey _topBarTourKey = GlobalKey();
  final GlobalKey _historyFallbackTourKey = GlobalKey();
  final GlobalKey _settingsFallbackTourKey = GlobalKey();

  // Bottom navigation tab spotlight keys
  final GlobalKey _hudTabTourKey = GlobalKey();
  final GlobalKey _tripsTabTourKey = GlobalKey();
  final GlobalKey _settingsTabTourKey = GlobalKey();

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

  List<TourSpotlightStep> _buildTourSteps(bool isLandscape) {
    return [
      TourSpotlightStep(
        targetKey: _speedTourKey,
        title: 'Speedometer & Skins',
        description:
            'Tap anywhere on the speedometer to switch between Digital, Classic, Cockpit, and live Map skins.',
        icon: Icons.speed_rounded,
        borderRadius: 16,
      ),
      TourSpotlightStep(
        targetKey: _rideModeTourKey,
        title: 'Car & Motorbike Modes',
        description:
            'Switch vehicle profiles with independent speed alerts and gauge scales. Locks automatically once a trip starts.',
        icon: Icons.two_wheeler_rounded,
        borderRadius: 999,
      ),
      TourSpotlightStep(
        targetKey: _actionBarTourKey,
        title: 'Start & Control Trips',
        description:
            'Tap Start to begin GPS tracking, Pause during stops, or tap Stop to finish and save your trip.',
        icon: Icons.play_arrow_rounded,
        borderRadius: 14,
      ),
      TourSpotlightStep(
        targetKey: _telemetryGridTourKey,
        title: 'Live Telemetry Grid',
        description:
            'Track real-time Trip Distance, Moving Time, and Max Speed at a glance while riding.',
        icon: Icons.grid_view_rounded,
        borderRadius: 14,
      ),
      TourSpotlightStep(
        targetKey: _topBarTourKey,
        title: 'Quick Controls Toolbar',
        description:
            'Check GPS lock, open Compass, flip windshield HUD mirror, rotate orientation, enter fullscreen, or pick skins.',
        icon: Icons.tune_rounded,
        borderRadius: 12,
      ),
      TourSpotlightStep(
        targetKey: isLandscape ? _speedTourKey : _hudTabTourKey,
        title: 'HUD Tab',
        description:
            'Your live speedometer and cockpit. Tap HUD in the bottom bar anytime to jump back to active telemetry.',
        icon: Icons.speed_rounded,
        borderRadius: 14,
      ),
      TourSpotlightStep(
        targetKey: isLandscape ? _historyFallbackTourKey : _tripsTabTourKey,
        title: 'Trips & Backup Tab',
        description:
            'View trip summaries, charts, route maps, filter by date or vehicle, and export or import CSV backups.',
        icon: Icons.route_rounded,
        borderRadius: 14,
      ),
      TourSpotlightStep(
        targetKey: isLandscape ? _settingsFallbackTourKey : _settingsTabTourKey,
        title: 'Settings Tab',
        description:
            'Customize themes, units, speed alerts, GPS calibration, floating HUD overlay, and app permissions.',
        icon: Icons.settings_rounded,
        borderRadius: 14,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final activeTab = ref.watch(mainTabProvider);
    final theme = ref.watch(hudThemeProvider);
    final tourState = ref.watch(dashboardTourProvider);

    return OrientationBuilder(
      builder: (context, orientation) {
        final isLandscape = orientation == Orientation.landscape;
        final showBottomBar = !isLandscape;

        return Stack(
          children: [
            Scaffold(
              backgroundColor: theme.backgroundColor,
              body: IndexedStack(
                index: activeTab,
                children: [
                  DashboardScreen(
                    embeddedInShell: true,
                    speedTourKey: _speedTourKey,
                    rideModeTourKey: _rideModeTourKey,
                    actionBarTourKey: _actionBarTourKey,
                    telemetryGridTourKey: _telemetryGridTourKey,
                    topBarTourKey: _topBarTourKey,
                    historyButtonTourKey: _historyFallbackTourKey,
                    settingsButtonTourKey: _settingsFallbackTourKey,
                  ),
                  const TripHistoryScreen(embeddedInShell: true),
                  const SettingsScreen(embeddedInShell: true),
                ],
              ),
              bottomNavigationBar: showBottomBar
                  ? IgnorePointer(
                      ignoring: tourState.isActive,
                      child: _buildBottomBar(theme, activeTab),
                    )
                  : null,
            ),
            if (tourState.isActive)
              Positioned.fill(
                child: DashboardTourOverlay(
                  steps: _buildTourSteps(isLandscape),
                  currentStep: tourState.currentStep,
                  theme: theme,
                  onNext: () =>
                      ref.read(dashboardTourProvider.notifier).nextStep(),
                  onPrevious: () =>
                      ref.read(dashboardTourProvider.notifier).previousStep(),
                  onSkip: () =>
                      ref.read(dashboardTourProvider.notifier).skipTour(),
                ),
              ),
          ],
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
                child: KeyedSubtree(
                  key: _hudTabTourKey,
                  child: _buildNavItem(
                    theme: theme,
                    icon: Icons.speed_rounded,
                    label: 'HUD',
                    isSelected: activeTab == 0,
                    onTap: () => _selectTab(0),
                  ),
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
                child: KeyedSubtree(
                  key: _settingsTabTourKey,
                  child: _buildNavItem(
                    theme: theme,
                    icon: Icons.settings_rounded,
                    label: 'Settings',
                    isSelected: activeTab == 2,
                    onTap: () => _selectTab(2),
                  ),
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
