import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/providers.dart';
import '../../data/vault_repository.dart';

final vaultRepositoryProvider = Provider<VaultRepository>((ref) {
  return VaultRepository(
    db: ref.watch(appDatabaseProvider),
    apiClient: ref.watch(apiClientProvider),
    cryptoService: ref.watch(cryptoServiceProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
    stepUpService: ref.watch(stepUpServiceProvider),
  );
});

final documentsStreamProvider = StreamProvider.autoDispose<List<LocalDocument>>((ref) {
  return ref.watch(vaultRepositoryProvider).watchDocuments();
});

final vaultSyncProvider = AsyncNotifierProvider<VaultSyncController, void>(
  VaultSyncController.new,
);

class VaultSyncController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> sync() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(vaultRepositoryProvider).sync());
  }
}
