# Local MCP on Mac

Incomes uses the same app and ledger store for manual and MCP actions.
Only the native Mac build includes the MCP adapter. The listener is off by
default. It uses a Unix domain socket in the app sandbox and opens no TCP port.

## Set up a client

1. Open Incomes on Mac. Turn on **Settings → MCP**.
2. For Codex, copy the setup command and run it once in Terminal. It registers
   the current executable with the argument `--mcp`. Repeat setup if the app
   moves. Other clients can launch the same executable with that argument.
3. Keep Incomes running. Start or reconnect the client. Listing tools needs
   no approval. On the first tool call, check the signing identifier and
   Team ID in Incomes. Choose **Allow for 24 Hours**, **Always Allow** or
   **Don’t Allow**. Declining blocks that connection until it reconnects.
4. Revoke individual clients in **Settings → MCP**, or turn MCP off to
   disconnect all clients and forget their permissions. Quitting Incomes
   ends connections and keeps the permissions. Clients may need to reconnect
   after relaunch.

The 24 hours start at approval. Reconnecting, restarting or using a tool
does not extend that time. The first tool call after expiry asks again,
even over the same connection. Expiry does not interrupt a call already
authorized. Upgrading from a version without item editing keeps the MCP
switch but drops all prior approvals. Each client must be approved again.

An approved client can read all ledgers, create, edit and delete items,
and rename ledgers without another prompt. The ledger creation compatibility warning still applies.
Revocation cannot undo completed writes or retrieve data sent to the client.
Only allow clients you trust with all ledger data and their connected services.

Client approval does not grant a subscription. The default ledger stays
editable without the Monthly Plan. If the plan ends, existing additional
ledgers remain readable. Attempts to create or change additional ledgers
or write their items return a localized tool error (`isError: true`).
Do not retry the write against the default ledger.

## Access and lifecycle

The client starts a second instance of the same executable in stdio mode.
It only forwards bytes to the open app. It skips app startup, migrations,
CloudKit and SwiftData. Both sides check the socket peer's audit token and
code directory hash. The app checks the relay's immediate parent using
Security.framework. It requires a valid Developer ID Application signature
with hardened runtime and remembers the approved Team ID and signing
identifier locally. Debug and Release have separate sockets and permissions.
A different signing identity needs fresh approval. Unsigned clients and
some wrappers or alternative distribution channels may not work.

The identifier is chosen by the signer. Incomes does not maintain a list
of approved vendors. The check identifies the immediate parent, without
establishing who controls its pipes or directs the signed process. A program
driving an approved client can use that client's access. The sandbox does
not grant general inspection of another process's file descriptors.

Only explicitly registered, discoverable App Intents appear. Hidden
operations such as file export and applying an import are excluded.
Use IDs from the open store, local dates as YYYY-MM-DD and decimal strings
in the current currency. Omit the optional ledger to use the default.
Tool annotations inform client approval policies. The app serializes
operations. Check the resulting state before retrying an interrupted write.

### Editing an individual item

Pass the returned `id` as `item` and its matching `revision` to `update_item`
or `delete_item`. Read the record again if it changed. Supply only fields
to change. Editing a repeating entry detaches that occurrence. Deletion
removes one occurrence. Neither tool accepts a list, a scope or a change
of ledger. Both are marked destructive. Shortcuts requires system
authentication and confirmation for these two actions. MCP uses the
client grant and leaves per-call approval to the client.

## Test without opening the installed app

With Xcode, Python 3 and a Developer ID signed `codex` executable on PATH, run

```sh
python3 -B Tools/Experiments/LocalMCP/test_isolation.py
python3 -B Tools/Experiments/LocalMCP/stdio_probe.py
```

