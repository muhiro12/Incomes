# Incomes release operations

Install the [shared Apogee CLI][cli] once with SwiftPM. These instructions
use Apogee 1.10.0. The app does not pin or build the tool. Run CLI commands
from the repository root so Apogee loads [apogee.json](../apogee.json).
Check the target before each operation. Explicitly select `IOS` or `MAC_OS`
for every version operation; the root configuration keeps the existing iOS default.
Verify Incomes Mac and iOS distribution independently.

[cli]: https://github.com/muhiro12/Apogee/blob/1.10.0/README.md#shared-cli
[mcp]: https://github.com/muhiro12/Apogee/blob/1.10.0/docs/mcp.md

Xcode Cloud remains responsible for formal builds, tests, and archives.
A successful release-tool command does not qualify the app for distribution.

## Setup

Run from the repository root using the selected Xcode toolchain:

```sh
xcode-select -p
xcodebuild -version
swift --version
apogee --version
apogee doctor
apogee --help
```

### Shared MCP server

A trusted client can use the same executable via [Apogee MCP][mcp].
Register it once per client with `apogee mcp`. The shared server ignores
the working directory. For remote calls, pass only the root configuration's
`appID` as `app_id`, plus explicit `platform` and `version` for version operations.
Use absolute file paths. For example, pass the specific
`AppStore/Metadata/<version>` directory as `metadata_path`.

Check `release-status` and `read-metadata` before planning metadata updates.
Omit `apply` for a dry run. Remote writes require a server started with
`--allow-apply` and an explicit `apply: true` after reviewing the plan.
Read back the changed metadata and repeat its dry run. For a new version,
verify the release policy with `release-status`. Repeating `create-version`
fails even in a dry run. Review submission requires separate approval.

For screenshot operations, add `--progress` to show preparation and upload
stages on standard error while keeping standard output as the final JSON
result. The flag is optional and does not change the dry-run or apply boundary.

## Screenshot migration from 1.4.0

Apogee uses Apple's App Asset Library, including `IPHONE_DUO`.
Production input directories now use display classes instead of the former
`APP_*` names. For the current Incomes captures, use these directories under
each App Store locale:

| Capture target | Directory |
| --- | --- |
| iPhone | `IPHONE_DYNAMIC_ISLAND_MEDIUM_DISPLAY` |
| iPhone Duo | `IPHONE_DUO` |
| iPad | `IPAD_13_DISPLAY` |
| Apple Watch | `WATCH_SERIES_10` |

Preserve the approved image bytes and numbered order. Do not mix old and new
directory names. Apple's runtime reference data determines compatible image
dimensions and placement groups; Apogee does not resize or retarget images.
Only supplied locale/display directories are updated. Omitted directories and
empty directories do not request deletion of obsolete placements.

Start each new operation with a new private recovery directory. Legacy
`state.json` journals cannot resume Asset Library operations. The new
`asset-library-state.json` records asset and placement identities and original
order; it does not export original image bytes. Keep the approved source files
and earlier recovery records. Obsolete placements may be removed, while shared
library images remain available.

Obtain a fresh `update-screenshots --dry-run` plan before an approved `--apply`.
Placement removal or reordering also requires `--allow-destructive` and the
matching plan token. Existing images may be planned for upload again if they
lack Apogee's SHA-256 identity metadata. That writable metadata is not a
server-verified checksum: the new API has no `sourceFileChecksum`. Verification
checks processing, compatible specifications, byte counts, asset and placement
identities, readiness, and order. Inspect the entire plan before applying.

