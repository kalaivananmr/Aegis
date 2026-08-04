import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db/prisma";
import { authenticate } from "../../middleware/authenticate";
import { Errors } from "../../utils/errors";

const pushTokenSchema = z.object({
  pushToken: z.string().min(1),
});

// docs/12-api-specifications.md §6. Actual delivery (FCM/APNs calls) isn't
// wired up yet - that needs a Firebase project, an external dependency not
// yet set up, same status as real AWS deployment (see backend/README.md).
// This endpoint just persists the token so it's ready once delivery exists.
export async function notificationsRoutes(app: FastifyInstance) {
  app.addHook("preHandler", authenticate);

  app.post("/v1/devices/:deviceId/push-token", async (req, reply) => {
    const { deviceId } = req.params as { deviceId: string };
    const body = pushTokenSchema.parse(req.body);

    const device = await prisma.device.findUnique({ where: { id: deviceId } });
    if (!device || device.userId !== req.userId) {
      throw Errors.notFound("device");
    }

    await prisma.device.update({
      where: { id: deviceId },
      data: { pushToken: body.pushToken },
    });

    reply.code(204).send();
  });
}
