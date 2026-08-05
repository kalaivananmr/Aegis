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
  /**
   * Create-or-overwrite by client-supplied id (client is offline-first and
   * generates its own UUIDs). Caller must have already checked findRaw
   * ownership.
   *
   * `clientUpdatedAt` MUST be stored as the row's `updatedAt` (not left to
   * Prisma's `@updatedAt` auto-population, which stamps the SERVER's write
   * time instead). If the stored timestamp reflected server write time,
   * two client pushes close together (e.g. Bills' auto-match: create,
   * then an update seconds later) could have the *earlier* push's actual
   * server-side write land *after* the *later* push's client timestamp,
   * purely from network latency - causing the last-write-wins conflict
   * check in sync.service.ts to reject a genuinely newer write as stale.
   * Storing the client's own claimed timestamp keeps every comparison
   * apples-to-apples regardless of per-request latency.
   */
  upsert(userId: string, id: string, payload: TPayload, clientUpdatedAt: Date): Promise<OwnedRow>;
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
