# Deep review: `beamlab_languages` (v0.7.0)

**Date:** 2026-07-18
**Scope:** full library — public API, compile-time loaders, data files, tests, docs, packaging.
**Method:** read every source/data/test file; ran the full quality gate; ran live
compile-behaviour experiments (see "Verified findings"). All findings cite `file:line`.

This is a living document. Each finding has a status; the work log at the bottom
records what changed and when.

## Current state (verified)

- Version `0.7.0` (`mix.exs:5`). 54 languages, 2 conjugation paradigms (`fr`, `it`),
  3 level systems (`cefr`, `jlpt`, `hsk`).
- `mix test`: **83 doctests + 73 tests, 0 failures.**
- `mix credo`: **no issues.** `mix dialyzer`: **0 errors.** `mix format --check-formatted`: clean.
- `doc/`, `_build/`, `deps/` are gitignored (not committed). Working tree clean at start.

Overall assessment: the codebase is in good shape — tight API, consistent safe-default
contract, good doctests, disciplined changelogs. The findings below are mostly
doc/data drift, one real tooling bug (B1, now fixed), and test-coverage gaps around
the newer Italian paradigm.

---

## A. Documentation ↔ data contradictions

### A1. Norwegian genders: docs contradict the data — **FIXED (docs side)**

- `priv/data/languages.json:226-232` — `no` has `["m", "f", "n"]`.
- `lib/beamlab_languages.ex:19-22` (moduledoc) claims `no` uses `["c", "n"]`.
- `AGENTS.md` ("Data Files") also lists Norwegian among the `c`-gender languages.

Both can't be true. The data is defensible: Bokmål and Nynorsk both standardly have
three genders (feminine optionally merges with masculine in Bokmål, but the 3-gender
analysis is standard). Fix applied on the **docs side**: moduledoc and AGENTS.md no
longer name Norwegian as a `c` language. If the maintainer actually wants `["c","n"]`
for `no`, that's a data change instead — flagged as open question Q1.

### A2. Moduledoc still says "French only" — **FIXED**

- `lib/beamlab_languages.ex:38-39` — "v0.2 ships French only — more languages will be
  added as consumers need them", and `:87` "(French only as of v0.2)". Italian shipped
  in v0.6.0. Updated to name French + Italian.

### A3. README install version and "v1" wording stale — **FIXED**

- `README.md:20` — `{:beamlab_languages, "~> 0.3"}`; current is 0.7.0. Anyone
  copy-pasting misses levels, `tense_level/3`, `persons/2`, `reflexive?/2`.
- `README.md:84` — "v1 covers 50+ languages" while the package is 0.7.0; reworded to
  state the actual count.

### A4. AGENTS.md out of date — **FIXED**

- Project structure omitted `levels.ex`, `reflexive.ex`, `levels.json`, `it.json`;
  "Supporting modules" omitted `Levels` and `Reflexive`; the precommit description
  omitted `credo`/`dialyzer`; the `c`-gender note named Norwegian (see A1); testing
  guidelines didn't cover the newer API. All updated.

### A5. CHANGELOG link nits — **FIXED**

- `[0.2.0]` link defined twice (`CHANGELOG.md:69` and `:97`); no `[0.7.0]` link
  definition at the bottom. Deduped and added the missing ones.

---

## B. Code / tooling

### B1. New conjugation files don't trigger recompilation — **FIXED (verified)**

`BeamlabLanguages.Conjugation` computes `@files` via `File.ls(@dir)` at compile time
(`lib/beamlab_languages/conjugation.ex:15-23`) and registered `@external_resource`
only per *existing* file. Verified experiment:

1. `mix compile` (clean) → add `priv/data/conjugation/zz.json` → `mix compile`
   **does nothing**; `has_verb_conjugation?("zz")` → `false` until `mix compile --force`.
