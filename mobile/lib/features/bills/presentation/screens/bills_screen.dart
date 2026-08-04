import 'package:flutter/material.dart';

/// Placeholder - Module 3 (Bills) UI (reminders list, due/overdue grouping)
/// is built after Vault, per docs/07-ui-screens.md and the due-soon API
/// already built in ../backend.
class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bills')),
      body: const Center(child: Text('Coming next: bill and payment reminders.')),
    );
  }
}
