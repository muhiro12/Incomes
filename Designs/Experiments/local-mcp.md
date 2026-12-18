# Local MCP experiment

This branch tests whether the existing iPhone/iPad target can own a local
MCP endpoint when running as Designed for iPad on Apple silicon. It adds
neither a Mac target nor a dependency on Shortcuts.

- The server only starts in Debug, on Mac, and when launched explicitly
  with `--incomes-local-mcp-probe`. Normal startup is unchanged.
- The probe bypasses normal store startup. It uses an in-memory SwiftData
  container seeded with the existing minimal fixture. It does not use
  the production or Debug database, iCloud, or a real ledger.
- Swift MCP SDK implements the protocol. SwiftNIO binds to
  `127.0.0.1:18765` and serves `/mcp`. All accepted requests require a
  per-launch bearer token. The sole tool reads the fixture through
  `LedgerBalanceOperations`; it cannot write or recalculate balances.
- Packaging the adapter and enabling listeners are distinct decisions.
  Nothing here requires that a future iPhone/iPad build discard the
  adapter. There is no phone listener in this experiment. A release
  would need explicit decisions about pairing, lifecycle, scope and
  permissions, signed distribution, and dependency size.

## Run the probe

In Xcode choose the Incomes scheme, Debug and the **My Mac (Designed for
iPad)** destination. Use a temporary run scheme or local run settings,
adding the launch argument `--incomes-local-mcp-probe` and the environment
variable `INCOMES_MCP_TOKEN` with a fresh random value of at least 32 bytes.
Do not commit the token or run settings.

With the same token exported in the shell, run the following from the
repository root with Python 3 and `codex` on PATH.

```sh
python3 Tools/Experiments/LocalMCP/check.py
```

Run this against a dedicated probe. The check deliberately cycles through
five sessions, expiring older clients. It checks missing and incorrect
tokens, foreign Origin and Host headers, malformed initialization,
session retirement and deletion.
It then runs two separate `codex app-server` processes with temporary
`CODEX_HOME` directories and ephemeral threads. Each must discover just
`get_sample_ledger_balance`, return `175500` for `{"ledger":"sample"}`
and reject missing, non-sample and extra arguments with `-32602`.
The check makes direct tool calls without a model turn. For manual
testing, use this temporary Codex configuration.

```toml
[mcp_servers.incomes_sample]
url = "http://127.0.0.1:18765/mcp"
bearer_token_env_var = "INCOMES_MCP_TOKEN"
```

Verify that port 18765 is closed on normal startup and after stopping
the probe. Remove the temporary run settings and unset the token.

## Session lifetime

Clients that initialize with a handshake get separate SDK servers and
transports. A client may disappear without sending DELETE. To allow
reconnection without restarting the app, the probe keeps the four most
recently opened sessions. Opening a fifth retires the oldest even if it
is still in use. Stateless requests share a separate server. All servers
read the same in-memory sample.

## Verification on Xcode 27.3

Repository rules and the full Debug build for iPad Simulator passed.
To exercise the transport on iPadOS 27.2 Simulator, a disposable copy
replaced only the `isiOSAppOnMac` condition with `true`. The probe bound
to IPv4 loopback. With Codex CLI 0.177.4, the second client originally
failed with a missing session ID. The check above passed after separating
sessions. The listener closed on process termination.
With the original platform check restored, the Simulator
left the port closed both on normal startup and when launched with
the probe argument and token.

On **My Mac (Designed for iPad)** the full signed build stopped because
the Watch provisioning profile did not include the selected development
certificate. A disposable project copy omitting the Watch dependency and
embedding built with signing enabled. During Xcode MCP Run, the Mac
installation service rejected the Xcode Service connection
(`IDEInstallLocalMacService` code `-99`) before the app could start.
No signing or account settings were changed.

The remaining check is to run the signed app from the Xcode GUI on
Designed for iPad, repeat the script and check the listener at startup
and shutdown. Simulator results do not establish Mac runtime viability.
Distribution and iCloud behavior remain outside this experiment.
