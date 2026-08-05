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

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'aegis.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}

@DriftDatabase(tables: [LocalAccounts, LocalCategories, LocalTransactions, SyncCursors])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;
}
