import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

const REMINDER_TYPES = [
  "credit_card",
  "loan_emi",
  "electricity",
  "water",
  "gas",
  "internet",
  "mobile_recharge",
  "insurance",
  "school_fees",
  "rent",
  "property_tax",
  "vehicle_insurance",
  "vehicle_service",
  "passport_renewal",
  "dl_renewal",
  "investment",
  "other",
] as const;

const dueRuleSchema = z.object({
  freq: z.enum(["once", "weekly", "monthly", "quarterly", "annually", "custom"]),
  nextDueDate: z.string().date(), // "YYYY-MM-DD" - the anchor this schedule currently points at
  intervalDays: z.number().int().positive().nullish(), // only meaningful for freq="custom"
  dayOfMonth: z.number().int().min(1).max(31).nullish(),
});

// NOTE on FR-BILL-04 (auto-match a transaction to a reminder): matching
// requires comparing a reminder's title/amount against a transaction's
// counterparty/amount - both of which are client-encrypted and never
// decrypted server-side. So the match itself is computed ON-DEVICE by the
// client (which holds the decryption keys); this server only stores the
// *result* the client already determined (status + lastMatchedTransactionId),
// exactly like any other field. There is no server-side matching logic to
// build here, by design - see docs/14-security-architecture.md's
// on-device-first principle.
const payloadSchema = z.object({
  type: z.enum(REMINDER_TYPES),
  titleEncrypted: z.string(), // base64 ciphertext
  amountEstimateEncrypted: z.string().nullish(), // base64 ciphertext
  dueRule: dueRuleSchema,
  leadTimeDays: z.array(z.number().int().min(0)).default([30, 7, 1]),
  linkedDocumentId: z.string().uuid().nullish(),
  status: z.enum(["unpaid", "paid"]).default("unpaid"),
  lastMatchedTransactionId: z.string().uuid().nullish(),
});

type ReminderPayload = z.infer<typeof payloadSchema>;

export const remindersAdapter: EntityAdapter<ReminderPayload> = {
  name: "reminders",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as {
      type: string;
      titleEncrypted: Buffer;
      amountEstimateEncrypted: Buffer | null;
      dueRule: unknown;
      leadTimeDays: number[];
      linkedDocumentId: string | null;
      status: string;
      lastMatchedTransactionId: string | null;
    };
    return {
      type: r.type,
      titleEncrypted: r.titleEncrypted.toString("base64"),
      amountEstimateEncrypted: r.amountEstimateEncrypted?.toString("base64") ?? null,
      dueRule: r.dueRule,
      leadTimeDays: r.leadTimeDays,
      linkedDocumentId: r.linkedDocumentId,
      status: r.status,
      lastMatchedTransactionId: r.lastMatchedTransactionId,
    };
  },

  async findOwned(userId, id) {
    return prisma.reminder.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.reminder.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    if (payload.linkedDocumentId) {
      const doc = await prisma.document.findFirst({
        where: { id: payload.linkedDocumentId, userId },
      });
      if (!doc) {
        throw new Error("VALIDATION: linkedDocumentId does not belong to this user");
      }
    }
    if (payload.lastMatchedTransactionId) {
      const txn = await prisma.transaction.findFirst({
        where: { id: payload.lastMatchedTransactionId, userId },
      });
      if (!txn) {
        throw new Error("VALIDATION: lastMatchedTransactionId does not belong to this user");
      }
    }

    const data = {
      userId,
      type: payload.type,
      titleEncrypted: Buffer.from(payload.titleEncrypted, "base64"),
      amountEstimateEncrypted: payload.amountEstimateEncrypted
        ? Buffer.from(payload.amountEstimateEncrypted, "base64")
        : null,
      dueRule: payload.dueRule,
      nextDueDate: new Date(payload.dueRule.nextDueDate),
      leadTimeDays: payload.leadTimeDays,
      linkedDocumentId: payload.linkedDocumentId ?? null,
      status: payload.status,
      lastMatchedTransactionId: payload.lastMatchedTransactionId ?? null,
      deletedAt: null,
      updatedAt: clientUpdatedAt,
    };
    return prisma.reminder.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.reminder.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    return prisma.reminder.findMany({
      where: { userId, syncVersion: { gt: since } },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
