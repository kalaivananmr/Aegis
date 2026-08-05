import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers.dart';
import '../../data/auth_repository.dart';

enum AuthStatus { unauthenticated, authenticated }

class AuthState {
  const AuthState({required this.status, this.session});

  final AuthStatus status;
  final AuthSession? session;

  bool get isAuthenticated => status == AuthStatus.authenticated;
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStorageProvider),
    ref.watch(cryptoServiceProvider),
    ref.watch(deviceKeyServiceProvider),
  );
});

final authControllerProvider = AsyncNotifierProvider<AuthController, AuthState>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<AuthState> {
  late final AuthRepository _repo;

  @override
  Future<AuthState> build() async {
    _repo = ref.watch(authRepositoryProvider);

    // A refresh-token failure anywhere in the app (any API call, not just
    // ones this controller initiated) should drop the user back to the
    // login screen - wiring this here means every feature gets that for
    // free just by going through apiClientProvider.
    ref.watch(apiClientProvider).onSessionExpired = () {
      state = const AsyncData(AuthState(status: AuthStatus.unauthenticated));
    };

    final session = await _repo.restoreSession();
    return AuthState(
      status: session != null ? AuthStatus.authenticated : AuthStatus.unauthenticated,
      session: session,
    );
  }

  Future<void> signup({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final session = await _repo.signup(email: email, password: password);
      return AuthState(status: AuthStatus.authenticated, session: session);
    });
  }

  Future<void> login({required String email, required String password}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final session = await _repo.login(email: email, password: password);
      return AuthState(status: AuthStatus.authenticated, session: session);
    });
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AsyncData(AuthState(status: AuthStatus.unauthenticated));
  }
}
