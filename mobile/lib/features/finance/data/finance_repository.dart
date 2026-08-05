import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../core/crypto/crypto_service.dart';
import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/storage/secure_token_storage.dart';

const _uuid = Uuid();

/// Local-first Module 1 (PFM) data layer: every read comes from Drift
/// (source of truth per docs/13-system-architecture.md), every write lands
/// there instantly, and sync() reconciles with the backend afterward - the
/// UI never blocks on network. Mirrors the entity-agnostic push/pull
/// protocol in backend/src/modules/sync/sync.routes.ts.
///
/// Categories are intentionally NOT handled by this pass (LocalCategories
/// exists in the schema for later) - transactions just carry a null
/// categoryId for now. Rule-based/AI categorization is Phase 1/2 scope
/// beyond this increment; scoping it out keeps this slice to what
/// docs/16-roadmap.md's Sprint 2 actually calls for (accounts + manual
/// transaction entry).
class FinanceRepository {
  FinanceRepository({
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

  Stream<List<LocalAccount>> watchAccounts() {
    return (_db.select(_db.localAccounts)..where((t) => t.deleted.equals(false))).watch();
  }

  Stream<List<LocalTransaction>> watchTransactions() {
    return (_db.select(_db.localTransactions)
          ..where((t) => t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
        .watch();
  }

  // ---------------- Local-first writes ----------------

  Future<String> addAccount({
    required String name,
    required String type,
    required String currency,
    required int startingBalanceMinor,
  }) async {
    final id = _uuid.v4();
    await _db.into(_db.localAccounts).insert(
          LocalAccountsCompanion.insert(
            id: id,
            name: name,
            type: type,
            currency: currency,
            startingBalanceMinor: Value(startingBalanceMinor),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  Future<String> addTransaction({
    required String accountId,
    required String direction,
    required int amountMinor,
    required String counterparty,
    String? note,
    required DateTime occurredAt,
  }) async {
    final id = _uuid.v4();
    await _db.into(_db.localTransactions).insert(
          LocalTransactionsCompanion.insert(
            id: id,
            accountId: accountId,
            direction: direction,
            amountMinor: amountMinor,
            counterparty: counterparty,
            note: Value(note),
            source: 'manual',
            occurredAt: occurredAt,
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  // ---------------- Sync ----------------

  Future<void>? _syncInFlight;

  /// Push local changes first, then pull remote ones - so a change made on
  /// this device isn't immediately overwritten by a stale pull, and a
  /// concurrent edit from another device still wins fairly via the
  /// backend's clientUpdatedAt-based conflict resolution either way.
  ///
  /// Concurrent callers share one in-flight sync rather than racing two
  /// independent push/pull sequences against the same local DB - same
  /// pattern as ApiClient's token-refresh guard. A concrete race in this
  /// exact shape was found and fixed in BillsRepository (see its doc
  /// comment); applying the same guard here preemptively rather than
  /// waiting to hit it.
  Future<void> sync() {
    return _syncInFlight ??= _doSync().whenComplete(() => _syncInFlight = null);
  }

  Future<void> _doSync() async {
    await _pushDirty();
    await _pull();
  }

  Future<void> _pushDirty() async {
    final dirtyAccounts =
        await (_db.select(_db.localAccounts)..where((t) => t.dirty.equals(true))).get();
    final dirtyTxns =
        await (_db.select(_db.localTransactions)..where((t) => t.dirty.equals(true))).get();
    if (dirtyAccounts.isEmpty && dirtyTxns.isEmpty) return;

    final key = await _requireKey();
    final changes = <Map<String, dynamic>>[];

    for (final a in dirtyAccounts) {
      changes.add({
        'entity': 'accounts',
        'op': a.deleted ? 'delete' : 'create',
        'id': a.id,
        'clientUpdatedAt': a.updatedAt.toIso8601String(),
        if (!a.deleted)
          'payload': {
            'nameEncrypted': await _crypto.encryptToBase64(key, a.name),
            'type': a.type,
            'currency': a.currency,
            'startingBalanceEncrypted': await _crypto.encryptToBase64(
              key,
              a.startingBalanceMinor.toString(),
            ),
          },
      });
    }
    for (final t in dirtyTxns) {
      changes.add({
        'entity': 'transactions',
        'op': t.deleted ? 'delete' : 'create',
        'id': t.id,
        'clientUpdatedAt': t.updatedAt.toIso8601String(),
        if (!t.deleted)
          'payload': {
            'accountId': t.accountId,
            'categoryId': t.categoryId,
            'direction': t.direction,
            'amountEncrypted': await _crypto.encryptToBase64(key, t.amountMinor.toString()),
            'counterpartyEncrypted': await _crypto.encryptToBase64(key, t.counterparty),
            'noteEncrypted': t.note != null ? await _crypto.encryptToBase64(key, t.note!) : null,
            'source': t.source,
            'occurredAt': t.occurredAt.toUtc().toIso8601String(),
          },
      });
    }

    final response = await runApiCall(
      () => _apiClient.dio.post('/v1/sync/push', data: {'changes': changes}),
    );
    final accepted = ((response.data as Map)['accepted'] as List)
        .map((e) => (e as Map)['id'] as String)
        .toSet();

    await _db.transaction(() async {
      for (final id in accepted) {
        await (_db.update(_db.localAccounts)..where((t) => t.id.equals(id)))
            .write(const LocalAccountsCompanion(dirty: Value(false)));
        await (_db.update(_db.localTransactions)..where((t) => t.id.equals(id)))
            .write(const LocalTransactionsCompanion(dirty: Value(false)));
      }
    });
    // Rows rejected/conflicted server-side (see PushResult in
    // backend/src/modules/sync/sync.service.ts) are deliberately left
    // dirty=true here, so the next sync() retries them rather than
    // silently dropping a change the server didn't accept.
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
        final entity = change['entity'] as String;
        final id = change['id'] as String;
        final op = change['op'] as String;
        final payload = change['payload'] as Map<String, dynamic>?;
        final updatedAt = DateTime.parse(change['updatedAt'] as String);

        if (entity == 'accounts') {
          await _mergeAccount(key, id, op, payload, updatedAt);
        } else if (entity == 'transactions') {
          await _mergeTransaction(key, id, op, payload, updatedAt);
        }
        // categories/budgets/documents/reminders: no local table use yet
        // in this pass - the cursor still advances below so a future pull
        // (once those modules land) starts from here, not from scratch.
      }

      final newCursors = data['cursor'] as Map<String, dynamic>;
      for (final entry in newCursors.entries) {
        await _db.into(_db.syncCursors).insertOnConflictUpdate(
              SyncCursorsCompanion.insert(entity: entry.key, cursor: Value(entry.value as String)),
            );
      }
    });
  }

  Future<void> _mergeAccount(
    SecretKey key,
    String id,
    String op,
    Map<String, dynamic>? payload,
    DateTime updatedAt,
  ) async {
    if (op == 'delete') {
      await (_db.update(_db.localAccounts)..where((t) => t.id.equals(id))).write(
        LocalAccountsCompanion(deleted: const Value(true), dirty: const Value(false), updatedAt: Value(updatedAt)),
      );
      return;
    }
    final name = await _crypto.decryptFromBase64(key, payload!['nameEncrypted'] as String);
    final balance = int.parse(
      await _crypto.decryptFromBase64(key, payload['startingBalanceEncrypted'] as String),
    );
    await _db.into(_db.localAccounts).insertOnConflictUpdate(
          LocalAccountsCompanion.insert(
            id: id,
            name: name,
            type: payload['type'] as String,
            currency: payload['currency'] as String,
            startingBalanceMinor: Value(balance),
            updatedAt: updatedAt,
            dirty: const Value(false),
          ),
        );
  }

  Future<void> _mergeTransaction(
    SecretKey key,
    String id,
    String op,
    Map<String, dynamic>? payload,
    DateTime updatedAt,
  ) async {
    if (op == 'delete') {
      await (_db.update(_db.localTransactions)..where((t) => t.id.equals(id))).write(
        LocalTransactionsCompanion(deleted: const Value(true), dirty: const Value(false), updatedAt: Value(updatedAt)),
      );
      return;
    }
    final counterparty = await _crypto.decryptFromBase64(
      key,
      payload!['counterpartyEncrypted'] as String,
    );
    final amount = int.parse(await _crypto.decryptFromBase64(key, payload['amountEncrypted'] as String));
    final noteEncrypted = payload['noteEncrypted'] as String?;
    final note = noteEncrypted != null ? await _crypto.decryptFromBase64(key, noteEncrypted) : null;

    await _db.into(_db.localTransactions).insertOnConflictUpdate(
          LocalTransactionsCompanion.insert(
            id: id,
            accountId: payload['accountId'] as String,
            categoryId: Value(payload['categoryId'] as String?),
            direction: payload['direction'] as String,
            amountMinor: amount,
            counterparty: counterparty,
            note: Value(note),
            source: payload['source'] as String,
            occurredAt: DateTime.parse(payload['occurredAt'] as String),
            updatedAt: updatedAt,
            dirty: const Value(false),
          ),
        );
  }
}
