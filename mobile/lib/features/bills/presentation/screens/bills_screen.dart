import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/db/app_database.dart';
import '../../data/bills_repository.dart';
import '../providers/bills_provider.dart';
import 'add_reminder_screen.dart';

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

/// Grouped Overdue / Due Today / Upcoming / Paid per docs/09-wireframes.md's
/// "Bills — Reminders List". Classification is computed client-side
/// (BillsRepository.classify) from the same plaintext nextDueDate the
/// backend's GET /reminders/due-soon uses server-side - both read the same
/// non-sensitive field, so they agree; this screen just doesn't need the
/// extra network round trip to render, consistent with the local-first
/// principle used everywhere else in the app.
class BillsScreen extends ConsumerStatefulWidget {
  const BillsScreen({super.key});

  @override
  ConsumerState<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends ConsumerState<BillsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(billsSyncProvider.notifier).sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final remindersAsync = ref.watch(remindersStreamProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Bills & Reminders')),
      body: RefreshIndicator(
        onRefresh: () => ref.read(billsSyncProvider.notifier).sync(),
        child: remindersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Something went wrong: $err')),
          data: (reminders) {
            if (reminders.isEmpty) {
              return ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'No reminders yet. Add one with the + button below.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            }

            final now = DateTime.now();
            final grouped = <DueClassification, List<LocalReminder>>{
              DueClassification.overdue: [],
              DueClassification.dueToday: [],
              DueClassification.upcoming: [],
              DueClassification.paid: [],
            };
            for (final r in reminders) {
              grouped[BillsRepository.classify(r, now)]!.add(r);
            }

            return ListView(
              children: [
                _Section(title: 'Overdue', reminders: grouped[DueClassification.overdue]!),
                _Section(title: 'Due Today', reminders: grouped[DueClassification.dueToday]!),
                _Section(title: 'Upcoming', reminders: grouped[DueClassification.upcoming]!),
                _Section(title: 'Paid', reminders: grouped[DueClassification.paid]!),
                const SizedBox(height: 80),
              ],
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        key: const Key('add-reminder-fab'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const AddReminderScreen()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _Section extends ConsumerWidget {
  const _Section({required this.title, required this.reminders});

  final String title;
  final List<LocalReminder> reminders;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (reminders.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
        ),
        for (final r in reminders)
          ListTile(
            leading: Icon(
              r.status == 'paid' ? Icons.check_circle_outline : Icons.event_outlined,
              color: r.status == 'paid' ? Colors.green : null,
            ),
            title: Text(r.title),
            subtitle: Text(
              '${_typeLabels[r.type] ?? r.type} · Due ${r.nextDueDate.toIso8601String().substring(0, 10)}'
              '${r.lastMatchedTransactionId != null ? ' · auto-matched' : ''}',
            ),
            trailing: r.status == 'unpaid'
                ? TextButton(
                    onPressed: () => ref.read(billsRepositoryProvider).markPaidManually(r.id),
                    child: const Text('Mark Paid'),
                  )
                : TextButton(
                    onPressed: () => ref.read(billsRepositoryProvider).markUnpaid(r.id),
                    child: const Text('Undo'),
                  ),
          ),
      ],
    );
  }
}
