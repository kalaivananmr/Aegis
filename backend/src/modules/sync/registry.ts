import { accountsAdapter } from "./entities/accounts";
import { categoriesAdapter } from "./entities/categories";
import { transactionsAdapter } from "./entities/transactions";
import { budgetsAdapter } from "./entities/budgets";
import { documentsAdapter } from "./entities/documents";
import { remindersAdapter } from "./entities/reminders";
import type { EntityAdapter } from "./types";

// Every synced entity, keyed by wire name. Adding a new entity in a later
// phase means adding one adapter + one registry line - the push/pull engine
// in sync.service.ts is unchanged. (Documents' *file blob* is not synced
// this way - see src/modules/vault/vault.routes.ts.)
export const entityRegistry: Record<string, EntityAdapter<any>> = {
  accounts: accountsAdapter,
  categories: categoriesAdapter,
  transactions: transactionsAdapter,
  budgets: budgetsAdapter,
  documents: documentsAdapter,
  reminders: remindersAdapter,
};

export type EntityName = keyof typeof entityRegistry;
