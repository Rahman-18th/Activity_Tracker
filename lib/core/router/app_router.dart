import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/features/activity/pages/activity_list_page.dart';
import '../../presentation/features/activity/pages/activity_timer_page.dart';
import '../../presentation/features/analytics/pages/analytics_page.dart';
import '../../presentation/features/auth/pages/auth_page.dart';
import '../../presentation/features/auth/providers/auth_notifier.dart';
import '../../presentation/features/settings/pages/settings_page.dart';

String? resolveAuthRedirect({
  required String location,
  required bool isResolved,
  required bool isAuthenticated,
  required bool isGuest,
}) {
  if (!isResolved) {
    return null;
  }
  final onAuthRoute = location == '/auth';
  if (isAuthenticated) {
    return onAuthRoute ? '/' : null;
  }
  if (isGuest) {
    return null;
  }
  return onAuthRoute ? null : '/auth';
}

class _AuthRefreshNotifier extends ChangeNotifier {
  void refresh() => notifyListeners();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRefreshNotifier();
  ref.listen<AppAuthState>(authStateProvider, (previous, next) {
    if (previous?.isResolved != next.isResolved ||
        previous?.isAuthenticated != next.isAuthenticated ||
        previous?.isGuest != next.isGuest) {
      refreshNotifier.refresh();
    }
  });

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      return resolveAuthRedirect(
        location: state.matchedLocation,
        isResolved: authState.isResolved,
        isAuthenticated: authState.isAuthenticated,
        isGuest: authState.isGuest,
      );
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const ActivityListPage(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthPage(),
      ),
      GoRoute(
        path: '/timer/:id',
        builder: (context, state) => ActivityTimerPage(
          activityId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
      GoRoute(
        path: '/analytics',
        builder: (context, state) => const AnalyticsPage(),
      ),
    ],
  );

  ref.onDispose(() {
    refreshNotifier.dispose();
    router.dispose();
  });

  return router;
});
