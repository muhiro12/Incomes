# Item input qualification

## Scope

This is a historical qualification record. The 6.3 development change in
[#426](https://github.com/muhiro12/Incomes/issues/426) retires the template path.
The retained inference value, locale, save/reopen, and file-export tests now use
direct typed fixtures; template-only grammar and round-trip tests are removed.
Readable content copying has separate tests. The model measurements below have
not been rerun for this interface simplification and are not new release evidence.

This record covers deterministic logic and UI-free real-model evaluation of
the inference and template paths present on 2026-10-29. See
[Item input and content sharing](item-input-and-sharing.md) for current behavior.
Inference tests supply fixed typed results; they do not invoke a model.
Template tests supply literal documents. Both exercise the shared Item value
and persistence contracts. A separate opt-in probe calls Foundation Models
with the production generation type and prompt code. Neither requires app UI
automation; their evidence is reported separately below.

## Behavioral coverage

| Boundary | Verified behavior |
| --- | --- |
| Generated values | Real canonical calendar days, nonempty content, nonnegative exact amounts, and mutually exclusive positive income/outgo are required. |
| Unknown values | An unspecified amount becomes a valid zero-valued draft with review metadata. Explicit zero remains distinct. An empty date keeps the selected date; ledger and priority remain unchanged. |
| Template grammar | Fixed fields, versions, strict values, size limits and review snapshots retain their existing tests. Lone carriage returns are rejected on read and export; CRLF is supported. |
| Localized amounts | `12.50` and `1.234` retain their numeric value under `en_US`, `ja_JP`, `fr_FR` and `de_DE`, including conversion to another editor locale and ledger reassignment. |
| Persistence and output | Both typed inference updates and templates pass through canonical Item creation, disk-backed save, store reopening, exact file-export comparison, and template export/read. |
| Field fidelity | Multiline Japanese/French content, literal headings, HTML and links remain data. Date, amounts, category, priority and default/additional ledger ownership survive the round trip. |

These regression tests exposed and corrected an empty generated date being
parsed as a default date in 2000, localized amounts losing their interpretation
locale, and a lone carriage return accepted on import but refused on export.
Unspecified-amount metadata also implements the selected zero-draft policy
without changing the persisted Item schema.

## Deterministic test results

- Full IncomesLibrary test plan after source-date resolution: 1,793 passed,
  no failures or skips. Date tests include source mismatch, missing precision,
  invalid calendar days, five-language relative days, Japanese particles,
  width variants, year/leap-day boundaries and three time zones across DST.
- Incomes consumer build passed; Xcode reported no warnings or errors.
- Repository SwiftLint, architecture and Operations boundary checks passed.
- Five new UI/error strings have English, Japanese, Spanish, French and
  Simplified Chinese translations.

The shared tests run with the Apple SDK and isolated temporary stores on an
iOS Simulator. They exercise logic, not simulated taps or the app's screens.
The qualification fixtures contain synthetic data only.

## UI-free real-model results

Run the [Item inference evaluator](../../Tools/Experiments/ItemInference/README.md)
to compile the production generation type and prompt helpers directly and
call `SystemLanguageModel.default` through `LanguageModelSession`. It uses
framework-default generation options and compares actual outputs afterwards;
the expected values are not supplied to the model. The process runs on macOS,
without app screens, Simulator taps, app records or settings changes. It does
not execute the iOS service's error wrapper or persistence path.

Baseline run on macOS 27.2 (26B123), arm64, Swift 6.4.2, SDK 27.2, with reference
date October 29, 2026, Asia/Tokyo: **16 requests completed, 10 matched, 6 semantic
mismatches, no request errors or timeouts**. Each case ran twice in a fresh
process/session. Elapsed times including process startup were 1.227–2.221 s;
these are Mac measurements, not iPhone performance or an accuracy estimate.

| Case | Matches | Observed issue |
| --- | ---: | --- |
| Explicit expense | 2/2 | None in the scored fields |
| Explicit income | 2/2 | None in the scored fields |
| Exact day, unknown amount | 2/2 | Zero amounts with unspecified-amount state |
| Explicit zero | 2/2 | Correctly distinct from unknown amount |
| Ambiguous month | 0/2 | Invented November 1 or October 29 instead of an empty date |
| Missing date | 0/2 | Supplied October 29 instead of an empty date |
| Yesterday | 0/2 | Returned October 29 instead of October 28 |
| English fractional expense | 2/2 | Decimal amount preserved |

Scored fields are exact day, income, outgo and unknown-amount state; content
must also be nonempty. Description wording and category meaning are recorded
without semantic scoring. The evaluator returns a failing exit status for
these mismatches. Reports retain raw fields, generated JSON, actual rendered
prompts, source hashes and host configuration outside the repository.

## Source-date resolution follow-up

The app now asks the model to copy a `dateExpression` from the source rather
than calculate `yyyyMMdd`. Both the app and probe construct the same normalized
`ItemFormInferenceResult` using `ItemInferenceDateOperations`. The resolver
requires source occurrence, resolves supported complete expressions, and leaves
invalid, incomplete or unsupported dates empty for review. Relative days use
Calendar arithmetic. Raw generated JSON and the copied expression are recorded
alongside the normalized day; expected values are never used for normalization.

The final UI-free evaluation completed **32/32 matches**, with no request
errors, timeouts or scored-field mismatches: the original eight cases and eight
additional cases, each repeated twice. The original cases' expectations were
unchanged. Additions cover year boundaries, leap day, tomorrow, French,
Spanish and Chinese, a month without a day, and an invalid date. Individual
cases override the reference day when needed. The host/toolchain match the
baseline; elapsed times including process startup were 1.254–2.395 s.

An earlier expanded run exposed a Spanish payment classified as income. The
prompt and guides now explicitly distinguish money received from money paid
or spent; both final Spanish samples match. The added month-only rent fixture
was clarified to explicitly say the person will pay: its earlier text did not
establish whether rent was income or expense. Its date expectation remains
empty. The baseline eight cases were not rewritten to fit outputs.

Supported expressions and unresolved formats are documented in the
[date boundary](item-input-and-sharing.md#inference-and-shared-form-boundaries).
This sample demonstrates the tested app behavior; it does not establish that
the model itself performs reliable calendar arithmetic or reads arbitrary prose
correctly. Description/category meaning and physical-device performance remain
outside this evaluation.

## Transaction input model comparison, December 2026

For [#432](https://github.com/muhiro12/Incomes/issues/432), an isolated evaluation
app used the Incomes bundle identifier and PCC entitlement on an iOS 27.2
Simulator. Both models received the same 11 synthetic Japanese and English
inputs, twice each. Each request used a fresh session, greedy sampling, the same
locale and reference day, and the production prompt, generated type and
normalization from `b5b5ac0b`. Expected answers stayed outside the app.
Inputs included purchases, income, zero and missing amounts, an ambiguous month,
fractional amounts, two receipts, an uncertain payment direction and two copied
items with multiline descriptions.

| Observation | On device | Private Cloud Compute |
| --- | ---: | ---: |
| Original scored fields all matched, including nonempty content | 22/22 | 20/22 |
| Date, income, outgo and unknown-amount state matched | 22/22 | 22/22 |
| Receipt description contained just the merchant name | 0/4 | 4/4 |
| Copied description and category preserved verbatim | 4/4 | 4/4 |

For the receipts, the local model included settlement rows in the description.
PCC produced concise merchant names. For the English example with an unknown
payment direction, PCC returned empty content twice. The ordinary app would
reject that draft at validation. The standalone comparison inspected normalized
output and did not exercise the editor, actual OCR, quota exhaustion or recovery
from a network failure.

Keep transaction entry on device for now. These cases identified a specific
receipt-description benefit and a failure on ordinary prose, with no improvement
in the scored financial fields. Reconsider an explicit PCC option if a broader
receipt sample shows fewer corrections after improving local descriptions.
Device signing and distribution need separate verification.
Monthly browsing has no PCC route.

### Receipt description follow-up

The original Mac evaluator matched all 39 cases with its existing criteria.
After requiring the merchant alone as the description on the two receipt
fixtures, the same outputs matched 37/39. Both receipts still had the correct
payment date and total. This change to scoring makes a visible correction in
the editor count as a failure.

A trial that distinguished receipt descriptions from copied item descriptions
in both the instructions and the generated type matched 70/78 on the Mac. Both
runs returned the two expected merchant names. Both also read 12 earned points
as the expense on a receipt whose discounted total was 1,200, and truncated
three explicitly supplied multiline descriptions. Keep the existing production
instructions and generated type.

The amount validator now excludes recognized standalone earned-points rows as
evidence for a monetary value. A matching value on a separate payment row can
still support that amount. If the only match is the points row, the ordinary
invalid-result flow lets the person review the source or enter the item
manually. Replaying the observed model expression against the same receipt
rejected `12` and accepted `1,200`. With the production prompt and this validator,
a fresh Mac run completed 39/39 requests. All scored financial fields matched.
The two merchant descriptions remained the only mismatches (37/39 overall).

## Evidence boundary

A validator can reject an invalid date or an inexact amount. It cannot establish
that a valid value corresponds to the original prose. Exploratory generation
also produced an unsupported exact date for a source naming only a month;
adding a generated uncertainty flag did not resolve that case and the date-flag
experiment was reverted. This is a separate model-quality observation, not a
failure of the typed-value or template round-trip tests.

Generated unknown-state metadata describes what the model reported. It does
not independently verify that the source omitted a value. Proposals remain
editable and require the ordinary explicit Create action. These unit-test
results do not establish general extraction accuracy, UI quality, physical
phone performance, or release qualification. Source-backed resolution addresses
the reproduced date failures without treating typed generation or a generated
confidence flag as proof of source fidelity.
