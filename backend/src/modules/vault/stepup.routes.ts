import crypto from "node:crypto";
import type { FastifyInstance } from "fastify";
import { z } from "zod";
import { prisma } from "../../db/prisma";
import { authenticate } from "../../middleware/authenticate";
import { Errors } from "../../utils/errors";
import { signStepUpToken } from "../../utils/jwt";

const registerKeySchema = z.object({
  publicKey: z.string(), // base64 SPKI DER
  algorithm: z.literal("ed25519"),
});

const verifySchema = z.object({
  challengeId: z.string().uuid(),
  signature: z.string(), // base64
});

const CHALLENGE_TTL_MS = 2 * 60 * 1000;

export async function stepUpRoutes(app: FastifyInstance) {
  app.addHook("preHandler", authenticate);

  // Registers this device's Vault step-up public key. Called once per
  // device, right after the client generates a keypair in the OS Secure
  // Enclave/Keystore (private key non-exportable). Not itself a sensitive
  // operation - a public key alone grants nothing; it only becomes
  // meaningful once paired with a signature over a server-issued challenge.
  app.post("/v1/devices/me/vault-key", async (req, reply) => {
    const body = registerKeySchema.parse(req.body);

    let keyBuffer: Buffer;
    try {
      keyBuffer = Buffer.from(body.publicKey, "base64");
      const keyObject = crypto.createPublicKey({
        key: keyBuffer,
        format: "der",
        type: "spki",
      });
      if (keyObject.asymmetricKeyType !== "ed25519") {
        throw new Error("not ed25519");
      }
    } catch {
      throw Errors.validation("publicKey must be a valid Ed25519 SPKI DER key, base64-encoded.");
    }

    await prisma.device.update({
      where: { id: req.deviceId },
      data: { vaultPublicKey: keyBuffer, vaultPublicKeyAlgorithm: body.algorithm },
    });

    reply.code(204).send();
  });

  app.post("/v1/auth/step-up/challenge", async (req, reply) => {
    const device = await prisma.device.findUnique({ where: { id: req.deviceId } });
    if (!device?.vaultPublicKey) {
      throw Errors.deviceKeyNotRegistered();
    }

    const nonce = crypto.randomBytes(32);
    const challenge = await prisma.stepUpChallenge.create({
      data: {
        deviceId: req.deviceId,
        nonce,
        expiresAt: new Date(Date.now() + CHALLENGE_TTL_MS),
      },
    });

    reply.send({ challengeId: challenge.id, nonce: nonce.toString("base64") });
  });

  app.post("/v1/auth/step-up/verify", async (req, reply) => {
    const body = verifySchema.parse(req.body);

    const challenge = await prisma.stepUpChallenge.findUnique({
      where: { id: body.challengeId },
    });
    if (
      !challenge ||
      challenge.deviceId !== req.deviceId ||
      challenge.consumedAt ||
      challenge.expiresAt < new Date()
    ) {
      throw Errors.challengeInvalid();
    }

    const device = await prisma.device.findUnique({ where: { id: req.deviceId } });
    if (!device?.vaultPublicKey) {
      throw Errors.deviceKeyNotRegistered();
    }

    const publicKey = crypto.createPublicKey({
      key: device.vaultPublicKey,
      format: "der",
      type: "spki",
    });
    const signatureValid = crypto.verify(
      null,
      challenge.nonce,
      publicKey,
      Buffer.from(body.signature, "base64")
    );

    if (!signatureValid) {
      throw Errors.signatureInvalid();
    }

    // Single-use: consume immediately so a captured signature can't be
    // replayed to mint a second step-up token.
    await prisma.stepUpChallenge.update({
      where: { id: challenge.id },
      data: { consumedAt: new Date() },
    });

    const stepUpToken = signStepUpToken({ sub: req.userId, deviceId: req.deviceId });
    reply.send({ stepUpToken, expiresIn: 300 });
  });
}
