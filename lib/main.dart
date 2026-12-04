import 'package:flutter/foundation.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'api/session.dart';
import 'screens/account_screen.dart';
import 'screens/auth_screens.dart';
import 'screens/dashboard_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/metric_screen.dart';
import 'widgets/app_shell.dart';

void main() {
  usePathUrlStrategy(); // /reset?token=… links from the server need real paths, not #/
  final session = Session(ApiClient())..restore();
  runApp(HealthTrackerApp(session: session));
}

/// Gives every screen access to the session (and through it, the API client).
class SessionScope extends InheritedNotifier<Session> {
  const SessionScope({super.key, required Session session, required super.child}) : super(notifier: session);

  static Session of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<SessionScope>()!.notifier!;
}

const _publicPaths = {'/login', '/signup', '/forgot', '/reset'};

GoRouter buildRouter(Session session) => GoRouter(
      refreshListenable: session,
      initialLocation: '/',
      redirect: (context, state) {
        final path = state.uri.path;
        switch (session.status) {
          case SessionStatus.loading:
            return path == '/loading' ? null : '/loading?from=${Uri.encodeComponent(state.uri.toString())}';
          case SessionStatus.signedOut:
            if (_publicPaths.contains(path)) return null;
            return '/login';
          case SessionStatus.signedIn:
            if (path == '/loading') {
              final from = state.uri.queryParameters['from'];
              return from != null && !_publicPaths.contains(Uri.parse(from).path) && from != '/loading' ? from : '/';
            }
            if (path == '/login' || path == '/signup' || path == '/forgot') return '/';
            return null;
        }
      },
      routes: [
        GoRoute(path: '/loading', builder: (_, _) => const Scaffold(body: Center(child: CircularProgressIndicator()))),
        GoRoute(path: '/login', builder: (_, _) => const LoginScreen()),
        GoRoute(path: '/signup', builder: (_, _) => const SignupScreen()),
        GoRoute(path: '/forgot', builder: (_, _) => const ForgotScreen()),
        GoRoute(path: '/reset', builder: (_, s) => ResetScreen(token: s.uri.queryParameters['token'] ?? '')),
        ShellRoute(
          builder: (context, state, child) => AppShell(location: state.uri.path, child: child),
          routes: [
            GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
            GoRoute(path: '/metric/:type', builder: (_, s) => MetricScreen(type: s.pathParameters['type']!)),
            GoRoute(path: '/devices', builder: (_, _) => const DevicesScreen()),
            GoRoute(path: '/account', builder: (_, _) => const AccountScreen()),
          ],
        ),
      ],
    );

const seed = Color(0xFF6E56CF);

ThemeData buildTheme(Brightness b) {
  final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: b);
  return ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Roboto', // bundled (assets/fonts), so web never downloads fonts
    fontFamilyFallback: const ['Roboto'],
    scaffoldBackgroundColor: b == Brightness.light ? const Color(0xFFF7F6FB) : scheme.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      color: b == Brightness.light ? Colors.white : scheme.surfaceContainer,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    appBarTheme: const AppBarTheme(centerTitle: false, scrolledUnderElevation: 0),
  );
}

class HealthTrackerApp extends StatefulWidget {
  const HealthTrackerApp({super.key, required this.session});
  final Session session;

  @override
  State<HealthTrackerApp> createState() => _HealthTrackerAppState();
}

class _HealthTrackerAppState extends State<HealthTrackerApp> {
  late final GoRouter _router = buildRouter(widget.session);

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: widget.session,
      child: MaterialApp.router(
        title: 'Health Tracker',
        debugShowCheckedModeBanner: kDebugMode && !kIsWeb,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        routerConfig: _router,
      ),
    );
  }
}
