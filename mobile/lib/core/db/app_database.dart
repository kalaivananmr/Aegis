import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

/// Local-first source of truth (docs/13-system-architecture.md: "Local
/// SQLite is the source of truth for the UI at all times"). Every screen
/// reads from here, not directly from the network - the sync layer
/// (features/finance/data/finance_sync_service.dart) is what reconciles
/// this with the backend, not the UI.
///
/// Deliberately PLAINTEXT locally, unlike the encrypted payloads that go
/// over the wire (core/crypto/CryptoService). The device itself is the
/// trust boundary here (app-level PIN/biometric lock, OS sandboxing);
/// field-level encryption specifically protects data the SERVER stores,
/// per docs/14-security-architecture.md's zero-knowledge model. Whole-
/// database-at-rest encryption (e.g. SQLCipher) would be a reasonable
/// defense-in-depth addition later, but is a separate initiative from
/// what this table design is solving for right now.
class LocalAccounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // bank | cash | card | credit_card
  TextColumn get currency => text()();
  IntColumn get startingBalanceMinor => integer().withDefault(const Constant(0))();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  // True = created/edited locally and not yet confirmed pushed to the
  // backend. Cleared by FinanceSyncService after a successful push.
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalCategories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get icon => text().nullable()();
  TextColumn get parentCategoryId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class LocalTransactions extends Table {
  TextColumn get id => text()();
  TextColumn get accountId => text()();
  TextColumn get categoryId => text().nullable()();
  TextColumn get direction => text()(); // credit | debit
  IntColumn get amountMinor => integer()();
  TextColumn get counterparty => text()();
  TextColumn get note => text().nullable()();
  TextColumn get source => text()(); // sms | manual | import
  DateTimeColumn get occurredAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One row per synced entity ("accounts", "categories", "transactions", ...)
/// tracking the last-seen backend sync_version, per the per-entity-cursor
/// pull protocol in backend/src/modules/sync/sync.routes.ts.
class SyncCursors extends Table {
  TextColumn get entity => text()();
  TextColumn get cursor => text().withDefault(const Constant('0'))();

  @override
  Set<Column> get primaryKey => {entity};
}

/// Module 2 (Vault) metadata. `extractedFieldsJson` holds whatever the user
/// typed in the manual-entry form (docs/03-prd.md's documented OCR-failure
/// fallback path) - real OCR (ML Kit) is a follow-up, not built this pass,
/// see mobile/README.md. `localFilePath` points at the plaintext image file
/// this device captured (see class doc comment on why local storage is
/// plaintext); the file is only ever encrypted at the moment it's uploaded
/// (VaultRepository), matching the field-encryption-only-on-the-wire model
/// used for Finance.
class LocalDocuments extends Table {
  TextColumn get id => text()();
  TextColumn get documentType => text()();
  TextColumn get title => text()();
  TextColumn get extractedFieldsJson => text().withDefault(const Constant('{}'))();
  DateTimeColumn get expiryDate => dateTime().nullable()();
  TextColumn get localFilePath => text().nullable()();
  BoolColumn get hasFile => boolean().withDefault(const Constant(false))();
  // Separate from `dirty` (metadata) because the file upload is a distinct
  // step-up-gated endpoint (PUT /v1/documents/:id/file), not part of the
  // regular sync push - see VaultRepository.
  BoolColumn get fileDirty => boolean().withDefault(const Constant(false))();
  IntColumn get fileSizeBytes => integer().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

/// Module 3 (Bills) reminders. `nextDueDate` is denormalized out of
/// `dueRuleJson` (which holds freq/intervalDays/dayOfMonth) for the same
/// reason the backend does it (backend/prisma/schema.prisma Reminder model):
/// classification (overdue/due_today/upcoming) and sorting need it directly
/// queryable, and it's not sensitive data anyway - see docs/10-database-
/// schema.md's design-tension note, mirrored here.
///
/// `status` only ever holds "unpaid"/"paid" - the *paid* determination
/// comes from BillsRepository's on-device auto-match against decrypted
/// local transactions (see its doc comment for why that can't run on the
/// server), never from the backend.
class LocalReminders extends Table {
  TextColumn get id => text()();
  TextColumn get type => text()();
  TextColumn get title => text()();
  IntColumn get amountEstimateMinor => integer().nullable()();
  TextColumn get dueRuleJson => text()();
  DateTimeColumn get nextDueDate => dateTime()();
  TextColumn get leadTimeDaysJson => text().withDefault(const Constant('[7,1]'))();
  TextColumn get linkedDocumentId => text().nullable()();
  TextColumn get status => text().withDefault(const Constant('unpaid'))(); // unpaid | paid
  TextColumn get lastMatchedTransactionId => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get deleted => boolean().withDefault(const Constant(false))();
  BoolColumn get dirty => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {id};
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'aegis.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

@DriftDatabase(
  tables: [
    LocalAccounts,
    LocalCategories,
    LocalTransactions,
    SyncCursors,
    LocalDocuments,
    LocalReminders,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  // Drift's default DateTime storage is a Unix-seconds INTEGER, which
  // truncates sub-second precision. That's exactly what broke Bills'
  // auto-match: a reminder pushed twice within the same wall-clock second
  // (initial create, then the auto-match update moments later) could read
  // back a `updatedAt` with its milliseconds zeroed out, making the
  // client's genuinely-later write compare as *older* than the server's
  // own full-precision `now()` - the backend's last-write-wins conflict
  // check then rejected the real update as stale. Storing as ISO8601 TEXT
  // keeps full precision (and is unambiguously UTC), fixing this.
  @override
  DriftDatabaseOptions get options => const DriftDatabaseOptions(storeDateTimeAsText: true);

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) => m.createAll(),
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(localDocuments);
          }
          if (from < 3) {
            await m.createTable(localReminders);
          }
          if (from < 4) {
            // storeDateTimeAsText changes the underlying SQL column type
            // for every DateTime column (INTEGER -> TEXT) - a structural
            // change, not just a runtime setting. No production data
            // exists yet to preserve, so a full recreate is the simplest
            // correct migration pre-launch.
            for (final table in allTables) {
              await m.deleteTable(table.actualTableName);
            }
            await m.createAll();
          }
        },
      );
}
