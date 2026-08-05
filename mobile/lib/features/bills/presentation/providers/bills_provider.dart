import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../../../../core/providers.dart';
import '../../data/bills_repository.dart';

final billsRepositoryProvider = Provider<BillsRepository>((ref) {
  return BillsRepository(
    db: ref.watch(appDatabaseProvider),
    apiClient: ref.watch(apiClientProvider),
    cryptoService: ref.watch(cryptoServiceProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final remindersStreamProvider = StreamProvider.autoDispose<List<LocalReminder>>((ref) {
  return ref.watch(billsRepositoryProvider).watchReminders();
});

final billsSyncProvider = AsyncNotifierProvider<BillsSyncController, void>(
  BillsSyncController.new,
);

class BillsSyncController extends AsyncNotifier<void> {
  @override
  Future<void> build() async {}

  Future<void> sync() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(billsRepositoryProvider).sync());
  }
}
