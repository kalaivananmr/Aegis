/*
  Warnings:

  - Added the required column `encryption_salt` to the `users` table without a default value. This is not possible if the table is not empty.

*/
-- AlterTable
ALTER TABLE "users" ADD COLUMN     "encryption_salt" TEXT NOT NULL;
