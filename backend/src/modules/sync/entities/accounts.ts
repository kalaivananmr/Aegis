import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

const payloadSchema = z.object({
  nameEncrypted: z.string(), // base64 ciphertext
  type: z.enum(["bank", "cash", "card", "credit_card"]),
  smsSenderPatternEncrypted: z.string().nullish(), // base64 ciphertext or null
  currency: z.string().length(3),
  startingBalanceEncrypted: z.string(), // base64 ciphertext
});

type AccountPayload = z.infer<typeof payloadSchema>;

export const accountsAdapter: EntityAdapter<AccountPayload> = {
  name: "accounts",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as {
      nameEncrypted: Buffer;
      type: string;
      smsSenderPatternEncrypted: Buffer | null;
      currency: string;
      startingBalanceEncrypted: Buffer;
    };
    return {
      nameEncrypted: r.nameEncrypted.toString("base64"),
      type: r.type,
      smsSenderPatternEncrypted: r.smsSenderPatternEncrypted?.toString("base64") ?? null,
      currency: r.currency,
      startingBalanceEncrypted: r.startingBalanceEncrypted.toString("base64"),
    };
  },

  async findOwned(userId, id) {
    return prisma.account.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.account.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    const data = {
      userId,
      nameEncrypted: Buffer.from(payload.nameEncrypted, "base64"),
      type: payload.type,
      smsSenderPatternEncrypted: payload.smsSenderPatternEncrypted
        ? Buffer.from(payload.smsSenderPatternEncrypted, "base64")
        : null,
      currency: payload.currency,
      startingBalanceEncrypted: Buffer.from(payload.startingBalanceEncrypted, "base64"),
      deletedAt: null,
      // Store the client's own claimed timestamp, not Prisma's @updatedAt
      // server-write-time default - see types.ts EntityAdapter.upsert doc.
      updatedAt: clientUpdatedAt,
    };
    return prisma.account.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.account.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    return prisma.account.findMany({
      where: { userId, syncVersion: { gt: since } },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
