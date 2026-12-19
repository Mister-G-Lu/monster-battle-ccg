# Monster Battle CCG — Godot 4 Client

A standalone, data-driven lane-battler client for the **full Lua engine port**.
It is based on the Lua rules in `src/manager/offline_battle.lua`: crystal
economy, sacrifice/immolation, positional combat (front melee / back ranged /
magic), consume spells, statuses, shifting slots, scripted enemy powers, and a
**deck-wipeout win condition** (first side with zero monsters anywhere —
draw pile, hand, or board — loses). House rules: both sides start with 3
crystals and gain 3 more at the start of each new round (unspent crystals
carry over). Ending a turn with no creature on your board is a skipped turn:
the next card of your deck is sacrificed (monster pile first, then item pile,
then a creature from your hand, else any hand card). That card gives no
crystal, but the +3 round income still applies.

The campaign uses authored regions and bosses with a 3-card faction recruit
draft after each victory: open the recruit screen, preview any of the five
factions' three offers (crests and identity text included), then recruit one
card or skip to remove a card from your deck. See
[`PVE_ROGUELITE_PLAN.md`](docs/PVE_ROGUELITE_PLAN.md).

## Run

Open this directory in Godot **4.7+** and press F5 to open the main menu.
Choose New campaign to enter The Shadow Road, or Training battle to open the
standalone encounter. Campaign progress and recruit choices are saved locally.
A new campaign starts with the faction picker: five crests explain each
faction's identity (War, Fortune, Balance, Nature, Chaos) and choosing one
starts a full 10-creature, 7-item starter deck in that faction's colours. The
first two creatures and two items become your first battle hand. After a win,
the recruit screen lets you switch between all five factions to compare their
offer before taking a card; offers always include a creature and an item from
that faction and never offer a third copy of a card already in your deck.
Skipping the recruit lets you remove one card from your deck instead, and the
recruit screen shows the next encounter's act and faction.
The final boss's hero health phase remains planned. No external assets required: all card text is generated
from `data/cards_player.json` + `data/cards_enemy.json`. The title landscape and
the battle forest clearing are illustrated SVG backdrops painted by Python
scripts (`tools/generate_menu_art.py`, `tools/generate_battle_art.py`); card
faces, icons, effects and animated battle atmosphere are code-built.

Faction readability: every card, unit panel and equipment tab uses its card's
faction colour for the whole border (war red, nature green, balance purple,
chaos gold, fortune blue, neutral silver). The card face names the faction
next to the card type (e.g. `CREATURE · WAR`), unit panels show the faction on
the powers line, and attached equipment colours its tab by the item's faction.

Controls: click a hand card to select it, then click a glowing slot, or drag
the card from hand to a glowing slot · **Settings** sets battle speed and
toggles sound effects · **Space** ends the turn · **F** cycles battle speed ·
**Sacrifice** arm-then-pick for immolation (pick a hand card or one of your
creatures) · **Esc** clears a selection · **N** starts a new training battle
and rematches from the result screen. After a campaign win, **Continue
campaign** opens the faction recruit screen; after a campaign loss it opens
the RUN ENDED screen, where **Retry encounter** returns to the route map.

Keyword symbols: card faces and unit panels show a compact symbol (and value)
for each keyword instead of spelling its name. Right-click a hand or draft
card, click a card in the equipment popup, or click the **?** button on a unit
panel to open the full keyword explanation. Card symbols are code-drawn, so no
external icon library or licence is needed.

## Commands

```sh
# regenerate card data after editing CSVs (run from repo root)
python3 godot/tools/export_cards.py

# repaint the illustrated backdrops (title landscape + battle clearing)
python3 godot/tools/generate_menu_art.py
python3 godot/tools/generate_battle_art.py

# run GUT tests headlessly
cd godot
godot --headless --import . >/dev/null 2>&1
godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gexit
# or: make godot-test   (from the repo root)

# run GUT tests + check 80% line coverage on changed GDScript lines
make godot-coverage

# static syntax check (no engine required)
gdparse godot/scripts/**/*.gd godot/tests/*.gd
```

CI runs the same headless test suite and the changed-line coverage check via `.github/workflows/godot-test.yml`.

## Layout

