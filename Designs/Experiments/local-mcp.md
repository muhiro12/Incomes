# Local MCP experiment

The single Incomes app target builds a native Mac app with a loopback MCP
server. Only the macOS app links the Swift MCP SDK and SwiftNIO. Both apps
embed Widgets. Only iOS embeds Watch. The original Designed for iPad build
is a comparison point for this experiment.

## Try stdio without opening the installed app

On macOS 26 or later, with Xcode, Python 3 and `codex` on PATH, run

```sh
python3 -B Tools/Experiments/LocalMCP/test_isolation.py
python3 -B Tools/Experiments/LocalMCP/stdio_probe.py
```

The runner creates a temporary Mac app with its own bundle ID and a
command-line entry point instead of the normal app launch sequence. It
verifies the signature and sandbox and rejects shared storage, iCloud,
network entitlements and embedded extensions. It creates one temporary
Codex configuration pointing directly at the executable inside the bundle.
Two fresh Codex app-server processes use that configuration without a
bearer token, clipboard, loopback port or model turn.

Both clients discover the app's tool catalog. The sample allows only
`get_ledger_balance` and `get_all_items_count` on three in-memory items.
Separate protocol checks verify that discovery and a rejected write leave
the store unopened, both reads reuse one store, and closing stdin ends the
process. The runner removes its build and client configuration on exit.

This tests transport and startup only. Any process able to launch the
sample can read its fixtures. Access to real ledgers would require an
authorization decision in Incomes. The installed app and its HTTP grants
are unchanged.

## Check the native Mac HTTP build

Normal Debug builds share the development database with Widgets. For this
in-memory probe only, build a separate signed copy without App Group access.
Run it through the script so the app skips normal startup.

```sh
python3 Tools/Experiments/LocalMCP/test_isolation.py
probe=$(mktemp -d)
xcodebuild -project Incomes.xcodeproj -scheme Incomes -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$probe" \
  CODE_SIGN_ENTITLEMENTS= REGISTER_APP_GROUPS=NO CODE_SIGN_IDENTITY=- \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM= build
python3 Tools/Experiments/LocalMCP/native.py "$probe/Build/Products/Debug/Incomes.app"
```

Debug and Release share a bundle ID. The runner verifies the signature,
Debug display name, sandbox and signed capabilities before launching
the executable. It rejects distribution builds and App Group access in
either the host or its embedded widgets. The probe uses an in-memory preview
with three sample items and no CloudKit. Two separate Codex clients discover the catalog
and read the sample count and balance. The runner then stops its own
process and checks the port. This check requires macOS 26 or later for
the full set of intelligence tools. Normal launch leaves MCP disabled.

## Check an installed build with explicit user access

Use a native Mac build, or the previous Designed for iPad TestFlight
build 752 for comparison. This path uses
the app's current ledgers and normal sync settings. A client with the token
can read all ledger data, including through multiple calls. Only grant
access to a trusted local client.

1. Open Settings → MCP in Incomes on Mac. In build 754 and the earlier
   Designed for iPad experiment (build 752), use Settings → Advanced → Debug.
   Choose Start MCP and leave that screen open. Copy the access token.
2. From the repository root, run the command below. Paste the token at
   the hidden prompt. Avoid pasting a token into a chat or shell history.
3. Confirm that both clients discover the catalog. The flag below skips
   all tool calls. Omitting it also reads the default ledger balance.
   The check prints no financial values, requests no model turn, performs
   no edits and leaves no persistent Codex configuration.
4. Choose Stop MCP. The token also expires after ten minutes, on leaving
   the screen or when the scene enters the background. Starting again
   issues a new token. Stopping access cannot undo a committed edit or
   retrieve data already sent to a client.

```sh
python3 Tools/Experiments/LocalMCP/check.py --live --catalog-only
```

The Streamable HTTP endpoint is `http://127.0.0.1:18765/mcp`. Configure
a bearer token through the client's environment. The clipboard copy is
local to this device. While running, the app clears its unchanged copy
after one minute. The listener is off by default. The native Mac Release
build offers the same opt-in access to the current store.

The catalog covers App Intent actions and two entity searches. Supply
IDs from the current store, local dates as YYYY-MM-DD and monetary amounts
as decimal strings in the current currency. Omit the optional ledger to
use the default. Display actions show their results in the app. Navigation
can end the grant. Writes, exports, navigation and display require approval
in Incomes. An import can request a second confirmation after comparison.
The system's Shortcuts discovery settings remain unchanged. Availability
of intelligence actions depends on the OS, device and model. Calls are
serialized. Check the resulting state before retrying an interrupted write.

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
prompts. It tests the full catalog, declined writes, item changes, file
round trips, revocation and reconnection. It never installs the regular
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
