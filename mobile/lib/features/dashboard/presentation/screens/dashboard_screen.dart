import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../finance/presentation/providers/finance_provider.dart';
import '../../../finance/presentation/widgets/currency_format.dart';

/// Real balance/income/expense/recent-transactions now come from the local
/// Drift store (Module 1's data layer) - Bills/Vault cards stay empty-state
/// per docs/07-ui-screens.md until those modules land, per the established
/// module-by-module build order.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull?.session;
    final accountsAsync = ref.watch(accountsStreamProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);

    final accounts = accountsAsync.valueOrNull ?? [];
    final transactions = transactionsAsync.valueOrNull ?? [];
    final currency = accounts.isNotEmpty ? accounts.first.currency : 'INR';

    final totalBalance = accounts.fold<int>(0, (sum, a) => sum + a.startingBalanceMinor) +
        transactions.fold<int>(
          0,
          (sum, t) => sum + (t.direction == 'credit' ? t.amountMinor : -t.amountMinor),
        );

    final now = DateTime.now();
    final thisMonthTxns = transactions.where(
      (t) => t.occurredAt.year == now.year && t.occurredAt.month == now.month,
    );
    final monthlyIncome = thisMonthTxns
        .where((t) => t.direction == 'credit')
        .fold<int>(0, (sum, t) => sum + t.amountMinor);
    final monthlyExpense = thisMonthTxns
        .where((t) => t.direction == 'debit')
        .fold<int>(0, (sum, t) => sum + t.amountMinor);

    return Scaffold(
      appBar: AppBar(title: const Text('Aegis')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(session?.email ?? '', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Text('Total Balance', style: Theme.of(context).textTheme.titleSmall),
                  Text(
                    formatMinorAmount(totalBalance, currency),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _MiniStat(label: 'Income (month)', value: formatMinorAmount(monthlyIncome, currency), color: Colors.green),
                      _MiniStat(label: 'Expense (month)', value: formatMinorAmount(monthlyExpense, currency), color: Colors.red),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (transactions.isEmpty)
            const _EmptyStateCard(
              icon: Icons.account_balance_wallet_outlined,
              title: 'No transactions yet',
              subtitle: 'Add your first account to start tracking income and expenses.',
            )
          else
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text('Recent Transactions', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ...transactions.take(5).map(
                        (t) => ListTile(
                          dense: true,
                          title: Text(t.counterparty),
                          trailing: Text(
                            '${t.direction == 'credit' ? '+' : '-'}${formatMinorAmount(t.amountMinor, currency)}',
                            style: TextStyle(
                              color: t.direction == 'credit' ? Colors.green : Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          const _EmptyStateCard(
            icon: Icons.event_available_outlined,
            title: 'No upcoming bills',
            subtitle: 'Set up a reminder so you never miss a due date.',
          ),
          const SizedBox(height: 12),
          const _EmptyStateCard(
            icon: Icons.folder_shared_outlined,
            title: 'No documents expiring soon',
            subtitle: 'Store an ID, passport, or policy in your Vault to get reminders.',
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodySmall),
        Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  const _EmptyStateCard({required this.icon, required this.title, required this.subtitle});

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(icon, size: 32, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
