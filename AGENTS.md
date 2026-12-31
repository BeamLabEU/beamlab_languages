# Agent Guide for beamlab_languages

## Project Overview

`beamlab_languages` is an Elixir library providing curated linguistic metadata for human languages. It is a **compile-time data library** with zero runtime dependencies, no GenServer, no ETS, and no runtime file I/O.

- **Language**: Elixir (requires `~> 1.18`)
- **Package manager**: Mix
- **Source**: `https://github.com/BeamLabEU/beamlab_languages`
- **License**: MIT
- **Version**: See `mix.exs` (`@version`)

## Key Characteristics

- All data is embedded at compile time from JSON files in `priv/data/`.
- The public API lives in `BeamlabLanguages` (`lib/beamlab_languages.ex`).
- Supporting modules are `BeamlabLanguages.Language` (struct), `BeamlabLanguages.Conjugation` (compile-time conjugation loader), `BeamlabLanguages.Levels` (compile-time proficiency-level loader), and `BeamlabLanguages.Reflexive` (per-language reflexive-verb rules).
- Every function that takes a language code normalizes it internally via `normalize/1`.
- Predicates (`has_gender?/1`, `known?/1`, `has_verb_conjugation?/1`) return `false` for unknown/`nil`/non-string input rather than raising.
- `direction/1` returns `:ltr` for unknown codes (safe default for rendering).

## Build & Test Commands

```bash
# Install dependencies
mix deps.get

# Compile
mix compile

# Run tests
mix test

# Format code
mix format

# Run all pre-commit checks — fails on any problem, rewrites nothing:
# compile --warnings-as-errors, deps.unlock --check-unused,
# format --check-formatted, credo --strict, dialyzer, then tests (MIX_ENV=test)
mix precommit
```

## Git Workflow

- **Work directly on `main`.** Commit and push to `main` — do not create feature branches.
- If a change is large or risky enough that branching seems warranted, **ask the maintainer first** rather than branching on your own initiative.

## Project Structure

```
lib/
  beamlab_languages.ex              # Public API
  beamlab_languages/
    language.ex                     # %Language{} struct
    conjugation.ex                  # Compile-time conjugation loader
    conjugation/
      validation.ex                 # Compile-time conjugation JSON validation
    levels.ex                       # Compile-time proficiency-level loader
    reflexive.ex                    # Per-language reflexive-verb rules
priv/data/
  languages.json                    # Core language metadata (54 languages)
  levels.json                       # Proficiency level systems (CEFR, JLPT, HSK)
  conjugation/
    en.json                         # Per-language conjugation paradigms
    fr.json
    it.json
    nl.json
test/
  beamlab_languages_test.exs        # Main test suite (doctests + unit tests)
```

## Data Files

### `priv/data/languages.json`

A JSON object keyed by 2-letter ISO 639-1 codes. Each value is an object with:

- `name` (string) — canonical English name
- `native_name` (string) — endonym
- `direction` (string) — `"ltr"` or `"rtl"`
- `has_gender` (boolean)
- `genders` (list of strings) — e.g. `["m", "f"]`, `["m", "f", "n"]`, `["c", "n"]`

**Important**: The `"c"` (common) gender is real and used by Danish, Dutch, and Swedish. Do not assume only `"m"`, `"f"`, `"n"` exist. (Norwegian `no` is `["m", "f", "n"]` — the standard three-gender analysis for Bokmål and Nynorsk.)

### `priv/data/conjugation/<code>.json`

Per-language conjugation paradigms. Schema (as of v0.4; tenses gained `"level"` in v0.4):

```json
{
  "verb_groups": [
    {"key": "...", "label_native": "...", "label_en": "..."}
  ],
  "persons": [
    {"key": "...", "label_native": "...", "label_en": "..."}
  ],
  "paradigm": {
    "modes": [
      {
        "key": "...",
        "label_native": "...",
        "label_en": "...",
        "tenses": [
          {"key": "...", "label_native": "...", "label_en": "...", "level": "A1"}
        ]
      }
    ]
  }
}
```

