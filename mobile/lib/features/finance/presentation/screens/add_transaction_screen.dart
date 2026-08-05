import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../providers/finance_provider.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key, required this.accounts});

  final List<LocalAccount> accounts;

  @override
  ConsumerState<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _counterpartyController = TextEditingController();
  final _noteController = TextEditingController();
  late String _accountId;
  String _direction = 'debit';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _accountId = widget.accounts.first.id;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _counterpartyController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final amountMajor = double.tryParse(_amountController.text) ?? 0;
    final amountMinor = (amountMajor * 100).round();

    await ref.read(financeRepositoryProvider).addTransaction(
          accountId: _accountId,
          direction: _direction,
          amountMinor: amountMinor,
          counterparty: _counterpartyController.text.trim(),
          note: _noteController.text.trim().isEmpty ? null : _noteController.text.trim(),
          occurredAt: DateTime.now(),
        );

    unawaited(ref.read(financeSyncProvider.notifier).sync());

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Transaction')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  key: const Key('transaction-direction-field'),
                  segments: const [
                    ButtonSegment(value: 'debit', label: Text('Expense')),
                    ButtonSegment(value: 'credit', label: Text('Income')),
                  ],
                  selected: {_direction},
                  onSelectionChanged: (s) => setState(() => _direction = s.first),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('transaction-amount-field'),
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Amount (₹)', border: OutlineInputBorder()),
                  validator: (v) {
                    final parsed = double.tryParse(v ?? '');
                    if (parsed == null || parsed <= 0) return 'Enter a valid amount';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: const Key('transaction-account-field'),
                  initialValue: _accountId,
                  decoration: const InputDecoration(labelText: 'Account', border: OutlineInputBorder()),
                  items: widget.accounts
                      .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                      .toList(),
                  onChanged: (v) => setState(() => _accountId = v ?? _accountId),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('transaction-counterparty-field'),
                  controller: _counterpartyController,
                  decoration: const InputDecoration(
                    labelText: 'Payee / Merchant',
                    hintText: 'e.g. Swiggy',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a payee' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('transaction-note-field'),
                  controller: _noteController,
                  decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 32),
                FilledButton(
                  key: const Key('save-transaction-button'),
                  onPressed: _saving ? null : _save,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _saving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
