import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/bills_provider.dart';

const _reminderTypes = [
  'credit_card',
  'loan_emi',
  'electricity',
  'water',
  'gas',
  'internet',
  'mobile_recharge',
  'insurance',
  'school_fees',
  'rent',
  'property_tax',
  'vehicle_insurance',
  'vehicle_service',
  'passport_renewal',
  'dl_renewal',
  'investment',
  'other',
];
const _typeLabels = {
  'credit_card': 'Credit Card',
  'loan_emi': 'Loan EMI',
  'electricity': 'Electricity',
  'water': 'Water',
  'gas': 'Gas',
  'internet': 'Internet',
  'mobile_recharge': 'Mobile Recharge',
  'insurance': 'Insurance',
  'school_fees': 'School Fees',
  'rent': 'Rent',
  'property_tax': 'Property Tax',
  'vehicle_insurance': 'Vehicle Insurance',
  'vehicle_service': 'Vehicle Service',
  'passport_renewal': 'Passport Renewal',
  'dl_renewal': 'Driving Licence Renewal',
  'investment': 'Investment',
  'other': 'Other',
};
const _freqOptions = ['once', 'weekly', 'monthly', 'quarterly', 'annually'];
const _freqLabels = {
  'once': 'One-time',
  'weekly': 'Weekly',
  'monthly': 'Monthly',
  'quarterly': 'Quarterly',
  'annually': 'Annually',
};

class AddReminderScreen extends ConsumerStatefulWidget {
  const AddReminderScreen({super.key});

  @override
  ConsumerState<AddReminderScreen> createState() => _AddReminderScreenState();
}

class _AddReminderScreenState extends ConsumerState<AddReminderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  String _type = 'electricity';
  String _freq = 'monthly';
  DateTime _dueDate = DateTime.now().add(const Duration(days: 7));
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final amountText = _amountController.text.trim();
    final amountMinor = amountText.isEmpty ? null : ((double.tryParse(amountText) ?? 0) * 100).round();

    await ref.read(billsRepositoryProvider).addReminder(
          type: _type,
          title: _titleController.text.trim(),
          amountEstimateMinor: amountMinor,
          freq: _freq,
          nextDueDate: _dueDate,
        );

    unawaited(ref.read(billsSyncProvider.notifier).sync());

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Reminder')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<String>(
                  key: const Key('reminder-type-field'),
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
                  items: _reminderTypes
                      .map((t) => DropdownMenuItem(value: t, child: Text(_typeLabels[t]!)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('reminder-title-field'),
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    hintText: 'e.g. BSES Electricity Bill',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter a title' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  key: const Key('reminder-amount-field'),
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Estimated amount (₹, optional)',
                    helperText: 'Helps auto-match this reminder to a transaction',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: const Key('reminder-freq-field'),
                  initialValue: _freq,
                  decoration: const InputDecoration(labelText: 'Repeats', border: OutlineInputBorder()),
                  items: _freqOptions
                      .map((f) => DropdownMenuItem(value: f, child: Text(_freqLabels[f]!)))
                      .toList(),
                  onChanged: (v) => setState(() => _freq = v ?? _freq),
                ),
                const SizedBox(height: 16),
                ListTile(
                  key: const Key('reminder-due-date-field'),
                  contentPadding: EdgeInsets.zero,
                  title: Text('Due ${_dueDate.toIso8601String().substring(0, 10)}'),
                  trailing: const Icon(Icons.calendar_today_outlined),
                  onTap: _pickDueDate,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('save-reminder-button'),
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
