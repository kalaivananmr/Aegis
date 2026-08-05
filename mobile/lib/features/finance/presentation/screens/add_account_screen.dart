import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/finance_provider.dart';

const _accountTypes = ['bank', 'cash', 'card', 'credit_card'];
const _accountTypeLabels = {
  'bank': 'Bank',
  'cash': 'Cash',
  'card': 'Debit Card',
  'credit_card': 'Credit Card',
};

class AddAccountScreen extends ConsumerStatefulWidget {
  const AddAccountScreen({super.key});

  @override
  ConsumerState<AddAccountScreen> createState() => _AddAccountScreenState();
}

class _AddAccountScreenState extends ConsumerState<AddAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _balanceController = TextEditingController(text: '0');
  String _type = 'bank';
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final balanceMajor = double.tryParse(_balanceController.text) ?? 0;
    final balanceMinor = (balanceMajor * 100).round();

    await ref.read(financeRepositoryProvider).addAccount(
          name: _nameController.text.trim(),
          type: _type,
          currency: 'INR',
          startingBalanceMinor: balanceMinor,
        );

    // Fire the sync in the background - the account is already visible
    // locally (that's the point of local-first), no need to make the user
    // wait on the network round trip before returning to the list.
    unawaited(ref.read(financeSyncProvider.notifier).sync());

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Account')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('account-name-field'),
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Account name',
                    hintText: 'e.g. HDFC Salary',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: const Key('account-type-field'),
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
                  items: _accountTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(_accountTypeLabels[t]!)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('account-balance-field'),
                  controller: _balanceController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Starting balance (₹)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => double.tryParse(v ?? '') == null ? 'Enter a valid amount' : null,
                ),
                const SizedBox(height: 32),
                FilledButton(
                  key: const Key('save-account-button'),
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
