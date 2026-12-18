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

Register an isolated Codex MCP configuration for the test:

```toml
[mcp_servers.incomes_sample]
url = "http://127.0.0.1:18765/mcp"
bearer_token_env_var = "INCOMES_MCP_TOKEN"
```

Pass the same token in the Codex process environment. The tool
`get_sample_ledger_balance` requires the argument `{"ledger":"sample"}`.
Confirm normal app launch does not start a listener; verify that a wrong
token and a foreign Origin are rejected, that the sample call returns a
balance, and that a missing or non-sample ledger is rejected. No real
financial data is needed. Stop the probe and remove the test configuration
when done.

## Verification on Xcode 27.3

The repository rules and the full Incomes Debug compile for **My Mac
(Designed for iPad)** passed with signing disabled for compilation only.
The normal signed build stopped because the existing Watch provisioning
profile did not include the selected development certificate. A disposable
project copy with only the Watch dependency and embedding removed built
and passed code signature verification. No project or account signing
settings were changed to obtain that result.

Launching the resulting raw iOS bundle through Launch Services returned
`kLSExecutableIncorrectFormat`. This does not establish whether Xcode's
Run action can launch it on the Designed for iPad destination. Local
Codex-to-Incomes calls, runtime authorization, and listener lifecycle
remain unverified. Run from Xcode before treating this as a viable product
feature. App Store or TestFlight distribution and iCloud behavior were
not tested.
