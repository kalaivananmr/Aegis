export type DueClassification = "overdue" | "due_today" | "upcoming";

// Pure date-math, deliberately separated from the route handler so it's
// unit-testable without a database. Both bounds are UTC-date-only
// comparisons - reminders' `nextDueDate` is a plain SQL DATE (see
// prisma/schema.prisma), not a timestamp, so there's no timezone-of-day
// ambiguity to worry about here (the ambiguity that *does* exist - what
// "today" means in the user's local timezone vs the server's - is the
// client's problem to resolve before it ever sets nextDueDate; the server
// just compares dates as given).
export function classifyDueDate(nextDueDate: Date, referenceDate: Date): DueClassification {
  const due = toUtcDateOnly(nextDueDate);
  const today = toUtcDateOnly(referenceDate);

  if (due.getTime() < today.getTime()) return "overdue";
  if (due.getTime() === today.getTime()) return "due_today";
  return "upcoming";
}

function toUtcDateOnly(date: Date): Date {
  return new Date(Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()));
}
