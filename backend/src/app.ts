import Fastify from "fastify";
import { randomUUID } from "node:crypto";
import { ZodError } from "zod";
import { ApiError } from "./utils/errors";
import { authRoutes } from "./modules/auth/auth.routes";
import { syncRoutes } from "./modules/sync/sync.routes";
import { stepUpRoutes } from "./modules/vault/stepup.routes";
import { vaultRoutes } from "./modules/vault/vault.routes";
import { billsRoutes } from "./modules/bills/bills.routes";
import { notificationsRoutes } from "./modules/notifications/notifications.routes";
import { env } from "./config/env";

export function buildApp() {
  const app = Fastify({
    logger: true,
    genReqId: () => randomUUID(),
    bodyLimit: env.maxDocumentUploadBytes + 1024,
  });

  // Encrypted document blobs arrive as raw bytes, not JSON - the client has
  // already AES-256-GCM-encrypted them (docs/14-security-architecture.md);
  // this server only ever needs to move opaque bytes, never parse them.
  app.addContentTypeParser(
    "application/octet-stream",
    { parseAs: "buffer" },
    (_req, body, done) => done(null, body)
  );

  // Standard error envelope - docs/12-api-specifications.md §9.
  app.setErrorHandler((err, req, reply) => {
    if (err instanceof ApiError) {
      reply.code(err.statusCode).send({
        error: { code: err.code, message: err.message, request_id: req.id },
      });
      return;
    }
    if (err instanceof ZodError) {
      reply.code(400).send({
        error: {
          code: "VALIDATION_ERROR",
          message: err.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; "),
          request_id: req.id,
        },
      });
      return;
    }
    req.log.error(err);
    reply.code(500).send({
      error: { code: "INTERNAL_ERROR", message: "Something went wrong.", request_id: req.id },
    });
  });

  app.get("/health", async () => ({ status: "ok" }));

  app.register(authRoutes);
  app.register(syncRoutes);
  app.register(stepUpRoutes);
  app.register(vaultRoutes);
  app.register(billsRoutes);
  app.register(notificationsRoutes);

  return app;
}
