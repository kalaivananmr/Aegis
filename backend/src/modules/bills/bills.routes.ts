import type { FastifyInstance } from "fastify";
import { prisma } from "../../db/prisma";
import { authenticate } from "../../middleware/authenticate";
import { classifyDueDate } from "./bills.service";

const DEFAULT_WITHIN_DAYS = 60;
const MAX_WITHIN_DAYS = 365;

// docs/12-api-specifications.md §4 GET /reminders/due-soon. Per that doc:
// "the client also computes this locally for the Dashboard, so this
// endpoint is a cross-check/fallback, not the sole source" - its primary
// real purpose is powering the server-side push-notification scheduler
// (docs/13-system-architecture.md §7), since that has to run even when the
// app isn't open. No scheduler/worker process is wired up yet (needs a
// deployment target - see backend/README.md); this endpoint is the
// query logic that scheduler will call, exposed now so it's independently
// testable and so a client can already use it as a fallback.
export async function billsRoutes(app: FastifyInstance) {
  app.addHook("preHandler", authenticate);

  app.get("/v1/reminders/due-soon", async (req, reply) => {
    const query = req.query as { withinDays?: string };
    const withinDays = Math.min(
      Math.max(Number(query.withinDays) || DEFAULT_WITHIN_DAYS, 0),
      MAX_WITHIN_DAYS
    );

    const now = new Date();
    const horizon = new Date(now);
    horizon.setUTCDate(horizon.getUTCDate() + withinDays);

    const reminders = await prisma.reminder.findMany({
      where: {
        userId: req.userId,
        deletedAt: null,
        status: "unpaid",
        // Overdue reminders have no lower bound - a bill due last month is
        // still overdue today, not just "within the window."
        nextDueDate: { lte: horizon },
      },
      orderBy: { nextDueDate: "asc" },
    });

    const classified = reminders.map((r) => ({
      id: r.id,
      type: r.type,
      titleEncrypted: r.titleEncrypted.toString("base64"),
      amountEstimateEncrypted: r.amountEstimateEncrypted?.toString("base64") ?? null,
      nextDueDate: r.nextDueDate.toISOString().slice(0, 10),
      classification: classifyDueDate(r.nextDueDate, now),
      leadTimeDays: r.leadTimeDays,
      linkedDocumentId: r.linkedDocumentId,
    }));

    reply.send({ reminders: classified });
  });
}
