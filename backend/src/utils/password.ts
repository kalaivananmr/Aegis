import argon2 from "argon2";

// Argon2id per docs/14-security-architecture.md §3. This hashes the login
// password server-side for authentication only - it is a separate concern
// from the client-side Master Key derivation that protects PFM/Vault
// payload encryption (that never leaves the device in usable form).
export function hashPassword(plain: string): Promise<string> {
  return argon2.hash(plain, { type: argon2.argon2id });
}

export function verifyPassword(hash: string, plain: string): Promise<boolean> {
  return argon2.verify(hash, plain);
}

export function isPasswordStrongEnough(plain: string): boolean {
  return plain.length >= 10;
}
