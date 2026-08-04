import { PrismaClient } from "@prisma/client";

// Single shared instance - Fastify handles the request lifecycle, Prisma
// manages its own connection pool underneath.
export const prisma = new PrismaClient();
