# Incomes Current Product and Architecture Overview

Incomes helps users plan income and outgo against future balances. The phone
app owns the editable store, widgets read it, and the Watch receives a snapshot
from the phone. App Intents expose selected operations to Shortcuts and Siri.

The [product principles](incomes-product-principles.md) explain the planning
model and its tradeoffs ([日本語](incomes-product-principles.ja.md)).

## Current End-User Features

### 1. Item capture and creation

- Create an item with date, content, income, outgo, category, and priority.
- Create from a selected year, month, content tag, or category tag, which
  pre-fills the form contextually.
- Duplicate an existing item into a new create flow.
- Create repeating items in two ways:
  - A simple repeat count via App Intents.
  - An explicit month picker in the iPhone UI, covering the base year and the
    following year.
- Keep the base month always included in repeating schedules.
- Show live suggestion chips for content and category based on existing tags.
- Validate that content is non-empty and numeric fields are decimal-safe before
  saving.

### 2. Assisted input and on-device inference

On supported devices with Apple Intelligence available, the user can type or
paste text, or recognize text from a receipt image. Input Assistance proposes a
date, content, amounts, and category in the editable form. The user reviews and
saves the item. The inference intent is hidden from Shortcuts discovery. See
[Item input and content sharing](../Architecture/item-input-and-sharing.md).

### 3. Item editing and mutation

- Open item details from list rows and context menus.
- Edit a single item.
- When the item belongs to a repeat series, choose mutation scope:
  - this item only
  - future items in the same series
  - all items in the same series
- Delete a single item or a list selection.
- Recalculate balances from a given item onward.

### 4. Year, month, content, and category browsing

- Select a book to browse its items, periods, charts, and balances. Premium
  supports additional independent books. See [Independent ledgers](../Architecture/independent-ledgers.md).
- Show years in the main sidebar.
- Show year summary rows with:
  - item count
  - total income
  - total outgo
  - a deficit warning when any related item balance is negative
- Show months inside the selected year.
- Open a month detail screen with:
  - month item list
  - balance chart
  - income and outgo chart
  - category income and outgo breakdown
- Open a year detail screen with year-scoped charts.
- Open content-based history across years.
- Open category-based history across years.
- Delete all items belonging to a selected year or month from list swipe
  actions.

### 5. Analytics and summaries

- Calculate and persist running balance per item.
- Show a balance line and area chart.
- Show income and outgo bar charts.
- Show category donut charts separately for income and outgo.
- Show month totals in widgets through shared calculators.
- On iOS 26 and later, open Monthly Summary and select Generate Summary to request an
  on-device narrative for that month. Browsing months does not start generation.
- Monthly narrative summaries use only local data and compare the current month
  with the previous month.
- Expose the monthly summary generator through a hidden App Intent.

### 6. Search and discovery

- Present an in-app search mode from the main split view.
- Search by content tag.
- Search by category tag.
- Search by balance range.
- Search by income range.
- Search by outgo range.
- Filter tag suggestions using normalized matching, including Japanese
  kana-friendly matching in the tag predicate layer.
- Show grouped search results by month.

### 7. Notifications and reminder scheduling

- Let users enable upcoming payment and announcement notifications independently.
- Let users set a minimum outgo threshold.
- Let users choose how many days before the due date to notify.
- Let users choose the delivery time.
- Request undecided permission on entering notification settings, when a
  fetched announcement qualifies for a reminder, or two seconds after a save
  with at least ten default-book items and a schedulable payment.
- Schedule one reminder 23 hours after leaving eligible unread announcements.
  Returning cancels the reservation. A single notice opens its body while
  multiple notices open the list.
- Register upcoming payment reminders using shared planning logic.
- Send a test notification from Settings.
- Deep-link from a notification to either:
  - the specific item
  - the related month
- Maintain badge counts and remove delivered notifications during refresh.
- Show current authorization status in Settings and offer a shortcut to system
  settings when permission is denied.

### 8. Yearly duplication and bulk planning

- Offer a dedicated yearly duplication screen from Settings.
- Suggest likely source and target years based on available year tags and
  repeat-group density.
- Build a duplication plan that groups source items by repeat pattern or by
  content and category fallback.
- Skip entries that already exist in the target year when configured to do so.
- Preview:
  - group count
  - item count
  - skipped duplicate count
- Create one proposed group directly.
- Edit a proposed group before creation by opening the item form with a draft.
- Expose preview and apply flows through hidden App Intents.
- Surface a seasonal promo for yearly duplication during late-year and
  early-year months.

### 9. Tag maintenance

- Review duplicate year, month, content, and category tags, inspect their items,
  and merge a group or resolve all groups of a selected type. Unused
  classification tags can also be deleted individually.
- Same-name independent books appear in a separate Ledger section. Confirming
  a merge there combines their items and balances. The hidden
  duplicate-resolution App Intent handles classification tags only.
