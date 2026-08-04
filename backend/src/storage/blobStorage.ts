// Storage abstraction for Vault encrypted file blobs. The blobs are already
// client-side AES-256-GCM ciphertext (docs/14-security-architecture.md) by
// the time they reach here - this layer just needs to persist and return
// opaque bytes reliably. LocalFsBlobStorage is the dev/local stand-in for
// docs/13-system-architecture.md's S3 target; swap the export in
// src/storage/index.ts for an S3BlobStorage once real AWS access exists -
// nothing else in the codebase needs to change, callers only depend on
// this interface.

export interface BlobStorage {
  putObject(key: string, data: Buffer): Promise<void>;
  getObject(key: string): Promise<Buffer | null>;
  deleteObject(key: string): Promise<void>;
}

import { promises as fs } from "node:fs";
import path from "node:path";

export class LocalFsBlobStorage implements BlobStorage {
  constructor(private readonly rootDir: string) {}

  private resolvePath(key: string): string {
    // Reject any key that could escape rootDir via traversal - keys are
    // server-generated (see vault.routes.ts), never taken verbatim from a
    // client request, but this guard costs nothing and removes the class
    // of bug entirely.
    const normalized = path.normalize(key);
    if (normalized.startsWith("..") || path.isAbsolute(normalized)) {
      throw new Error(`Refusing unsafe blob storage key: ${key}`);
    }
    return path.join(this.rootDir, normalized);
  }

  async putObject(key: string, data: Buffer): Promise<void> {
    const filePath = this.resolvePath(key);
    await fs.mkdir(path.dirname(filePath), { recursive: true });
    await fs.writeFile(filePath, data);
  }

  async getObject(key: string): Promise<Buffer | null> {
    try {
      return await fs.readFile(this.resolvePath(key));
    } catch (err) {
      if ((err as NodeJS.ErrnoException).code === "ENOENT") return null;
      throw err;
    }
  }

  async deleteObject(key: string): Promise<void> {
    try {
      await fs.unlink(this.resolvePath(key));
    } catch (err) {
      if ((err as NodeJS.ErrnoException).code !== "ENOENT") throw err;
    }
  }
}
