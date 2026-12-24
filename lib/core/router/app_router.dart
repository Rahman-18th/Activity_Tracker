import 'package:go_router/go_router.dart';
import '../../presentation/features/activity/pages/activity_list_page.dart';
import '../../presentation/features/activity/pages/activity_timer_page.dart';
import '../../presentation/features/settings/pages/settings_page.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const ActivityListPage(),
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
    ],
  );
}
