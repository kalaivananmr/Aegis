import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers.dart';
import '../../../../core/db/app_database.dart';
import '../../data/finance_repository.dart';

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(
    db: ref.watch(appDatabaseProvider),
    apiClient: ref.watch(apiClientProvider),
    cryptoService: ref.watch(cryptoServiceProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final accountsStreamProvider = StreamProvider.autoDispose<List<LocalAccount>>((ref) {
  return ref.watch(financeRepositoryProvider).watchAccounts();
});

final transactionsStreamProvider = StreamProvider.autoDispose<List<LocalTransaction>>((ref) {
  return ref.watch(financeRepositoryProvider).watchTransactions();
});

/// Fire-and-forget-ish sync trigger with a simple loading/error surface.
/// Screens call `ref.read(financeSyncProvider.notifier).sync()` (e.g. on
/// pull-to-refresh or right after a local write) rather than every screen
/// managing its own network call.
final financeSyncProvider = AsyncNotifierProvider<FinanceSyncController, void>(
  FinanceSyncController.new,
);

class FinanceSyncController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> sync() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(financeRepositoryProvider).sync());
  }
}
