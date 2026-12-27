import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../presentation/features/activity/pages/activity_list_page.dart';
import '../../presentation/features/activity/pages/activity_timer_page.dart';
import '../../presentation/features/analytics/pages/analytics_page.dart';
import '../../presentation/features/auth/pages/auth_page.dart';
import '../../presentation/features/auth/providers/auth_notifier.dart';
import '../../presentation/features/settings/pages/settings_page.dart';
import '../../presentation/features/tracking/pages/tracking_detail_page.dart';
import '../../presentation/features/tracking/pages/tracking_page.dart';
import '../../presentation/features/tracking/pages/tracking_share_page.dart';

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

Page<void> _buildSmoothPage({
  required LocalKey key,
  required Widget child,
  Offset beginOffset = const Offset(0.06, 0),
  bool withScale = false,
  Duration duration = const Duration(milliseconds: 240),
}) {
  return CustomTransitionPage<void>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      Widget result = FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
      if (withScale) {
        result = ScaleTransition(
          scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
          child: result,
        );
      }
      return result;
    },
  );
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
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          beginOffset: Offset.zero,
          duration: const Duration(milliseconds: 220),
          child: const ActivityListPage(),
        ),
      ),
      GoRoute(
        path: '/auth',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          beginOffset: Offset.zero,
          duration: const Duration(milliseconds: 220),
          child: const AuthPage(),
        ),
      ),
      GoRoute(
        path: '/timer/:id',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          beginOffset: const Offset(0, 0.05),
          withScale: true,
          duration: const Duration(milliseconds: 260),
          child: ActivityTimerPage(
            activityId: state.pathParameters['id']!,
            initialMicroMode: state.uri.queryParameters['micro'] == '1',
            microStepTitle: state.uri.queryParameters['step'],
          ),
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          child: const SettingsPage(),
        ),
      ),
      GoRoute(
        path: '/analytics',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          child: const AnalyticsPage(),
        ),
      ),
      GoRoute(
        path: '/tracking',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          child: const TrackingPage(),
        ),
      ),
      GoRoute(
        path: '/tracking/:id',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          child: TrackingDetailPage(
            sessionId: state.pathParameters['id']!,
          ),
        ),
      ),
      GoRoute(
        path: '/tracking/:id/share',
        pageBuilder: (context, state) => _buildSmoothPage(
          key: state.pageKey,
          beginOffset: const Offset(0, 0.08),
          child: TrackingSharePage(
            sessionId: state.pathParameters['id']!,
          ),
        ),
      ),
    ],
  );

  ref.onDispose(() {
    refreshNotifier.dispose();
    router.dispose();
  });

  return router;
});
