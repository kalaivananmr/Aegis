# Navigation Flow

## 1. Top-Level Structure

Bottom tab navigation, 5 tabs, persistent once authenticated:

```mermaid
flowchart TD
    Splash --> AuthCheck{Session valid?}
    AuthCheck -->|No| Welcome
    AuthCheck -->|Yes, but timed out| ReAuth[Biometric/PIN Re-auth]
    AuthCheck -->|Yes, active| Dashboard

    Welcome --> SignUp
    Welcome --> LogIn
    SignUp --> SMSPrimer[SMS Permission Primer - Android]
    SignUp --> BiometricSetup
    SMSPrimer --> BiometricSetup
    BiometricSetup --> PINSetup
    PINSetup --> Dashboard
    LogIn --> ReAuth
    ReAuth --> Dashboard

    Dashboard --> TabFinance[Finance Tab]
    Dashboard --> TabVault[Vault Tab]
    Dashboard --> TabBills[Bills Tab]
    Dashboard --> TabSettings[Settings Tab]
    Dashboard -.deep link.-> TxnDetail[Transaction Detail]
    Dashboard -.deep link.-> ReminderDetail[Reminder Detail]
    Dashboard -.deep link.-> DocDetail[Document Detail]
```

## 2. Module 1 — Finance Flow

```mermaid
flowchart TD
    TabFinance --> TxnList[Transactions List]
    TxnList --> UnparsedQueue[Unparsed SMS Queue]
    UnparsedQueue --> AddTxnManual[Add Transaction - prefilled]
    TxnList --> TxnDetail2[Transaction Detail/Edit]
    TxnList -->|FAB| AddTxnManual2[Add Transaction]
    TxnList --> Search1[Search Results]
    TabFinance --> Accounts
    Accounts --> AddAccount
    TabFinance --> Reports
    Reports --> ExportSheet[OS Share Sheet - PDF/Excel]
    TabFinance --> Budgets
    Budgets --> AddBudget
```

## 3. Module 2 — Vault Flow (note the mandatory re-auth gate)

```mermaid
flowchart TD
    TabVault --> VaultGate{Fresh biometric/PIN?}
    VaultGate -->|No| ReAuthModal[Step-up Re-auth Modal]
    ReAuthModal -->|Success| VaultHome
    ReAuthModal -->|Fail/Cancel| Dashboard
    VaultGate -->|Yes, within grace window| VaultHome

    VaultHome --> TypePicker[Document Type Picker]
    TypePicker --> Scan[Scan/Capture]
    Scan --> FieldReview[Field Review & Confirm]
    FieldReview --> DocDetail2[Document Detail]
    VaultHome --> DocDetail2
    VaultHome --> VaultSearch[Vault Search Results]
    DocDetail2 -->|Share/Export| ReAuthModal2[Step-up Re-auth Modal]
    ReAuthModal2 -->|Success| OSShare[OS Share Sheet]
```

## 4. Module 3 — Bills Flow

```mermaid
flowchart TD
    TabBills --> RemindersList[Reminders List]
    RemindersList -->|FAB| TypePicker2[Reminder Type Picker]
    TypePicker2 --> AddReminder[Add/Edit Reminder]
    AddReminder -->|optional link| VaultHome2[Vault: pick document]
    RemindersList --> ReminderDetail2[Reminder Detail]
    ReminderDetail2 --> AddReminder
```

## 5. Settings Flow

```mermaid
flowchart TD
    TabSettings --> SettingsHome
    SettingsHome --> ThemeLang[Theme / Language]
    SettingsHome --> NotifSettings[Notification Settings]
    SettingsHome --> BackupSettings[Backup Settings]
    SettingsHome --> DataPrivacy[Data & Privacy]
    DataPrivacy --> ExportData[Export All Data]
    DataPrivacy --> PermissionReview[Permission Review]
    DataPrivacy --> DeleteAccount[Delete Account - confirm flow]
    SettingsHome --> SecuritySettings
    SecuritySettings --> ChangePIN
    SecuritySettings --> SessionTimeout
```

## 6. Cross-Module Navigation Principles

1. **Vault is always gated**, regardless of entry point (tab tap, dashboard deep link, or a reminder's linked-document tap) — the re-auth check in §3 applies uniformly, not just via the tab.
2. **Deep links from Dashboard cards** (recent transaction, due payment, expiring document) jump directly to the relevant detail screen, bypassing the list view, to keep the "single glance → act" promise from the [Product Vision](00-product-vision.md).
3. **Back behavior:** Android hardware/gesture back and iOS swipe-back always return to the immediately previous screen in-stack; the bottom tab bar itself is not part of the back-stack (switching tabs and pressing back does not undo the tab switch).
4. **No orphaned states:** every screen reachable via forward navigation has a defined back/cancel path — enumerated per-screen in [UI Screens](07-ui-screens.md) states column where non-obvious.
