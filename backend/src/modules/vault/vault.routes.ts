import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db/prisma";
import { authenticate } from "../../middleware/authenticate";
import { requireStepUp } from "../../middleware/requireStepUp";
import { Errors } from "../../utils/errors";
import { blobStorage } from "../../storage";
import { env } from "../../config/env";

function documentBlobKey(userId: string, documentId: string): string {
  return `${userId}/${documentId}.enc`;
}

const accessLogSchema = z.object({
  action: z.enum(["view", "export", "share"]),
});

export async function vaultRoutes(app: FastifyInstance) {
  app.addHook("preHandler", authenticate);

  // Uploads the encrypted file blob for a document whose metadata was
  // already synced via /v1/sync/push (entity "documents"). Deliberately a
  // separate endpoint, not part of the sync payload - see
  // src/modules/sync/entities/documents.ts doc comment.
  app.put(
    "/v1/documents/:id/file",
    { preHandler: requireStepUp, bodyLimit: env.maxDocumentUploadBytes + 1024 },
    async (req, reply) => {
      const { id } = req.params as { id: string };
      const buffer = req.body as Buffer;

      if (!Buffer.isBuffer(buffer)) {
        throw Errors.validation("Request body must be application/octet-stream.");
      }
      if (buffer.length > env.maxDocumentUploadBytes) {
        throw Errors.fileTooLarge(env.maxDocumentUploadBytes);
      }

      const document = await prisma.document.findFirst({
        where: { id, userId: req.userId },
      });
      if (!document) {
        throw Errors.notFound("document");
      }

      await blobStorage.putObject(documentBlobKey(req.userId, id), buffer);

      // Raw SQL specifically to draw the next value from the *same*
      // Postgres sequence Prisma's @default(autoincrement()) uses, rather
      // than a naive `syncVersion + 1` update, which could race with a
      // concurrent metadata sync and hand out a value a client has already
      // seen (see sync.service.ts conflict-policy comment for why
      // monotonicity here matters). Values are still parameterized by
      // Prisma's tagged-template - only the static SQL text is inlined.
      await prisma.$executeRaw`
        UPDATE documents
        SET has_file = true,
            file_size_bytes = ${buffer.length},
            updated_at = now(),
            sync_version = nextval(pg_get_serial_sequence('documents', 'sync_version'))
        WHERE id = ${id} AND user_id = ${req.userId}
      `;

      reply.code(204).send();
    }
  );

  app.get("/v1/documents/:id/file", { preHandler: requireStepUp }, async (req, reply) => {
    const { id } = req.params as { id: string };

    const document = await prisma.document.findFirst({
      where: { id, userId: req.userId },
    });
    if (!document) {
      throw Errors.notFound("document");
    }
    if (!document.hasFile) {
      throw Errors.documentHasNoFile();
    }

    const buffer = await blobStorage.getObject(documentBlobKey(req.userId, id));
    if (!buffer) {
      throw Errors.documentHasNoFile();
    }

    reply.header("Content-Type", "application/octet-stream");
    reply.send(buffer);
  });

  // FR-VAULT-10: user-visible access audit trail. Not step-up-gated itself
  // (it's an append-only log of an access that already happened through a
  // gated path, or a purely local "view" of already-synced metadata) - see
  // README for the reasoning on what is/isn't server-side step-up-gated.
  app.post("/v1/documents/:id/access-log", async (req, reply) => {
    const { id } = req.params as { id: string };
    const body = accessLogSchema.parse(req.body);

    const document = await prisma.document.findFirst({
      where: { id, userId: req.userId },
    });
    if (!document) {
      throw Errors.notFound("document");
    }

    await prisma.$transaction([
      prisma.documentAccessLog.create({
        data: {
          documentId: id,
          userId: req.userId,
          deviceId: req.deviceId,
          action: body.action,
        },
      }),
      prisma.document.update({
        where: { id },
        data: { lastAccessedAt: new Date() },
      }),
    ]);

    reply.code(201).send();
  });

  app.get("/v1/documents/:id/access-log", async (req, reply) => {
    const { id } = req.params as { id: string };
    const document = await prisma.document.findFirst({
      where: { id, userId: req.userId },
    });
    if (!document) {
      throw Errors.notFound("document");
    }

    const logs = await prisma.documentAccessLog.findMany({
      where: { documentId: id },
      orderBy: { occurredAt: "desc" },
      take: 100,
    });
    reply.send({
      logs: logs.map((l) => ({
        action: l.action,
        deviceId: l.deviceId,
        occurredAt: l.occurredAt.toISOString(),
      })),
    });
  });
}
