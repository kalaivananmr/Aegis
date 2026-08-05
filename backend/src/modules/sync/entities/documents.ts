import { z } from "zod";
import { prisma } from "../../../db/prisma";
import type { EntityAdapter } from "../types";

const DOCUMENT_TYPES = [
  "aadhaar",
  "pan",
  "passport",
  "driving_licence",
  "voter_id",
  "ration_card",
  "insurance",
  "vehicle",
  "bank_detail",
  "card",
  "medical",
  "education",
  "property",
  "contact",
  "other",
] as const;

const payloadSchema = z.object({
  documentType: z.enum(DOCUMENT_TYPES),
  extractedFieldsEncrypted: z.string(), // base64 ciphertext - OCR'd fields, client-encrypted
  tagsEncrypted: z.string().nullish(), // base64 ciphertext
  searchTokens: z.array(z.string()).default([]), // blind-index HMAC tokens, not raw text - see docs/14-security-architecture.md §2.3
  expiryDate: z.string().date().nullish(), // "YYYY-MM-DD" - deliberately plaintext, see docs/10-database-schema.md
});

type DocumentPayload = z.infer<typeof payloadSchema>;

// hasFile/fileSizeBytes are intentionally absent from the payload schema and
// from the `data` object below - they're server-managed via the file
// upload endpoint (vault.routes.ts), never client-writable through sync.
// Omitting them from `data` means Prisma's update leaves them untouched.
export const documentsAdapter: EntityAdapter<DocumentPayload> = {
  name: "documents",

  parsePayload(raw) {
    return payloadSchema.parse(raw);
  },

  toWirePayload(row) {
    const r = row as {
      documentType: string;
      extractedFieldsEncrypted: Buffer;
      tagsEncrypted: Buffer | null;
      searchTokens: string[];
      expiryDate: Date | null;
      hasFile: boolean;
      fileSizeBytes: number | null;
    };
    return {
      documentType: r.documentType,
      extractedFieldsEncrypted: r.extractedFieldsEncrypted.toString("base64"),
      tagsEncrypted: r.tagsEncrypted?.toString("base64") ?? null,
      searchTokens: r.searchTokens,
      expiryDate: r.expiryDate ? r.expiryDate.toISOString().slice(0, 10) : null,
      hasFile: r.hasFile,
      fileSizeBytes: r.fileSizeBytes,
    };
  },

  async findOwned(userId, id) {
    return prisma.document.findFirst({ where: { id, userId } });
  },

  async findRaw(id) {
    return prisma.document.findUnique({ where: { id } });
  },

  async upsert(userId, id, payload, clientUpdatedAt) {
    const data = {
      userId,
      documentType: payload.documentType,
      extractedFieldsEncrypted: Buffer.from(payload.extractedFieldsEncrypted, "base64"),
      tagsEncrypted: payload.tagsEncrypted ? Buffer.from(payload.tagsEncrypted, "base64") : null,
      searchTokens: payload.searchTokens,
      expiryDate: payload.expiryDate ? new Date(payload.expiryDate) : null,
      deletedAt: null,
      updatedAt: clientUpdatedAt,
    };
    return prisma.document.upsert({
      where: { id },
      create: { id, ...data },
      update: data,
    });
  },

  async softDelete(userId, id) {
    return prisma.document.update({
      where: { id },
      data: { deletedAt: new Date() },
    });
  },

  async pullSince(userId, since, limit) {
    return prisma.document.findMany({
      where: { userId, syncVersion: { gt: since } },
      orderBy: { syncVersion: "asc" },
      take: limit,
    });
  },
};
