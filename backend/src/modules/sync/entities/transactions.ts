import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

const payloadSchema = z.object({
  accountId: z.string().uuid(),
  categoryId: z.string().uuid().nullish(),
  direction: z.enum(["credit", "debit"]),
  amountEncrypted: z.string(), // base64 ciphertext - server never sees the plaintext amount
  counterpartyEncrypted: z.string(),
  noteEncrypted: z.string().nullish(),
  source: z.enum(["sms", "manual", "import"]),
  occurredAt: z.string().datetime(),
  isRecurringCandidate: z.boolean().optional(),
});

type TransactionPayload = z.infer<typeof payloadSchema>;

export const transactionsAdapter: EntityAdapter<TransactionPayload> = {
  name: "transactions",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as {
      accountId: string;
      categoryId: string | null;
      direction: string;
      amountEncrypted: Buffer;
      counterpartyEncrypted: Buffer;
      noteEncrypted: Buffer | null;
      source: string;
      occurredAt: Date;
      isRecurringCandidate: boolean;
    };
    return {
      accountId: r.accountId,
      categoryId: r.categoryId,
      direction: r.direction,
      amountEncrypted: r.amountEncrypted.toString("base64"),
      counterpartyEncrypted: r.counterpartyEncrypted.toString("base64"),
      noteEncrypted: r.noteEncrypted?.toString("base64") ?? null,
      source: r.source,
      occurredAt: r.occurredAt.toISOString(),
      isRecurringCandidate: r.isRecurringCandidate,
    };
  },

  async findOwned(userId, id) {
    return prisma.transaction.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.transaction.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    // The referenced account (and category, if set) must belong to the same
    // user - otherwise a transaction could be pinned to another user's
    // account, leaking a cross-tenant relationship even though the
    // transaction's own encrypted fields stay opaque.
    const account = await prisma.account.findFirst({
      where: { id: payload.accountId, userId },
    });
    if (!account) {
      throw new Error("VALIDATION: accountId does not belong to this user");
    }
    if (payload.categoryId) {
      const category = await prisma.category.findFirst({
        where: { id: payload.categoryId, OR: [{ userId }, { userId: null }] },
      });
      if (!category) {
        throw new Error("VALIDATION: categoryId does not belong to this user");
      }
    }

    const data = {
      userId,
      accountId: payload.accountId,
      categoryId: payload.categoryId ?? null,
      direction: payload.direction,
      amountEncrypted: Buffer.from(payload.amountEncrypted, "base64"),
      counterpartyEncrypted: Buffer.from(payload.counterpartyEncrypted, "base64"),
      noteEncrypted: payload.noteEncrypted
        ? Buffer.from(payload.noteEncrypted, "base64")
        : null,
      source: payload.source,
      occurredAt: new Date(payload.occurredAt),
      isRecurringCandidate: payload.isRecurringCandidate ?? false,
      deletedAt: null,
      updatedAt: clientUpdatedAt,
    };
    return prisma.transaction.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.transaction.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    return prisma.transaction.findMany({
      where: { userId, syncVersion: { gt: since } },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
