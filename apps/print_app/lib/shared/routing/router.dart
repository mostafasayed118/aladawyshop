import 'package:go_router/go_router.dart';

import '../../features/home/presentation/pages/home_page.dart';

/// Factory function, not a global: each PrintApp owns its own GoRouter so
/// navigation state never leaks between instances (widget tests included).
/// Scaffold commit: the single home route only — the 4-tab shell joins in
/// the shell+domain commit.
GoRouter buildPrintRouter() => GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(path: '/home', builder: (_, _) => const PrintHomePage()),
  ],
);
