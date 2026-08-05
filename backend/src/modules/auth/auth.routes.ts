import crypto from "node:crypto";
import type { FastifyInstance } from "fastify";
import { prisma } from "../../db/prisma";
import {
  hashPassword,
  isPasswordStrongEnough,
  verifyPassword,
} from "../../utils/password";
import {
  generateRefreshToken,
  hashRefreshToken,
  refreshTokenExpiryDate,
  signAccessToken,
} from "../../utils/jwt";
import { Errors } from "../../utils/errors";
import { authenticate } from "../../middleware/authenticate";
import {
  loginSchema,
  logoutSchema,
  refreshSchema,
  signupSchema,
} from "./auth.schemas";

async function issueSession(userId: string, platform: "android" | "ios") {
  const refreshToken = generateRefreshToken();
  const device = await prisma.device.create({
    data: {
      userId,
      platform,
      refreshTokenHash: hashRefreshToken(refreshToken),
      refreshTokenExpiresAt: refreshTokenExpiryDate(),
    },
  });
  const accessToken = signAccessToken({ sub: userId, deviceId: device.id });
  return { accessToken, refreshToken, deviceId: device.id };
}

export async function authRoutes(app: FastifyInstance) {
  // FR-AUTH-01
  app.post("/v1/auth/signup", async (req, reply) => {
    const body = signupSchema.parse(req.body);

    if (!isPasswordStrongEnough(body.password)) {
      throw Errors.weakPassword();
    }

    const existing = await prisma.user.findUnique({ where: { email: body.email } });
    if (existing) {
      throw Errors.emailTaken();
    }

    const passwordHash = await hashPassword(body.password);
    // Generated once, at signup, and never regenerated - every device the
    // user ever logs in from must derive the same encryption key from the
    // same salt + their password. See prisma/schema.prisma User.encryptionSalt.
    const encryptionSalt = crypto.randomBytes(16).toString("base64");
    const user = await prisma.user.create({
      data: { email: body.email, passwordHash, encryptionSalt },
    });

    const session = await issueSession(user.id, body.platform);
    reply.code(201).send({
      user: {
        id: user.id,
        email: user.email,
        subscriptionTier: user.subscriptionTier,
        encryptionSalt: user.encryptionSalt,
      },
      ...session,
    });
  });

  app.post("/v1/auth/login", async (req, reply) => {
    const body = loginSchema.parse(req.body);

    const user = await prisma.user.findUnique({ where: { email: body.email } });
    if (!user || !(await verifyPassword(user.passwordHash, body.password))) {
      throw Errors.invalidCredentials();
    }

    const session = await issueSession(user.id, body.platform);
    reply.send({
      user: {
        id: user.id,
        email: user.email,
        subscriptionTier: user.subscriptionTier,
        encryptionSalt: user.encryptionSalt,
      },
      ...session,
    });
  });

  // Refresh tokens are single-use and rotated on every call - if a stolen
  // refresh token is used after the legitimate client already rotated it,
  // the hash comparison fails and the device session is revoked outright
  // (a simple, effective reuse-detection strategy).
  app.post("/v1/auth/refresh", async (req, reply) => {
    const body = refreshSchema.parse(req.body);

    const device = await prisma.device.findUnique({ where: { id: body.deviceId } });
    if (!device || device.revokedAt) {
      throw Errors.invalidRefreshToken();
    }
    if (device.refreshTokenExpiresAt < new Date()) {
      throw Errors.invalidRefreshToken();
    }
    if (device.refreshTokenHash !== hashRefreshToken(body.refreshToken)) {
      await prisma.device.update({
        where: { id: device.id },
        data: { revokedAt: new Date() },
      });
      throw Errors.invalidRefreshToken();
    }

    const newRefreshToken = generateRefreshToken();
    await prisma.device.update({
      where: { id: device.id },
      data: {
        refreshTokenHash: hashRefreshToken(newRefreshToken),
        refreshTokenExpiresAt: refreshTokenExpiryDate(),
        lastSeenAt: new Date(),
      },
    });

    const accessToken = signAccessToken({ sub: device.userId, deviceId: device.id });
    reply.send({ accessToken, refreshToken: newRefreshToken, deviceId: device.id });
  });

  // FR-AUTH devices/{deviceId}/revoke - here scoped to "log out this session"
  app.post("/v1/auth/logout", { preHandler: authenticate }, async (req, reply) => {
    const body = logoutSchema.parse(req.body);
    const device = await prisma.device.findUnique({ where: { id: body.deviceId } });
    if (!device || device.userId !== req.userId) {
      throw Errors.notFound("device");
    }
    await prisma.device.update({
      where: { id: device.id },
      data: { revokedAt: new Date() },
    });
    reply.code(204).send();
  });

  // Remote sign-out of another device, from Security Settings.
  app.post(
    "/v1/auth/devices/:deviceId/revoke",
    { preHandler: authenticate },
    async (req, reply) => {
      const { deviceId } = req.params as { deviceId: string };
      const device = await prisma.device.findUnique({ where: { id: deviceId } });
      if (!device || device.userId !== req.userId) {
        throw Errors.notFound("device");
      }
      await prisma.device.update({
        where: { id: device.id },
        data: { revokedAt: new Date() },
      });
      reply.code(204).send();
    }
  );
}
