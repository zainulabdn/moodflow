import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/models/mood_type.dart';
import '../features/checkin/checkin_launch.dart';
import '../features/checkin/checkin_screen.dart';
import '../features/debug/face_preview_screen.dart';
import '../features/history/day_detail_screen.dart';
import '../features/history/history_screen.dart';
import '../features/home/home_screen.dart';
import '../features/home/search_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/onboarding/intro_flow.dart';
import '../features/profile/profile_screen.dart';
import '../features/reflection/reflection_screen.dart';
import '../features/shell/app_shell.dart';
import 'tokens.dart';
import 'transitions.dart';

/// Route paths, so screens do not scatter string literals.
abstract final class Routes {
  static const home = '/';
  static const history = '/history';
  static const insights = '/insights';
  static const profile = '/profile';

  /// The splash followed by the welcome pages.
  static const welcome = '/welcome';
  static const checkin = '/checkin';
  static const search = '/search';
  static const faces = '/debug/faces';

  static String day(String dayKey) => '/day/$dayKey';

  /// [entryId] attaches the answers to an existing check-in.
  static String reflection(String promptId, {String? entryId}) =>
      entryId == null
      ? '/reflection/$promptId'
      : '/reflection/$promptId?entry=$entryId';
}

/// Development shortcut: `flutter run --dart-define=MOODFLOW_START=/debug/faces`
/// opens the app on that route instead of the splash. Debug builds only.
const _debugStart = String.fromEnvironment('MOODFLOW_START');
const _hasDebugStart = kDebugMode && _debugStart != '';

/// Where the app opens: the splash and welcome pages, at every launch.
/// Tests of other screens override this to start further in.
final initialLocationProvider = Provider<String>(
  (ref) => _hasDebugStart ? _debugStart : Routes.welcome,
);

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: ref.read(initialLocationProvider),
    routes: [
      GoRoute(
        path: Routes.welcome,
        pageBuilder: (context, state) =>
            fadeUpPage(key: state.pageKey, child: const IntroFlow()),
      ),
      StatefulShellRoute(
        // Arriving here from the welcome pages is a plain fade: they have
        // already flooded the screen with this page's colour, and the tabs
        // animate their own content in.
        pageBuilder: (context, state, shell) => fadePage(
          key: state.pageKey,
          child: AppShell(shell: shell),
        ),
        navigatorContainerBuilder: (context, shell, children) =>
            BranchStack(index: shell.currentIndex, children: children),
        branches: [
          _tab(Routes.home, const HomeScreen()),
          _tab(Routes.history, const HistoryScreen()),
          _tab(Routes.insights, const InsightsScreen()),
          _tab(Routes.profile, const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: Routes.checkin,
        pageBuilder: (context, state) {
          final launch = state.extra is CheckinLaunch
              ? state.extra! as CheckinLaunch
              : const CheckinLaunch();
          final child = CheckinScreen(launch: launch);
          if (launch.originRect case final origin?) {
            return containerTransformPage(
              key: state.pageKey,
              child: child,
              origin: origin,
              fromColor: context.palette.card,
              toColor: CheckinScreen.initialMood.color,
            );
          }
          if (launch.revealCenter case final center?) {
            return circularRevealPage(
              key: state.pageKey,
              child: child,
              center: center,
            );
          }
          return fadeUpPage(key: state.pageKey, child: child);
        },
      ),
      GoRoute(
        path: '/reflection/:promptId',
        pageBuilder: (context, state) => fadeUpPage(
          key: state.pageKey,
          child: ReflectionScreen(
            promptId: state.pathParameters['promptId']!,
            entryId: state.uri.queryParameters['entry'],
            mood: state.extra is MoodType ? state.extra! as MoodType : null,
          ),
        ),
      ),
      GoRoute(
        path: '/day/:day',
        pageBuilder: (context, state) => heroPage(
          key: state.pageKey,
          child: DayDetailScreen(dayKey: state.pathParameters['day']!),
        ),
      ),
      GoRoute(
        path: Routes.search,
        pageBuilder: (context, state) =>
            fadeUpPage(key: state.pageKey, child: const SearchScreen()),
      ),
      GoRoute(
        path: Routes.faces,
        pageBuilder: (context, state) =>
            fadeUpPage(key: state.pageKey, child: const FacePreviewScreen()),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

StatefulShellBranch _tab(String path, Widget screen) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        pageBuilder: (context, state) =>
            NoTransitionPage(key: state.pageKey, child: screen),
      ),
    ],
  );
}
