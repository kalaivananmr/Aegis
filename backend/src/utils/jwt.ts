import crypto from "node:crypto";
import jwt from "jsonwebtoken";
import { env } from "../config/env";

export interface AccessTokenPayload {
  sub: string; // userId
  deviceId: string;
}

export function signAccessToken(payload: AccessTokenPayload): string {
  return jwt.sign(payload, env.jwtAccessSecret, {
    // jsonwebtoken types expiresIn as a branded string literal union (ms
    // package's StringValue); env values are plain strings by nature.
    expiresIn: env.jwtAccessTtl as jwt.SignOptions["expiresIn"],
  });
}

export function verifyAccessToken(token: string): AccessTokenPayload {
  return jwt.verify(token, env.jwtAccessSecret) as AccessTokenPayload;
}

// Refresh tokens are high-entropy opaque strings (not JWTs) so that a stolen
// access-token-signing secret alone can't be used to mint valid refresh
// tokens. Only a hash is stored server-side (docs/14-security-architecture.md
// §3) so a DB read alone doesn't yield a usable token.
export function generateRefreshToken(): string {
  return crypto.randomBytes(48).toString("base64url");
}

export function hashRefreshToken(token: string): string {
  return crypto.createHash("sha256").update(token).digest("hex");
}

export function refreshTokenExpiryDate(): Date {
  const days = env.jwtRefreshTtlDays;
  return new Date(Date.now() + days * 24 * 60 * 60 * 1000);
}
