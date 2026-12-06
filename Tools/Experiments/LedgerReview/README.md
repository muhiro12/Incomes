# Ledger review experiment

Open `LedgerReview.xcodeproj` in Xcode 27, select LedgerReview and run on a
Mac or iPhone Simulator running OS 26 or later. The Japanese prototype has its
own bundle identifier. It reads the bundled yen fixture and keeps selections in
memory. The reference date is December 3, 2026.

## Try the five views

- **Year** shows year-to-date registered income and outgo. Compare the minimum
  immediately after any entry (March 2, ¥5,000) with the lowest closing balance
  across completed months (July, ¥117,000). Expand a row to see the entry and
  the balances before and after it.
- **Compare months** lets you change either month. October to November adds
  ¥39,000 in registered outgo. Transportation contributes ¥29,000 and card
  payments ¥10,000. Expand either category to inspect its source entries.
  A selected month includes all its scheduled entries.
- **By item** shows monthly payments with the exact selected name through the
  reference date. An Apple Card payment entry describes outgo. It cannot establish
  the card issuer's outstanding balance or the value of an external asset.
- **Upcoming** locates the first future entry that crosses from a nonnegative
  balance to a negative balance. The December 20 insurance payment moves the
  fixture from ¥207,000 to −¥123,000.
- **Ask** interprets free text with the local system model on demand. The user
  can correct the proposed view and see the scope before displaying an answer.
  The prompt carries the question, reference date, selected month pair and
  previously confirmed view. The ledger stays in the app. The examples below
  the form replay previously measured interpretations from both models.

The deterministic views work without Apple Intelligence. The fixture has a
known opening balance, ordered entries and activity in each completed month.
In a product implementation, use ledger-scoped authoritative balances, existing
same-day ordering and currency precision. Missing history, months carried
forward without entries and a partial current month need explicit handling.
Dates on entries do not establish that payments settled.

## Foundation Models comparison

A separate iOS 27.2 Simulator app with the Incomes bundle identifier and PCC
development entitlement ran the paired comparison. Expected answers were kept
outside the app. Both models used fresh sessions, greedy sampling and the same
guided output type. The prototype keeps the original instructions for live
on-device questions. PCC is available as recorded examples in the prototype.

| Question interpretation | On device | PCC |
| --- | ---: | ---: |
| Original instructions, 18 questions twice, exact topic and name | 22/36 | 28/36 |
| Revised instructions, original 18 questions once | 10/18 | 15/18 |
| Revised instructions, eight new phrasings once | 1/8 | 7/8 |

The original topic alone matched 22/36 locally and 30/36 on PCC. A stray name
on a correctly rejected write request explains the difference for PCC. The
revised instructions prioritized unsupported constraints and explicit balance
definitions. PCC still dropped a category qualifier from a named-payment query.
The revised instructions also changed correct local answers to month comparisons.
These are results on small synthetic sets. Native confirmations reveal the
proposed operation but cannot guarantee that a user notices an omitted condition.

For a separate narrative trial, each model described three supplied fact sets
twice in Japanese: differing balance minima plus a future shortfall, an expense
comparison, and insufficient history. Each preserved the supplied amounts and
their roles in the observed answers. The local comparison omitted the explicit
statement that the cause was unknown. The facts were already selected and
calculated. These trials did not test finding interesting events in raw ledgers
or establish a benefit over the interactive views.
