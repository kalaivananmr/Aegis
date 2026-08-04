import path from "node:path";
import { LocalFsBlobStorage, type BlobStorage } from "./blobStorage";

// Single place to swap in S3BlobStorage later (see blobStorage.ts doc comment).
export const blobStorage: BlobStorage = new LocalFsBlobStorage(
  path.join(__dirname, "..", "..", "storage", "documents")
);
