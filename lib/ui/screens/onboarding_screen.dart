import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../data/database/isar_service.dart';
import '../../providers/permissions_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/native_hud_service.dart';
import '../widgets/oem_guide_modal.dart';
import '../widgets/onboarding_progress_dots.dart';
import '../widgets/permission_card.dart';
import '../widgets/settings/settings_section_primitives.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  final VoidCallback onFinish;
  final int initialStep;

  const OnboardingScreen({
    super.key,
    required this.onFinish,
    this.initialStep = 0,
  });

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with WidgetsBindingObserver {
  static const int _totalSteps = 4;

  late final PageController _pageController;
  late int _currentStep;
  bool _isSubmitting = false;
  bool _overlayGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentStep = widget.initialStep.clamp(0, _totalSteps - 1);
    _pageController = PageController(initialPage: _currentStep);
    _refreshOverlayPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(permissionStatusProvider);
      _refreshOverlayPermission();
    }
  }

  Future<void> _refreshOverlayPermission() async {
    final granted = await NativeHudService.instance.hasOverlayPermission();
    if (mounted) {
      setState(() => _overlayGranted = granted);
    }
  }

  void _goToPage(int page) {
    HapticFeedback.selectionClick();
    _pageController.animateToPage(
      page.clamp(0, _totalSteps - 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  void _nextPage(bool locGranted) {
    if (_currentStep < _totalSteps - 1) {
      _goToPage(_currentStep + 1);
    } else if (locGranted) {
      _finishOnboarding();
    }
  }

  Future<void> _finishOnboarding() async {
    if (_isSubmitting) return;
    final locGranted = ref.read(permissionStatusProvider).maybeWhen(
          data: (d) => d.locationWhenInUse,
          orElse: () => false,
        );
    if (!locGranted) return;
    setState(() => _isSubmitting = true);
    try {
      await IsarService.instance.setOnboardingCompleted(true);
    } catch (e) {
      debugPrint('Error marking onboarding complete: $e');
    }
    if (mounted) {
      widget.onFinish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final permissionAsync = ref.watch(permissionStatusProvider);
    final theme = ref.watch(hudThemeProvider);
    final accent = theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;

    final locGranted = permissionAsync.maybeWhen(
      data: (d) => d.locationWhenInUse,
      orElse: () => false,
    );
    final notifGranted = permissionAsync.maybeWhen(
      data: (d) => d.notification,
      orElse: () => false,
    );
    final batteryIgnored = permissionAsync.maybeWhen(
      data: (d) => d.batteryOptimizationIgnored,
      orElse: () => false,
    );

    return Scaffold(
      backgroundColor: AppColors.amoledBlack,
      body: SafeArea(
        child: Column(
          children: [
            // Top bar: brand mark + Skip button on intro slides
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.asset(
                          'assets/app_icon.png',
                          width: 24,
                          height: 24,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Icon(
                            Icons.speed_rounded,
                            color: accent,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'OdoHUD',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                  if (_currentStep < _totalSteps - 1)
                    TextButton(
                      onPressed: () => _goToPage(_totalSteps - 1),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white60,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 36),
                ],
              ),
            ),

            // Slides
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (page) => setState(() => _currentStep = page),
                children: [
                  _buildFeatureSlide(
                    assetPath: 'assets/onboarding/onboarding_speed.jpg',
                    fallbackIcon: Icons.speed_rounded,
                    eyebrow: 'PRECISION COCKPIT',
                    title: 'Live Speed & HUD Skins',
                    description:
                        'Switch seamlessly between Digital, Classic, Cockpit, and Map skins with Car & Motorbike modes.',
                    accent: accent,
                  ),
                  _buildFeatureSlide(
                    assetPath: 'assets/onboarding/onboarding_tracking.jpg',
                    fallbackIcon: Icons.route_rounded,
                    eyebrow: 'RESILIENT TELEMETRY',
                    title: 'Background Trip Tracking',
                    description:
                        'Record GPS routes, start and stop addresses, and moving time smoothly with a quiet live notification.',
                    accent: accent,
                  ),
                  _buildFeatureSlide(
                    assetPath: 'assets/onboarding/onboarding_analytics.jpg',
                    fallbackIcon: Icons.insights_rounded,
                    eyebrow: '100% ON-DEVICE',
                    title: 'Floating HUD & Insights',
                    description:
                        'Keep a draggable speed pill over navigation apps, view trip charts, and back up your trips via CSV.',
                    accent: accent,
                  ),
                  _buildUnifiedPermissionsSlide(
                    theme: theme,
                    accent: accent,
                    locGranted: locGranted,
                    notifGranted: notifGranted,
                    batteryIgnored: batteryIgnored,
                  ),
                ],
              ),
            ),

            // Progress dots + Bottom action controls
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OnboardingProgressDots(
                    count: _totalSteps,
                    currentIndex: _currentStep,
                    activeColor: accent,
                  ),
                  if (_currentStep == _totalSteps - 1 && !locGranted) ...[
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: AppColors.warningAmber.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Allow GPS Location above to get started',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.62),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ] else
                    const SizedBox(height: 20),
                  Row(
                    children: [
                      if (_currentStep > 0) ...[
                        SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 20),
                              shape: RoundedRectangleBorder(
                                borderRadius:
                                    BorderRadius.circular(HudTheme.cardRadius),
                              ),
                            ),
                            onPressed: () => _goToPage(_currentStep - 1),
                            child: const Text(
                              'Back',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: Builder(
                            builder: (_) {
                              final isFinalSlide =
                                  _currentStep == _totalSteps - 1;
                              final isDisabled =
                                  _isSubmitting || (isFinalSlide && !locGranted);
                              return ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: onAccent,
                                  disabledBackgroundColor:
                                      Colors.white.withValues(alpha: 0.08),
                                  disabledForegroundColor:
                                      Colors.white.withValues(alpha: 0.34),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      HudTheme.cardRadius,
                                    ),
                                  ),
                                ),
                                onPressed: isDisabled
                                    ? null
                                    : () => _nextPage(locGranted),
                                child: _isSubmitting
                                    ? SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          color: onAccent,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(
                                        isFinalSlide ? 'Get Started' : 'Next',
                                        style: TextStyle(
                                          color: isDisabled
                                              ? Colors.white
                                                  .withValues(alpha: 0.34)
                                              : onAccent,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureSlide({
    required String assetPath,
    required IconData fallbackIcon,
    required String eyebrow,
    required String title,
    required String description,
    required Color accent,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            flex: 5,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280, maxWidth: 280),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.asset(
                  assetPath,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.25),
                        width: 1,
                      ),
                    ),
                    child: Icon(fallbackIcon, color: accent, size: 72),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            eyebrow,
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.68),
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnifiedPermissionsSlide({
    required HudTheme theme,
    required Color accent,
    required bool locGranted,
    required bool notifGranted,
    required bool batteryIgnored,
  }) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PERMISSIONS SETUP',
            style: TextStyle(
              color: accent,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ready for the road',
            style: TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Grant access below so OdoHUD can track your trips accurately in the background.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 18),
          PermissionCard(
            theme: theme,
            icon: Icons.gps_fixed_rounded,
            title: PermissionCopy.locationTitle,
            description: PermissionCopy.locationDescription,
            priority: PermissionPriority.required,
            isGranted: locGranted,
            grantedLabel: 'Granted',
            actionLabel: 'Allow',
            onTap: () async {
              await ref
                  .read(permissionStatusProvider.notifier)
                  .requestLocation();
            },
          ),
          const SizedBox(height: 10),
          PermissionCard(
            theme: theme,
            icon: Icons.notifications_none_rounded,
            title: PermissionCopy.notificationsTitle,
            description: PermissionCopy.notificationsDescription,
            priority: PermissionPriority.recommended,
            isGranted: notifGranted,
            grantedLabel: 'Allowed',
            actionLabel: 'Enable',
            onTap: () async {
              await ref
                  .read(permissionStatusProvider.notifier)
                  .requestNotification();
            },
          ),
          const SizedBox(height: 10),
          PermissionCard(
            theme: theme,
            icon: Icons.battery_saver_rounded,
            title: PermissionCopy.batteryTitle,
            description: PermissionCopy.batteryDescription,
            priority: PermissionPriority.recommended,
            isGranted: batteryIgnored,
            grantedLabel: 'Allowed',
            actionLabel: 'Allow',
            onTap: () async {
              await ref
                  .read(permissionStatusProvider.notifier)
                  .requestBatteryOptimization();
            },
          ),
          const SizedBox(height: 10),
          PermissionCard(
            theme: theme,
            icon: Icons.picture_in_picture_alt_rounded,
            title: PermissionCopy.overlayTitle,
            description: PermissionCopy.overlayDescription,
            priority: PermissionPriority.optional,
            isGranted: _overlayGranted,
            grantedLabel: 'Allowed',
            actionLabel: 'Enable',
            onTap: () async {
              await NativeHudService.instance.requestOverlayPermission();
              await _refreshOverlayPermission();
            },
          ),
          const SizedBox(height: 14),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.phonelink_setup_rounded,
                title: 'OEM Autostart Guide',
                subtitle: 'Quick tips for Samsung, Xiaomi & OnePlus',
                onTap: () => OemGuideModal.show(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
