import Fastify from "fastify";
import { randomUUID } from "node:crypto";
import { ZodError } from "zod";
import { ApiError } from "./utils/errors";
import { authRoutes } from "./modules/auth/auth.routes";
import { syncRoutes } from "./modules/sync/sync.routes";

export function buildApp() {
  const app = Fastify({ logger: true, genReqId: () => randomUUID() });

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

  return app;
}
