# Data import and export

Use **Settings > Manage items > Export data** to take your financial records
into another tool, such as an app that can analyze JSON. One Incomes file
contains all saved Items and additional account names, including empty accounts.
You can also use **Import data** to transfer records to another device or
restore them after a mistake, without iCloud.

The architecture, versioning rules, and extension rules are described in
[Data import and export](../Designs/Architecture/data-import-export.md).

## Export

The screen summarizes all ledgers. It shows the item count, the number of
additional ledger names, and the period covered by the items. You can export
empty additional ledgers even when the item count is zero. Export is disabled
when there are neither items nor additional ledgers. Records are
captured when Export is pressed;
later changes do not modify that file, and exporting never changes items, tags,
balances, or notifications. The file is written only to a destination chosen in
the system exporter; cancelling saves nothing.

The suggested file name includes the local time and UTC offset, for example
`Incomes-Export-2026-11-23_14-05-09+0900.incomes`. If you rename the saved
file, keep the `.incomes` extension so you can select it for import. The file
contains financial records. Share it only with people and tools you trust.

This version supports files up to 32 MiB. A larger export is refused with an
error rather than writing a file the app cannot reopen; existing data is kept.

## Import

For a device transfer, import the file soon after exporting it. Future
versions of Incomes may not support older file formats. A supported file can
still be imported regardless of when it was exported.

The person chooses a file in the system picker. Incomes reads and validates the
whole file before showing anything, then compares it with the saved items.

- A file equal to the saved items reports that there is nothing to import.
- With no saved items and iCloud sync off, every item is imported directly.
- Otherwise the person chooses **Merge** or **Replace**. The screen recommends
  exporting the current data first and offers that export in place.
  - Merge keeps saved items by default. Items only in the file are added and can be
    excluded one by one. Saved and file items that share a day and description
    but differ are shown together, and the person keeps the current items,
    uses the file's items, or keeps both.
  - Replace makes the Items in the accounts covered by the file equal to its
    contents after confirmation. Other accounts are preserved. Items equal on
    both sides stay in place.
- The summary shows how many Items are added, removed, unchanged, and kept,
  together with account names that will be created or changed. Merge keeps an
  existing account name unless the person explicitly selects the file's name.
- Export records the effective currency code, including the regional currency
  for System when available. A matching file leaves the current setting intact.
  If the code differs or is missing, explicitly choose to keep the current
  currency or cancel. A supported, different code can also be adopted for all
  ledgers after import succeeds. Existing and imported amounts are never converted.
- With iCloud sync on, a warning explains that the import also changes other
  devices, and that changes not yet received from them may duplicate or
  reappear.

Export, viewing, and account selection remain available after Premium expires.
Importing changes to additional accounts requires Premium; importing a legacy
file into the default account remains available under ordinary app rules.

Import keeps the saved balances of imported Items by default. You can choose
recalculation when reviewing differences.
If saved items
have changed while the person
is reviewing, the import stops and the review is shown again. A failed import
leaves the saved items unchanged.

New items keep the file's repeat-series identifiers. Equal items already in the
store keep their current series and links. Import does not combine different
series identities; restoring into an empty store preserves the exported series.

## Errors

Import refuses, without changing data, a file that:

- is larger than 32 MiB;
- is not an Incomes file, or is damaged;
- uses a file format or schema this version of Incomes cannot read, or
  covers a selection it cannot interpret;
- contains an invalid date, amount, or repeat identifier; or
- would produce a balance the store cannot keep exactly.

## File representation

The file is UTF-8 JSON with sorted keys, and its type
`com.muhiro12.Incomes.data` conforms to `public.json`.

| Key | Meaning |
| --- | --- |
| `fileType` | `com.muhiro12.Incomes.data`. |
| `formatVersion` | File format, currently `1`. |
| `schemaVersion` | Schema used to write the records, currently `2.0.0`. |
| `exportedAt` | ISO 8601 UTC time of the export. |
| `selection` | Covered account IDs and any additional record filters. |
| `settings.currencyCode` | Effective currency code at export time, when available. |
| `ledgers` | Additional account identities and names, including empty accounts. |
| `items` | Items with their owning account IDs, in deterministic order. |

Each item has these keys:

| Key | Meaning |
| --- | --- |
| `date` | Stored calendar day as Gregorian `yyyy-MM-dd`, without a time zone. |
| `content` | Item description. |
| `income`, `outgo` | Exact decimal strings; period separator, no grouping. |
| `category` | Stored category name, or empty when absent. |
| `priority` | Display priority among items on the same day. |
| `repeatID` | Repeat-series identifier, kept on import. |
| `balance` | Optional saved running balance, retained by default on import. |

Derived year, month, and description tags are represented by their underlying
fields. Debug tags, unused tags, identifiers local to the store, subscription
and iCloud settings, and diagnostics are not written.

Current Incomes versions also read files exported by Incomes 6.0. That release
used a `format` field and declared schema `3.0.0`. Incomes 6.0 cannot read
files written with the current header. Earlier development formats are
unsupported.
Accounts with the same name stay distinct when restored to an empty store.
When importing into an existing store, Incomes first looks for a matching
ledger reference. If it finds none, it can match a unique name on both sides.
The review names those existing ledgers: choosing Replace can remove their
items. Ambiguous name matches stop the import. The file version
can change without adding fields to the SwiftData store.
