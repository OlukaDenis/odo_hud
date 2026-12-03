import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/database/isar_service.dart';
import '../services/permission_service.dart';
import '../data/models/trip_record.dart';
import '../ui/screens/all_trips_screen.dart';
import '../ui/screens/fullscreen_dashboard_screen.dart';
import '../ui/screens/fullscreen_route_map_screen.dart';
import '../ui/screens/main_shell_screen.dart';
import '../ui/screens/onboarding_screen.dart';
import '../ui/screens/permissions_screen.dart';
import '../ui/screens/settings/about_settings_screen.dart';
import '../ui/screens/settings/display_settings_screen.dart';
import '../ui/screens/settings/linked_devices_screen.dart';
import '../ui/screens/settings/privacy_policy_screen.dart';
import '../ui/screens/settings/qr_pairing_scanner_screen.dart';
import '../ui/screens/settings/terms_and_conditions_screen.dart';
import '../ui/screens/settings/units_settings_screen.dart';
import '../ui/screens/settings_screen.dart';
import '../ui/screens/splash_screen.dart';
import '../ui/screens/trip_detail_screen.dart';
import '../ui/screens/trip_history_screen.dart';
import '../ui/screens/trip_share_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    debugLogDiagnostics: false,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) {
          final stepParam = state.uri.queryParameters['step'];
          final initialStep = int.tryParse(stepParam ?? '0') ?? 0;
          return OnboardingScreen(
            initialStep: initialStep,
            onFinish: () {
              context.go('/dashboard');
            },
          );
        },
      ),
      GoRoute(
        path: '/dashboard',
        builder: (context, state) => const MainShellScreen(),
      ),
      GoRoute(
        path: '/fullscreen-dashboard',
        builder: (context, state) => const FullscreenDashboardScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'units',
            builder: (context, state) => const UnitsSettingsScreen(),
          ),
          GoRoute(
            path: 'display',
            builder: (context, state) => const DisplaySettingsScreen(),
          ),
          GoRoute(
            path: 'about',
            builder: (context, state) => const AboutSettingsScreen(),
          ),
          GoRoute(
            path: 'privacy-policy',
            builder: (context, state) => const PrivacyPolicyScreen(),
          ),
          GoRoute(
            path: 'terms-and-conditions',
            builder: (context, state) => const TermsAndConditionsScreen(),
          ),
          GoRoute(
            path: 'linked-devices',
            builder: (context, state) => const LinkedDevicesScreen(),
            routes: [
              GoRoute(
                path: 'scan',
                builder: (context, state) => const QrPairingScannerScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsScreen(),
      ),
      GoRoute(
        path: '/history',
        builder: (context, state) => const TripHistoryScreen(),
        routes: [
          GoRoute(
            path: 'all',
            builder: (context, state) => const AllTripsScreen(),
          ),
          GoRoute(
            path: 'detail',
            builder: (context, state) {
              final trip = state.extra as TripRecord;
              return TripDetailScreen(trip: trip);
            },
          ),
          GoRoute(
            path: 'route-map',
            builder: (context, state) {
              final trip = state.extra as TripRecord;
              return FullscreenRouteMapScreen(trip: trip);
            },
          ),
          GoRoute(
            path: 'share',
            builder: (context, state) {
              final trip = state.extra as TripRecord;
              return TripShareScreen(trip: trip);
            },
          ),
        ],
      ),
    ],
    redirect: (context, state) async {
      final currentLoc = state.matchedLocation;

      // Allow the splash screen to display for its 2-second duration
      if (currentLoc == '/') {
        return null;
      }

      final isCompleted = await IsarService.instance.isOnboardingCompleted();
      final report = await PermissionService.instance.checkCurrentStatus();

      // 1. If onboarding has NOT been completed or essential Location is missing
      if (!isCompleted || !report.hasEssentialPermissions) {
        if (currentLoc != '/onboarding') {
          final step = isCompleted ? '3' : '0';
          return '/onboarding?step=$step';
        }
        return null;
      }

      // 2. If onboarding is completed and essential permissions exist, redirect onboarding to dashboard
      if (currentLoc == '/onboarding') {
        return '/dashboard';
      }

      return null;
    },
  );
});
