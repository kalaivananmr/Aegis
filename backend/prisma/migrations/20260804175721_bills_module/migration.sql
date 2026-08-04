-- AlterTable
ALTER TABLE "devices" ADD COLUMN     "push_token" TEXT;

-- CreateTable
CREATE TABLE "reminders" (
    "id" TEXT NOT NULL,
    "user_id" TEXT NOT NULL,
    "type" TEXT NOT NULL,
    "title_encrypted" BYTEA NOT NULL,
    "amount_estimate_encrypted" BYTEA,
    "due_rule" JSONB NOT NULL,
    "next_due_date" DATE NOT NULL,
    "lead_time_days" INTEGER[],
    "linked_document_id" TEXT,
    "status" TEXT NOT NULL DEFAULT 'unpaid',
    "last_matched_transaction_id" TEXT,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL,
    "deleted_at" TIMESTAMP(3),
    "sync_version" BIGSERIAL NOT NULL,

    CONSTRAINT "reminders_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "reminders_user_id_sync_version_idx" ON "reminders"("user_id", "sync_version");

-- CreateIndex
CREATE INDEX "reminders_user_id_next_due_date_idx" ON "reminders"("user_id", "next_due_date");

-- AddForeignKey
ALTER TABLE "reminders" ADD CONSTRAINT "reminders_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reminders" ADD CONSTRAINT "reminders_linked_document_id_fkey" FOREIGN KEY ("linked_document_id") REFERENCES "documents"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "reminders" ADD CONSTRAINT "reminders_last_matched_transaction_id_fkey" FOREIGN KEY ("last_matched_transaction_id") REFERENCES "transactions"("id") ON DELETE SET NULL ON UPDATE CASCADE;
