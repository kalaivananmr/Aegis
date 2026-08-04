import 'package:flutter/material.dart';

/// Placeholder - Module 1 (PFM) UI (accounts, transactions, reports,
/// budgets) is the next module to build on top of the app shell, per
/// docs/07-ui-screens.md and the backend already built in ../backend.
class FinanceScreen extends StatelessWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Finance')),
      body: const Center(child: Text('Coming next: accounts, transactions, budgets, reports.')),
    );
  }
}
