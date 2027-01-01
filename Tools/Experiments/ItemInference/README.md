# Item inference evaluation without UI

Call the real Foundation Models Swift API on a Mac with macOS 26 or later,
a compatible Xcode and Apple Intelligence available in the requested language:

```sh
python3 Tools/Experiments/ItemInference/evaluate.py \
  --repetitions 2 \
  --output /tmp/incomes-item-inference-results.json
```

No simulated taps, screenshot workflow, `fm` CLI, external AI account or saved
app data is used. Compilation and model-service access must be permitted in
the process environment. The runner is opt-in; normal unit tests never invoke it.

## Production code reuse

The script compiles the shared platform adapter's actual `ItemFormInferenceGeneratedFields`
(`@Generable`), normalized `ItemFormInferenceResult`, shared source-date resolver,
prompt builder, resource renderer, JSON-literal and locale helpers
directly from their source files. It copies the two production prompt resources
unchanged into a temporary bundle. The probe provides only the standalone
equivalent of SwiftPM's generated `Bundle.module` accessor.

Like `ItemInferenceService`, it uses `SystemLanguageModel.default`, checks model
and locale availability, creates a fresh `LanguageModelSession` with the shared
instructions, and calls `respond(generating: ItemFormInferenceGeneratedFields.self)`
with greedy sampling, matching the app service. It supplies only the source text,
reference date and locale to the model. Expected values are used afterwards
for scoring and are never included in the model prompt.

This is a standalone macOS process, not the signed iOS app service wrapper.
It records raw extraction and reuses the app's source-backed date and amount normalization
before scoring. It does not invoke the service's error mapping, financial-value
validation, form handoff or persistence. Those boundaries retain unit tests.

## Cases and interpretation

Thirty-two synthetic text cases cover expense, income, an unknown amount, explicit zero,
an ambiguous month, a missing date, a relative day and an English fractional
amount, plus year/leap-day boundaries, other app languages, a specified month
without a day, and an invalid calendar day. Additional cases cover receipt totals,
cash tendered and change, discounts, refunds, rent received, formatted external
output, decimal precision, nonfinancial numbers, literal instructions, multiple
dates and an explicitly unknown payment direction. Four `holdout_` cases were
added after tuning the initial examples to check different receipt values,
Spanish rent income and English direction uncertainty. The default reference day is
October 29, 2026, in Asia/Tokyo; a case can override `referenceDate`. Missing
or ambiguous dates are expected to remain empty; unknown amounts are expected
to be explicitly marked and become zero-valued drafts under app policy.

The runner compares the normalized day, numeric Decimal values and unknown-amount state,
and requires nonempty content. The Japanese and English `holdout_receipt_`
examples also score the merchant name as the expected description. A correct total with settlement lines pasted into
the description now counts as a mismatch. Other prose and receipt examples do
not score description wording or category semantics. Mismatches fail the command;
they are not corrected with expected values or counted as successful reads.

Seven additional [copy fixtures](../../../IncomesLibrary/Tests/Default/Fixtures/ItemInferenceCopyCases.json)
cover five languages, multiline content, income, fractional amounts, and explicit
zero without a configured currency. `ItemInferenceCopyFixtureTests` verifies
that their source text equals the production `ItemContentOperations` output for
the specified synthetic Items. These cases also score exact content and category
preservation. This measures information loss without promising a copy/import
round trip. Use repeated `--case <id>` arguments to evaluate selected cases.

Each request starts a new process/session. A request error or deadline stops
the remaining cases and is recorded separately from a semantic mismatch.
Times include process startup and service work; they are not iPhone latency.
Normalization rejections are recorded with the raw generated fields and scored
as mismatches; they do not count as successful reads or stop unrelated cases.
The report records the copied date expression, normalized day, raw generated
JSON, rendered prompts, source hashes,
host/toolchain and per-case comparisons outside the repository. Small repeated
samples do not establish a population accuracy rate or release qualification.
