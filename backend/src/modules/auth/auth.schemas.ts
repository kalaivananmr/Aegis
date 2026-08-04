import { z } from "zod";

export const signupSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
  platform: z.enum(["android", "ios"]),
});

export const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
  platform: z.enum(["android", "ios"]),
});

export const refreshSchema = z.object({
  refreshToken: z.string().min(1),
  deviceId: z.string().uuid(),
});

export const logoutSchema = z.object({
  deviceId: z.string().uuid(),
});
