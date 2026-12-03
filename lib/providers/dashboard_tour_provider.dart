import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DashboardTourState {
  final bool isActive;
  final int currentStep;
  final bool hasLoaded;

  const DashboardTourState({
    this.isActive = false,
    this.currentStep = 0,
    this.hasLoaded = false,
  });

  DashboardTourState copyWith({
    bool? isActive,
    int? currentStep,
    bool? hasLoaded,
  }) {
    return DashboardTourState(
      isActive: isActive ?? this.isActive,
      currentStep: currentStep ?? this.currentStep,
      hasLoaded: hasLoaded ?? this.hasLoaded,
    );
  }
}

class DashboardTourNotifier extends StateNotifier<DashboardTourState> {
  static const _prefKey = 'dashboard_tour_completed';
  static const int totalSteps = 8;

  DashboardTourNotifier() : super(const DashboardTourState());

  Future<void> startTourIfPending() async {
    if (state.isActive) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final completed = prefs.getBool(_prefKey) ?? false;
      if (!mounted) return;
      if (!completed) {
        state = state.copyWith(
          isActive: true,
          currentStep: 0,
          hasLoaded: true,
        );
      } else {
        state = state.copyWith(isActive: false, hasLoaded: true);
      }
    } catch (_) {
      if (mounted) {
        state = state.copyWith(hasLoaded: true);
      }
    }
  }

  void replayTour() {
    state = state.copyWith(
      isActive: true,
      currentStep: 0,
      hasLoaded: true,
    );
  }

  Future<void> nextStep() async {
    if (state.currentStep + 1 < totalSteps) {
      state = state.copyWith(currentStep: state.currentStep + 1);
    } else {
      await completeTour();
    }
  }

  void previousStep() {
    if (state.currentStep > 0) {
      state = state.copyWith(currentStep: state.currentStep - 1);
    }
  }

  Future<void> skipTour() async {
    await completeTour();
  }

  Future<void> completeTour() async {
    state = state.copyWith(isActive: false, currentStep: 0, hasLoaded: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (_) {}
  }
}

final dashboardTourProvider =
    StateNotifierProvider<DashboardTourNotifier, DashboardTourState>((ref) {
  return DashboardTourNotifier();
});