The runner builds a separate, sandboxed Mac app without app groups, iCloud,
network entitlements or extensions. It checks the signature before launch,
uses a temporary Codex home and requests no model turn. A fixture answers
approval prompts. The host seeds three in-memory items on each launch.
The test exercises discovery, denial, approval, item creation, single-item corrections and deletion, stale input, ledger
rename, the ledger warning, plan expiry on an open connection, invalidation
of previous approvals, reconnection
after host restart, expiry on an open connection using a simulated clock, revocation
on an active connection and disabling access. It also checks that a direct
Python client claiming to be Codex cannot connect. Run IDs isolate sample
permissions. An interrupted run can leave its file in the sample sandbox.

The older HTTP adapter is retained only in the following iOS experiment.

## Reproduce the original Designed for iPad experiment

On an Apple silicon Mac, use the selected Xcode, Python 3 and `codex` on
PATH. The development team must already be able to sign a plain iOS app
with a separate bundle ID for this Mac. From the repository root, run

```sh
python3 Tools/Experiments/LocalMCP/test_isolation.py
python3 Tools/Experiments/LocalMCP/run.py
python3 Tools/Experiments/LocalMCP/run.py --integration
```

The first command tests the isolation checks without installing anything.
The second builds and runs a temporary iOS sample with a hosted test.
The third uses the same identity checks and a separate entry point with
an empty in-memory store. It compiles the app sources without DEBUG,
excludes the production entry point, uses preview services and disables
remote version checks in the temporary copy. A fixture answers approval
prompts. It tests catalog discovery, declined ledger creation, item
creation and retrieval, revocation and reconnection. It never installs the regular
Incomes app. The following details describe the smaller sample.
Leave TCP port 18765 free. The test briefly opens a sample window.
Use only this disposable host for the iOS-on-Mac experiment.

- The temporary project copies only the MCP adapter, library import and
  IncomesLibrary from the app, with a dedicated SwiftUI entry point.
  The sample has no normal startup path, App Intents, widgets or Watch app.
  Without the probe argument or outside Designed for iPad it stays inactive.
- Before launch the runner checks the signed app identity
  `com.example.IncomesMCPSample`, allowed development entitlements, embedded
  components and Info.plist. App Groups, iCloud, shared keychain access,
  background modes and product URL or file registrations are excluded.
  The OS may retain the sample's own sandbox.
- The probe uses an in-memory SwiftData container with CloudKit disabled.
  It seeds three fixture items and exposes one read-only tool,
  `get_sample_ledger_balance`, using `LedgerBalanceOperations.snapshot`.
- The runner selects the Mac's Designed for iPad destination through the
  iOS project and scheme for both build and test. The test verifies
  `isiOSAppOnMac`. The runner matches the listener's PID and IPv4 loopback
  address before passing a fresh bearer token to the client.
- `check.py` exercises missing and incorrect tokens, foreign Origin and
  Host headers, malformed initialization, session retirement and deletion.
  Two separate Codex app-server processes use temporary Codex homes and
  ephemeral threads. Each must discover just the sample tool, return
  `175500` for `{"ledger":"sample"}` and reject missing, non-sample and
  extra arguments with `-32602`. No model turn is requested.
- The runner checks that the listener closes after XCTest exits and
  removes the temporary project, scheme, token and derived data.

## Session lifetime

A client may disappear without sending DELETE. Handshake clients get
separate servers and transports. The probe keeps the four most recently
opened sessions. Opening a fifth retires the oldest even if it is still
in use. Stateless requests share a separate server. All servers for a grant share its store and access checks.

## Verification and limits

With Xcode 27.3 and Codex CLI 0.177.4, the isolated app ran on macOS 27.2.1
as Designed for iPad. Both clients read the sample balance in one app
process. The rejection and session checks passed. The listener closed
when the hosted test ended.

The project and scheme matter. Passing the test-run file alone selected
the native Mac destination and failed to launch the iOS executable.
The hosted test keeps the process alive during the client checks.
In a separate check, UIKit rejected a request to close the only scene
because the sample did not support multiple scenes. The window stayed open.
Availability after closing the last window, during sleep or after wake
remains unverified. The isolated tests cannot establish the behavior of TestFlight,
production sync or the approval UI on the installed app.
