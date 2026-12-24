# UI Design

This document describes the **implemented UI**: scene organization, layout, interaction,
target highlighting, animation responsibilities and UI↔engine synchronization.
Architecture and the remaining proposed core splits are in
[`ARCHITECTURE.md`](ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements);
battle presentation details are in
[`godot/docs/PRESENTER_ARCHITECTURE.md`](godot/docs/PRESENTER_ARCHITECTURE.md).

Source files: `godot/scripts/main.gd`, `godot/scripts/ui/battle/*`,
`godot/scripts/ui/campaign/*`, `godot/scripts/ui/cards/*`,
`godot/scripts/ui/common/*`, `godot/scenes/menu.tscn`, `godot/scenes/main.tscn`.

## 1. Scene organization

The project has **two scenes**, each a single full-screen `Control` root with a script.
Everything inside is constructed in code:

| Scene | Root node / script | Purpose |
|---|---|---|
| `godot/scenes/menu.tscn` | `CampaignMenu` → `ui/campaign/campaign_menu.gd` | Project main scene. Title/home, Card Explorer, Boss Dossier, Profile/run history, faction picker, pack deck build/editor, route map, recruit draft, deck thinning, camp, run end. |
| `godot/scenes/main.tscn` | `LaneBattle` → `main.gd` | Battle screen for training and campaign encounters. |

### Campaign menu (`menu.tscn`)

`campaign_menu.gd:_ready()` builds a fixed visual stack. The menu is the controller and
composition root; each phase body is built by a `campaign_*_screen.gd` builder over
shared helpers in `campaign_widgets.gd`; builders invoke menu action/lifecycle methods on
the host and never mutate run state (ADR-0007):

```text
CampaignMenu (Control, full rect)
├── BattleTable (shared illustrated forest backdrop)
├── TitleBackdrop (title landscape parallax/motes, shown on menu screens)
├── ColorRect veil (dimming layer; alpha/color changes per screen)
└── MarginContainer (100px left/right, 68px top/bottom)
    └── VBoxContainer body (alignment/separation set per screen)
        └── screen widgets (rebuilt by _clear() + the owning screen builder on navigation)
```

On ready: if `CampaignSession.return_to_route` is true, it clears the flag and jumps to
the phase screen (`_show_route()`); otherwise it shows the home screen. `_clear()`
removes all body children, dismisses the new-campaign confirmation, keyword popup and
deck popup, and hides the title backdrop. `_begin_screen()` re-shows backdrop, sets veil color and
body spacing. Screen methods instantiate the owning builder (`CampaignHomeScreen`,
`CampaignFactionScreen`, `CampaignDeckScreen`, `CampaignRouteScreen`,
`CampaignDraftScreen`, `CampaignRemoveScreen`, `CampaignCampScreen`,
`CampaignForgeScreen`, `CampaignExplorerScreen`, `CampaignBossDossierScreen`,
`CampaignProfileScreen`) with the menu host
reference; builders lay out widgets and invoke menu action Callables without mutating run
state. In pack mode the menu also owns `deck_tab` (`"reserve"` or `"deck"`) for the
shared build/editor screen.

Phase routing (`_show_route`) uses `CampaignSession.phase()`:

