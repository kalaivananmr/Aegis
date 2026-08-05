import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

// Category name/icon are intentionally NOT encrypted (docs/10-database-schema.md:
// "Categories ... Not sensitive (e.g., 'Groceries')") - only per-user custom
// categories exist here; system defaults are seeded separately with userId=null.
const payloadSchema = z.object({
  name: z.string().min(1).max(100),
  icon: z.string().max(50).nullish(),
  parentCategoryId: z.string().uuid().nullish(),
});

type CategoryPayload = z.infer<typeof payloadSchema>;

export const categoriesAdapter: EntityAdapter<CategoryPayload> = {
  name: "categories",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as { name: string; icon: string | null; parentCategoryId: string | null };
    return { name: r.name, icon: r.icon, parentCategoryId: r.parentCategoryId };
  },

  async findOwned(userId, id) {
    return prisma.category.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.category.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    const data = {
      userId,
      name: payload.name,
      icon: payload.icon ?? null,
      parentCategoryId: payload.parentCategoryId ?? null,
      deletedAt: null,
      updatedAt: clientUpdatedAt,
    };
    return prisma.category.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.category.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    // Includes shared system-default categories (userId null) alongside the
    // user's own custom ones, so a client's category picker stays complete.
    return prisma.category.findMany({
      where: {
        syncVersion: { gt: since },
        OR: [{ userId }, { userId: null }],
      },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