2. The Langust handoff doc already hit this downstream ("`mix compile --force` +
   restart", see `dev_docs/2026-06-14-italian-conjugation-paradigm-task.md:127`).

**Fix applied:** register the directory itself as `@external_resource @dir`
(`conjugation.ex:25-29`). Re-verified: adding `zz.json` now recompiles and the
paradigm is live. Deleting a file also recompiles (directory mtime changes).

Side notes from the investigation:

- Editing an *existing* JSON file always worked (verified: content edit to `fr.json`
  recompiles). Mix 1.19 tracks external resources by **content hash**, not mtime —
  a bare `touch` does *not* recompile. Worth knowing when debugging "my edit didn't
  take": it's edits, not timestamps, that count.
- `@external_resource` paths resolve through `:code.priv_dir/1`, i.e. into
  `_build/dev/lib/beamlab_languages/priv/...` (a symlink in dev). Harmless, but the
  compile manifest records the `_build` path.

### B2. No compile-time validation of conjugation JSON — **FIXED (verified)**

A malformed paradigm file used to fail with an unhelpful error far from the cause:

- missing `"persons"` → `Enum.map(nil, …)` ArgumentError (`conjugation.ex:87`)
- missing `"paradigm"` / `"modes"` → function-clause error in `to_paradigm`
- a label item missing `"label_en"` → anonymous-fn clause error, no file context

**Fix applied:** new `BeamlabLanguages.Conjugation.Validation` module
(`lib/beamlab_languages/conjugation/validation.ex`) validates every decoded file at
compile time — required keys, non-empty labels, duplicate keys, person-key number
suffixes, tense level type — and raises `ArgumentError` naming the file and the
exact problem. Verified end-to-end: a scratch malformed `zz.json` failed the compile
with `invalid conjugation data in …/zz.json: persons: entry "1sg" is missing
"label_en"`. Covered by a dedicated test suite (10 cases).

### B3. `persons/2` raises on non-list opts — **FIXED**

`persons(code, opts) when is_list(opts)` raised `FunctionClauseError` for
`persons("fr", :singular)`, breaking the library's "never raise on sloppy input"
contract. Fixed: non-keyword opts are treated as "no filter" (full list), via
`Keyword.keyword?/1` guard. Doc, doctest, spec (`any()`), and tests updated.

### B4. Person-key number derivation constrains future key formats — **OPEN (note)**

`number_for_key` (`conjugation.ex:36-43`) derives `:singular/:plural/:dual` from the
key *suffix* (`sg`/`pl`/`du`). The moduledoc promises future Arabic-style gender-split
persons — keys like `"2sg_m"` would end in `"_m"` and get `number: nil`. Not a bug
today; the key-format contract ("keys must end in sg/pl/du") is now written into
AGENTS.md's schema notes, the integrity test asserts every person key gets a
recognised number, **and the B2 validation now rejects suffix-less person keys at
compile time** — so a future paradigm that needs different keys will fail loud here
first, which is the intended tripwire.

### B5. `mix precommit` never ran the tests — **FIXED (verified)**

The alias was `["compile", "format", "credo", "dialyzer", "test"]` (`mix.exs:47`).
Aliases run in the `dev` environment, and `mix test` refuses to run outside `test` —
so the documented pre-commit check died at the last step with the "running in the dev
environment" error. (First four steps passed; the test step never executed.) Fixed by
invoking the suite in a subprocess with `MIX_ENV=test` via a function step in the
alias. Verified: `mix precommit` now runs all five steps to a green finish.

---

## C. Test coverage gaps — **FIXED**

### C1. Italian paradigm untested on its own

`it.json` shipped in v0.6.0 with tests only touching `it` incidentally (`persons/2`
filter, `reflexive?/2`). Nothing pinned `verb_groups("it")`, the mode list, tense
order, or `tense_level("it", …)`. The Langust doc marks `indicativo/presente` and
`imperativo/presente` = A1 as **load-bearing** for A1 generation — now pinned by tests.

### C2. Level-validity test was French-only

"every French tense has a CEFR level" hardcoded `fr`. Generalized: for **every**
paradigm code, every tense `level` is `nil` or a key of
`levels(level_system(code))`. (Verified while writing: all 16 fr + 15 it levels are
valid CEFR keys — the new test passes on current data.)

### C3. No cross-file consistency tests

Added: every conjugation file code exists in `languages.json`; person **keys** are
identical across paradigms (Langust relies on the shared `1sg…3pl` slots per the
handoff doc); every mode/tense/group/person in **every** paradigm has non-empty
`key`/`label_native`/`label_en`; `has_verb_conjugation?/1` agrees with
`conjugation_paradigm/1` across all codes (the last existed already).

---

## D. Data review (spot-checked, mostly solid)

Checked every gender list and direction against standard grammars. All 54 entries
look right: `bn`/`hy`/`ka` genderless, `mr`/`gu`/`ta`/`te` m/f/n, `hi`/`pa` m/f,
`da`/`nl`/`sv` `["c","n"]`, RTL exactly `{ar, he, fa, ur}`. Bantu noun classes (`sw`,
`zu`, `yo`) deliberately out of scope per the roadmap — consistent.

### D1. `normalize/1` alias gaps — **FIXED**

`@aliases` mapped only `nb`/`nn` (`beamlab_languages.ex:109`), while the module
comment targets "real-world input from POSIX locales, glibc, and browsers". Added:
Java legacy `"iw"` → `"he"` and `"in"` → `"id"` (`java.util.Locale` still emits
these, e.g. `"iw_IL"`, `"in_ID"`), and removed-ISO `"mo"` → `"ro"`. Deliberately
skipped: `"ji"` (no curated `yi` entry) and `"sh"` (ambiguous between `sr`/`hr`) —
both documented in the code comment and pinned by tests.

### D2. French indicative order is not level-monotonic — **RESOLVED 2026-07-18**

`fr.json` indicative was: A1, A2, A2, B1, C1, C1, **A2**, B2 — `futur_simple` (A2) sat
after `passe_antérieur` (C1). Italian's indicative is monotonic A1→C1. So the two
files followed different philosophies: fr grouped by time frame (all pasts, then
futures), it by curriculum level. The contract says "teaching order, stable across
versions".

**Resolution:** Option A applied — reordered `fr.json` indicatif to level-monotonic
(A1, A2, A2, A2, B1, B2, C1, C1), matching `it.json` and every other French mode.
Full analysis and both options in
`dev_docs/2026-07-18-q2-french-indicative-tense-order.md` (decision log updated
there). `test/beamlab_languages_test.exs` and `CHANGELOG.md` updated to match;
`mix test` green.

### D3. Level-data nits — **OPEN (nits)**

- HSK keys are `"HSK1"` but labels `"HSK 1"` (with space); CEFR/JLPT have key == label.
- CEFR `C2` description is `"Proficiency"`; the conventional label is "Mastery"/"Proficient".
- HSK 3.0 defines levels 7–9; only 1–6 modelled. Fine as a scope choice; worth a comment.
- `level_system/1` defaults everything except zh/ja/ko to CEFR — including `ar`, `sw`,
  `yo`, `zu`. Pragmatic and documented; just don't read it as a claim about how those
  languages are actually taught.

---

## E. Observations (no action needed)

- `verb_groups/1` returns `nil` both for "no paradigm" and "paradigm without groups" —
  conflated by design and documented (`beamlab_languages.ex:438-441`); consumers can
  distinguish via `has_verb_conjugation?/1`.
- `String.to_atom` on `direction` (`beamlab_languages.ex:128`) is compile-time on
  trusted data; the integrity test bounds it to `:ltr | :rtl`. Fine.
- `levels/1` takes a *system* key, not a language — a naming wart the 0.7.0 changelog
  already had to explain. `language_levels/1` is the remedy; renaming `levels/1` is a
  v1 conversation, not a 0.x one.
- `levels.json` is registered like the other data files and content-hash tracked;
  single fixed files never had the B1 problem.
- Packaging (`mix.exs:60`) includes `priv/data` — good; Hex tarballs get the data.

---

## Open questions for the maintainer

- **Q1** (from A1): **RESOLVED 2026-07-18** — kept `no` as `["m","f","n"]` (standard
  three-gender analysis), fixed the docs, and pinned the decision with a test.
- **Q2** (from D2): **RESOLVED 2026-07-18** — reordered `fr.json` indicatif to
  level-monotonic (Option A); see
  `dev_docs/2026-07-18-q2-french-indicative-tense-order.md` decision log.
- **Q3** (from D1): **RESOLVED 2026-07-18** — adopted `iw→he`, `in→id`, `mo→ro`;
  skipped `ji`/`sh` (documented why in the code comment).
- **Q4** (from B2/B3): **RESOLVED 2026-07-18** — compile-time validation landed
  (`Conjugation.Validation`), and `persons/2` now treats non-keyword opts as
  "no filter" instead of raising.

## Work log

### 2026-07-18 — review + first fixes

- Ran full gate: test / credo / dialyzer / format — all green before any change.
- Verified B1 experimentally (add-file and content-edit cases), then **fixed B1**:
  `@external_resource @dir` in `lib/beamlab_languages/conjugation.ex`; re-verified
  with a scratch `zz.json` (added → recompiles → `has_verb_conjugation?("zz")` true;
  scratch file removed after).
- Fixed A1–A5 (docs only): moduledoc gender/`c` claims and "French only" lines;
  README install version + coverage wording; AGENTS.md structure/modules/precommit/
  `c`-gender note/testing guidelines; CHANGELOG duplicate `[0.2.0]` link + missing
  `[0.7.0]` link.
- Fixed C1–C3: added Italian paradigm tests, generalized the level-validity test to
  all paradigm codes against `levels(level_system(code))`, added cross-file
  consistency tests (conjugation codes ⊆ known languages, shared person keys,
  non-empty labels across all paradigms).
- Found and **fixed B5** while validating: the `precommit` alias's `test` step ran in
  `dev` env and `mix test` refused — the suite never actually ran via `mix precommit`.
  Now invoked with `MIX_ENV=test` in a subprocess; full alias verified green.
- CHANGELOG `[Unreleased]` entry for the B1 + B5 fixes and the new tests.
- Left OPEN (awaiting maintainer): B2, B3, B4, D1, D2, D3 — see Q1–Q4.

### 2026-07-18 (second pass) — Q1–Q4

- **Q1 resolved:** Norwegian data kept as `["m","f","n"]`; pinned with a dedicated
  test (`da`/`nl`/`sv` `["c","n"]` vs `no` `["m","f","n"]`) so docs and data can't
  silently drift apart again.
- **Q2:** wrote `dev_docs/2026-07-18-q2-french-indicative-tense-order.md` — full
  tables (fr/it, all modes), the two options (reorder vs. document grouping), impact
  analysis, and questions for downstream agents. No data change until answers arrive.
- **Q3 resolved:** added `iw→he`, `in→id`, `mo→ro` to `@aliases`; skipped `ji`/`sh`
  with the rationale in the code comment; tests + doctests + AGENTS.md updated.
- **Q4 resolved:** new `BeamlabLanguages.Conjugation.Validation` validates every
  conjugation file at compile time (verified: malformed scratch file failed the
  compile naming file + problem); `persons/2` treats non-keyword opts as no filter
  instead of raising. 10 validation tests + tolerance tests added.
- CHANGELOG `[Unreleased]` extended (aliases, validation, `persons/2` fix,
  gender pin test). Suite now at **85 doctests + 100 tests, 0 failures**;
  credo/dialyzer/format clean via `mix precommit`.
- Remaining OPEN: D3 nits (HSK label spacing, C2 "Proficiency" wording, HSK 7–9)
  — untouched by maintainer choice.

### 2026-07-18 (third pass) — Q2 resolved, D2 closed

- Applied Option A: `fr.json` indicatif reordered to level-monotonic
  (`present, passe_compose, imparfait, futur_simple, plus_que_parfait,
  futur_anterieur, passe_simple, passe_anterieur`); "indicatif has 8 tenses in
  teaching order" test updated to match; `CHANGELOG.md` `### Changed` entry added.
  `mix test` green (100 tests, 85 doctests, 0 failures). Decision log filled in
  `dev_docs/2026-07-18-q2-french-indicative-tense-order.md`.

### 2026-07-18 — v0.8.0 released

- Verified the Q2 change set (exact Option A order; tests + changelog + decision
  log consistent), `mix precommit` green, committed and pushed.
- Bumped `mix.exs` to 0.8.0, cut the CHANGELOG `[0.8.0] - 2026-07-18` section
  (Changed / Fixed / Added from this review), tagged `v0.8.0`, pushed.
- `mix hex.publish` as user `ddon`: package live at
  https://hex.pm/packages/beamlab_languages/0.8.0, docs on hexdocs. Tarball
  contents verified (all `lib/`, all `priv/data/`).
- Known cosmetic issue for next time: ex_doc warns that CHANGELOG entries
  reference hidden (`@moduledoc false`) modules (`BeamlabLanguages.Conjugation`,
  `…Validation.validate!/2`) — docs still published; reword or unhide later.
- All review findings are now closed except the D3 nits (HSK label spacing,
  C2 "Proficiency" wording, HSK 7–9), deliberately left for a future pass.
