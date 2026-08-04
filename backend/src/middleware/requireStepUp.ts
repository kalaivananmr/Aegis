import type { FastifyReply, FastifyRequest } from "fastify";
import { verifyStepUpToken } from "../utils/jwt";
import { Errors } from "../utils/errors";

// Gates Vault file retrieval/upload (FR-VAULT-07, API spec §5). Must run
// *after* `authenticate` - it cross-checks the step-up token's sub/deviceId
// against the already-authenticated request so a step-up token minted for
// one device/user can't be replayed against another session that happens
// to reuse the header.
export async function requireStepUp(req: FastifyRequest, _reply: FastifyReply) {
  const header = req.headers["x-step-up-token"];
  if (typeof header !== "string" || !header) {
    throw Errors.stepUpRequired();
  }

  let payload;
  try {
    payload = verifyStepUpToken(header);
  } catch {
    throw Errors.stepUpRequired();
  }

  if (payload.sub !== req.userId || payload.deviceId !== req.deviceId) {
    throw Errors.stepUpRequired();
  }
}
