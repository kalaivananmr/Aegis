import 'dart:convert';
import 'dart:io';
import 'package:cryptography/cryptography.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../../../core/crypto/crypto_service.dart';
import '../../../core/db/app_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/step_up_service.dart';
import '../../../core/storage/secure_token_storage.dart';

const _uuid = Uuid();

/// Local-first Module 2 (Vault) data layer, mirroring FinanceRepository's
/// pattern. Two things are Vault-specific and don't exist in Finance:
///
///  1. Metadata (type, title/fields, expiry) syncs through the normal
///     push/pull engine like any other entity - see _pushMetadata/_pull.
///  2. The file blob is a SEPARATE, step-up-gated upload/download path
///     (PUT/GET /v1/documents/:id/file with an X-Step-Up-Token header),
///     tracked by its own `fileDirty` flag independent of metadata `dirty`
///     - see backend/src/modules/vault/vault.routes.ts and
///     mobile/README.md for why the client can't fold this into the
///     normal sync batch.
///
/// No real OCR yet (see mobile/README.md) - `extractedFieldsJson` holds
/// whatever the user typed manually.
class VaultRepository {
  VaultRepository({
    required AppDatabase db,
    required ApiClient apiClient,
    required CryptoService cryptoService,
    required SecureTokenStorage tokenStorage,
    required StepUpService stepUpService,
  })  : _db = db,
        _apiClient = apiClient,
        _crypto = cryptoService,
        _tokenStorage = tokenStorage,
        _stepUp = stepUpService;

  final AppDatabase _db;
  final ApiClient _apiClient;
  final CryptoService _crypto;
  final SecureTokenStorage _tokenStorage;
  final StepUpService _stepUp;

  Future<SecretKey> _requireKey() async {
    final bytes = await _tokenStorage.encryptionKeyBytes;
    if (bytes == null) {
      throw StateError('No encryption key available - is the user logged in?');
    }
    return _crypto.keyFromBytes(bytes);
  }

