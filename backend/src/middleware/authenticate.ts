import type { FastifyReply, FastifyRequest } from "fastify";
import { verifyAccessToken } from "../utils/jwt";
import { Errors } from "../utils/errors";
import { prisma } from "../db/prisma";

declare module "fastify" {
  interface FastifyRequest {
    userId: string;
    deviceId: string;
  }
}

// Verifies the access JWT and confirms the issuing device hasn't been
// remotely revoked (FR-AUTH: "System shall support remote sign-out").
// A revoked device's still-unexpired access token would otherwise remain
// valid for up to JWT_ACCESS_TTL after revocation - checking here closes
// that window down to per-request granularity.
export async function authenticate(req: FastifyRequest, _reply: FastifyReply) {
  const header = req.headers.authorization;
  if (!header?.startsWith("Bearer ")) {
    throw Errors.unauthorized();
  }

  const token = header.slice("Bearer ".length);
  let payload;
  try {
    payload = verifyAccessToken(token);
  } catch {
    throw Errors.unauthorized();
  }

  const device = await prisma.device.findUnique({ where: { id: payload.deviceId } });
  if (!device || device.userId !== payload.sub) {
    throw Errors.unauthorized();
  }
  if (device.revokedAt) {
    throw Errors.deviceRevoked();
  }

  req.userId = payload.sub;
  req.deviceId = payload.deviceId;
}
