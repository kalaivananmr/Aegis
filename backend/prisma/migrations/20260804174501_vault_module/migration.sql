-- AlterTable
ALTER TABLE "devices" ADD COLUMN     "vault_public_key" BYTEA,
ADD COLUMN     "vault_public_key_algorithm" TEXT;

-- CreateTable
CREATE TABLE "step_up_challenges" (
    "id" TEXT NOT NULL,
    "device_id" TEXT NOT NULL,
    "nonce" BYTEA NOT NULL,
    "expires_at" TIMESTAMP(3) NOT NULL,
    "consumed_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "step_up_challenges_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "documents" (
    "id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "document_type" TEXT NOT NULL,
    "extracted_fields_encrypted" BYTEA NOT NULL,
    "tags_encrypted" BYTEA,
    "search_tokens" TEXT[],
    "expiry_date" DATE,
    "has_file" BOOLEAN NOT NULL DEFAULT false,
    "file_size_bytes" INTEGER,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,
    "deleted_at" TIMESTAMP(3),
    "last_accessed_at" TIMESTAMP(3),
    "sync_version" BIGSERIAL NOT NULL,

    CONSTRAINT "documents_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "document_access_log" (
    "id" TEXT NOT NULL,
    "document_id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "device_id" TEXT,
    "action" TEXT NOT NULL,
    "occurred_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "document_access_log_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "documents_user_id_sync_version_idx" ON "documents"("user_id", "sync_version");

-- CreateIndex
CREATE INDEX "documents_user_id_document_type_idx" ON "documents"("user_id", "document_type");

-- CreateIndex
CREATE INDEX "documents_user_id_expiry_date_idx" ON "documents"("user_id", "expiry_date");

-- CreateIndex
CREATE INDEX "document_access_log_document_id_occurred_at_idx" ON "document_access_log"("document_id", "occurred_at");

-- AddForeignKey
ALTER TABLE "step_up_challenges" ADD CONSTRAINT "step_up_challenges_device_id_fkey" FOREIGN KEY ("device_id") REFERENCES "devices"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "documents" ADD CONSTRAINT "documents_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "document_access_log" ADD CONSTRAINT "document_access_log_document_id_fkey" FOREIGN KEY ("document_id") REFERENCES "documents"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "document_access_log" ADD CONSTRAINT "document_access_log_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