| Phase | Screen | Main content/actions |
|---|---|---|
| `faction` | Faction picker (`campaign_faction_screen.gd`) | **Starter deck** uses two steps. Step 1 (`CAMPAIGN / PICK YOUR FIRST FACTION`, `Pick your first faction`, subtitle: `Choose the faction that leads your deck.`); **Pack draft** shows a single-pick heading (`CAMPAIGN / CHOOSE YOUR PACK FACTION`, `Pick your pack faction`, subtitle: every faction pack is included, choose the faction that gets the bigger pack): **Starter deck / Pack draft** pill toggle (calls `CampaignSession.set_opening_mode`), compact **DIFFICULTY** pager (`tier_step` ◀/▶ buttons, tier title, disabled at locked/bound tiers; calls `CampaignSession.set_tier`), **HELP** toggles (`help_option` pills **Crystal +1** and **Camp Rest +1**; calls `CampaignSession.set_help_option`; optional per-run help, no permanent stats), a tier-description/unlock hint line, pack footnote (builds 10 + 10 and edits up to 12 + 12) or, in starter mode, the bottom line `Every faction starts with 10 creatures and 7 items.`, gold `TWO-FACTION STARTER` line (`Next, pick a partner and mix in 5 cards.`; pack mode shows the mixed deck bonus instead), and five compact faction cards/crests (name, tagline, `short_identity` line, Choose button; no keyword row or per-card count); choosing a faction stores the primary and opens Step 2. Step 2 (`CAMPAIGN / PICK YOUR SECOND FACTION`, `Pick your second faction`, `First faction: <name>.`): four partner faction cards (no primary) with `Adds 3 creatures · 2 items` and a card tooltip (`<Name> · <tagline>` + `Partner cards: <5 exact card names from duo.partner>`), footnote (starter swaps out 3 primary creatures + 2 primary faction items for the partner's 5 cards; 2 shared items stay), gold line (5 partner cards turn on the mixed bonus: +1 starting crystal each battle; every reward draft still offers all five factions), **Change first faction** (clears the primary pick) and **Main menu**; choosing a partner starts the run on the route. In pack mode a single faction pick starts the build screen. Copy counts (10/7/5/3/2) come from the `CampaignSession` constants. |
| `build` | Deck build (`campaign_deck_screen.gd`) | `PACK DRAFT / BUILD YOUR DECK`, hint, deck/reserve counts, **Deck / Reserve** pill tabs, scrollable `CardView` grid (click moves a card between deck and reserve; right-click inspects), **Auto-build**, **Start run** (disabled unless the deck has 10 creatures + 10 items), and **Main menu**. |
| `deck` | Deck editor (`campaign_deck_screen.gd`) | `WARBAND / DECK EDITOR`, hint and counts for the mode cap (12 creatures + 12 items in pack mode, 15 + 15 for starter decks; build stays 10 + 10), the same tabs/grid, **Auto-build** (fills to the cap and opens the deck tab), and **Done**; opened from the route **Edit deck** button in both opening modes. Clicking a card swaps it between deck and reserve; reserve cards never count toward the deck limit. |
| `route` | Route map (`_show_route_map` → `campaign_route_screen.gd`) | Act heading and step count beside a compact **BOSS DOSSIER** button (opens the current region and resolved variant); on the seven fork steps a `PATH FORK` row of compact pills (`route_option` meta) switches the active node between the main and alternate encounter, swaps the active map seal and resets focus to **Enter encounter**; earlier forks keep their chosen branch seal and name on the cleared trail. Left column with custom-drawn `RouteMap` (act nodes/ENTER button), current node type/encounter name/description and power note (`POWER_NOTES` in `campaign_route_screen.gd`; when a tier has `power_shift` and the power is timed, the note names its earlier start; overgrowth says its two-Sapling round moves earlier and passive warding shows no note), right column `ENEMY SCOUT` row of up to three scaled `CardView`s from the exact seeded enemy deck (two creatures + one item, or three creatures when the deck has no items; click to inspect), warband roster line starting with `CampaignSession.warband_name()` (`War + Fortune warband` for a duo, `War warband` for pack/legacy solo), roster sizes (with `· N in reserve` when any cards are in reserve and `· <tier> · Help: .../No help` plus `· Mixed deck +1` while active from `CampaignSession.setup_summary()`), **View deck** (read-only current-deck popup), **Edit deck** (both opening modes), **Enter encounter** and **Main menu**. Enemy deck names and full text rosters are no longer shown. |
| `draft` | Recruit draft | Header (`VICTORY / RECRUIT` or `CAMP / BONUS RECRUIT`) and next encounter name/act (`NEXT ENCOUNTER`) with a compact `SCOUT ENEMY` button that opens a popup showing the same three-card visual enemy scout (`CardView`s, click to inspect), without an enemy card-name list; five faction tabs (never restricted to the two starter factions); a gold second-faction hint line under the tabs (`Duo <Primary> + <Partner>: N card(s) with another faction. All five tabs stay open for rewards; check them for gaps: ...` for a duo run, `No second faction yet...` for a pure legacy deck, or `Mixed deck: N card(s) with another faction beside <starter>...`, then what each other faction adds: Reach/Rally, crystals, Reflect, Regeneration, disruption; counts come from `collection_card_ids()` so pack reserve cards count too, and a two-faction card counts once) and a second gold line for the mixed deck bonus (`MIXED DECK BONUS · Deck: N/4 cards from another faction for +1 starting crystal each battle` or `MIXED DECK BONUS · +1 starting crystal each battle`; deck count, not reserve); body separation 3 keeps the screen inside 1600x900; a compact gold line shows `DECK n/max creatures · n/max items | RESERVE n creatures · n items · Extra recruits go to your reserve; swap them in from the deck editor.`; selected faction identity/tagline; three `CardView` offers; neutral badge when neutral gear is present; offers always stay enabled and extras overflow to the reserve at the deck cap; **View deck** (read-only current-deck popup), then **Skip recruit** or **Back to camp**. |
| `remove` | Remove card | Heading and blurb for camp Rest (and legacy skipped-recruit saves; the camp blurb shows the current `camp_rest_left` card count), scrollable 5-column grid of `CardView`s from `collection_card_ids()` (deck plus reserve in both modes), **Keep warband / Back to camp / Finish rest**. |
| `camp` | Camp | Interlude heading, `STARTING CRYSTALS  ·  N each battle` from `starting_crystals()` (camp boon + help + mixed deck bonus − tier penalty), four option panels in a 2x2 grid (Rest with dynamic caption/description from `camp_rest_removals()`, Recruit, Crystal (+2 starting crystals), Forge), **View deck** (read-only current-deck popup) and **Main menu**. |
| `forge` | Forge camp (`campaign_forge_screen.gd`) | `INTERLUDE  /  FORGE`, title `Forge a card`, hint `Choose one owned card. All copies gain +2 HP and cost 1 less for the rest of this run.`, optional `FORGED · ...` list, scrollable card grid of eligible owned creatures, equips and armor (boosted card faces show the forge bonus), `No cards left to forge...` when empty, and **Back to camp**. Clicking a card forges it and returns to the route. |
| `failed` / `complete` | Run end | `RUN ENDED` + **Retry encounter** / **Main menu**, or `RUN COMPLETE` with the profile progress line (`profile_progress_text()`: best clear tier and next unlocked tier, or all tiers cleared). Once the profile has a clear, `complete` also shows `POST-GAME BOSS · <hydra_status_text upper>`: `Chromatic Hydra · 100 / 100 HP · 5 heads remain` (or `Hydra slain · 1 clear`), the stat line `Melee 5 · Rally 2 · Immunity · Summons a head each enemy turn from round 2 (max 2) · Damage persists across runs`, and, while `hydra_available()`, a primary **Challenge Chromatic Hydra** button beside **Main menu**. After the run's attempt it instead shows `The Hydra keeps its wounds. Clear another campaign to challenge it again.` with **Main menu** primary; a slain Hydra has no challenge button. |

**Card Explorer** (`_open_card_explorer` → `campaign_explorer_screen.gd`, opened from
home, not a run phase): heading `COLLECTION / CARD EXPLORER`, count line
`DISCOVERED  n / total  ·  SHOWING  n CARDS`, hint line, `explorer_filter` pill row
(All, War, Fortune, Balance, Nature, Chaos, Neutral, Dual), `explorer_sort` pill row
(Faction, Crystal), a 5-column scrollable `CardView` grid of the player pool paged five
cards at a time (one visible row; the page fits the 356px scroll without an inner scroll),
`explorer_page` Prev/Next pager with `Page n / m` (disabled at the
ends), and **Main menu**. Discovered cards render at full colour; undiscovered cards
stay greyed out through `CardView.set_dimmed(true)` (`dimmed`/modulate, button stays
clickable) and still open `CardDetailPopup` on click or right-click. Filter and sort
changes reset `explorer_page` to the first page. The pure helper
`scripts/core/card_explorer.gd` defines the keys: `any`, the five faction ids in
`factions.json` order (dual cards match both parent factions), `neutral` (`all` kind)
and `dual` (two or more named factions). Faction sort groups pure factions in faction
order, then dual cards, then neutral, with cost ascending and name/id tie-breaks;
Crystal sort orders cost ascending, then faction rank, name and id. The menu owns
`explorer_filter`, `explorer_sort` and `explorer_page`; enemy-pool cards are never shown.

**Boss Dossier** (`_open_boss_dossier` / `_open_boss_dossier_from_route` →
`campaign_boss_dossier_screen.gd`, opened from home or the route header, not a run
phase): heading `CAMPAIGN  /  REGION BOSS DOSSIER`, title `Boss Dossier`, four region
pill tabs (`dossier_region`: Whispering Woods, Sunken Caverns, Emberpeak, Shadowspire),
and a scrollable body with a left roster (`ENEMY ROSTER  ·  n OPTIONS`) grouped
under tier headings `ELITE  ·  n OPTION(S)` and `BOSS  ·  n OPTION(S)`. Every pre-boss
node and random `bossChoices` variant uses the single tier name Elite; bosses use Boss.
Roster buttons use `CampaignWidgets.pill_tab` (meta `dossier_entry` =
`node_id:index`) and show `ELITE  ·  name` or `BOSS  ·  name`.
The detail shows the title (`ELITE`/`BOSS`/`FINAL BOSS` — name, or an authored boss title), encounter name,
node meta with `RANDOM VARIANT n OF m` on choice entries, description,
`POWER  ·  <name>` or `NO SCRIPTED POWER`, `TIP  ·  ...`,
`DECK  ·  ...` (fixed decks, seeded pools, or `Elite deck · fixed core ...` for
authored elite decks) and up to five clickable key `CardView`s (boss and signature creatures)
in a `CampaignWidgets.scout_row`. Opened from the route it selects the current act and
resolved variant; the back button reads `Back to route` and returns to the route, or
`Main menu` from home. Data comes from `CampaignSession.boss_dossier()` and
`scripts/core/campaign_boss_dossier.gd`.

**Profile** (`_open_profile` → `campaign_profile_screen.gd`, opened from home, not a
run phase): heading `PROFILE / RUN HISTORY`, lifetime totals line
`CLEARS n · DEFEATS n · ROUNDS n · CARDS DISCOVERED n`, hint line, and when
`profile_clears() > 0` a gold `POST-GAME · <hydra_status_text upper>` status line, a
gold `WARBAND TITLE · <profile_title upper>` title line, and a 3x2 goal grid (six
panel buttons: completed goals show `DONE · <title>`, others show `progress / target`),
then `RECENT RUNS · NEWEST FIRST · LAST 20 KEPT`. With no finished runs it shows an
empty hint; otherwise a scrollable list (capped at 230px so the screen fits 1600x900)
shows newest-first rows with columns `RESULT` (`WON`/`FAILED`), `WARBAND`, `OPENING`,
`TIER`, `LAST NODE`, `NODES` (`cleared / total`) and `ROUNDS`, plus **Main menu**.

Home (`_show_home`) shows the title block above two equal-width action columns in a
centered menu block (`campaign_home_screen.gd`, menu width clamped to 820–1040 logical
px so it fits at large UI scales). The left column holds campaign actions: **Continue
campaign** (only if `CampaignSession.has_run()` and phase is an active run phase),
**New campaign** (confirmation dialog if an active run exists), **Training battle**,
and **Profile**. The right column holds **Card Explorer**, **Boss Dossier**, and
**Settings**. Each column takes half the menu width so **Boss Dossier** no longer sits
in a row beside **Card Explorer**. The first available action receives focus.
`CampaignSession.save_error` is shown in red at the bottom of the centered home
block, aligned with the left column.

**Keyboard navigation (campaign menu):** every screen rebuild focuses a default
action: the primary action when present (`Continue campaign` or `New campaign` on
home, `Enter encounter` on the route, `Retry encounter` on the failed run-end screen),
then a screen default such as the first recruit offer or card grid tile, the first
faction `Choose` button on the faction pickers, otherwise the first enabled action.
`Tab` / `Shift+Tab` and the arrow keys cycle a visible gold focus ring through the
enabled actions in layout order (`TitleAction` buttons glow, pills, faction tabs,
faction choose buttons, card tiles, result buttons and popups use
`UIFactory.focus_style`). The ring sits just outside the face so it stays visible on
already-selected pills. `Enter` activates the focused action; when no action is focused
it fires the screen's primary action at once and only shows the focus ring on other
screens. Rebuilding a screen for a filter, sort, tab or page keeps focus on the same
control when it still exists, and the screen scroll follows focus so the ring stays
on screen at large UI scales. Campaign card tiles (draft offers, deck/reserve cards,
remove grid, explorer cards, dossier and scout cards) accept focus and open or pick
with `Enter`; battle hand cards stay mouse-only so `Space` keeps its end-turn meaning.
The deck and scout popups focus `Close`, so `Enter` closes them and focus returns to
the screen default. Card detail and equipment popups also focus `Close`, so `Enter`
closes them. Closing a popup hides and frees it and releases focus before the next
screen interaction, so the next mouse click is live; a played hand card clears its
slot before the deploy animation ends. Dialogs and popups keep their own keyboard
handling. Because the route screen always focuses or fires `Enter encounter`, `Enter`
starts the encounter after a defeat retry with the keyboard or mouse.

### Battle screen (`main.tscn`)

`main.gd:_ready()` sets the theme, loads content, builds the layout with
`BattleScreenLayout.build(...)`, adds `BattlePresenter` as a child, and starts a battle
deferred. `BattleScreenLayout` adds widgets to the root `Control`; `BattlePresenter`
creates its `Playback` and `BoardView` child nodes (with `Playback` owning the
`EventAnimator` child) and owns `BattleEffects`/`BattleLog` as `RefCounted` collaborators.
`main.gd` owns a `BattleInteractionController` `RefCounted` helper (ADR-0008) for
selection, sacrifice arming, drag/key guards, shortcuts, equip-replace confirmation and
accepted action routing; `main.gd` forwards selection properties and handler wrappers.
Transient popups, confirmation dialogs, the result overlay and the content-error screen
are added to the root as needed.

Battle structure by ownership:

```text
LaneBattle (Control, main.gd)
├── BattleTable (backdrop, full rect)
├── Labels/buttons created by battle_screen_layout.gd:
│   enemy info, enemy/player captions, round, settings, speed badge, status,
│   sacrifice button, end turn button, hidden surrender button
├── CrystalGem (player crystal hexagon)
├── BattleLogPanel (built by BattleLog.build_panel, placed right side)
├── BoardLayer (Control, full rect, mouse_filter IGNORE)
│   ├── banner_host (built by BattleEffects.build_banner)
│   ├── terrain HBox rows with 3 LaneSlot controls per side
│   └── UnitView nodes spawned by BattleBoardView for deployed units
├── CardFan (BattleHandView, 4 CardView children)
├── BattlePresenter (Node, added in _ready)
│   ├── Playback (BattlePlayback Node)
│   │   └── EventAnimator (BattleEventAnimator Node)
│   └── BoardView (BattleBoardView Node)
│   (BattleEffects and BattleLog are RefCounted helpers held by presenter)
└── dynamic popups/dialogs: CardDetailPopup, ConfirmationDialog (equip replace),
    AcceptDialog (settings, debug errors), BattleResultOverlay, error screen
```

`BattleInteractionController` is a `RefCounted` helper owned by `main.gd`, not a scene
child; the equip-replace `ConfirmationDialog` is added to the root by that helper.

## 2. Battlefield layout

Layout is code-driven with anchor/span coordinates in
`ui/battle/battle_screen_layout.gd`; colors, palette and hand-fan math live in
`ui/battle/battle_layout.gd`. The viewport is 1600×900 with `canvas_items` stretch.

| Widget | Anchor (left, top) | Span (width, height) | Notes |
|---|---|---|---|
| Enemy info (`ENEMY · N MONSTERS · N EQUIP · N OTHER`) | 0.035, 0.025 | 0.36, 0.05 | Updated from engine enemy totals in sync. |
| Round label (`ROUND NN / 50`) | 0.42, 0.035 | 0.16, 0.035 | Centered. |
| Settings button | 0.615, 0.025 | 0.10, 0.045 | Opens `PlaybackSettings` dialog. |
| Speed badge (`SPEED ×N`) | 0.725, 0.025 | 0.15, 0.045 | Gold when rate ≠ 1.0. |
| Status label | 0.28, 0.075 | 0.44, 0.03 | Turn/action/error hints. |
| Enemy caption | 0.115, 0.145 | 0.18, 0.035 | Encounter title (`setup.title`) in campaign, `OPPONENT` otherwise. |
| Enemy terrain row | 0.105, 0.18 | 0.79, 0.20 | Three `LaneSlot` pads. |
| Player caption | 0.115, 0.41 | 0.22, 0.035 | `YOUR CREATURES`. |
| Player terrain row | 0.105, 0.44 | 0.79, 0.20 | Three `LaneSlot` pads. |
| Crystal gem | 0.865, 0.70 | 0.115, 0.21 | Player crystals. |
| Battle log | 0.90, 0.105 | 0.095, 0.575 | Right strip; 8-line cap. |
| Hand (`CardFan`) | 0.08, 0.635 | 0.84, 0.345 | Four fanned `CardView`s. |
| Sacrifice button | 0.035, 0.93 | 0.10, 0.052 | Arm/cancel sacrifice mode. |
| End turn button | 0.87, 0.925 | 0.105, 0.06 | `END TURN →`. |

**Terrain order:** the engine uses 0-based slots where **0 is front** and **1/2 are back
row**. The row is built in visual order `[pos 1, pos 0, pos 2]`; `frames[side]` is
re-indexed to engine position. Visually: back-left = slot 1, center = slot 0 (front),
back-right = slot 2. Diagonal ranged targeting (slot 1 ↔ enemy slot 2, slot 2 ↔ enemy
slot 1) therefore crosses the board diagonally. Both rows are centered `HBoxContainer`s
with 28px separation; each slot has 156px minimum height.

**Unit views:** `BattleBoardView.spawn_unit` creates a `UnitView` in `BoardLayer` above the
slot frames. Each panel shows faction-coloured border, portrait art, name, an
`HP n/n · ARMOR n` stat line (armor only when above zero), HP bar, keyword symbol
strip, status symbols, an equipped-item tab (opens an equipment popup with inspectable
card) and a `?` keyword-detail button. The Settings dialog has a **Monster stats size**
option (`1×`, `2×`, `3×`) that scales the HP/armor stat line (`stats_scale`). At `2×`
the panel widens slightly (132px tall). At `3×` armor moves to a second line and the
panel grows to 190px (`UnitView.scaled_panel_size`), and the equipment tab becomes a
compact `▣ ITEM` button inside the panel's bottom-left corner (tooltip names the item),
so hand cards cannot cover it. `BattleBoardView.set_stats_scale` resizes and repositions
live units. `3×` uses a 36px stat font and is the largest size that fits the two 180px
board rows; its 190px panel sits close to the hand fan, so a lifted hovered hand card
can briefly cover the panel's bottom edge. `4×` would need a taller board or fewer
panel rows. Clicking a
deployed unit card (or right-clicking its slot) opens the same full unit detail popup
as the `?` button; a selected hand card or armed sacrifice still routes slot clicks to
targeting first. Units are positioned from slot frame geometry
(`unit_origin`/`unit_position`) and tweens are relative to those origins, so overlays
do not affect layout containers.

**Backdrop and theme:** `ui/common/battle_table.gd` draws the shared illustrated forest
backdrop (`art/forest_arena.svg`) with light shafts/fireflies and is also used by the
campaign menu. `ui/common/ui_factory.gd` supplies the dark theme, styleboxes, labels,
buttons and faction colors/names; card faces use parchment surfaces with faction-coloured
borders. The hand fan uses `Layout.hand_layout` to fit four cards in the hand anchor with
rotation, hover scale `1.08`, hover lift `18px`, and hover z-index 40.

## 3. Card interaction

### Selection and click-to-play

- `BattleHudView.render_hand(engine, selected, targets, interactive, sacrifice_mode, frames)`
  configures each `CardView` with card data, selected flag, playability and affordability.
  A card is playable when `interactive`, affordable (`cost <= crystals`) and
  `engine.can_play(index)`; in sacrifice mode all held cards are marked selectable
  regardless of cost/targets. Unaffordable cards are dimmed via modulate.
- `CardView` is a `Button` with its face rendered into a `SubViewport` and displayed with
  a subtle tilt shader (`card_tilt.gdshader`) responding to hover. Left click emits
  `card_selected(hand_index)`.
- `BattleInteractionController.on_hand_pressed(index)` (through the
  `main._on_hand_pressed` facade wrapper): ignored while input is locked; if sacrifice
  mode is armed, immediately submits a hand sacrifice; otherwise toggles selection
  (`selected = index if selected != index else -1`) and re-renders with target
  highlights. `main.gd` forwards `selected`/`sacrifice_armed` to the helper.
- With a card selected, clicking a legal `LaneSlot` emits `slot_clicked(side, pos)` →
  `main._on_slot_pressed` → `BattleInteractionController.on_slot_pressed` →
  `_try_move(selected, side, pos)`. Illegal clicks show an error; an illegal drop is
  rejected earlier by slot drop data.

### Dragging and repositioning

- `CardView._get_drag_data` returns `{"kind": "battle_card", "hand_index": ..., "card_uid": ...}`
  and emits `card_drag_started(hand_index)` (not when the card is disabled or has no
  uid). The drag preview reuses the rendered card face texture at full size and keeps the
  grab point under the pointer.
- `BattleInteractionController.on_hand_drag` (via `main._on_hand_drag`) sets `selected`
  and calls `presenter.set_targets(engine.get_place_slots(index))` to highlight legal
  targets **without rebuilding the hand mid-drag**.
- `LaneSlot._can_drop_data` accepts only payloads with `kind == "battle_card"` when the
  slot is `targetable`; `_drop_data` emits `card_dropped(hand_index, side, pos, card_uid)`.
- `BattleInteractionController.on_hand_dropped` (via `main._on_hand_dropped`) verifies
  the hand card's current uid matches the dragged uid (error "That card changed while
  dragging; try again." otherwise), then calls `_try_move`. If a drag is released
  outside a legal slot, `main._notification(NOTIFICATION_DRAG_END)` delegates to
  `handle_drag_end`, which clears the selection when input is unlocked and sacrifice
  mode is not armed.
- **Repositioning on the board:** there is no free dragging of deployed units. Placement
  is deterministic by engine rules: deploying a monster into an occupied own slot shifts
  residents right; deaths, sacrifices and unsummons compact slots left; a Fear hit
  swaps front/back; equipment attaches to an existing own monster and replaces any
  previous item. `BattleInteractionController._try_move` checks engine legal targets,
  and if a player equip/armor would overwrite an existing item (`_item_being_replaced`),
  it shows a `ConfirmationDialog` ("Replace equipment?") before committing; cancel clears
  the selection.

### Inspection and detail popups

- **Right-click** any hand/draft/remove `CardView` → `inspect_requested(card)`:
  - Hand: `BattleHandView` forwards `detail_requested(card)` to `main._show_card_detail`.
  - Campaign screens connect directly to `_show_card_detail`.
- Clicking a deployed unit card, right-clicking its `LaneSlot`, clicking a card inside a
  unit's equipment popup, or clicking the `?` button on a `UnitView` opens the same
  `CardDetailPopup` with full keyword/status explanations, symbols, values, HP/armor,
  equipment data and unit state for either side. `slot_inspect_requested` forwards
  right-clicks; left-clicks with no selected hand card or armed sacrifice inspect the
  slot's unit. `CardDetailPopup.replace_owned(existing, parent, card, on_hidden)` accepts
  a freed previous handle, opens a new popup, and calls `on_hidden` when it closes so the
  owner clears its handle; `replace()` and `dismiss()` also ignore freed handles.
  `_reset_battle_state()` and `CampaignMenu._clear()` dismiss the popup on restart/rebuild.
- On card faces, keyword symbols replace full names; values are shown only when
  meaningful (`KeywordSymbols.uses_value`). The detail popup shows merged powers,
  statuses, descriptions, any `lore` paragraph on two-faction cards, and
  card-type notes (for example, consume-only powers are marked not active on armor).

### Sacrifice mode

- `Sacrifice` button (bottom-left) calls `BattleInteractionController.toggle_sacrifice`
  (through `main._toggle_sacrifice`), which toggles `sacrifice_armed` when input is
  unlocked and `engine.own.is_sacrifice` is true. While armed, the button text becomes
  `CANCEL SACRIFICE`, its label turns gold, the status text changes to "Choose one of
  your creatures or cards to sacrifice." and `_render_ui` marks all occupied own slots as
  targetable (and all hand cards selectable).
- Clicking a hand card calls `engine.handle_sacrifice({"is_hand": true, "pos": index})`
  through the helper; clicking an own occupied slot calls
  `engine.handle_sacrifice({"is_hand": false, "pos": pos})`. Enemy slots and empty slots
  are not accepted. **Esc** calls `cancel_selection()`, clearing selection/sacrifice mode
  and restoring the previous status text. Input is locked during playback.

### Keyboard shortcuts, settings and errors

- `main._unhandled_key_input` delegates to `BattleInteractionController.handle_key`,
  which handles pressed non-echo keys when `engine != null`:
  - **Space** — end turn (`end_turn`, calls `engine.handle_attack()`).
  - **F** — cycle playback speed via `main._toggle_fast` / `Layout.next_playback_rate`,
    save rate, update badge.
  - **N** — start a new training battle only when not in a campaign battle.
  - **Esc** — cancel selection and sacrifice mode.
- **Settings**: `PlaybackSettings` dialog offers monster stats sizes `1×, 2×, 3×`
  (`STATS_SCALES`, max `3`; persisted as `display/monster_stats_scale`), animation rates
  `0.5, 0.75, 1.0, 1.5, 2.0, 2.5`, and a sound-effects toggle; all persist to
  `user://playback_settings.cfg`. In battle, choosing a stats size calls
  `main._set_stats_scale(scale)` -> `presenter.set_stats_scale` ->
  `BattleBoardView.set_stats_scale`, so live and future units update at once; the saved
  size loads when a battle scene starts. The 1.0×
  baseline uses `PlaybackSettings.DURATION_BASE = 2.0`, so it matches the old 0.5× pace
  and gives beginners time to follow each action; 2.0× now matches the old 1.0× pace. In
  battle, selecting a rate calls `main._set_playback_rate(rate)`, which sets
  `presenter.speed = PlaybackSettings.speed_for_rate(rate)` (`DURATION_BASE / rate`,
  higher rate = faster playback). The dialog is available from the campaign home screen
  and the battle top bar.
- **Action errors:** engine `handle_*` calls return `""` on success or a string error
  code. `main._show_error(code)` always plays the `"error"` SFX; in debug builds
  (`OS.is_debug_build()`) it also opens an `AcceptDialog` titled "Action not available"
  with text from `Layout.error_message(code)`. Release builds skip the popup.
- **Startup content errors:** missing/invalid JSON or failed
  `BattleContent.validate_content` replaces the battle UI with
  `BattleErrorScreen.show_error(message)`.
- **Surrender:** `BattleInteractionController.surrender` (exposed through
  `main._surrender()`) calls `engine.handle_surrender()` and `_after_action()`, but the
  layout creates the surrender button with `visible = false` and no visible control is
  wired to it today.

## 4. Legal-target highlighting

- `BattleEngine.get_place_slots(hand_pos)` computes legal targets using **player
  perspective** (`own` = player side, `enemy` = enemy side):
  - returns empty lists if the card is missing, unaffordable, or (for consume) a lone
    `crystal` power;
  - **monster:** every position `0..first empty own slot`;
  - **equip/armor:** occupied own slots where every set bit of the card's `kind` is in
    the monster's `kind`, or when the card has the `all` flag (64);
  - **consume:** occupied, non-immune targets on the side(s) allowed by the **first
    power's** `target_type` (`own`, `enemy`, or `all` for both).
- When a card is selected, `BattleHudView.render_hand` calls `set_targets(targets)` which
  sets `LaneSlot.set_targetable(pos in list)` on every player/enemy frame. `LaneSlot._draw`
  lifts the pad, brightens its fill and draws its position mark (`MELEE` for slot 0,
  `RANGED` for 1/2) in gold when targetable; `_can_drop_data` requires `targetable`.
- During drag, only the glow is updated (`presenter.set_targets`) and the hand is left
  intact. During command playback `interactive` is false, so the hand is non-interactive
  and all target highlights clear (targets are passed only when `selected >= 0` and
  interactive). After playback finishes, `_render_ui(not engine.is_over)` re-evaluates
  playability and target highlights from the engine.
- For sacrifice mode, `_render_ui` synthesizes targets `{"own": occupied own slots,
  "enemy": []}` and highlights those pads; hand cards become selectable via
  `sacrifice_mode`.

## 5. Animation responsibilities and command playback

| Component | Type | Owns |
|---|---|---|
| `BattlePlayback` | `Node` child of presenter | Command queue, `_playing`/`busy`, all `cmd_battle_*` handlers, HUD/board mirror updates, final engine sync, emits `playback_finished`/`battle_over`; owns the `EventAnimator` child, forwards `speed`, and delegates all tweens/waits (including sync fade-in) without owning `_dur`. |
| `BattleEventAnimator` | `Node` child of playback | Nested attack event playback, lunge tracking (`_returning`), deploy/attach/swap/dead/unsummon tweens, destroy feedback, `fade_in_unit` sync pop-in, event effects/SFX, all speed-scaled `wait`/`_dur`, crystal float anchor. Never mutates engine state. |
| `BattleEffects` | `RefCounted` helper | Shake, nudge, bursts/particles, flash/pulse, action cues, floating numbers, ghost card, projectiles, banners. Creates tweens/timers on its host node and scales durations by its own `speed`. |
| `BattleBoardView` | `Node` child of presenter | `units`, slot layout/geometry, `UnitView` spawn/kill/compact/swap/remove, board movement tweens; emits `unit_shifted`/`unit_removed`. |
| `BattleHudView` | `RefCounted` helper | Hand card faces, HUD totals/crystals/round/status, target highlights, crystal pulse tween. |
| `BattleHandView` + `CardView` | `Control`s | Fan layout, hover tweens, inspect signal, card scale/tilt shader; no rules or selection decisions. |
| `BattleLog` | `RefCounted` helper | Log panel and wording, 8-line cap; no animations or speed scaling. |
| `main.gd` | `Control` root | Lifecycle/settings/results/error routing, render and layout/presenter wiring; forwards selection facade properties/wrappers; never animates engine outcome directly. |
| `BattleInteractionController` | `RefCounted` helper owned by main | Selection/sacrifice state, drag/key guards, shortcuts, equip-replace confirmation and accepted move/sacrifice/end-turn/surrender intents through the engine `handle_*` API. |

### Playback sequence

`main` calls `presenter.enqueue(engine.take_commands())` after `engine.start()` and after
each accepted player action (`_after_action`). `BattlePlayback.enqueue`:
- if commands are empty, immediately emits `playback_finished`;
- otherwise appends to `_queue`, sets `_playing = true`, `busy = true`, and starts
  `_drain()`;
- `_drain()` pops one command at a time and `await _play_command(cmd)` sequentially; when
  empty it clears busy flags, runs `_sync_from_engine()` and emits `playback_finished`.
- `presenter.busy` forwards `playback.busy`; `main._input_locked()` returns true while
  busy or game over, which disables buttons, cards and shortcuts that check it.

Command handlers in `_play_command`:
- `cmd_battle_start`: sets status subtitle (`Battle joined` fallback).
- `cmd_battle_init`: builds both hands (explicit `hand_pos`), monster totals + crystal
  counts, renders hand/crystals; sets crystals to `STARTING_CRYSTALS` for initial display.
- `cmd_battle_round`: updates `ROUND %02d / %02d` (denominator from `engine.opts.get("max_rounds", 50)`; note the engine timeout check uses hardcoded `BattleEngine.MAX_ROUNDS = 50`, see `GAME_DESIGN.md` §1).
- `cmd_battle_prepa`: syncs crystals, sets turn status/log/banner/SFX; player prep shows
  deploy/equip instruction on round 1 and play instruction later.
- `cmd_battle_phase`: shows `YOUR ATTACK` / `ENEMY ATTACK` banner and status when a side
  has attackers.
- `cmd_battle_move`: syncs crystals, logs card, animates deploy (hand card flies to slot
  for player; enemy drops in) with resident shift mirroring engine slot shifting, or
  attaches equip/armor/consume with ghost/pulse effects, sets the hand slot to
  `new_card`.
- `cmd_battle_punish`: updates hand/total mirror, logs the forced sacrifice, shows red
  `-1 CARD` floater and `HAND PENALTY` / `DECK PENALTY` banner.
- `cmd_battle_discard`: syncs crystals, logs sacrificed card/unit, replaces hand card or
  kills/compacts board unit, and updates the monster-total mirror (final sync restores
  authoritative totals when a replacement draw keeps the total unchanged).
- `cmd_battle_attack`: iterates `event_list`; melee `anim` events pair with lunge logic
  (`animator` `_begin_lunge` for melee, followed by damage landing, return tween), other
  events go through the animator's event playback, then `_return_lungers` finishes any
  pending returns. Nested visuals live in `BattleEventAnimator`
  (`playback.animator`); playback calls `animator.animate_deploy`, `animate_attach`,
  `apply_dead`, `apply_unsummon`, `apply_swap` and `wait` for motion/timing.
- `cmd_battle_sync`: rebuilds hands, monster totals, crystals and board units from
  `sync_actor_list` (used after scripted token summons/board buffs); new units fade/scale
  in.
- `cmd_battle_over`: waits, logs result, banner (`VICTORY`/`DEFEAT` etc.), then emits
  `battle_over(winner)`; `playback_finished` follows after drain.

### Attack event feedback

`BattleEventAnimator` handles engine event types (`play_attack` / `_play_event`):
- `anim`: action cue/log; `melee` waits briefly (real lunge handled in `_apply_attack`),
  `ranged` plays a projectile, `magic` pulses/flashes caster/target, `heal`/`heal_all`
  pulses green, other powers flash target/caster (thorns/counter/reflect/silence/etc.).
- `damage`: subtracts from displayed HP, red flash/nudge, floating `-N`, SFX and screen
  shake for `value >= 4`; schedules lunge returns.
- `heal`: adds displayed HP (no cap applied in playback; engine event value is already
  the actual healed amount), green flash/floater/SFX.
- `armor`: adjusts displayed armor; detaches item if armor reaches 0; blue floater.
- `dead`: logs, bursts particles, SFX/shake, kills/removes the unit view, adjusts
  monster total, compacts slots.
- `status`: adds status symbol/round to unit view and shows purple label.
- `crystal`: adjusts HUD crystals, renders crystals, float/SFX for player.
- `destroy`: detaches item/clears armor and shows `SHATTERED` feedback.
- `unsummon`: fades/slides out unit, clears slot, compacts and adjusts monster total +1
  (engine total is unchanged; corrected by final sync — see §6).
- `swap`: swaps unit views in board and tweens positions.
- `armor_block` (presentation-only today): shows `BLOCKED`; not emitted by the current
  engine. Unknown event types wait briefly.

**Timing and speed:** `BattleEventAnimator._dur(base)` multiplies durations by `speed`;
speed is set from the UI as `PlaybackSettings.speed_for_rate(rate)` (`DURATION_BASE / rate`
with `DURATION_BASE = 2.0`), so 1.0× uses the old 0.5× pace and a 2× UI rate gives the
old 1.0× durations. `PlaybackSettings.rate_for_speed(speed)` maps back for the **F**
toggle. `Speed` propagates to `BattlePlayback` (which forwards it to
`BattleEventAnimator`), `BattleBoardView`, `BattleHudView` and `BattleEffects` via
`BattlePresenter.speed` setter. Pausing/stopping playback (`presenter.pause_playback`)
clears pending commands and resets transient effects (used by tests/UI cleanup).

### Result flow

- On `playback_finished`, `main._playback_finished()` re-renders (`interactive =
  not engine.is_over`), then if `engine.is_over` calls `_finish_battle_ui()`: disables
  buttons, snapshots `_result_title` from setup before the campaign advances, calls
  `CampaignSession.finish_battle(engine.win_user_id == engine.own.user_id, engine.round)`
  for campaign battles, and shows `BattleResultOverlay`.
- Overlay stats come from `engine.round` and `presenter.totals` after sync. The kicker
  uses `Layout.result_kicker(campaign_battle, _result_title, current_node.name)`.
  The payload sets `timeout = (engine.end_reason == "timeout")`; timeout results use the
  shared `BattleLog.timeout_outcome(won, player_left, enemy_left)` wording: the playback
  banner and overlay heading show **TIME LIMIT REACHED**, and the log/status/overlay line
  says `Time limit reached` instead of wipeout text. Win/loss comes from `won`; totals
  only split an outnumber win (`you outnumbered the enemy and win`) from a tie win
  (`tied forces; you survived and win`). A timeout loss says the enemy outnumbered you
  and tells the player to retry.
- Hydra battles call `CampaignSession.finish_hydra_battle(won, round, remaining_hp)`
  instead of `finish_battle()`; the payload adds `hydra_fight`, `hydra_hp`, `hydra_damage`
  and `hydra_saved`, and uses kicker `POST-GAME BOSS · THE CHROMATIC HYDRA`. Overlay
  heading is **HYDRA SLAIN** on a win, **TIME LIMIT REACHED** on a timeout loss, else
  **DEFEAT**; the line is `The Chromatic Hydra falls. Its heads are silent.` on a win or
  `The Hydra endures. Damage dealt is kept for your next run.` on a saved loss (unsaved:
  `The Hydra endures. Its damage could not be saved.`). Stats rows are `Hydra HP left`
  (`x / 100`) and `Damage dealt` instead of creature totals. The primary button is always
  **Return to Shadow Road** and `_on_result_primary` routes straight to `menu.tscn`, so a
  Hydra timeout never retries in place; `_leave_to_menu()` clears `hydra_battle_active`.
- Training overlay primary button is **Rematch** (`_rematch()` restarts the battle in
  place with a new random seed), switching to **Retry encounter** on a timeout loss for
  the same action; campaign overlay primary is **Continue campaign** on win, **Retry
  encounter** on a timeout loss, or **Continue** on a normal loss. Campaign **Retry
  encounter** calls `CampaignSession.retry_current()` and restarts the same encounter in
  place (`_start_battle()`); the other campaign buttons route to `menu.tscn`.
  **Main menu** routes to `menu.tscn`; for campaign battles `_leave_to_menu()` clears
  `CampaignSession.return_to_route` so the menu opens home instead of the route screen.
  Campaign `finish_battle` set `return_to_route = true`, so **Continue** opens the route
  dispatcher (draft/camp/complete after a win, failed screen after a loss).
- The overlay takes keyboard focus on its primary button: **Enter** activates the
  focused button, **Tab**, **Shift+Tab** and the arrow keys cycle between the primary
  and **Main menu** buttons, and **Space** is swallowed so ending a turn never confirms
  a result. If focus is lost, **Enter** activates the primary button.

## 6. Visual state synchronization

Two layers exist, with different authority:

1. **Authoritative battle state** — `BattleEngine` actors, slots, hand and command buffer.
   It changes synchronously when `main` calls `handle_*`.
2. **Visual mirrors** — `BattlePlayback` + `BattleEventAnimator` + `BattleHudView` +
   `BattleBoardView`:
   - `hud.hand_cards` (`{"player": [4], "enemy": [4]}`), `hud.totals`,
     `hud.crystals`, round/status labels, enemy info label;
   - `board.units` (`{"player": [3], "enemy": [3]}` of `UnitView`s), slot frames and
     targetable flags;
   - card face configuration, item tabs, unit HP/armor/status displays.

Playback updates mirrors incrementally as commands/events animate. At the end of every
drain, **`BattlePlayback._sync_from_engine()` is the authoritative catch-up**:
- `hud.update_enemy_info(engine)` recomputes the enemy info label from enemy totals;
- for each side, copies the actor's 4 hand cards via `_store_hand` into HUD snapshots,
  sets monster total and crystal count from the actor;
- for each board position, compares the `UnitView` uid with the engine slot monster
  uid: frees/replaces mismatched views with `spawn_unit`, or updates existing
  hp/armor/item/statuses and snaps unit position to slot origin;
- frees/clears extra views for empty engine slots, renders crystals, prunes orphans and
  updates the round label.
- Any visual drift during playback (such as the temporary +1 HUD total for `unsummon`)
  is repaired here; playback input is locked until the sync completes and
  `playback_finished` is emitted.

After `playback_finished`, `main` calls `presenter.render_hand(...)` with fresh engine
state (`can_play`, affordability, targets) and `sync_hover_with_pointer(true)` so hover
state re-syncs when the pointer rests on a card that was disabled during playback.

**Synchronization boundaries to keep:**
- Engine never waits for animations or reads UI state; it emits commands synchronously.
- UI never sends mutations to engine actors/slots; it only calls `handle_*` and queries
  targeting/display data. `BattleHudView.update_enemy_info` and playback's
  `_sync_from_engine` only read engine state.
- If adding a new command/event, add its handler to `BattlePlayback` (not views or
  `main`); add nested event/motion visuals to `BattleEventAnimator`; ensure either the
  incremental mirror updates are correct or they are covered by the final sync.
  `BattleBoardView.unit_shifted`/`unit_removed` exist so playback/animator can keep lunge
  return targets valid without accessing board internals.
- `BattleHandView` hover state is UI-local; `main` resets it on `_after_action` and
  resyncs it after playback.

## 7. Shared visual and audio components

- **Cards and art:** `CardArtLibrary` resolves `res://art/cards/<art_key>.svg`, caches
  textures and overlays them on `CardIllustration` (procedural fallback if missing/broken).
  `CardView` uses a `SubViewport` face, tilt shader and `KeywordStrip`; `UnitView` uses the
  same art/keyword pieces for deployed units and equipment popups.
- **Keyword UI:** `KeywordSymbols` owns names, descriptions, active-value rules, merged
  powers and status rows; `KeywordIconDrawer` (`keyword_icon_drawer.gd`) owns icon-key
  mapping and code-drawn vector icons behind `KeywordSymbols.icon_key`/`draw_icon`.
  `KeywordIcon`/`KeywordStrip` render compact rows on card faces and unit panels;
  `CardDetailPopup` renders full explanations. Updates to keyword behavior should update
  engine, metadata, icon drawer and tests together (see `CONTRIBUTING.md`).
- **Campaign widgets:** `CampaignWidgets` (`campaign_widgets.gd`) owns shared campaign
  labels/title actions, faction cards/tabs, pill tabs (`pill_tab`, `tab_row`), card tiles
  and scrollable card grids (`card_tile`, `card_scroll_grid`, `hide_empty_card_grid`),
  camp choices, draft hover and the enemy scout row/header/panel; per-screen builders
  (`campaign_*_screen.gd`) compose them into the
  menu body. `RouteMap` custom-draws a carved-seal trail with cleared/active/upcoming
  states and an invisible focusable ENTER button positioned over the active node; it
  emits `enter_requested` on press. `FactionEmblem` draws code-built crests per faction.
  `TitleBackdrop` parallaxes the generated `shadow_road_title.svg` with drifting motes;
  `TitleAction` is the carved stone button used across campaign screens.
- **Audio and preferences:** `Sfx` synthesises all WAVs in code (`click`, `select`,
  `deploy`, `equip`, `spell`, `melee`, `ranged`, `magic`, `hit`, `heal`, `status`,
  `crystal`, `death`, `turn`, `error`, etc.); `PlaybackSettings` persists speed, sound
  toggle and monster stats size in `user://playback_settings.cfg`.
- **Theme/colors:** `UIFactory.dark_theme()`, panel/text/gold palette constants in
  `ui_factory.gd` and `battle_layout.gd`; faction colours: war red, nature green, balance
  purple, chaos gold, fortune blue, neutral silver. Every card border, unit panel and
  equipment tab uses its card's faction colour. Two-faction cards split the frame
  left/right between both faction colours, show both names (for example `War / Nature`),
  and add a `LORE` block in the detail popup.

## 8. UI boundaries and non-goals

- The UI does not compute combat outcomes, costs, card targeting rules or campaign
  progression; those belong to `BattleEngine`/`BattleModel` and `CampaignSession`.
- `main.gd`/`BattleInteractionController` validate drops against
  `engine.get_place_slots` before calling engine methods, but the engine remains the
  final validator and returns error codes.
- New reusable animation/visual helpers go in `BattleEffects`, `BattleBoardView` or
  `BattleHudView`; nested attack-event/motion visuals and tween timing go in
  `BattleEventAnimator` (`battle_event_animator.gd`); new `cmd_battle_*` handling goes in
  `BattlePlayback`; selection/input/equip-confirm changes go in
  `battle_interaction_controller.gd`; keyword icon drawing goes in
  `keyword_icon_drawer.gd`. New shared widgets/theme helpers go in `ui/common/` and
  `ui_factory.gd`; shared campaign widgets go in `campaign_widgets.gd`; layout constants
  and pure UI helpers go in `battle_layout.gd`.
- Remaining proposed splits (typed `BattleEvents`, `BattleController`/full
  `BattleModel`, narrowing `BattleAI`, optional campaign session persistence helpers) and
  the rationale are in
  [`ARCHITECTURE.md`](ARCHITECTURE.md#10-current-architecture-vs-proposed-improvements).
  They are not implemented; do not introduce or document them as existing modules.