- Item updates and deletions clean up unused classification tags. Empty ledger
  tags persist so a book remains available after its last item is removed. The
  [March 2026 tag audit](https://github.com/muhiro12/Incomes/blob/3a0978ab8f9432ccd19c8e5e44be5a84b07929ec/Designs/Overviews/tag-phase1-audit.md)
  documents the earlier orphan-tag behavior.

### 10. Settings, subscription, and monetization

- Show subscription entry points when premium is not active.
- Use StoreKit 2 subscription state to determine premium access.
- Retain the saved iCloud choice through subscription lapses; unresolved access
  retains the last resolved Premium state.
- Configure iCloud at launch only when both that choice and saved Premium access
  are on. The open container keeps its configuration until the next launch.
- Show the saved choice separately from this session's sync configuration, and
  allow turning a retained choice off during a lapse. See
  [Subscription and iCloud](../Architecture/subscription-and-icloud.md).
- Allow currency code selection from all supported currency codes.
- Export every item to a versioned Incomes file through the system exporter.
- Import an Incomes file after reviewing its difference from the saved items,
  either directly into an empty store or by merging or replacing.
  See the [file guide](../../docs/data-import-export.md) for import modes and
  the information carried by the file.
- Show open-source license information.
- Show app version and build number.
- Show reusable TipKit education flows again on demand.
- Show Google Mobile Ads native placements when premium is not active.

### 11. Remote configuration and update gating

The phone checks the update policy before user-requested writes, including
App Intent mutations. When an update is required or its status cannot be
established, users can still read and export their records. The
[remote configuration guide](../../README.md#remote-configuration) covers
offline behavior, timed requirements, and the publisher configuration.

### 12. Shortcuts, Siri, and App Intents

- App Shortcuts open the app, create and show an item, and display recent or
  upcoming items, the current month, or its charts.
- App Intents create, update, and delete items, recalculate balances, query
  items, and open app routes. Ledger-aware actions use the default book when
  the optional ledger is omitted.
- Ledger actions list, open, create, or rename books and read saved balances.
  Import preview reports differences before a write. Paid operations check the
  same entitlement as the app.
- Backup execution, ownership recovery, and AI adapters are hidden from
  Shortcuts discovery. See [Independent ledgers](../Architecture/independent-ledgers.md)
  for the exposure and compatibility rules.

### 13. Tips, prompts, and review nudges

- Use TipKit to guide key flows such as:
  - first item creation
  - repeat item creation
  - month browsing
  - item detail usage
  - search
  - subscription
  - yearly duplication
- Request App Store review opportunistically after create or save flows and on
  foreground activation using randomized policies.

### 14. Debug and development tools

Settings > Advanced > Debug provides logs and read-only item and tag inspection.
The startup-error screen can open logs even when the database cannot be opened.
Diagnostic Mode enables detailed logs and additional item fields. Users can
inspect and export the logs. DEBUG builds also provide sample insertion
and development tools. See [Diagnostic boundaries](../Architecture/sample-data-profiles.md#diagnostic-boundaries).

## Apple Watch Features

- Show items from the default book using the same domain model as the phone.
- On launch, activate `WatchConnectivity` and request recent items from the
  phone.
- Sync a trimmed snapshot for the previous, current, and next month only.
- A successful sync replaces the local Watch mirror with that snapshot.
- Show the upcoming day of items on the main watch screen.
- Show a manual reload action.
- Show a Settings entry point.
- Inspect received items and tags in Debug in both build configurations.
- In DEBUG builds, remove sample data from the local Watch mirror.

## Widget Features

Widgets use the default book.

### Month summary widget

- Configurable for previous, current, or next month.
- Shows total income and total outgo for the selected month.
- Deep-links into the corresponding month in the app.

### Month net income widget

- Configurable for previous, current, or next month.
- Shows the net income for the selected month.
- Indicates positive or negative direction visually.
- Deep-links into the corresponding month in the app.

### Upcoming widget

- Configurable for next or previous item direction.
- Shows the date, content, and net amount of the selected item.
- Deep-links to the item when possible and falls back to the relevant month or
  home route.

## Data Model and Storage Design

### Core model

`Item` is the central financial record and currently stores:

- UTC-backed persisted date
- content
- income
- outgo
- priority
- repeat series identifier
- running balance
- derived relationships to tags

Year, year-month, content, and category tags index items for navigation and
filtering. Debug tags identify sample data. Separate ledger and default-ledger
tags record book ownership. The [ledger contract](../Architecture/independent-ledgers.md#identity-and-ownership)
covers empty books, unassigned items, and conflicting ownership.

### Persistence and sharing

- The Release SwiftData store lives in `group.com.muhiro12.Incomes`.
  Debug uses `group.com.muhiro12.Incomes.Debug` without CloudKit.
- Legacy SQLite files are migrated from the old Application Support location
  into the shared container on first launch.
- Production startup enables CloudKit when both the saved iCloud choice and
  last resolved Premium access are on. Settings shows the current session's
  configuration.
- Widgets open the shared store read-only without running migrations.
- Watch uses the same schema in an isolated in-memory store populated by
  phone snapshot payloads.

### Balance behavior

- Running balance is persisted on each item.
- Balance is recalculated from the earliest affected date after item creates,
  updates, deletes, sync replacements, and sample-data seeding.

## Architecture and design

- The [architecture guide](../Architecture/ARCHITECTURE_GUIDE.md) describes
  how financial rules are shared between the UI and App Intents, how views
  observe SwiftData, and where mutations, routing, and failures are handled.
- [Shared service design](../Architecture/shared-service-design.md) covers
  platform package adoption and where new operations and adapters belong.
- [Requirements](../../README.md#requirements) lists supported platforms and
  the additional requirements for on-device inference.
