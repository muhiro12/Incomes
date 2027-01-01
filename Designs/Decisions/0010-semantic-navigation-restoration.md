# ADR 0010: Semantic Navigation Restoration

- Date: 2026-09-30
- Status: Accepted

## Context

Incomes opens on today's year and month. When the system ends a suspended
scene and the current month has no items, a person returning to the app
can resume the year or month they were reviewing. Links, widgets,
notifications, and App Intents also open specific destinations. These explicit
requests take precedence over the stored selection.

`NavigationSplitView` column geometry and internal view state change with size
classes and OS releases, so they are poor candidates for persistence.

## Decision

Restore the semantic selection, not view internals.

- Durable within a scene: the selected year, year summary, or month. The main
  view stores it as the canonical deep link for `IncomesRoute.year`,
  `.yearSummary`, or `.month` in `@SceneStorage`.
- Session-only: search text and filters, the item detail sheet, Settings,
  yearly duplication, and tag maintenance screens.
- Never restored: split-view column presentation or unsaved item form input.
  The form retains its own save and discard contract.

Launch order:

1. An incoming link, widget, notification, or App Intent takes precedence,
   whether it arrives before or after initialization.
2. On ordinary launch, open the current local month if it contains items in
   the selected ledger.
3. Otherwise, apply the stored selection if its year still exists. A deleted
   month falls back to its year. With no usable selection, show the current
   year if available or the empty selection.

Initialization runs once per navigation router. Returning to an active scene
preserves the month being reviewed. On relaunch, the system may provide a
selection from `@SceneStorage`. A newly created scene has no saved selection.

## Consequences

- Restoration reuses `IncomesRouteParser` and the route executor, so a stored
  route resolves exactly like the same deep link.
- A stored route that a future version no longer restores is ignored.
- Compact and regular layouts both restore the same semantic selection.
- If there is no usable detail selection, request the sidebar as the preferred
  compact column and reveal it in the regular split view. This is a
  session-only presentation choice, not a restored view preference. Release
  that visibility override when the detail becomes usable, unless the native
  split view has since changed it. Native Back and sidebar toggles retain
  control of their presentation; a compact Back does not erase the semantic
  destination.
- `MainNavigationOperations.restorableRoute(yearTag:selectedTag:)`,
  `restorationURL(for:)`, and `restorableRoute(from:)` convert between the
  scene selection, its restorable route, and its stored URL.
