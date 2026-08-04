import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

/// Sprint-1 scope: proves the shell + auth session works end to end.
/// Real content (balance, spending chart, upcoming bills, expiring
/// documents - docs/07-ui-screens.md) is wired in as each module's data
/// layer is built; each card below is the empty state described there.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider).valueOrNull?.session;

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
                  Text('Welcome', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(session?.email ?? '', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _EmptyStateCard(
            icon: Icons.account_balance_wallet_outlined,
            title: 'No transactions yet',
            subtitle: 'Add your first account to start tracking income and expenses.',
          ),
          const SizedBox(height: 12),
          _EmptyStateCard(
            icon: Icons.event_available_outlined,
            title: 'No upcoming bills',
            subtitle: 'Set up a reminder so you never miss a due date.',
          ),
          const SizedBox(height: 12),
          _EmptyStateCard(
            icon: Icons.folder_shared_outlined,
            title: 'No documents expiring soon',
            subtitle: 'Store an ID, passport, or policy in your Vault to get reminders.',
          ),
        ],
      ),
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
