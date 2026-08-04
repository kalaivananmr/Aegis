import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { authenticate } from "../../middleware/authenticate";
import { pullChanges, pushChanges, type PullCursor } from "./sync.service";
import { entityRegistry } from "./registry";

const pushSchema = z.object({
  changes: z
    .array(
      z.object({
        entity: z.string(),
        op: z.enum(["create", "update", "delete"]),
        id: z.string().uuid(),
        payload: z.unknown().optional(),
        clientUpdatedAt: z.string(),
      })
    )
    .max(500), // bounded batch size - large backlogs page across multiple pushes
});

const DEFAULT_LIMIT = 200;
const MAX_LIMIT = 500;

function parseCursorParam(raw: unknown): bigint {
  if (typeof raw !== "string") return 0n;
  try {
    const n = BigInt(raw);
    return n < 0n ? 0n : n;
  } catch {
    return 0n;
  }
}

export async function syncRoutes(app: FastifyInstance) {
  app.addHook("preHandler", authenticate);

  // docs/12-api-specifications.md §3 POST /sync/push
  app.post("/v1/sync/push", async (req, reply) => {
    const body = pushSchema.parse(req.body);
    const result = await pushChanges(req.userId, body.changes);
    reply.send(result);
  });

  // docs/12-api-specifications.md §3 GET /sync/pull?since=
  // `since` is per-entity here (sinceAccounts/sinceCategories/...) rather
  // than one global opaque cursor - each PFM entity has its own
  // auto-incrementing sync_version sequence (see prisma/schema.prisma),
  // which is simpler to reason about than maintaining one shared sequence
  // across tables. Clients persist the returned cursor object as-is.
  app.get("/v1/sync/pull", async (req, reply) => {
    const query = req.query as Record<string, string | undefined>;
    const since: PullCursor = {
      accounts: parseCursorParam(query.sinceAccounts),
      categories: parseCursorParam(query.sinceCategories),
      transactions: parseCursorParam(query.sinceTransactions),
      budgets: parseCursorParam(query.sinceBudgets),
      documents: parseCursorParam(query.sinceDocuments),
      reminders: parseCursorParam(query.sinceReminders),
    };
    const limit = Math.min(
      Math.max(Number(query.limit) || DEFAULT_LIMIT, 1),
      MAX_LIMIT
    );

    const { changes, cursor } = await pullChanges(req.userId, since, limit);
    reply.send({
      changes,
      cursor: {
        accounts: cursor.accounts.toString(),
        categories: cursor.categories.toString(),
        transactions: cursor.transactions.toString(),
        budgets: cursor.budgets.toString(),
        documents: cursor.documents.toString(),
        reminders: cursor.reminders.toString(),
      },
      entities: Object.keys(entityRegistry),
    });
  });
}
