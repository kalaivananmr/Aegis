import 'dart:convert';
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../core/crypto/crypto_service.dart';
import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_token_storage.dart';

const _uuid = Uuid();

enum DueClassification { overdue, dueToday, upcoming, paid }

/// Local-first Module 3 (Bills) data layer, same shape as Finance/Vault.
///
/// The one thing that's genuinely different here: FR-BILL-04's "auto-match
/// a transaction to a reminder" is implemented ON-DEVICE, in [runAutoMatch],
/// and can *only* be implemented on-device - the backend never sees
/// decrypted amounts or payees (backend/src/modules/sync/entities/
/// reminders.ts's doc comment explains this is deliberate, not missing).
/// This repository holds the actual matching heuristic; the server's role
/// is just to store whichever `status`/`lastMatchedTransactionId` this
/// device already decided, like any other field.
class BillsRepository {
  BillsRepository({
    required AppDatabase db,
    required ApiClient apiClient,
    required CryptoService cryptoService,
    required SecureTokenStorage tokenStorage,
  })  : _db = db,
        _apiClient = apiClient,
        _crypto = cryptoService,
        _tokenStorage = tokenStorage;

  final AppDatabase _db;
  final ApiClient _apiClient;
  final CryptoService _crypto;
  final SecureTokenStorage _tokenStorage;

  Future<SecretKey> _requireKey() async {
    final bytes = await _tokenStorage.encryptionKeyBytes;
    if (bytes == null) {
      throw StateError('No encryption key available - is the user logged in?');
    }
    return _crypto.keyFromBytes(bytes);
  }

  // ---------------- Local-first reads ----------------

