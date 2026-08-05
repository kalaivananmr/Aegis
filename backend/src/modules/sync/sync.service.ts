import { ZodError } from "zod";
import { entityRegistry } from "./registry";
import type { PushChange } from "./types";

export interface PushResult {
  accepted: { entity: string; id: string }[];
  conflicts: { entity: string; id: string; reason: string }[];
  rejected: { entity: string; id: string; reason: string }[];
}

// Conflict policy: last-write-wins by clientUpdatedAt vs the server row's
// stored updatedAt, per docs/12-api-specifications.md §3. Every adapter's
// upsert() stores clientUpdatedAt itself as the row's updatedAt (not
// Prisma's @updatedAt server-write-time default) - see types.ts
// EntityAdapter.upsert doc for why: comparing a server-write-time value
// against a client-claimed value lets network latency alone flip the
// outcome for two client pushes close together, rejecting a genuinely
// newer write as stale. A cross-tenant ownership guard runs before any
// write - see types.ts RawRow / findRaw doc comment for why this can't
// just be "upsert by bare id".
export async function pushChanges(userId: string, changes: PushChange[]): Promise<PushResult> {
  const result: PushResult = { accepted: [], conflicts: [], rejected: [] };

  for (const change of changes) {
    const adapter = entityRegistry[change.entity];
    if (!adapter) {
      result.rejected.push({ entity: change.entity, id: change.id, reason: "UNKNOWN_ENTITY" });
      continue;
    }

    const clientUpdatedAt = new Date(change.clientUpdatedAt);
    if (Number.isNaN(clientUpdatedAt.getTime())) {
      result.rejected.push({ entity: change.entity, id: change.id, reason: "INVALID_TIMESTAMP" });
      continue;
    }

    const raw = await adapter.findRaw(change.id);
    if (raw && raw.userId !== userId) {
      // Either another user's row, or a system-managed row (userId null,
      // e.g. a default category) - never writable via sync.
      result.rejected.push({ entity: change.entity, id: change.id, reason: "FORBIDDEN" });
      continue;
    }

    if (change.op === "delete") {
      if (!raw) {
        // Already absent - end state matches intent, treat as success.
        result.accepted.push({ entity: change.entity, id: change.id });
        continue;
      }
      if (raw.updatedAt > clientUpdatedAt) {
        result.conflicts.push({
          entity: change.entity,
          id: change.id,
          reason: "SERVER_NEWER",
        });
        continue;
      }
      await adapter.softDelete(userId, change.id);
      result.accepted.push({ entity: change.entity, id: change.id });
      continue;
    }

    // create / update -> idempotent upsert (client-generated UUIDs make the
    // two operations equivalent from the server's point of view).
    if (raw && raw.updatedAt > clientUpdatedAt) {
      result.conflicts.push({ entity: change.entity, id: change.id, reason: "SERVER_NEWER" });
      continue;
    }

    try {
      const payload = adapter.parsePayload(change.payload);
      await adapter.upsert(userId, change.id, payload, clientUpdatedAt);
      result.accepted.push({ entity: change.entity, id: change.id });
    } catch (err) {
      const reason =
        err instanceof ZodError
          ? "VALIDATION_ERROR"
          : err instanceof Error
            ? err.message
            : "UNKNOWN_ERROR";
      result.rejected.push({ entity: change.entity, id: change.id, reason });
    }
  }

  return result;
}

export interface PullCursor {
  accounts: bigint;
  categories: bigint;
  transactions: bigint;
  budgets: bigint;
  documents: bigint;
  reminders: bigint;
}

export interface PullResultChange {
  entity: string;
  id: string;
  op: "upsert" | "delete";
  payload: Record<string, unknown> | null;
  updatedAt: string;
  syncVersion: string; // BigInt serialized as string over the wire
}

export async function pullChanges(
  userId: string,
  since: PullCursor,
  limit: number
): Promise<{ changes: PullResultChange[]; cursor: PullCursor }> {
  const changes: PullResultChange[] = [];
  const cursor: PullCursor = { ...since };

  for (const entityName of Object.keys(entityRegistry) as (keyof PullCursor)[]) {
    const adapter = entityRegistry[entityName];
    const rows = (await adapter.pullSince(userId, since[entityName], limit)) as Array<{
      id: string;
      updatedAt: Date;
      deletedAt: Date | null;
      syncVersion: bigint;
    }>;

    for (const row of rows) {
      changes.push({
        entity: entityName,
        id: row.id,
        op: row.deletedAt ? "delete" : "upsert",
        payload: row.deletedAt ? null : adapter.toWirePayload(row),
        updatedAt: row.updatedAt.toISOString(),
        syncVersion: row.syncVersion.toString(),
      });
      if (row.syncVersion > cursor[entityName]) {
        cursor[entityName] = row.syncVersion;
      }
    }
  }

  return { changes, cursor };
}
