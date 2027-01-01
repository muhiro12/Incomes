# Incomes

## Branches and release review

Use `develop` for daily development. Keep agent review and the documented
verification checks in the daily workflow. `main` tracks the released baseline.
Before shipping, open a pull request from `develop` into `main`, share the release
diff with the owner, and record the exact candidate commit. Wait for the owner's
review and approval before merging; do not create a separate candidate branch
by default. After publication, merge only the reviewed, released candidate.
If `develop` has advanced, avoid including later work and consult the owner when
needed. Preserve commit ancestry so the next release comparison starts from the
previous released candidate.

## Overview

Incomes is a budget planner for looking ahead at future balances and deciding
how to use your money. Planned income and expenses form the basis of that
outlook; recurring items, balance charts, and month/year views help users keep
their plan current across iPhone, Apple Watch, and widgets.

The app uses SwiftUI and stores data with SwiftData in a shared app
group container, optionally syncs through CloudKit, and layers on StoreKit 2
subscriptions, Google Mobile Ads, App Intents, and on-device input assistance.

[Download on the App Store](https://apps.apple.com/app/id1584472982)

## Targets

- **Incomes** – one SwiftUI app target for iOS, iPadOS and native macOS. It drives the end-to-end experience with SwiftUI
  views, SwiftData, and on-device services such as notifications, ads, and App
  Intents.
- **Watch** – a watchOS companion that mirrors upcoming payments, settings, and
  read-only diagnostics while staying in sync with the phone via
  WatchConnectivity snapshots.
- **Widgets** – one WidgetKit bundle for iOS, iPadOS and macOS that surfaces
  balances, upcoming transactions, and monthly breakdowns.
- **Share Extension** – an iOS and iPadOS text-only entry point for reviewing
  a new item, choosing its book, and confirming a save through the shared
  item operations. The host owns store migration and CloudKit sync.
- **IncomesLibrary** – the shared domain layer containing the SwiftData models,
  balance calculator, notification planner, and sync payloads used by every
  target.

## Feature highlights

- Plan recurring income and outgo, preview future balances, search past
  items, and set reminders for upcoming payments. Independent books keep
  their own items and balances. See [Independent ledgers](Designs/Architecture/independent-ledgers.md).
- Enter an item by hand or review a draft from text or a receipt. On supported
  devices, Apple Intelligence also generates monthly summaries. See
  [Item input and content sharing](Designs/Architecture/item-input-and-sharing.md).
- Open a book, create items, check a balance, or preview an import from
  Shortcuts. Existing shortcuts use the default book when no ledger is supplied.
- Export and restore items with a review of the changes before import. See the
  [file guide](docs/data-import-export.md).
- Premium users can choose iCloud sync. That choice survives a subscription
  lapse. The app applies it with saved Premium access at the next launch. See
  [Subscription and iCloud](Designs/Architecture/subscription-and-icloud.md).

See the [product overview](Designs/Overviews/incomes-current-overview.md) for
the feature inventory across the app, Watch, widgets, and App Intents.

## Architecture records

- [Product and design principles](Designs/Overviews/incomes-product-principles.md)
  explain the budget-planning purpose and model tradeoffs
  ([日本語](Designs/Overviews/incomes-product-principles.ja.md)).
- The [architecture guide](Designs/Architecture/ARCHITECTURE_GUIDE.md) describes
  shared finance rules, live SwiftData reads, target responsibilities, and where
  to test a change.
- [Sample data and diagnostics](Designs/Architecture/sample-data-profiles.md)
  covers the separate DEBUG store, preview profiles, and the diagnostic tools
  available in Release.

## Platform package posture

[Shared service design](Designs/Architecture/shared-service-design.md#mhplatform-adoption)
records the platform products used by each target and the app's UI dependencies.

- The app opts into MHPlatform's consent-managed ads and exposes privacy
  options in Settings when required by the SDK. Startup cleanup preserves the
  SDK's current consent keys. AdMob Privacy & messaging configuration remains
  publisher-owned; local verification does not confirm live account setup.
  Debug builds accept `INCOMES_ADS_CONSENT_DEBUG_GEOGRAPHY=eea`,
  `regulatedUSState`, or `other` for regional consent checks on test devices.
  Debug uses Google's sample AdMob app ID and cannot verify the published
  Incomes consent message. Distribution builds ignore this environment
  variable and keep the production AdMob app ID.
- The standard update controller uses `MHRemoteConfig` through the existing
  umbrellas to fetch and validate the shared MHAppConfig document. Update policy
  owns only `features.remoteUpdate`. The same fetch supplies in-app announcements.
- Ledger migration retains its existing numeric-string comparison through
  `MHAppVersionComparison`; adopting typed remote-update versions does not
  change migration ordering.

## Requirements

- Xcode 27 or later to read the JSON project configuration. The current
  [format qualification](Designs/Architecture/xcode-project-format.md)
  uses Xcode 27.2 RC (27B48). Match local release verification to the actual
  toolchain used for the release candidate; project-format compatibility alone
  does not qualify a toolchain for release.
- The app and widgets deploy to iOS 18 or later. The watchOS companion
  deploys to watchOS 11 or later. The native Mac build requires macOS 15 or later.
- An Apple Developer account configured for App Groups, iCloud, StoreKit 2,
  notifications, and ads.
- A device or simulator running iOS 26 or later with Foundation Models support
  for on-device inference features.

## Setup

Follow these steps to run a local build:

1. Clone the repository, check out `develop`, and open the project directory.
   Release tags preserve the corresponding published baselines.
2. Update bundle identifiers and the app group constant to match your
   provisioning profile if you are not using the production identifiers.
3. If you are shipping a fork with your own identifiers, update
   `IncomesLibrary/Sources/Persistence/AppGroup.swift`,
   `Incomes/Configurations/Incomes.entitlements`,
   `Incomes/Configurations/IncomesMac.entitlements`,
   `Incomes/Configurations/IncomesDebug.entitlements`,
   `Watch/Configurations/Watch.entitlements`,
   `Widgets/Configurations/Widgets.entitlements`, and
   `Incomes/Sources/Platform/IncomesMonetizationConfiguration.swift`.
4. Open `Incomes.xcodeproj` in Xcode, select the **Incomes** scheme, and run on
   an iOS 18 or later simulator or device. Use an iOS 26 or later destination
   when testing Foundation Models features. Enable the **Watch** and
   **Widgets** schemes if you want to test the companion experiences.

### Debug and Release

Choose the **Incomes** scheme and **Debug** for local development. Select
**My Mac** for the native Mac app. **Incomes Debug** installs alongside
Incomes. Sign each target for its own bundle ID and the matching App Group.

| Target | Debug | Release |
| --- | --- | --- |
| App | `com.muhiro12.Incomes.Debug` | `com.muhiro12.Incomes` |
| Widgets | `com.muhiro12.Incomes.Debug.Widgets` | `com.muhiro12.Incomes.Widgets` |
| Watch | `com.muhiro12.Incomes.Debug.Watch` | `com.muhiro12.Incomes.Watch` |
| Share Extension | `com.muhiro12.Incomes.Debug.ShareExtension` | `com.muhiro12.Incomes.ShareExtension` |
| App Group | `group.com.muhiro12.Incomes.Debug` | `group.com.muhiro12.Incomes` |

Debug uses local [sample data](Designs/Architecture/sample-data-profiles.md),
test ads and `incomes-debug://` links. It has no iCloud, push, associated
domains or StoreKit purchases. Widgets read only their own group's store.
Only the iOS target embeds Watch and Share Extension. Only the native Mac app includes
[local MCP](Designs/Experiments/local-mcp.md). Use the executable inside
`Incomes Debug.app` to connect to the development sandbox on Mac. The
setup command registers `incomes-debug` separately from `incomes`.

Reserve TestFlight and App Store Connect for Release. A local Release run
or profiling session can access real data. Do not use it for fixture tests.
Signing a distribution archive and validating the upgrade from Designed for
iPad require separate qualification.

### Remote configuration

Debug skips the production update policy and announcement feed.
Release fetches the shared
[MHAppConfig document](https://github.com/muhiro12/MHAppConfig/blob/main/incomes/app.json)
through its HTTPS Raw URL in `IncomesRemoteUpdateConfiguration`. The common
envelope validates the app identity and selects `features.remoteUpdate`.
The update feature requires an explicit `schemaVersion` of `1`.
The policy preserves the existing minimum version of `5.0`, with an empty
`scheduledRequirements` list until a future release decision is made.

An unchanged static policy requires no publisher expiry, scheduled workflow,
or periodic commit. Edit the update feature and increase its revision only when
the release decision changes. Keep the baseline in `requirement` when adding
timed plans to `scheduledRequirements`. The controller applies the highest
currently active minimum and reevaluates activation and end times before writes.
Ending a plan leaves other active requirements in force. Full cancellation needs
explicit `requirement: null` and an empty plan list, with a higher revision.

The standard controller uses the Incomes Store ID and the package's default
publication reference without a fixed country code. It automatically isolates
update-section validation from unrelated features in the shared document;
an invalid update section cannot renew evidence or authorize writes. No
app-owned plan selector, feature recovery registry, or older-reader fallback
is needed.

`prepare()` runs at startup and foreground entry. Only a validated network fetch
renews policy evidence, with up to 30 days of offline reuse. App Store publication
evidence has its separate 24-hour lifetime. Storage is source-scoped in
Application Support. By default, missing, incompatible, or expired evidence
blocks protected writes, and invalid setup never falls back to the old endpoint.
Settings includes a dedicated Offline Editing screen explaining its benefit and
data risks. Explicit confirmation enables a device-local exception for unavailable
update evidence. Confirmed required updates still block while the evidence remains
valid. Unreceived or expired requirements can be bypassed; even one write may cause
data problems that a later update cannot repair. Developer-provided data repair
or recovery is not offered for this exception. The setting defaults to off and
does not disable refreshes or change iCloud sync. It is read again before each
mutation, including headless App Intents. The controller
restores retained evidence on the first operation check, so a background App
Intent can use still-valid permission offline without an app-owned preparation
flag. Read-only evaluations expose one decision, reason, revision, active minimum,
and evidence freshness; logs use the same diagnostic instant as the decision.
Controller instances and processes coordinate revision-checked shared evidence
through the configured store. Previews and isolated environments disable fetching
and update enforcement.

Phone UI and App Intents check immediately before user-requested item, ledger,
and tag mutations, balance recalculation, import, yearly duplication, and data
maintenance. Rejection skips the mutation and success effects. Browsing, export,
retry, and the Store route remain available. Startup data migration, automatic
CloudKit delivery, and the Watch's local mirror are outside this user-operation
gate. Existing binaries are not retroactively protected.

The old `.config.json` remains compatible with already-distributed app versions.
It is not fetched by this integration and must not be replaced with the new wire
format. Forks must configure their own endpoint, Store ID, and app identity.

Use the package's [configuration and update contract](https://github.com/muhiro12/MHPlatform/blob/1.25.0/Designs/Architecture/remote-update.md)
for deployment, plan changes, postponement, and explicit cancellation.

### In-app announcements

After a compatible app release, publish localized notices under
`features.announcements` in the existing Incomes configuration. The next
successful startup or foreground fetch delivers them. Open **Settings >
Announcements** to read active notices in publication order. The Settings
button indicates when there are unread notices. On iOS 26 and later its badge
shows the unread count. The Announcements row also shows this count. Each
notice is marked as read on this device when its body becomes visible. It can
still be read again while active. A successful fetch removes read IDs withdrawn
from the configuration. Fetch and validation failures preserve read history.
Subscribers and free users see the same feed.

Settings > Push notification settings has independent choices for upcoming
payments and announcements. The iOS in-app notification settings action opens
this same screen. Both choices default to on. On upgrade, a previous
payment notification opt-out also initializes announcements to off. Denying
iOS permission shows both choices as off while preserving them for later.
Opening notification settings requests undecided permission immediately.
Saving an item can request it after two seconds when the default book has at
least ten items and a schedulable payment. This takes priority over a review
request for that save.

An eligible unread announcement can also request permission while the app is
active. Leaving with unread announcements schedules one local reminder for
23 hours later. Each notice must be visible both at departure and at delivery
under the last fetched publication, including its 24-hour freshness limit.
Returning cancels the reservation. A device that has not fetched a notice
cannot schedule it. Each ID is reminded at most once per device. Tapping a
single notice opens its body if still active; multiple notices open the list.
Viewing a body is what marks it as read.

Use the [MHPlatform announcement format](https://github.com/muhiro12/MHPlatform/blob/1.25.0/Designs/Architecture/announcements.md)
for localized plain text, stable IDs, optional UTC start/end times, and app
version bounds. Validate the document with `mh-validate-remote-config
--announcements` before publication. For a subscription price notice, supply
the confirmed effective date and terms for the intended audience. Language
selection is independent of the customer's App Store storefront.

A valid empty feed, a missing section, or an invalid section clears the
display. On a network failure the app can show its last observation for up to
24 hours in the same process. It checks publication windows while the app is
open, at minute granularity. Notice publication is independent of the update
policy revision, StoreKit pricing, and permission to edit records.

## Build and Test

See [Xcode project format](Designs/Architecture/xcode-project-format.md) for
configuration compatibility, conversion qualification, and rollback.

Use Xcode and the active Xcode-native integration for Apple build, test, run,
Simulator, runtime logs, Preview rendering, screenshots, and live UI inspection.
Xcode Cloud owns formal CI builds, tests, and archives.

Before changing Xcode selection, record the original scheme and destination,
switch only to discovered values, and end sessions or runs started solely for
verification. Restore the original scheme first, rediscover its destinations,
restore the original destination, and confirm the selection. Report failed
restoration.

The remaining helper scripts in `ci_scripts/` are intentionally small. Direct
entrypoints live in `ci_scripts/tasks/`, shared shell helpers live in
`ci_scripts/lib/`, and `ci_scripts/ci_post_clone.sh` is reserved for external
post-clone CI setup.

- `bash ci_scripts/tasks/check_environment.sh --profile <swiftlint|rules>`
  diagnoses missing local prerequisites before running the retained scripts.
- `bash ci_scripts/tasks/format_swift.sh` is the explicit SwiftLint autofix
  step to run after Swift edits.
- `bash ci_scripts/tasks/lint_swift.sh` runs the project-managed SwiftLint
  binary without requiring a separately installed `swiftlint` command.
- `bash ci_scripts/tasks/check_repository_rules.sh` runs SwiftLint plus the
  repository-specific static architecture checks that are not naturally covered
  by the Xcode-native integration.
- Release UI smoke auditing uses live Simulator evidence. Use the
  [release UI smoke audit guide](Designs/Architecture/release-ui-smoke-audit.md)
  when a release or UI-sensitive change needs live Simulator evidence.

SwiftLint is resolved from the `SimplyDanny/SwiftLintPlugins` package declared
in `Incomes.xcodeproj`. The repository scripts do not require a separately
installed `swiftlint` binary on your `PATH`.

After Swift edits, run the formatter and then the repository checks.
Both commands check their prerequisites automatically.

```sh
bash ci_scripts/tasks/format_swift.sh
bash ci_scripts/tasks/check_repository_rules.sh
```

Choose verification by the changed boundary and resolve actions from the
active integration's tool inventory:

- Shared-library logic, model, or test changes: run the `IncomesLibrary`
  scheme's tests on a discovered iOS Simulator.
- Public library APIs, `*Operations`, shared sync or wire contracts, SwiftData
  schema, or adapter-facing contracts: also build the `Incomes` consumer scheme.
- App compile checks: build `Incomes` on a discovered iOS Simulator.
- Widgets changes: build `Widgets` on a discovered iOS Simulator and macOS.
- Watch changes: build `Watch` on a discovered watchOS Simulator. Product
  linkage changes also need an `Incomes` embedding build; paired-device
  delivery remains separate runtime evidence.
- Runtime or UI-sensitive changes: add a targeted run and runtime-log review,
  with Preview, live UI, or screenshot evidence appropriate to the change.

Before pushing, review the results of the applicable checks and inspect the
outgoing commits and their destination. A standard clone supports this workflow
without a Git hook, a private receipt, or a manual receipt comparison.

Runtime and UI checks require signed App Group entitlements at launch. Do not
disable signing for these checks; `CODE_SIGNING_ALLOWED=NO` is limited to
compile-only builds. Library tests, surface builds, and runtime/UI evidence
prove different boundaries.

Follow the repository SwiftLint configuration and existing Swift source style.
Markdown follows the [markdownlint rules](https://github.com/DavidAnson/markdownlint/blob/main/doc/Rules.md).

Helper scripts may write disposable cache data under `.build/ci/shared/`.

The lint and format scripts run the project's registered SwiftLint binary on
tracked Swift files and non-ignored untracked Swift files. An explicit
`CI_SWIFTLINT_BIN` must match an artifact in those configured package roots.
Missing resolution or tool mismatches are incomplete verification, not a reason
to install another linter. Boundary searches likewise distinguish no matches
from failed or unavailable searches.

### SDK mismatch during test linking

If package tests report a macOS sysroot while targeting iOS Simulator, inspect
the actual link command and the build service's `SDKROOT` environment first.
A host macOS SDK can reach Clang even when Swift's `-sdk` points to the correct
Simulator SDK. This was reproduced with Xcode 27.2; it does not require changing
the package's supported platforms or suppressing the warning. See the
[Swift compiler discussion](https://forums.swift.org/t/getting-incompatible-sysroot-warning-when-compiling-for-ios-with-sdk-and-target-set/80584).

When the native integration retains that environment and cannot override it,
use the selected Xcode's executable directly with `SDKROOT` removed for this
invocation. Replace the destination placeholder with the app's discovered
Simulator UUID:

```sh
env -u SDKROOT "$(xcode-select -p)/usr/bin/xcodebuild" \
  -project Incomes.xcodeproj -scheme IncomesLibrary \
  -destination 'platform=iOS Simulator,id=<discovered-simulator-uuid>' test
```

This is a scoped fallback, not a change to the running native build service.
Verify that the affected test bundles actually relink and inspect their
diagnostics; a cached build alone does not demonstrate that the warning is gone.

### App Intents extraction in package tests

With Xcode 27.2, both generated library test bundles report
`Metadata extraction skipped, no AppIntents.framework dependency found`.
`IncomesLibrary`, its tests, and their current dependencies contain no App Intents;
these diagnostics do not indicate missing metadata in the app's Shortcuts.

For the library-only command-line fallback, skip the unnecessary extraction task
with `LM_SKIP_METADATA_EXTRACTION=YES`. Swift Build checks this setting before
[creating the metadata tasks](https://github.com/swiftlang/swift-build/blob/9222a8ade22dead4273fa5f10d3550a988e6c094/Sources/SWBApplePlatform/AppIntentsMetadataTaskProducer.swift).
Keep these build products separate from normal app builds:

```sh
env -u SDKROOT "$(xcode-select -p)/usr/bin/xcodebuild" \
  -project Incomes.xcodeproj -scheme IncomesLibrary \
  -destination 'platform=iOS Simulator,id=<discovered-simulator-uuid>' \
  -derivedDataPath /tmp/incomes-library-tests-no-appintents \
  LM_SKIP_METADATA_EXTRACTION=YES test
```

This invocation-wide override is limited to the library scheme. Do not apply it
to app, widget, watch, or archive builds, which need App Intents metadata.
Reassess it if the library or its dependencies start defining App Intents.
The native integration tools cannot currently override settings for these generated
SwiftPM test targets, so its unmodified test builds may still emit the warnings.
Do not add an unused AppIntents dependency or suppress all extractor warnings
to make those builds quiet.

## Release operations

Use the shared Apogee CLI or its MCP server for [release operations](AppStore/README.md).
The root `apogee.json` identifies Incomes; explicitly select iOS or macOS.
No app target links Apogee. The shared CLI validates metadata, inspects release
status and TestFlight feedback, and supports reviewed version, metadata, screenshot,
build-attachment and submission operations.

Xcode Cloud continues to own formal builds, tests, archives, and binary upload.
The current workflow starts from `develop`. Before each candidate, confirm its
settings and the source commit, action results, uploaded build, and actual Xcode
version in the build record. Match that toolchain locally. Follow the
[release procedure](AppStore/README.md#subsequent-6x-releases) to connect the
published App Store build, release tag, GitHub Release, and owner-reviewed
`develop`-to-`main` PR without including later development.
Apogee creates App Store versions and changes publication policy only through
explicit, reviewed operations, and never builds or uploads binaries.

## Useful links

- [App Store](https://apps.apple.com/app/id1584472982)
- [Privacy Policy](.github/pages/privacy.md)
