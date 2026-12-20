# ADR-0002: Data-driven JSON content, validation and cost audit

## Context

The project has a large card catalog (1,557 cards in `godot/data/cards.json`: 440 player
and 1,117 enemy cards, including monsters, equipment, armor and consume spells), multiple
acts and encounters, five faction starter decks, and an effect pricing model used to keep
card costs consistent. Content is edited frequently for balance and design passes, and
the game must stay runnable from a clean checkout without a custom editor or external
database. Card art is also generated (original SVGs) from keys stored in card data.

## Decision

- Keep a **single canonical card database** at `godot/data/cards.json`; every card has a
  `pool` of `"player"` or `"enemy"`. Do not split the pools into separate card files or
  hardcode card stats in GDScript.
- Keep the other content in dedicated JSON files: `campaign.json` (regions, nodes, pools,
  fixed `deckIds`, scripted powers, tokens), `battle_setup.json` (training encounter,
  `max_rounds`, enemy power), `factions.json` (faction identity and 10-creature/7-item
  starter decks), and `effect_costs.json` (CV pricing table/schema v1).
- Load and validate at boundaries:
  - `content_loader.gd` reads JSON, requires a `cards` array, unique non-empty ids and a
    valid `pool`.
  - `battle_content.gd:validate_content` validates card types/health/cost, deck shape,
    known card ids, pile types, player-pool membership and positive `max_rounds` before a
    battle starts; `main.gd` shows `BattleErrorScreen` on failure.
  - `campaign_session.gd` resolves/validates encounters, fixed decks, seeded pools and
    starter decks; it filters unsupported enemy powers via `SUPPORTED_POWERS`.
  - `effect_cost.py` is the single source of CV math used by the audit exporter/check;
    `effect_cost_audit.py` checks player card costs against `data/effect_costs.json`.
- Card art is addressed by `art_key`; `check_godot_sanity.py` verifies every card art key
  has one well-formed, unique SVG under `godot/art/cards/`, and `CardArtLibrary` falls
  back to procedural `CardIllustration` if an asset is missing/broken.
- Sanity/test tooling (Godot sanity checks, content/encounter/faction/art tests) is part
  of the content workflow; card-cost changes require the effect audit.

## Alternatives considered

- **Per-card Godot Resource files or GDScript definitions:** rejected because of the
  large catalog, bulk balance edits, merge conflicts and the need for Python cost/art
  tools to read the same data easily.
- **A database or external service:** rejected; single-player local game, no runtime
  backend, and JSON files in git are sufficient and portable.
- **Generating a single compiled content blob:** rejected; direct JSON keeps diffs and
  review understandable and avoids an extra build step.
- **One schema covering all power semantics:** not implemented; validators currently
  check structure/ids/content constraints while engine loops tolerate unknown power names.
  A stricter schema remains a future option (see consequences).

## Consequences

- Cards, encounters, factions and pricing are inspectable, diffable and editable with
  standard tools; the runtime needs only the JSON files and Python tools need only the
  standard library.
- Validation responsibility is split across `content_loader.gd`, `battle_content.gd`,
  `campaign_session.gd` and tool scripts. Power names and target semantics are
  string-based; malformed power entries can be skipped silently rather than rejected at
  load time.
- Adding a new keyword/power requires touching data conventions, engine handling, AI
  scoring/target filters where relevant, `KeywordSymbols` metadata/icons and tests.
- Art keys must stay unique and backed by generated SVGs; the sanity gate and
  `test_card_art.gd` enforce this, and the card-art generator is a Python tool rather
  than a runtime dependency.

## Current status

**Accepted — implemented.** See `godot/data/*.json`, `godot/scripts/core/content_loader.gd`,
`battle_content.gd`, `campaign_session.gd`, `godot/tools/checks/effect_cost*.py`, and
`godot/docs/CARD_DESIGN.md`, `EFFECT_COST_DESIGN.md`, `ART_ASSET_PLAN.md`.
