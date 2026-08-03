# Low-Fidelity Wireframes

ASCII wireframes for the highest-traffic screens, per [UI Screens](07-ui-screens.md). These specify layout/hierarchy only — no visual design (color, type, spacing) is implied. Use these as the brief for a high-fidelity design tool (Figma) pass before development.

## Dashboard

```
┌─────────────────────────────────┐
│  Aegis            🔔  👤        │
├─────────────────────────────────┤
│  ┌───────────────────────────┐  │
│  │ Total Balance              │  │
│  │ ₹1,24,500                  │  │
│  │ Income ₹85,000 Exp ₹42,300 │  │
│  │ Saved this month ₹42,700   │  │
│  └───────────────────────────┘  │
│  ┌─────────────┐┌─────────────┐ │
│  │ Upcoming     ││ Expiring    │ │
│  │ Bills (3)    ││ Docs (1)    │ │
│  │ Electricity  ││ Passport    │ │
│  │  due in 2d   ││  30d left   │ │
│  └─────────────┘└─────────────┘ │
│  ┌───────────────────────────┐  │
│  │ Spending this month  [▼M] │  │
│  │   ▁▃▅▇▆▃▂  (category bars)│  │
│  └───────────────────────────┘  │
│  Recent Transactions      See all│
│  • Swiggy          -₹450   Today│
│  • Salary        +₹85,000  1 Aug│
│  • Netflix          -₹649  1 Aug│
├─────────────────────────────────┤
│  [Home][Finance][Vault][Bills][⚙]│
└─────────────────────────────────┘
```

## Finance — Transactions List

```
┌─────────────────────────────────┐
│  ← Transactions          🔍  ⚗  │  (⚗ = filter)
├─────────────────────────────────┤
│  ⚠ 2 unparsed SMS — review  >   │  (banner, only if queue non-empty)
├─────────────────────────────────┤
│  TODAY                          │
│  🍔 Swiggy          -₹450       │
│     Food & Dining · SMS         │
│  ⛽ HP Petrol       -₹1,200      │
│     Transport · SMS             │
│  YESTERDAY                      │
│  🛒 BigBasket       -₹2,340     │
│     Groceries · Manual          │
├─────────────────────────────────┤
│  [Home][Finance][Vault][Bills][⚙]│
│                            (+)   │  (FAB, add manual txn)
└─────────────────────────────────┘
```

## Finance — Add Transaction (Manual)

```
┌─────────────────────────────────┐
│  ✕ Add Transaction        Save  │
├─────────────────────────────────┤
│         ₹  [  1 2 5 0  ]        │
│                                  │
│  Type:   ( Expense ) ( Income )  │
│  Category:  [ Food & Dining  ▾] │
│  Account:   [ HDFC •••4521   ▾] │
│  Date:      [ Today          ▾] │
│  Note:      [ optional            ]│
│                                  │
│  ┌───────────────────────────┐  │
│  │ 1  2  3                    │  │
│  │ 4  5  6      (number pad)  │  │
│  │ 7  8  9                    │  │
│  │ .  0  ⌫                    │  │
│  └───────────────────────────┘  │
└─────────────────────────────────┘
```

## Vault — Re-Auth Gate (modal, blocking)

```
┌─────────────────────────────────┐
│                                  │
│            🔒                   │
│      Unlock your Vault          │
│  Your documents need a fresh    │
│  check every time, even if the  │
│  app is already open.           │
│                                  │
│      [ Use Face ID ]            │
│      [ Enter PIN instead ]      │
│                                  │
│           Cancel                │
└─────────────────────────────────┘
```

## Vault — Home

```
┌─────────────────────────────────┐
│  Vault                    🔍    │
├─────────────────────────────────┤
│  [Identity] [Insurance] [Vehicle]│
│  [Financial][Medical]  [Property]│
│  [Education][Contacts]           │
├─────────────────────────────────┤
│  Recent                          │
│  📄 Aadhaar Card      Added 2d   │
│  📄 Car Insurance     Added 5d   │
│  📄 PAN Card          Added 1w   │
├─────────────────────────────────┤
│  [Home][Finance][Vault][Bills][⚙]│
│                            (+)   │
└─────────────────────────────────┘
```

## Vault — Field Review & Confirm (post-OCR)

```
┌─────────────────────────────────┐
│  ✕ Confirm Details        Save  │
├─────────────────────────────────┤
│  [ scanned image thumbnail ]    │
│                                  │
│  Document Type: Aadhaar Card    │
│  Number:   [ 1234 5678 9012 ]   │
│  ⚠ Doesn't match expected format│
│  Name:     [ Priya Sharma     ] │
│  DOB:      [ 12/04/1996       ] │
│  Expiry:   ( n/a for this type )│
│  Tags:     [ identity, personal ]│
└─────────────────────────────────┘
```

## Bills — Reminders List

```
┌─────────────────────────────────┐
│  Bills & Reminders               │
├─────────────────────────────────┤
│  OVERDUE                         │
│  🔴 Water Bill      -2 days      │
│  DUE SOON                        │
│  🟡 Electricity     due in 2d    │
│  🟡 Netflix         due in 4d    │
│  UPCOMING                        │
│  ⚪ Home Loan EMI    due 5 Sep   │
│     ✓ auto-matched last month    │
├─────────────────────────────────┤
│  [Home][Finance][Vault][Bills][⚙]│
│                            (+)   │
└─────────────────────────────────┘
```

## Notes for the High-Fidelity Design Pass

- Empty states (see [UI Screens](07-ui-screens.md)) are not wireframed individually here — apply the pattern: icon + one-line explanation + single primary CTA, consistently across all lists.
- The Vault re-auth modal must be visually distinct from a normal screen (e.g., full-bleed, no visible app chrome behind it) to reinforce that this is a security boundary, not routine navigation friction.
- Charts (dashboard spending, reports) should follow a consistent, accessible color system — see [dataviz guidance] to be applied during high-fidelity design, ensuring category colors are distinguishable and consistent across dashboard, reports, and budget screens.