See the [screenshot guide](https://github.com/muhiro12/Apogee/blob/1.10.0/docs/screenshots.md)
for input limits, recovery, and the verification contract.

## Local metadata

Prepare release notes for the actual intended version in a private directory:

```text
<version>/
  en-US/release_notes.txt
  es-ES/release_notes.txt
  fr-FR/release_notes.txt
  ja/release_notes.txt
  zh-Hans/release_notes.txt
```

Use the locale identifiers present on the target App Store Connect version.
Xcode language identifiers such as `en`, `es`, and `fr` are not sufficient to
select App Store regions; confirm the mapping remotely before writing.

The repository's `AppStore/Metadata/` and `AppStore/Plans/` directories are
ignored. Keep version-specific input and full remote output there or in other
private storage. `apogee.json` resolves its default metadata path beside the
configuration file; an explicit CLI path resolves from the current directory.
Prefer an absolute input path for release work:

```sh
export RELEASE_METADATA_PATH="/absolute/private/path/to/intended-version"
apogee validate-metadata \
  --metadata-path "$RELEASE_METADATA_PATH" --release-notes-only
```

Validation needs no API credentials and makes no App Store Connect requests.
It validates UTF-8 input and safe paths,
not Apple's locale support, length limits, permissions, or version editability.
An empty file requests clearing a field; omit files for fields left unchanged.

Release notes are plain text. When copying a draft from chat or a Markdown
document, copy only the content inside any code block; exclude opening and
closing fences such as triple backticks and any language label. Apogee's
validation does not detect these presentation wrappers. Review every locale's
complete text in the dry-run diff, including the first and last lines, before
applying it. After publication, check the actual storefront text as well as
the App Store Connect values.

Do not copy 5.x notes into a 6.x release or create placeholder remote versions.

## Authentication

Apogee requires a team API key; individual API keys are unsupported.
An Account Holder or Admin can generate one in App Store Connect under
**Users and Access > Integrations > App Store Connect API > Team Keys**.
Select the role needed for the intended operations. Team keys can access every
app in the account; setting Incomes' app ID does not narrow that permission.
Follow Apple's [API key setup](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api/).

Download the private key once, store it outside the repository, and restrict
file access to its owner. Configure the execution shell locally:

```sh
export ASC_KEY_ID="YOUR_TEAM_KEY_ID"
export ASC_ISSUER_ID="YOUR_TEAM_ISSUER_ID"
export ASC_PRIVATE_KEY_PATH="/absolute/private/path/to/AuthKey_YOUR_TEAM_KEY_ID.p8"
```

Keep the key, credential environment files, and tokens out of Git and chat.
Apogee does not load `.env` files automatically. If using a private shell
environment file, source it in the shell running the command. Avoid shell tracing.
`ASC_PRIVATE_KEY_BASE64`, when set, overrides `ASC_PRIVATE_KEY_PATH`.

## Initial account validation

Read an existing version with the app ID and platform stated explicitly:

```sh
export RELEASE_VERSION="ACTUAL_EXISTING_VERSION"
apogee release-status \
  --app-id 1584472982 --platform IOS --version "$RELEASE_VERSION"
```

Compare the version, attached build, review submissions, release type, and
earliest release date with App Store Connect. Read the currently released version
for the baseline, and check macOS separately with `--platform MAC_OS`. Reading
status does not validate remote writes.

For the first metadata write, use an existing editable version intended for a
real release. Agree on the version, locales, and complete text, then save the
current remote values in private storage. Set `RELEASE_VERSION` explicitly:

```sh
export RELEASE_VERSION="ACTUAL_EDITABLE_VERSION"
apogee update-release-notes \
  --app-id 1584472982 --platform IOS --version "$RELEASE_VERSION" \
  --metadata-path "$RELEASE_METADATA_PATH" --dry-run
```

Review the entire diff before approving that specific update. Only then replace
`--dry-run` with `--apply`. Read the values back in App Store Connect and run a
fresh dry run; expect no differences. If an operation fails, inspect remote
state before retrying: locale writes are sequential and do not roll back.
Keep the tag, resolved SHA, toolchain, commands, results, and remaining limits
in private validation notes for the Apogee adoption handoff.

If final release copy is not ready, explicitly approved temporary text can
validate writes on the actual editable version. Record whether that text remains
or was restored, and replace any remaining temporary text before submission.
Successful metadata validation does not authorize review submission or release.

## Subsequent 6.x releases

1. Develop and commit on `develop`. Keep `main` at the latest published baseline;
   version tags identify the corresponding released source commits.
2. Verify library behavior, affected app surfaces, and relevant runtime flows.
   The current Xcode Cloud workflow starts from `develop`. Confirm its settings
   before each candidate and match local release verification to the actual
   Xcode version recorded for that candidate's Cloud build.
3. Open a pull request from `develop` into `main`, record the exact candidate
   commit, and share the release diff and its
   [compatibility review](#compatibility-review) with the owner. Wait for the
   owner's review and approval before merging. Do not create a separate
   candidate branch by default. The PR can remain open while App Store review
   is pending.
4. Use Xcode Cloud to build, test, archive, and upload that candidate. Confirm
   the source SHA, required action results, and uploaded build number in the
   Cloud build record. Apogee does not build or upload app binaries.
5. Prepare the App Store version, locales, publication timing, and any review,
   privacy, or subscription updates. Before creating a version, use
   `release-status` to read the previous published version's release type.
   Pass that type explicitly to `create-version` unless the owner has chosen
   a different option. For example, use `--release-type AFTER_APPROVAL` when
   the previous version released automatically after approval. For `SCHEDULED`,
   use the intended future date for this version with `--earliest-release-date`.
   After creation, read back the release type and any scheduled date.
   `update-version-settings` can change copyright or release policy. Both
   commands plan first and apply only when approved.
   Locale creation and review declarations stay in App Store Connect.
6. Validate metadata, inspect release status, and review/apply the intended
   metadata update. `read-metadata` exports the stored remote values, and
   `update-screenshots` plans Asset Library placements and applies an approved
   plan with private recovery storage. Attach an exact processed build through
   a separate `attach-build --dry-run`, followed by its approved `--apply`.
7. Treat `submit-for-review` as a separate release decision after all evidence
   is ready. Read `build-feedback` for the candidate build, then check the dry
   run, attached build, and publication timing before applying. Monitor with
   `release-status`. Pending review is not publication: leave the release tag,
   published GitHub Release, `main` integration, and next-version increment
   until the release is complete.
8. Confirm the intended version is available on each intended App Store platform,
   then match each platform's attached App Store Connect build to the Cloud
   source SHA. Create the version
   tag and GitHub Release for that exact released source commit. After the
   owner's PR approval, merge `develop` into `main` while preserving candidate
   ancestry and excluding later development. If `develop` has advanced beyond
   the approved candidate, avoid including that work and consult the owner when
   needed. The merge commit may have a different SHA from the release tag;
   verify its source tree matches the published candidate.
9. Once the release is complete, increment the next development version on
   `develop` using the existing version-commit convention. Keep that increment
   out of the completed release tag and `main` baseline.

### Compatibility review

Compare the previous published source tag with the exact candidate SHA, not
the moving development branch. Use the full release diff for review and start
the compatibility pass with the following narrower path inventory. Set
`released` (published tag) and `candidate` (recorded SHA) before running it:

```sh
git diff --name-status "$released" "$candidate" -- \
  ':(glob)**/Intents/**' \
  IncomesLibrary/Sources/Persistence/ \
  IncomesLibrary/Sources/Preferences/ \
  IncomesLibrary/Sources/WatchSync/ \
  IncomesLibrary/Sources/ImportExport/
```

Paths below are relative to `IncomesLibrary/Sources/` unless stated otherwise.

| Contract | Review first |
| --- | --- |
| Saved Shortcuts and App Intents | App and feature `Intents/` directories: action and entity identities, parameters, results, and observable effects. |
| Existing stores | `Persistence/IncomesSchemaV*.swift`, `IncomesSchemaMigrationPlan.swift` and container/migration code. Check the model changes they represent. |
| Saved settings | `Preferences/`: stored keys, descriptors, domains, defaults, and lifecycle/migration behavior. |
| Phone–Watch exchange | `WatchSync/`: request, reply, `ItemWire`, refresh signals, decoding and persistence behavior. |
| Portable files | `ImportExport/`: review wire and restore decisions separately, as described below. |

For `ImportExport/`, distinguish the roles without moving files:

- **Format and readers:** `IncomesFile*.swift`, in particular the codec,
  format/version definitions, value coding and older-format adapters. Look for
  removed readers as well as changed fields and encodings.
- **Restore semantics:** `ItemImport*.swift`, especially the comparer, match
  keys, merge decisions, policies, balance planner and operations. Inspect
  what records are kept, replaced or added, how they are owned, and what
  happens to saved balances. A changed restore rule can affect compatibility
  even when the serialized format is unchanged.
- **Export preparation:** `ItemExport*.swift`, including priority planning.
  Inspect whether the prepared file preserves the intended financial order;
  a refactor that leaves the output and restore behavior unchanged needs no
  separate format decision.

Review related tests under `IncomesLibrary/Tests/Default/` in
`Persistence/`, `Preferences/`, `WatchSync/`, `ImportExport/` and
`Navigation/`, and the applicable historical files and stores in
`Fixtures/`. Use the full diff to find contract changes outside the listed
paths, such as shared Item ordering, ledger ownership, routes, or dependency
updates. An unchanged path list alone does not prove compatibility.

For example, the `6.0` to `6.1` diff deletes the old file reader types
and adds an adapter for the 6.0 format; inspect the version/fixture tests to
understand the retained compatibility. The `6.2` to `6.3` diff changes the
import balance planner, export priority preparation, and Watch ordering without
a new portable-file format version. Review the shared `ItemOrdering` change
and the new import and Watch ordering tests as part of those contracts.

In the release PR, call out affected contracts, the behavioral effect for
existing data, saved shortcuts or older clients, applicable verification
(including the released baseline where relevant), and any remaining gaps.
Identify unchanged contracts only after reviewing their relevant diff. Keep
compatibility decisions distinct from ordinary internal refactors and from
successful compilation.

No operation runs automatically from an app build or Git push.
Use Apogee's [adoption guide](https://github.com/muhiro12/Apogee/blob/1.10.0/docs/adoption.md)
for command boundaries and failure recovery. After a shared CLI update, verify its published tag and installed revision,
run local metadata validation, and
check release status and a fresh metadata dry run before the next write.