```text
godot/
  scenes/main.tscn          # single scene; root node has the script below
  data/cards_player.json    # 440 level-1 cards: the draftable player pool — generated
  data/cards_enemy.json     # 1,162 cards: levels 2+, tokens, flags=0 bosses — generated
  data/battle_setup.json    # encounter config: decks, enemy scripted power
  data/factions.json        # faction identities, crests and starter decks
  art/                      # generated illustrated SVG backdrops (title + battle)
  tools/export_cards.py     # CSV -> both pools generator + balance pass (see docs/CARD_DESIGN.md)
  tools/card_overrides.json # hand-curated pool/stat escapes for the exporter
  tools/generate_menu_art.py   # title landscape -> art/shadow_road_title.svg
  tools/generate_battle_art.py # battle clearing -> art/forest_arena.svg
  tools/check_changed_coverage.py # 80% changed-line coverage check from coverage.lcov
  scripts/
    main.gd                 # bootstraps the UI in code and wires input to the engine
    core/
      battle_engine.gd      # full battle rules port — no Node dependencies
      battle_model.gd       # Actor/Slot/side data + power/status constants
      content_loader.gd     # JSON config loading + deck-id validation
    ui/
      card_view.gd          # draggable card button (symbols, drag payload, inspect)
      faction_emblem.gd     # code-drawn faction crest medallions
      card_illustration.gd  # procedural card portrait drawn in the card frame
      keyword_symbols.gd    # keyword names, explanations and code-drawn icons
      keyword_icon.gd       # one drawn keyword symbol control
      keyword_strip.gd      # compact symbol row for cards and unit panels
      card_detail_popup.gd  # full keyword explanation popup
      battle_table.gd       # battle backdrop + animated light shafts/fireflies
      title_backdrop.gd     # title landscape parallax and drifting motes
      lane_slot.gd          # lane cell + click/drop signals, target glow
      unit_view.gd          # board monster view: hp, statuses, attached items
      forces_bar.gd         # wipeout meter (forces remaining) per side
      crystal_gem.gd        # big blue hexagon crystal counter beside the hand
      battle_presenter.gd   # command playback -> animations, screen state
      campaign_menu.gd      # title, faction picker, route map, recruit and thinning screens
      route_map.gd          # animated act route with the ENTER prompt
      playback_settings.gd  # battle speed + sound toggle dialog
      sfx.gd                # procedural sound effects (no audio assets)
      ui_factory.gd         # Theme + widget builders (styleboxes, labels, buttons)
  tests/
    test_battle_engine.gd   # rules regression: economy, combat, statuses, powers
    test_battle_presenter.gd # playback: dead units vanish, survivors shift, deploy inserts
    test_content.gd         # loader validation + setup/deck integrity
    test_drag_drop.gd       # UI: configure, drag payload, click-to-move
    test_campaign_session.gd # faction start, route, save/reload, retry
    test_campaign_factions.gd # faction crests, starter decks, picker UI
    test_battle_layout.gd   # hand fan fit, hover clearance, route map prompt
    test_crystal_gem.gd     # blue crystal hexagon: value, font fit, bounds
    test_sfx.gd             # synthesized sounds + persisted toggle
    test_faction_borders.gd # faction border colours, labels, arena backdrop
    test_keyword_symbols.gd # keyword symbols, explanations, popup, unit panel
    test_keyword_ui_wiring.gd # hand/draft right-click popup wiring
    support_draw_probe.gd   # test helper that draws every keyword symbol
    balance_sim.gd          # headless AI-vs-AI mono-faction and Mr. Pay to Win simulator
    economy_probe.gd        # crystal-flow and finisher-cost probe
```

Coverage: `.gutcheck.json` instruments `scripts/core/` plus the keyword UI
files (`keyword_symbols.gd`, `keyword_icon.gd`, `keyword_strip.gd`,
`card_detail_popup.gd`, `card_view.gd`, `unit_view.gd`, `campaign_menu.gd`,
`main.gd`) and enforces an 80% line gate. `make godot-coverage` also runs
`tools/check_changed_coverage.py` to check that at least 80% of changed
executable lines are covered in every changed file and in total. Override the
comparison base with `make godot-coverage COVERAGE_BASE=<commit>`.

Balance simulation: `tests/balance_sim.gd` runs headless AI-vs-AI games with
mono-faction decks (both sides use the battle AI). From `godot/` run:
`./tools/Godot_v4.7.1-stable_win64_console.exe --headless --path . -s res://tests/balance_sim.gd -- --seeds 20 --deck-mode random`
`random` draws a fresh deck each game and is the primary faction sample;
`--deck-mode fixed` plays one hand-picked example deck per faction (illustrative
only, not a balance estimate). Mono decks use faction-specific gear only
(neutral all-kind gear is excluded). The script prints faction win rates,
head-to-head results, side bias, and the fixed deck lists.

Deck-building check: `--deck-mode crafted` plays the hand-built `CRAFTED_DECK`
(Balance magic core: two copies each of its five chosen monsters, Staff Of
Flight x2, Ebony Staff, Armor Of Darkness x2, Potion and Dragon'S Tear) against
fresh random mono-faction decks from both side assignments. Random decks sample
10 distinct monsters, 3 random equips and 2 random armors from the faction
pool, so crafted's 2-copy limit and chosen gear are the deckbuilding edge. Run:
`./tools/Godot_v4.7.1-stable_win64_console.exe --headless --path . -s res://tests/balance_sim.gd -- --seeds 100 --deck-mode crafted`.
On the current card data and default base seed, `--seeds 100` gives 94.0%
same-faction (188W-12L) and 92.1% against all random mono-factions (921W-79L);
the mode exits non-zero if the same-faction winrate is not above 50%. The fixed
example decks are not optimized lists; crafted mode is the hand-built-vs-random
check.

Crystal-economy probe: run `tests/economy_probe.gd` with
`-- --seeds 25` to print per-round crystal buckets for cheap and random decks,
the Sabershark comparison, and cost-5/6/7 boss castability. See
`docs/FINISHER_DESIGN.md` for the results and the implemented per-faction
6-cost finishers.

Mr. Pay to Win check: add `--deck-mode p2w --p2w-deck all --opponents random`
(or `--opponents fixed`) to play the legendary two-faction decks against the
mono field from both sides. Decks: `all_legendary` (Balance + War, only epic
cards, up to 2 copies), `legendary_core` (one copy of each unique Balance + War
legendary monster plus strong fillers), and `war_fortune` (all-legendary War +
Fortune weapon deck). The report includes the same-seed mono baseline and
non-timeout win rates; add `--baseline 0` to skip the baseline run.

## Design boundaries

- Rules stay in `scripts/core/` with **zero Node dependencies** so they are
  testable headlessly; `battle_engine.gd` is a pure state machine driven by
  input commands and returning UI command packets.
- UI (`scripts/ui/`, `main.gd`) never decides outcomes — it sends intents to
  the engine and animates what the engine emits. Every playback ends with a
  sync from engine state.
- Content is data: cards come from CSV-exported JSON; encounters from
  `battle_setup.json`. The runner does not hardcode card ids.
