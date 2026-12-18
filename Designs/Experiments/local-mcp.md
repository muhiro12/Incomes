# Local MCP experiment

Can the iOS app answer local MCP calls on Apple silicon when running as
**Designed for iPad**? The probe uses the app's Swift MCP SDK and SwiftNIO
adapter and the existing IncomesLibrary balance operation. The experiment
adds no Mac Catalyst support, macOS target, helper service or distribution
configuration.

## Run an isolated check

On an Apple silicon Mac, use the selected Xcode, Python 3 and `codex` on
PATH. The development team must already be able to sign a plain iOS app
with a separate bundle ID for this Mac. From the repository root, run

```sh
python3 Tools/Experiments/LocalMCP/test_isolation.py
python3 Tools/Experiments/LocalMCP/run.py
```

The first command tests the isolation checks without installing anything.
The second builds and runs a temporary iOS sample with a hosted test.
Leave TCP port 18765 free. The test briefly opens a sample window.
Use this path for local verification. Launching the regular Incomes scheme
would retain the product's app identity, shared preferences and entitlements.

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
in use. Stateless requests share a separate server. All servers read the
same in-memory sample.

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
remains unverified. This experiment also does not qualify the shipping app,
persistent stores, cloud sync, pairing, access to real ledgers or
distribution. These remain separate product decisions.