  Future<Directory> _vaultDirectory() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final vaultDir = Directory(p.join(docsDir.path, 'vault'));
    if (!await vaultDir.exists()) {
      await vaultDir.create(recursive: true);
    }
    return vaultDir;
  }

  // ---------------- Local-first reads ----------------

  Stream<List<LocalDocument>> watchDocuments() {
    return (_db.select(_db.localDocuments)
          ..where((t) => t.deleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  // ---------------- Local-first writes ----------------

  Future<String> addDocument({
    required String documentType,
    required String title,
    required Map<String, dynamic> extractedFields,
    DateTime? expiryDate,
    required File imageFile,
  }) async {
    final id = _uuid.v4();
    final vaultDir = await _vaultDirectory();
    final localPath = p.join(vaultDir.path, '$id${p.extension(imageFile.path)}');
    final savedFile = await imageFile.copy(localPath);
    final fileSize = await savedFile.length();

    await _db.into(_db.localDocuments).insert(
          LocalDocumentsCompanion.insert(
            id: id,
            documentType: documentType,
            title: title,
            extractedFieldsJson: Value(jsonEncode(extractedFields)),
            expiryDate: Value(expiryDate),
            localFilePath: Value(localPath),
            hasFile: const Value(true),
            fileDirty: const Value(true),
            fileSizeBytes: Value(fileSize),
            updatedAt: DateTime.now().toUtc(),
          ),
        );
    return id;
  }

  /// Downloads and decrypts the file if it isn't already cached locally
  /// (e.g. metadata synced from another device, file never fetched here
  /// yet). Returns the local path to a plaintext file ready to display.
  Future<String> ensureLocalFile(LocalDocument doc) async {
    if (doc.localFilePath != null && await File(doc.localFilePath!).exists()) {
      return doc.localFilePath!;
    }
    final key = await _requireKey();
    final token = await _stepUp.getValidToken();

    final response = await runApiCall(
      () => _apiClient.dio.get<List<int>>(
        '/v1/documents/${doc.id}/file',
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'X-Step-Up-Token': token},
        ),
      ),
    );
    final decrypted = await _crypto.decryptBytes(key, response.data!);

    final vaultDir = await _vaultDirectory();
    final path = p.join(vaultDir.path, '${doc.id}.dec');
    await File(path).writeAsBytes(decrypted);

    await (_db.update(_db.localDocuments)..where((t) => t.id.equals(doc.id))).write(
      LocalDocumentsCompanion(localFilePath: Value(path)),
    );
    return path;
  }

  // ---------------- Sync ----------------

  Future<void>? _syncInFlight;

  /// Concurrent callers share one in-flight sync rather than racing
  /// independent push/upload/pull sequences against the same local DB and
  /// step-up token cache - same guard as FinanceRepository/BillsRepository,
  /// see BillsRepository's doc comment for the concrete race this pattern
  /// was found fixing.
  Future<void> sync() {
    return _syncInFlight ??= _doSync().whenComplete(() => _syncInFlight = null);
  }

  Future<void> _doSync() async {
    await _pushMetadata();
    await _uploadPendingFiles();
    await _pull();
  }

  Future<void> _pushMetadata() async {
    final dirty = await (_db.select(_db.localDocuments)..where((t) => t.dirty.equals(true))).get();
    if (dirty.isEmpty) return;

    final key = await _requireKey();
    final changes = <Map<String, dynamic>>[];
    for (final d in dirty) {
      changes.add({
        'entity': 'documents',
        'op': d.deleted ? 'delete' : 'create',
        'id': d.id,
        'clientUpdatedAt': d.updatedAt.toIso8601String(),
        if (!d.deleted)
          'payload': {
            'documentType': d.documentType,
            'extractedFieldsEncrypted': await _crypto.encryptToBase64(
              key,
              jsonEncode({'title': d.title, ...jsonDecode(d.extractedFieldsJson) as Map}),
            ),
            'searchTokens': <String>[],
            'expiryDate': d.expiryDate != null ? _formatDate(d.expiryDate!) : null,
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
      await (_db.update(_db.localDocuments)..where((t) => t.id.equals(id)))
          .write(const LocalDocumentsCompanion(dirty: Value(false)));
    }
  }

  Future<void> _uploadPendingFiles() async {
    final pending = await (_db.select(_db.localDocuments)
          ..where((t) => t.fileDirty.equals(true) & t.hasFile.equals(true) & t.dirty.equals(false)))
        .get();
    if (pending.isEmpty) return;

    final key = await _requireKey();
    for (final d in pending) {
      if (d.localFilePath == null) continue;
      final plaintextBytes = await File(d.localFilePath!).readAsBytes();
      final encryptedBytes = await _crypto.encryptBytes(key, plaintextBytes);
      final token = await _stepUp.getValidToken();

      await runApiCall(
        () => _apiClient.dio.put(
          '/v1/documents/${d.id}/file',
          data: encryptedBytes,
          options: Options(
            contentType: 'application/octet-stream',
            headers: {'X-Step-Up-Token': token},
          ),
        ),
      );

      await (_db.update(_db.localDocuments)..where((t) => t.id.equals(d.id)))
          .write(const LocalDocumentsCompanion(fileDirty: Value(false)));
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
        if (change['entity'] != 'documents') continue;

        final id = change['id'] as String;
        final op = change['op'] as String;
        final payload = change['payload'] as Map<String, dynamic>?;
        final updatedAt = DateTime.parse(change['updatedAt'] as String);

        if (op == 'delete') {
          await (_db.update(_db.localDocuments)..where((t) => t.id.equals(id))).write(
            LocalDocumentsCompanion(
              deleted: const Value(true),
              dirty: const Value(false),
              updatedAt: Value(updatedAt),
            ),
          );
          continue;
        }

        final fieldsJson = await _crypto.decryptFromBase64(
          key,
          payload!['extractedFieldsEncrypted'] as String,
        );
        final decoded = jsonDecode(fieldsJson) as Map<String, dynamic>;
        final title = decoded.remove('title') as String? ?? 'Untitled';
        final expiryStr = payload['expiryDate'] as String?;

        await _db.into(_db.localDocuments).insertOnConflictUpdate(
              LocalDocumentsCompanion.insert(
                id: id,
                documentType: payload['documentType'] as String,
                title: title,
                extractedFieldsJson: Value(jsonEncode(decoded)),
                expiryDate: Value(expiryStr != null ? DateTime.parse(expiryStr) : null),
                hasFile: Value(payload['hasFile'] as bool? ?? false),
                fileSizeBytes: Value(payload['fileSizeBytes'] as int?),
                updatedAt: updatedAt,
                dirty: const Value(false),
                fileDirty: const Value(false),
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