- `verb_groups` may be `null` if the language has a paradigm but no pedagogical group system.
- Order of `modes` and `tenses` is **teaching order** — opinionated and must stay stable across versions. Within a mode, tenses never step back down in `level` (enforced by a test).
- Every label entry must have both `label_native` and `label_en`.
- Tense `"level"` is a CEFR / JLPT / HSK key marking curriculum placement; omit it if genuinely unknown. Every Dutch, English, French, and Italian tense currently has one.
- Person keys must end in `sg` / `pl` / `du` — grammatical number is derived from that suffix by the loader.

## Adding or Updating Data

1. Edit the relevant JSON file(s).
2. Run `mix test` to verify.
3. Run `mix format` if you edited `.ex` files.
4. Update `CHANGELOG.md` under `## [Unreleased]` or the appropriate version section.

**Do not** bump the version in `mix.exs` unless explicitly asked.

## Code Conventions

- All public functions in `BeamlabLanguages` have `@spec` and doctests.
- Use `String.t()` and `boolean()` in specs, not `binary()` / `bool()`.
- Pattern-match on the `%Language{}` struct in function bodies; do not access fields directly via map syntax in public API functions.
- Conjugation functions delegate to `BeamlabLanguages.Conjugation`; do not inline that logic.
- Normalize input via `normalize/1` before any lookup. Return safe defaults (`false`, `nil`, `[]`, `:ltr`) for invalid input.
- Gender codes are strings (`"m"`, `"f"`, `"n"`, `"c"`), not atoms.

## Architecture Notes

- `BeamlabLanguages` reads `priv/data/languages.json` at compile time via `@external_resource`. Editing the JSON triggers automatic recompilation. (Mix tracks external resources by content hash — a bare `touch` does not recompile; an actual content change does.)
- `BeamlabLanguages.Conjugation` reads all `priv/data/conjugation/*.json` files at compile time. Each file is declared as `@external_resource`, and the directory itself is too — so adding a new `<code>.json` also triggers recompilation. Every file is validated by `BeamlabLanguages.Conjugation.Validation.validate!/2` at compile time; a malformed file fails the compile naming the file and the problem.
- `BeamlabLanguages.Levels` reads `priv/data/levels.json` at compile time via `@external_resource`.
- `BeamlabLanguages.Reflexive` is code, not data: per-language morphological rules as pattern-matched function heads (currently `fr` and `it`).
- The `@aliases` module attribute maps deprecated/regional codes (`"nb"`, `"nn"` → `"no"`; Java legacy `"iw"` → `"he"`, `"in"` → `"id"`; removed ISO `"mo"` → `"ro"`; Android/Chrome `"fil"` → `"tl"`, the only accepted 3-letter code) to canonical ones.
- The `@level_systems` module attribute maps language codes to proficiency systems (`"zh"` → `"hsk"`, `"ja"` → `"jlpt"`, `"ko"` → `nil`); CEFR is the default for every other known language.
- There is intentionally no runtime configuration, no ETS caching, and no dynamic code loading.

## Testing Guidelines

- Tests are in `test/beamlab_languages_test.exs`.
- Doctests are enabled (`doctest BeamlabLanguages`).
- Tests are `async: true`.
- When adding new language data, add tests covering:
  - The new code is returned by `list_codes/0`
  - `get/1`, `name/1`, `native_name/1`, `direction/1`, `has_gender?/1`, `genders/1` return expected values
  - If adding conjugation data: `has_verb_conjugation?/1`, `verb_groups/1`, `persons/1`, `conjugation_paradigm/1`, `tense_level/3`
- The existing "data integrity" test verifies every entry has all required fields and valid values.
- Paradigm-agnostic tests already cover every conjugation file (label presence, level validity against `levels(level_system(code))`, shared person keys, code membership in `languages.json`) — a new paradigm gets them for free.

## Things to Avoid

- Do not add runtime dependencies. This library ships with zero.
- Do not add GenServer, Agent, or ETS. All data is compile-time.
- Do not change the shape of existing JSON schemas without updating both the Elixir code that reads them and the tests.
- Do not break the safe-default contract: unknown/`nil`/non-string input must not raise for predicates.
- Do not remove or rename public functions without a major version bump.
