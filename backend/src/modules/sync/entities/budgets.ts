import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

const payloadSchema = z.object({
  categoryId: z.string().uuid(),
  period: z.enum(["monthly"]).default("monthly"),
  amountEncrypted: z.string(),
  alertThresholds: z.array(z.number().int().min(1)).default([80, 100]),
});

type BudgetPayload = z.infer<typeof payloadSchema>;

export const budgetsAdapter: EntityAdapter<BudgetPayload> = {
  name: "budgets",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as {
      categoryId: string;
      period: string;
      amountEncrypted: Buffer;
      alertThresholds: number[];
    };
    return {
      categoryId: r.categoryId,
      period: r.period,
      amountEncrypted: r.amountEncrypted.toString("base64"),
      alertThresholds: r.alertThresholds,
    };
  },

  async findOwned(userId, id) {
    return prisma.budget.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.budget.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    const category = await prisma.category.findFirst({
      where: { id: payload.categoryId, OR: [{ userId }, { userId: null }] },
    });
    if (!category) {
      throw new Error("VALIDATION: categoryId does not belong to this user");
    }

    const data = {
      userId,
      categoryId: payload.categoryId,
      period: payload.period,
      amountEncrypted: Buffer.from(payload.amountEncrypted, "base64"),
      alertThresholds: payload.alertThresholds,
      deletedAt: null,
      updatedAt: clientUpdatedAt,
    };
    return prisma.budget.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.budget.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    return prisma.budget.findMany({
      where: { userId, syncVersion: { gt: since } },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
