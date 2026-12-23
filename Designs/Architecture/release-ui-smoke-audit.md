# Release UI Smoke Audit

## Purpose

Release UI smoke auditing is a release-time visual confidence pass for the
real app running in Simulator. It complements the repository's Xcode-native
build, shared-library test, and static rule-check posture without replacing it.

Use this audit to catch issues that library tests and app builds cannot see:

- launch failures
- blank or frozen primary screens
- unreachable core navigation
- obvious clipping, overlap, or unreadable text
- broken sheets, popovers, sidebars, and split-view layouts
- simulator-only coverage gaps that need human follow-up
- visual issues a human release reviewer can spot from captured screenshots

## Relationship to Verification

Follow [Build and Test](../../README.md#build-and-test) for Xcode-native
build and shared-library test evidence, selection restoration, and runtime
signing requirements. Run
`bash ci_scripts/tasks/check_repository_rules.sh` for SwiftLint and
repository-specific static architecture checks. Release UI smoke auditing adds
runtime logs, screenshots, and live UI inspection when needed; it is a separate
release-confidence pass and should not be added to every task by default.

## Workflow

Use the `xcode-ui-smoke-auditor` skill when available; otherwise follow the
workflow below. Resolve build, run, runtime-log, UI inspection, and screenshot
actions from the active Xcode-native integration's tool inventory.

The repository expectation is:

1. Run Xcode-native build/test checks and retained repository rules.
2. Run release UI smoke only when preparing a release or when a UI-sensitive
   change needs live Simulator evidence.
3. Prefer representative iPhone and iPad Simulator coverage when available.
   For iPad, treat landscape as the representative layout because sidebar and
   split-view behavior are core release surfaces.
4. Treat the Apple Watch app as companion target coverage. Audit it when the
   available tool surface supports watchOS Simulator inspection; otherwise,
   report it as a coverage gap with the concrete blocker.
5. Keep screenshots and findings in the audit report, not as committed test
   artifacts.
6. Group screenshots by device, orientation, and screen so the report can be
   used both as agent evidence and as a human release review gallery.
7. Treat skipped targets and state-dependent coverage as explicit coverage
   gaps.

For development sample changes, use the library's disk-store tests for insertion,
duplicate refusal and reopen behavior. Revisit the live diagnostics screen when
its controls, displayed counts, or Debug/Release wiring change. Library tests
cover clearing the old month when the year changes and preserving it when the
same year is selected. After changing native navigation, check Back and opening
the same month again on the affected compact or split layout.

## Native Mac sheets

Use the native Mac Debug app and its development store for sheet changes.
At the initial window size, inspect the visible content as well as the
accessibility hierarchy. A collapsed sheet can still report every list row.

- Open Settings, scroll to MCP, go back and reopen it. Verify the close
  button returns to the main window with a click. Escape alone can mask a
  broken button.
- Open Manage Ledgers, select the default ledger, go back and select it
  again. Check the form remains responsive. Also check this path on iOS
  when changing how the ledger list is supplied.
- Open a sample item, cancel editing, then close the detail. Expand a
  balance chart and close it. Check that only the top sheet closes.
- With the sidebar visible, select a different month. Compare the initial
  date from Command-N with the toolbar's create button. Press Command-Comma
  in the form, cancel, and verify Settings opens only when invoked again.

## Safety Rules

Release UI smoke auditing is non-destructive by default.

- Do not erase simulators, delete app data, reset keychains, or wipe
  containers unless explicitly requested.
- Do not perform purchases, account actions, sends, deletes, or other
  externally visible actions.
- Do not add UI test targets, snapshot tests, accessibility identifiers, or
  debug routes solely as part of the audit.
- Use repository-provided debug or sample data flows only when they are
  clearly safe.
- If deterministic state is needed, prefer debug-only launch arguments that do
  not remove existing data.

## Reporting

Reports should be evidence-backed and concise. Include:

1. `blocking issues`
2. `warnings`
3. `notes`
4. `coverage gaps`
5. `screenshots`
6. `scheme, destination, and restoration result`

When no issue is found, state that no blocking issue was observed in the
audited coverage and still list remaining gaps.

Screenshot evidence should be reviewable. Prefer inline images when the
environment supports local image rendering, and call out screenshots that are
sideways, cropped, blank, obscured, or otherwise insufficient for human review.
