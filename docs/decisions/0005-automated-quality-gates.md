# ADR-0005: Automated quality gates (sanity, duplication, coverage, hooks)

## Context

The project is developed by humans and coding agents, carries a large JSON content set
and a delicate rules port, and relies on headless determinism. Regressions can come from
behavior changes, duplicated helpers, scene/path drift, dynamic GDScript access that hides
errors from static checks, missing tests for changed lines, or content/art mismatches. The
team wants fast local checks (including without the Godot binary), a consistent pre-commit
and pre-push gate, and matching CI so a clean check means a clean review.

## Decision

- **Headless GUT test suites:** `.gutconfig.json` discovers only `tests/unit/` and
  `tests/ui/` (`include_subdirs: false`, prefix `test_`). Shared fixtures live in
  `tests/support/`; headless simulations live in `tests/simulations/` and run with
  `godot -s`. `run_gut.py` fails on broken/ignored tests and on exit-time ObjectDB or
  resource leak warnings.
- **Coverage gate:** `.gutcheck.json` instruments `res://scripts/` (tests/addons excluded)
  with an 80% overall target and `fail_on_skipped: true`; `check_changed_coverage.py`
  enforces **80% line coverage per changed file and in total** from LCOV for the diff range.
- **Duplicate gate:** `check_duplication.py` rejects byte-identical files, identical
  top-level function bodies, copied 4-line blocks beyond thresholds and new production
  function names that reuse an existing name in staged mode; scans tracked and untracked
  sources, handles staged renames, excludes `godot/art/` and allows an explicit
  `# dup-ok: <reason>` exemption for genuine intentional duplicates.
- **Godot sanity gate:** `check_godot_sanity.py` (no engine required) checks project main
  scene/autoload/plugins, scene ext-resources and literal `res://` references, JSON
  parsing/duplicate keys, card ids/pools/art keys/SVG uniqueness and well-formedness,
  faction starter references, `.gutcheck.json` source dirs, Python syntax, GDScript
  no duplicate top-level functions/mixed indentation/conflict markers, explicit return
  types on production functions, direct property/method/signal access (no string-name
  `.set/.call/.connect/.emit_signal`, no `Callable(self, "name")`), literal `res://` loads
  and `RefCounted` core rule (with the `CampaignSession` autoload exception).
- **One runner:** `godot/tools/checks/run_checks.py` runs static checks by default and
  adds GUT + changed-line coverage with `--tests`; supports `--staged` and `--committed`
  snapshots (refusing if `godot/` working-tree files do not match the snapshot).
- **Repository hooks:** `make hooks` sets `core.hooksPath=.githooks`. `.githooks/pre-commit`
  runs `run_checks.py --staged --tests`; `.githooks/pre-push` requires a clean `godot/`
  tree and checks committed coverage for the whole push range (base from `COVERAGE_BASE`,
  merge-base with the remote branch/`origin/main`, or `HEAD~1`).
- **CI:** `.github/workflows/godot-test.yml` runs shell syntax checks (`sh -n`), a
  syntax-only `gdparse` pass from `gdtoolkit` over `godot/scripts` and `godot/tests`,
  duplicate/sanity checks, headless import, GUT, simulator smoke runs
  (`campaign_sim --mode smoke`, `economy_probe --seeds 1`,
  `balance_sim --seeds 1 --deck-mode fixed`) and changed-line coverage against the
  PR/push base. `.github/workflows/release.yml` handles tag/manual packaging.

## Alternatives considered

- **Manual review only:** rejected; subtle rules/content regressions and copy-paste drift
  are easy to miss, especially with agents.
- **A single coverage percentage for the whole repository:** kept as a GUTCheck target,
  but insufficient alone because untouched high-coverage code can mask new untested lines;
  the changed-line per-file gate was added.
- **Allow dynamic GDScript access/loads and rely on runtime tests:** rejected; string
  property/method/signal access and dynamic paths hide rename/path bugs from static
  analysis and break the sanity scanner's guarantees.
- **Separate third-party linters or coverage services:** rejected/not needed; GUT +
  GUTCheck + standard-library Python checks keep dependencies small. `gdtoolkit` is used
  only for the `gdparse` syntax parse in CI, not as a linter or formatter; `gdlint` and
  `gdformat` are not part of the gate. GUTCheck and GUT are vendored with pinned
  research notes (`godot/docs/LIBRARY_RESEARCH.md`).

## Consequences

- Most rule, content, convention and coverage regressions are caught locally before
  commit/push and again in CI, with no Godot binary required for static checks.
- The workflow has friction: pre-commit requires `godot/` changes to be staged (refuses
  unstaged/untracked files under `godot/`), pre-push requires a clean `godot/` tree,
  new code needs tests covering at least 80% of changed lines per file and in total, and
  copy-pasted blocks/names fail unless refactored into shared helpers (or explicitly
  exempted with a reason).
- Scripts must follow literal `res://` loads, direct typed access, explicit return types
  and `RefCounted` core rules; some legitimate dynamic/test patterns require renaming or
  helper changes. Any change to these gates is itself architectural (update this ADR and
  workflow docs).
- Art/data/tool changes must keep JSON/scene/art/sanity invariants current; a stale path
  or unreferenced art key fails fast.

## Current status

**Accepted — implemented.** See `godot/tools/checks/`, `godot/tools/run_godot.py`,
`.githooks/`, `.github/workflows/godot-test.yml`, `godot/.gutconfig.json`,
`godot/.gutcheck.json`, `Makefile`, root `README.md` (`Useful scripts and commands`),
and `godot/README.md` (`Commands`, `Linting, formatting and naming`,
`GDScript conventions`).
