# Shared Service Design

## Purpose

This document describes the boundary between the shared implementation and the
delivery surfaces in Incomes. It explains where new code should live when the
same business use case must work across the iOS app, App Intents, Apple Watch,
and widgets.

## Core Principles

- `IncomesLibrary` is the behavioral source of truth for the product.
- Public business use cases that delivery surfaces call are exposed through
  `*Operations` facades.
- `Incomes` owns SwiftUI presentation and adapters for Apple frameworks.
- `AppIntent` types are adapters, not a second domain layer.
- Views keep presentation state and navigation, but reusable business decisions
  and mutations belong in shared operations.
- Delivery surfaces should be able to fail visually or operationally without
  invalidating the domain behavior covered by `IncomesLibrary` tests.
- `IncomesLibrary` remains a single module unless there is a stronger reason
  than code organization alone.
- Thin targets here are responsibility-thin. They may still contain UI shells,
  lifecycle wiring, and framework adapters so long as reusable rules stay in
  `IncomesLibrary`.

## Responsibility Boundaries

<!-- markdownlint-disable MD013 -->

| Concern | Lives in | Examples |
| --- | --- | --- |
| Business operations | `IncomesLibrary` | `Item*Operations`, `Tag*Operations`, `ItemSummaryOperations`, `YearlyItemDuplication*Operations`, `WidgetEntryOperations`, `WatchSyncOperations`, `UpcomingPaymentOperations`, `SettingsStatusOperations`, `DataMaintenanceOperations` |
| Library collaborators and contracts | `IncomesLibrary` | `Item`, `Tag`, predicates, calculators, builders, planners, loaders, parsers, codecs, route contracts, wire payloads, snapshot models |
| Apple framework adapters | `Incomes` | `ItemInferenceService`, `NotificationService`, App Intent types, deep-link routing, StoreKit, ads |
| App-side platform support | `Incomes/Sources/Platform` | `IncomesPlatformEnvironmentFactory`, `MHAppRuntimeBootstrap` assembly, `MHAppRoutePipeline<IncomesRoute>` assembly, `IncomesRouteBridge`, `MHReviewFlow` policy helpers, Foundation Models availability helpers, WidgetKit reload helpers, preference access helpers, App Group route store, pasteboard helpers, WatchConnectivity phone bridge |
| Watch and widget surfaces | `Watch`, `Widgets` | WatchConnectivity transport, widget timeline providers, target-local screen state, entry presentation |
| Presentation orchestration | `Incomes` | SwiftUI views, navigation state, form state, app workflows in `App/Workflows`, item mutation coordinators in `Features/Item/Mutation`, and settings coordinators in `Features/Settings` |

<!-- markdownlint-enable MD013 -->

## MHPlatform Adoption

- `Incomes` is the intentional `MHPlatform` umbrella adopter.
- `IncomesLibrary` adopts `MHPlatformCore` and must not depend on the
  full `MHPlatform` umbrella. Its separate `MHFilePackage` dependency supplies
  the suggested filename stem used by Settings and Shortcuts for flat Incomes files.
- `Watch` intentionally stays on the narrower `MHPreferences` and
  `MHPreferencesUI` products.
- `Widgets` intentionally stay off direct MHPlatform package adoption.
- This repository intentionally uses the MHPlatform 1.x semver range
  `1.25.0..<2.0.0` for consent-managed ads, retained verified purchase
  identifiers, shared announcement retention, and opt-in diagnostic logging.
- One `MHAnnouncementStore` retains the last feed across app windows for up to
  24 hours. The installed app language takes precedence when choosing a region.
- Native ad placements choose `MHNativeAdLayout.compact` or `.media`. The ad
  view takes the proposed row width and its natural height; the app owns the
  surrounding list section, padding, and any frame constraints.
- iOS requests network ads only when `canDisplayAds` allows it. The iOS
  adapter uses GoogleMobileAdsWrapper directly to distinguish load failures
  from loading or a temporarily collapsed row. Settings offers SDK privacy
  options when required.
- A list can designate one placement for a bundled promotion. macOS shows
  only these promotions. On iOS the placement chooses a promotion with a
  probability of 10% per view identity, or falls back to one when network
  ads are unavailable or fail. Pending consent leaves the placement empty.
  Promotions use local assets and do not track impressions or clicks.
