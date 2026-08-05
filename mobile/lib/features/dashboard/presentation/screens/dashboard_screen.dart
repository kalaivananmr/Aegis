import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../bills/data/bills_repository.dart';
import '../../../bills/presentation/providers/bills_provider.dart';
import '../../../finance/presentation/providers/finance_provider.dart';
import '../../../finance/presentation/widgets/currency_format.dart';
import '../../../vault/presentation/providers/vault_provider.dart';

/// Real balance/income/expense/recent-transactions/upcoming-bills/expiring-
/// documents now all come from local Drift data - every core module's data
/// layer exists as of the Bills tab landing, matching FR-DASH-01's full
/// card set (docs/07-ui-screens.md), computed without a network round trip
/// per the local-first principle used everywhere else in the app.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull?.session;
    final accountsAsync = ref.watch(accountsStreamProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final remindersAsync = ref.watch(remindersStreamProvider);
    final documentsAsync = ref.watch(documentsStreamProvider);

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

    final reminders = remindersAsync.valueOrNull ?? [];
    final dueBills = reminders
        .where((r) => BillsRepository.classify(r, now) != DueClassification.paid)
        .toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));

    final documents = documentsAsync.valueOrNull ?? [];
    final expiringDocs = documents.where((d) => d.expiryDate != null).toList()
      ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));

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
          if (dueBills.isEmpty)
            const _EmptyStateCard(
              icon: Icons.event_available_outlined,
              title: 'No upcoming bills',
              subtitle: 'Set up a reminder so you never miss a due date.',
            )
          else
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text('Upcoming Bills', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ...dueBills.take(5).map(
                        (r) => ListTile(
                          dense: true,
                          leading: Icon(
                            BillsRepository.classify(r, now) == DueClassification.overdue
                                ? Icons.error_outline
                                : Icons.event_outlined,
                            color: BillsRepository.classify(r, now) == DueClassification.overdue
                                ? Colors.red
                                : null,
                          ),
                          title: Text(r.title),
                          trailing: Text(r.nextDueDate.toIso8601String().substring(0, 10)),
                        ),
                      ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (expiringDocs.isEmpty)
            const _EmptyStateCard(
              icon: Icons.folder_shared_outlined,
              title: 'No documents expiring soon',
              subtitle: 'Store an ID, passport, or policy in your Vault to get reminders.',
            )
          else
            Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text('Expiring Documents', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  ...expiringDocs.take(5).map(
                        (d) => ListTile(
                          dense: true,
                          leading: const Icon(Icons.description_outlined),
                          title: Text(d.title),
                          trailing: Text(d.expiryDate!.toIso8601String().substring(0, 10)),
                        ),
                      ),
                ],
              ),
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
