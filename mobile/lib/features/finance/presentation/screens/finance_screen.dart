import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../providers/finance_provider.dart';
import '../widgets/currency_format.dart';
import 'add_account_screen.dart';
import 'add_transaction_screen.dart';

class FinanceScreen extends ConsumerStatefulWidget {
  const FinanceScreen({super.key});

  @override
  ConsumerState<FinanceScreen> createState() => _FinanceScreenState();
}

class _FinanceScreenState extends ConsumerState<FinanceScreen> {
  @override
  void initState() {
    super.initState();
    // Pull any changes from other devices/the server on first open - local
    // data is already visible instantly regardless (that's the point of
    // local-first reads), this just reconciles in the background.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(financeSyncProvider.notifier).sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsStreamProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Finance')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(financeSyncProvider.notifier).sync(),
        child: accountsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Something went wrong: $err')),
          data: (accounts) {
            return ListView(
              children: [
                _AccountsRow(accounts: accounts),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text('Transactions', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
                transactionsAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (err, _) => Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Could not load transactions: $err'),
                  ),
                  data: (transactions) {
                    if (transactions.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No transactions yet. Add one with the + button below.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      );
                    }
                    final accountsById = {for (final a in accounts) a.id: a};
                    return Column(
                      children: transactions.map((t) {
                        final account = accountsById[t.accountId];
                        final isCredit = t.direction == 'credit';
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isCredit
                                ? Colors.green.withValues(alpha: 0.15)
                                : Colors.red.withValues(alpha: 0.1),
                            child: Icon(
                              isCredit ? Icons.arrow_downward : Icons.arrow_upward,
                              color: isCredit ? Colors.green : Colors.red,
                            ),
                          ),
                          title: Text(t.counterparty),
                          subtitle: Text(account?.name ?? 'Unknown account'),
                          trailing: Text(
                            '${isCredit ? '+' : '-'}${formatMinorAmount(t.amountMinor, account?.currency ?? 'INR')}',
                            style: TextStyle(
                              color: isCredit ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 80),
              ],
            );
          },
        ),
      ),
      floatingActionButton: accountsAsync.maybeWhen(
        data: (accounts) => FloatingActionButton(
          key: const Key('add-transaction-fab'),
          onPressed: accounts.isEmpty
              ? () => _openAddAccount(context)
              : () => _openAddTransaction(context, accounts),
          child: const Icon(Icons.add),
        ),
        orElse: () => null,
      ),
    );
  }

  void _openAddAccount(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddAccountScreen()));
  }

  void _openAddTransaction(BuildContext context, List<LocalAccount> accounts) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AddTransactionScreen(accounts: accounts)),
    );
  }
}

class _AccountsRow extends StatelessWidget {
  const _AccountsRow({required this.accounts});

  final List<LocalAccount> accounts;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 110,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(16),
        children: [
          ...accounts.map(
            (a) => Container(
              width: 180,
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    a.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    formatMinorAmount(a.startingBalanceMinor, a.currency),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ),
          InkWell(
            key: const Key('add-account-card'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const AddAccountScreen()),
            ),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 120,
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).colorScheme.outline),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [Icon(Icons.add), Text('Add Account')],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
