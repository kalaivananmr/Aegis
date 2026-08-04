import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/signup_screen.dart';
import '../features/auth/presentation/screens/welcome_screen.dart';
import '../features/bills/presentation/screens/bills_screen.dart';
import '../features/dashboard/presentation/screens/dashboard_screen.dart';
import '../features/finance/presentation/screens/finance_screen.dart';
import '../features/settings/presentation/screens/settings_screen.dart';
import '../features/vault/presentation/screens/vault_screen.dart';
import 'app_shell.dart';
import 'splash_screen.dart';

const _authRoutes = {'/welcome', '/signup', '/login'};

/// Bridges Riverpod's authControllerProvider to go_router's Listenable-based
/// refresh mechanism, so a login/logout/session-expiry anywhere in the app
/// triggers GoRouter to re-run `redirect` without needing every screen to
/// manually navigate on auth changes.
class _AuthRefreshListenable extends ChangeNotifier {
  _AuthRefreshListenable(Ref ref) {
    ref.listen(authControllerProvider, (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final authListenable = _AuthRefreshListenable(ref);
  ref.onDispose(authListenable.dispose);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: authListenable,
    redirect: (context, state) {
      final authState = ref.read(authControllerProvider);
      final loc = state.matchedLocation;

      if (authState.isLoading) {
        return loc == '/splash' ? null : '/splash';
      }
      final isAuthenticated = authState.valueOrNull?.isAuthenticated ?? false;
      if (!isAuthenticated) {
        return _authRoutes.contains(loc) ? null : '/welcome';
      }
      return (_authRoutes.contains(loc) || loc == '/splash') ? '/dashboard' : null;
    },
    routes: [
      GoRoute(path: '/splash', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/welcome', builder: (context, state) => const WelcomeScreen()),
      GoRoute(path: '/signup', builder: (context, state) => const SignupScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: '/dashboard', builder: (context, state) => const DashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/finance', builder: (context, state) => const FinanceScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/vault', builder: (context, state) => const VaultScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/bills', builder: (context, state) => const BillsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/settings', builder: (context, state) => const SettingsScreen())],
          ),
        ],
      ),
    ],
  );
});