  Stream<List<LocalReminder>> watchReminders() {
    return (_db.select(_db.localReminders)
          ..where((t) => t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.nextDueDate)]))
        .watch();
  }

  static DueClassification classify(LocalReminder reminder, DateTime now) {
    if (reminder.status == 'paid') return DueClassification.paid;
    final today = DateTime.utc(now.year, now.month, now.day);
    final due = DateTime.utc(
      reminder.nextDueDate.year,
      reminder.nextDueDate.month,
      reminder.nextDueDate.day,
    );
    if (due.isBefore(today)) return DueClassification.overdue;
    if (due.isAtSameMomentAs(today)) return DueClassification.dueToday;
    return DueClassification.upcoming;
  }

  // ---------------- Local-first writes ----------------

  Future<String> addReminder({
    required String type,
    required String title,
    int? amountEstimateMinor,
    required String freq,
    required DateTime nextDueDate,
    String? linkedDocumentId,
  }) async {
    final id = _uuid.v4();
    await _db.into(_db.localReminders).insert(
          LocalRemindersCompanion.insert(
            id: id,
            type: type,
            title: title,
            amountEstimateMinor: Value(amountEstimateMinor),
            dueRuleJson: jsonEncode({'freq': freq}),
            nextDueDate: nextDueDate,
            linkedDocumentId: Value(linkedDocumentId),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  Future<void> markPaidManually(String reminderId) async {
    await (_db.update(_db.localReminders)..where((t) => t.id.equals(reminderId))).write(
      LocalRemindersCompanion(
        status: const Value('paid'),
        updatedAt: Value(DateTime.now().toUtc()),
        dirty: const Value(true),
      ),
    );
  }

  /// Reverts an auto-match or manual mark-paid - "tap to undo" per
  /// docs/07-ui-screens.md's reminder-detail spec for auto-matched items.
  Future<void> markUnpaid(String reminderId) async {
    await (_db.update(_db.localReminders)..where((t) => t.id.equals(reminderId))).write(
      LocalRemindersCompanion(
        status: const Value('unpaid'),
        lastMatchedTransactionId: const Value(null),
        updatedAt: Value(DateTime.now().toUtc()),
        dirty: const Value(true),
      ),
    );
  }

  // ---------------- Auto-match (on-device only, see class doc comment) ----------------

  static const _dateWindow = Duration(days: 5);
  static const _amountToleranceFraction = 0.1; // 10%
  static const _minAmountToleranceMinor = 100; // at least 1 currency unit, for small amounts

  /// Scans unpaid reminders against local (already-decrypted) transactions
  /// and marks a reminder paid when a plausible match is found. Runs after
  /// every sync (new transactions may have arrived) and can be triggered
  /// manually. Returns the number of reminders newly matched.
  Future<int> runAutoMatch() async {
    final unpaid = await (_db.select(_db.localReminders)
          ..where((t) => t.status.equals('unpaid') & t.deleted.equals(false)))
        .get();
    if (unpaid.isEmpty) return 0;

    final debitTransactions = await (_db.select(_db.localTransactions)
          ..where((t) => t.direction.equals('debit') & t.deleted.equals(false)))
        .get();
    if (debitTransactions.isEmpty) return 0;

    var matchedCount = 0;
    for (final reminder in unpaid) {
      final match = _findBestMatch(reminder, debitTransactions);
      if (match == null) continue;

      await (_db.update(_db.localReminders)..where((t) => t.id.equals(reminder.id))).write(
        LocalRemindersCompanion(
          status: const Value('paid'),
          lastMatchedTransactionId: Value(match.id),
          updatedAt: Value(DateTime.now().toUtc()),
          dirty: const Value(true),
        ),
      );
      matchedCount++;
    }
    return matchedCount;
  }

  LocalTransaction? _findBestMatch(LocalReminder reminder, List<LocalTransaction> candidates) {
    final titleWords = reminder.title
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();

    LocalTransaction? best;
    Duration? bestDelta;

    for (final txn in candidates) {
      final delta = txn.occurredAt.difference(reminder.nextDueDate).abs();
      if (delta > _dateWindow) continue;

      final estimate = reminder.amountEstimateMinor;
      final hasAmountSignal = estimate != null;
      if (hasAmountSignal) {
        final tolerance = (estimate * _amountToleranceFraction)
            .round()
            .clamp(_minAmountToleranceMinor, 1 << 30);
        if ((txn.amountMinor - estimate).abs() > tolerance) continue;
      }

      final counterpartyLower = txn.counterparty.toLowerCase();
      final hasKeywordOverlap = titleWords.any((w) => counterpartyLower.contains(w));

      // Require at least one real signal (amount proximity OR a shared
      // keyword) - date proximity alone is far too weak (lots of unrelated
      // transactions happen within 5 days of any given due date).
      if (!hasAmountSignal && !hasKeywordOverlap) continue;

      if (best == null || delta < bestDelta!) {
        best = txn;
        bestDelta = delta;
      }
    }
    return best;
  }

  // ---------------- Sync ----------------

  Future<void>? _syncInFlight;

  /// Concurrent callers share one in-flight sync rather than racing two
  /// independent push/pull/match/push sequences against the same local DB -
  /// same pattern as ApiClient's token-refresh guard. This isn't
  /// theoretical: two overlapping syncs raced in exactly this repository
  /// during integration testing (a second sync's pull landed between the
  /// first sync's local auto-match write and its follow-up push, silently
  /// overwriting the freshly-matched row back to "unpaid, not dirty"
  /// before it was ever sent) - see mobile/README.md.
  Future<void> sync() {
    return _syncInFlight ??= _doSync().whenComplete(() => _syncInFlight = null);
  }

  Future<void> _doSync() async {
    await _pushDirty();
    await _pull();
    await runAutoMatch();
    // A reminder auto-matched above is now dirty (status/lastMatchedTransactionId
    // changed) - push that result back so other devices see it too.
    await _pushDirty();
  }

  Future<void> _pushDirty() async {
    final dirty = await (_db.select(_db.localReminders)..where((t) => t.dirty.equals(true))).get();
    if (dirty.isEmpty) return;

    final key = await _requireKey();
    final changes = <Map<String, dynamic>>[];
    for (final r in dirty) {
      changes.add({
        'entity': 'reminders',
        'op': r.deleted ? 'delete' : 'create',
        'id': r.id,
        'clientUpdatedAt': r.updatedAt.toIso8601String(),
        if (!r.deleted)
          'payload': {
            'type': r.type,
            'titleEncrypted': await _crypto.encryptToBase64(key, r.title),
            'amountEstimateEncrypted': r.amountEstimateMinor != null
                ? await _crypto.encryptToBase64(key, r.amountEstimateMinor!.toString())
                : null,
            'dueRule': {
              ...jsonDecode(r.dueRuleJson) as Map<String, dynamic>,
              'nextDueDate': _formatDate(r.nextDueDate),
            },
            'leadTimeDays': (jsonDecode(r.leadTimeDaysJson) as List).cast<int>(),
            'linkedDocumentId': r.linkedDocumentId,
            'status': r.status,
            'lastMatchedTransactionId': r.lastMatchedTransactionId,
          },
      });
    }

    final response = await runApiCall(
      () => _apiClient.dio.post('/v1/sync/push', data: {'changes': changes}),
    );
    final accepted = ((response.data as Map)['accepted'] as List)
        .map((e) => (e as Map)['id'] as String)
        .toSet();
    for (final id in accepted) {
      await (_db.update(_db.localReminders)..where((t) => t.id.equals(id)))
          .write(const LocalRemindersCompanion(dirty: Value(false)));
    }
  }

  Future<void> _pull() async {
    final key = await _requireKey();
    final cursorRows = await _db.select(_db.syncCursors).get();
    final cursorMap = {for (final c in cursorRows) c.entity: c.cursor};

    final response = await runApiCall(
      () => _apiClient.dio.get(
        '/v1/sync/pull',
        queryParameters: {
          'sinceAccounts': cursorMap['accounts'] ?? '0',
          'sinceCategories': cursorMap['categories'] ?? '0',
          'sinceTransactions': cursorMap['transactions'] ?? '0',
          'sinceBudgets': cursorMap['budgets'] ?? '0',
          'sinceDocuments': cursorMap['documents'] ?? '0',
          'sinceReminders': cursorMap['reminders'] ?? '0',
          'limit': 500,
        },
      ),
    );
    final data = response.data as Map<String, dynamic>;
    final changes = data['changes'] as List;

    await _db.transaction(() async {
      for (final raw in changes) {
        final change = raw as Map<String, dynamic>;
        if (change['entity'] != 'reminders') continue;

        final id = change['id'] as String;
        final op = change['op'] as String;
        final payload = change['payload'] as Map<String, dynamic>?;
        final updatedAt = DateTime.parse(change['updatedAt'] as String);

        if (op == 'delete') {
          await (_db.update(_db.localReminders)..where((t) => t.id.equals(id))).write(
            LocalRemindersCompanion(
              deleted: const Value(true),
              dirty: const Value(false),
              updatedAt: Value(updatedAt),
            ),
          );
          continue;
        }

        final title = await _crypto.decryptFromBase64(key, payload!['titleEncrypted'] as String);
        final amountEncrypted = payload['amountEstimateEncrypted'] as String?;
        final amountEstimate = amountEncrypted != null
            ? int.parse(await _crypto.decryptFromBase64(key, amountEncrypted))
            : null;
        final dueRule = payload['dueRule'] as Map<String, dynamic>;
        final nextDueDateStr = dueRule['nextDueDate'] as String;
        final extraRule = Map<String, dynamic>.from(dueRule)..remove('nextDueDate');

        await _db.into(_db.localReminders).insertOnConflictUpdate(
              LocalRemindersCompanion.insert(
                id: id,
                type: payload['type'] as String,
                title: title,
                amountEstimateMinor: Value(amountEstimate),
                dueRuleJson: jsonEncode(extraRule),
                nextDueDate: DateTime.parse(nextDueDateStr),
                leadTimeDaysJson: Value(jsonEncode(payload['leadTimeDays'] ?? [7, 1])),
                linkedDocumentId: Value(payload['linkedDocumentId'] as String?),
                status: Value(payload['status'] as String? ?? 'unpaid'),
                lastMatchedTransactionId: Value(payload['lastMatchedTransactionId'] as String?),
                updatedAt: updatedAt,
                dirty: const Value(false),
              ),
            );
      }

      final newCursors = data['cursor'] as Map<String, dynamic>;
      for (final entry in newCursors.entries) {
        await _db.into(_db.syncCursors).insertOnConflictUpdate(
              SyncCursorsCompanion.insert(entity: entry.key, cursor: Value(entry.value as String)),
            );
      }
    });
  }

  String _formatDate(DateTime date) {
    final utc = date.toUtc();
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
