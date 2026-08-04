import { accountsAdapter } from "./entities/accounts";
import { categoriesAdapter } from "./entities/categories";
import { transactionsAdapter } from "./entities/transactions";
import { budgetsAdapter } from "./entities/budgets";
import type { EntityAdapter } from "./types";

// Every synced PFM entity, keyed by wire name. Adding Vault documents or
// Bill reminders in a later phase means adding one adapter + one registry
// line - the push/pull engine in sync.service.ts is unchanged.
export const entityRegistry: Record<string, EntityAdapter<any>> = {
  accounts: accountsAdapter,
  categories: categoriesAdapter,
  transactions: transactionsAdapter,
  budgets: budgetsAdapter,
};

export type EntityName = keyof typeof entityRegistry;
