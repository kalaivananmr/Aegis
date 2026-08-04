// Generic shape every synced entity (accounts, transactions, categories,
// budgets - see docs/12-api-specifications.md §3) implements, so the sync
// engine and routes stay entity-agnostic and new entities (Vault documents,
// reminders, later phases) can be added by writing one adapter file, not by
// touching the push/pull engine itself.

export interface OwnedRow {
  id: string;
  updatedAt: Date;
  deletedAt: Date | null;
  syncVersion: bigint;
}

export interface RawRow extends OwnedRow {
  userId: string | null;
}

export interface EntityAdapter<TPayload> {
  name: string;
  parsePayload(raw: unknown): TPayload;
  /** Converts a DB row (Buffers etc.) into a JSON-safe wire payload. */
  toWirePayload(row: unknown): Record<string, unknown>;
  findOwned(userId: string, id: string): Promise<OwnedRow | null>;
  /**
   * Looks up a row by id regardless of owner. Used only to guard against a
   * client-generated UUID colliding with a row owned by a *different* user
   * before create/update touches it - upsert-by-bare-id would otherwise
   * silently reassign/overwrite another user's data. See sync.service.ts.
   */
  findRaw(id: string): Promise<RawRow | null>;
  /** Create-or-overwrite by client-supplied id (client is offline-first and generates its own UUIDs). Caller must have already checked findRaw ownership. */
  upsert(userId: string, id: string, payload: TPayload): Promise<OwnedRow>;
  softDelete(userId: string, id: string): Promise<OwnedRow>;
  pullSince(userId: string, since: bigint, limit: number): Promise<unknown[]>;
}

export interface PushChange {
  entity: string;
  op: "create" | "update" | "delete";
  id: string;
  payload?: unknown;
  clientUpdatedAt: string; // ISO datetime
}