- App and Watch startup run `IncomesPreferenceLifecycle.runSynchronously`
  before preference consumers. Its cleanup allowlist covers every
  app-owned standard-domain key, including both log snapshot slots, plus the
  exact keys StoreKit writes to that domain. The app supplies current
  `MHAdsConsentStorage` descriptors before cleanup; the library stays independent
  of the advertising SDK.
- `MHAppVersionComparison.numericStringsRequireUpdate` preserves the existing
  ledger-migration version ordering independently of typed remote-update policy.
- `RemoteUpdateOperations` shares scheduled update evidence between UI and
  mutation entry points. It delegates storage, preparation, and operation checks
  to `MHRemoteUpdateController`, whose standard configuration lookup uses
  `MHRemoteConfig`. First-operation restoration is package-owned. The observable
  adapter retains one `MHRemoteUpdateEvaluation` and derives its decision from
  that same instant; app logs include the reason and evidence freshness. Invalid
  setup stays unavailable and blocks writes; preview environments explicitly
  disable fetching and enforcement.
- `IncomesMutationWorkflow` checks configured update requirements before phone
  UI and App Intent mutations and their success effects. Startup migration,
  automatic CloudKit delivery, preferences, and the Watch's local mirror remain
  separate. Read/export routes do not require write permission.
- `IncomesRemoteUpdateConfiguration` selects MHAppConfig's `incomes/app.json`
  HTTPS Raw endpoint and uses the package's default publication reference.
  `features.remoteUpdate` carries the baseline and additional timed requirements
  in the common envelope. The package selects the strictest active minimum and
  isolates update-section failures from unrelated feature payloads; the app adds
  no plan-selection or older-reader fallback layer.
  No publisher renewal is needed; accepted fetch evidence has a 30-day offline
  lifetime, separate from 24-hour publication evidence. Restoring or reusing a
  response never manufactures new freshness. The legacy endpoint remains for
  already-distributed apps, and this client has no legacy-fetch fallback.

## MHDesign Adoption

- `Incomes`, `Watch`, and `Widgets` adopt only the `MHDesign` product from
  MHUI 2.7 or later.
- The app keeps native SwiftUI containers and its existing presentation styles.
  The `mhPresentation(.plain)` option applies to themed MHUI components.
  Native lists and forms already use system styling without that dependency.
- Every surface reads `MHDesignMetrics.standard`, the shared eight-point
  baseline, from the environment default. The app does not pin earlier
  package values; review affected layouts when MHDesign changes that baseline.

See the [library sources](../../IncomesLibrary/Sources) for available operations and wire types.

## Placement Rules

1. If an operation defines product behavior, add or extend a library
   `*Operations` facade first.
2. If an operation depends on Apple-only frameworks, keep it in `Incomes` and
   make it call library APIs.
3. If a view, intent, widget, or watch target starts calling helper
   collaborators or recreating date parsing, duplicate resolution, yearly
   duplication planning, or mutation rules, treat that as a missing operation.
4. Keep platform-specific types out of `IncomesLibrary`. Convert them at the
   boundary into library models or value types.
5. Shared serialization contracts used by multiple targets belong in
   `IncomesLibrary`, even when transport happens through Apple-only APIs such as
   WatchConnectivity.
6. Treat hidden intents as acceptable when the capability is useful but the
   shortcut should not be broadly discoverable.
7. If glue code is app-only but reused by multiple app entry points, factor it
   into `Incomes/Sources/Platform` instead of moving it into
   `IncomesLibrary`.

The [testing boundary](ARCHITECTURE_GUIDE.md#testing-boundary) describes how to
cover shared rules and verify adapters. The [adapter responsibilities](ARCHITECTURE_GUIDE.md#adapter-responsibilities)
section covers navigation, notifications, mutation follow-ups, and Watch sync.

## Examples

- `MonthlySummaryGenerator` calls Foundation Models in the app.
  `MonthlySummaryOperations` owns deterministic context, prompts, and fallback
  summaries in the library.
- `IncomesIntentRouteStore` transfers pending URLs from App Intents through the
  App Group. The app route pipeline consumes them.
- `IncomesWidgetReloader` turns shared mutation hints into WidgetKit timeline
  reloads. The shared library can describe this effect without importing WidgetKit.

## Refactoring Heuristic

When a business rule is duplicated, the default fix is to move the rule into
`IncomesLibrary` and expose it through `*Operations` rather than duplicating it
in another view, intent, or target.
When the duplicated code is still Apple-framework glue, the default fix is to
extract it into `Incomes/Sources/Platform`.
