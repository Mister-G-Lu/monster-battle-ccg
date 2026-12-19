# Godot CCG libraries and testing choices

Research checked 2026-12-15. The battle prototype intentionally keeps its rules and lane validation in local code; external card libraries should only own presentation/dragging, never decide combat legality.

## Card UI and drag/drop candidates

| Library | Fit | Trade-offs |
|---|---|---|
| [Card Framework](https://github.com/chun92/card-framework) | Best low-risk add-on candidate for the current UI-style project: Godot 4.6+, MIT, JSON card data, draggable cards, hand/pile containers, custom containers, editor previews, and a FreeCell example. It can supply card/hand motion while our battle rules still validate lane placement. | Its abstractions are pile/hand oriented. A lane board would need custom drop targets/adapters. It adds a manager/container lifecycle that may be more than this tiny prototype needs. |
| [SimpleCards V2](https://github.com/twdoor/simple-cards-v-2) | Sleek and highly relevant if standardizing on Godot 4.7.2+: UI-based draggable cards, custom faces/layouts, hand/pile/slot containers, and animated transfers. MIT. The project explicitly leaves turns and game rules to the game. | Newer, higher-version requirement, and a larger editor/layout system. Re-evaluate once the game has chosen its card art/layout and Godot version. |
| [Godot Card Game Framework](https://github.com/db0/godot-card-game-framework) | Broad feature set: hand shapes, drag/drop, targeting, animations, and scriptable card effects. | AGPL-3.0 and a broad rules/effect scripting framework. Not a good fit for a minimal, freely redesignable rules core unless that license and extra system are deliberately wanted. |
| [Godot CardPileFramework](https://github.com/Ggross98/Godot-CardPileFramework) | Lightweight separation: card/pile movement and drop-target signals are separate from gameplay rules; includes optional draw/hand/discard helpers. MIT. | Current version is C# and targets Godot 4.7.1/.NET 8, while this prototype is GDScript. Its author notes rapid iteration. Prefer it only if the project intentionally moves to C#. |

**Implemented now:** small native Godot Control drag/drop on `CardView` and `LaneSlot`. A dragged payload contains only card instance identity and hand index; the receiving lane checks that it is an empty player lane, then calls the same `BattleRules.apply_player_action()` path as click-to-select. This is deliberately less magical than a framework, avoids a new runtime dependency, and preserves authority in the rules module. `Card Framework` is the first add-on to prototype if hand fanning/hover motion becomes a time sink; `SimpleCards V2` is a stronger visual-system candidate if Godot 4.7.2+ is adopted.

## Test and coverage libraries

- [GUT (Godot Unit Test)](https://github.com/bitwes/Gut) is the established GDScript unit-test add-on. GUT 9.x targets Godot 4; the project vendors GUT 9.7.1 (MIT).
- [GUTCheck](https://github.com/andypoorman/GUTCheck) instruments GDScript at test time, exports LCOV/Cobertura reports, and supports a coverage gate. It is MIT-licensed and documents Godot 4.6+ support. The project vendors commit `6b98fa21728ed7c0208531e52ef9bb1a9e883742` and sets an 80% line-coverage gate over `scripts/core/` plus the keyword UI files (`keyword_symbols.gd`, `keyword_icon.gd`, `keyword_strip.gd`, `card_detail_popup.gd`, `card_art_library.gd`, `card_view.gd`, `unit_view.gd`, `campaign_menu.gd`, `main.gd`), not over third-party addons or unrelated presentation widgets.

The distinction matters: Godot does not provide built-in GDScript line coverage. The gate must be run in Godot (not inferred from the number of test assertions). Run `make godot-test`; it should fail if coverage is below 80% or any GUT test fails. `make godot-coverage` also runs `tools/check_changed_coverage.py` to enforce 80% line coverage on changed GDScript lines. `coverage.lcov` and `coverage.xml` are generated reports and are ignored by Git.

## Vendored dependency pins

- GUT `9.7.1`, upstream commit `aeb5d4f3f7f0a6c9b5e178876d6c99b791fda605`, MIT: `addons/gut/`.
- GUTCheck commit `6b98fa21728ed7c0208531e52ef9bb1a9e883742`, MIT: `addons/gut_check/`.

Both original license files are kept beside the vendored sources. Upgrade these together only after running the headless suite and confirming the coverage hook still enforces the threshold.
