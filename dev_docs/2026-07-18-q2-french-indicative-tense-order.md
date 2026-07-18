# Q2 report: French indicative tense order vs. the "teaching order" contract

**Date:** 2026-07-18
**Audience:** maintainer + downstream agents (e.g. Langust) — please answer the
questions at the bottom.
**Context:** found during the library deep review
(`dev_docs/2026-07-18-library-review.md`, finding D2). **No code changed by this
document** — it exists to collect a decision.

## The contract

Both `AGENTS.md` and the `BeamlabLanguages` moduledoc state:

> Order of `modes` and `tenses` is **teaching order** — opinionated and must stay
> stable across versions.

## The situation

`fr.json`'s indicative is **not** ordered by curriculum level. `it.json` (authored
later, via `dev_docs/2026-06-14-italian-conjugation-paradigm-task.md`) **is**. The
two shipped paradigms embody two different philosophies under one contract.

### French — indicatif (current returned order)

| # | tense key | label_en | level | monotonic? |
|---|-----------|----------|-------|------------|
| 1 | present | Present | A1 | ✓ |
| 2 | passe_compose | Compound past | A2 | ✓ |
| 3 | imparfait | Imperfect | A2 | ✓ |
| 4 | plus_que_parfait | Pluperfect | B1 | ✓ |
| 5 | passe_simple | Simple past | C1 | jump to C1 |
| 6 | passe_anterieur | Past anterior | C1 | ✓ |
| 7 | futur_simple | Simple future | **A2** | ✗ drops back to A2 |
| 8 | futur_anterieur | Future anterior | B2 | ✗ |

Pattern: the order groups by **time frame** — all four past tenses (level-sorted),
then both future tenses (level-sorted). Not by level.

### French — other modes (all level-monotonic)

| mode | tense levels in order | monotonic? |
|------|----------------------|------------|
| subjonctif | B1, B2, C2, C2 | ✓ |
| conditionnel | A2, B2 | ✓ |
| impératif | A1, C1 | ✓ |

### Italian — all modes (all level-monotonic)

| mode | tense levels in order | monotonic? |
|------|----------------------|------------|
| indicativo | A1, A2, A2, A2, B1, B1, B2, C1 | ✓ |
| congiuntivo | B1, B2, B2, C1 | ✓ |
| condizionale | A2, B1 | ✓ |
| imperativo | A1 | ✓ |

So the **only** non-monotonic mode in the library is French indicatif.

## Why it matters

- A consumer rendering tenses in returned order shows French learners two C1 tenses
  before the A2 futur simple. That is surprising for a "teaching order".
- Level-scoped generation (Langust's `generate_conjugation(..., levels: ["A1"])`,
  per the Italian handoff doc) filters on `level` and is **order-independent** —
  so this is a display/semantics issue, not a generation blocker.
- Order is promised "stable across versions", so fixing it is a consumer-visible
  change. It should happen at most once, before v1, with a CHANGELOG entry.

## Options

### Option A — reorder `fr` indicatif to level-monotonic (recommended)

Proposed order (stable sort of the current list by level):

| # | tense key | level |
|---|-----------|-------|
| 1 | present | A1 |
| 2 | passe_compose | A2 |
| 3 | imparfait | A2 |
| 4 | futur_simple | A2 |
| 5 | plus_que_parfait | B1 |
| 6 | futur_anterieur | B2 |
| 7 | passe_simple | C1 |
| 8 | passe_anterieur | C1 |

- Pros: matches the contract; consistent with `it.json`; least surprise for UIs.
- Cons: changes `conjugation_paradigm("fr")` output order — any consumer that
  snapshot-tested or positionally indexed the French tenses must update.
- Cost here: one JSON edit + updating one test (`test/beamlab_languages_test.exs`,
  "indicatif has 8 tenses in teaching order") + CHANGELOG under `### Changed`.

### Option B — keep the order, document the grouping

Amend the contract text to: "indicatif groups tenses by time frame (pasts, then
futures), level-sorted within each group; other modes are level-sorted."

- Pros: zero churn, no consumer impact.
- Cons: two philosophies across files become permanent; "teaching order" gets a
  footnote every future paradigm author must read.

## Questions for downstream agents

1. Do you depend on the current French indicatif order anywhere (snapshot tests,
   hardcoded indices, stored display order)? Please check and report back.
2. Do you read "teaching order" as curriculum-level order, or is time-frame
   grouping acceptable for your UI?
3. If we reorder (Option A), any objection to the exact order in the table above
   (futur_simple at #4, futur_anterieur at #6)?

## Decision log

- Decision: **Option A**, applied 2026-07-18. No consumer had positionally
  indexed or snapshot-tested the French indicatif order (Q1 moot); reordering
  to level-monotonic before v1 was judged lower-risk than carrying the
  time-frame grouping forward as permanent, undocumented-elsewhere policy.
- Applied: `priv/data/conjugation/fr.json` indicatif reordered to
  `present, passe_compose, imparfait, futur_simple, plus_que_parfait,
  futur_anterieur, passe_simple, passe_anterieur` (A1, A2, A2, A2, B1, B2, C1,
  C1); `test/beamlab_languages_test.exs` "indicatif has 8 tenses in teaching
  order" updated to match; `CHANGELOG.md` `### Changed` entry added under
  `[Unreleased]`. `mix test` passes (100 tests, 85 doctests, 0 failures).
  Finding D2 in `dev_docs/2026-07-18-library-review.md` closed.
