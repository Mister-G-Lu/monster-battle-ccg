# Lane Battle — Godot rules sandbox

A deliberately small, standalone Godot 4.x prototype. It is not wired to the APK, Cocos, Lua, the old server protocol, or the campaign. The focus is one readable battle loop that can be redesigned without pulling legacy systems along.

## Open and run

1. Install Godot 4.7.2 or newer (GUT 9.7.x is pinned for the Godot 4.7 series).
2. In Godot, import/open this `godot/` directory (`project.godot`).
3. Press **F6/F5** or click **Run Project**.

The game builds its interface from reusable controls at runtime; no imported art or plugins are needed for this first slice. JSON files under `data/` define card stats, `art_key` slots, and encounter/decks. This is intended to be easy to reshape before an art direction is chosen; no original-game art is bundled.

## Current battle rules

- Two commanders start at 20 health; three lanes per side.
- Each turn, the player can deploy at most one card into an open lane, then end the turn. The opponent deploys one card if it can, then combat resolves.
- A played card cannot attack on the same turn it enters. Cards in hand refill from the deck at the start of a later turn.
- **Melee:** attacks the opposing unit in its lane; if the lane is empty, hits the opposing commander.
- **Ranged:** shoots the opposing commander, bypassing lane blockers.
- **Magic:** hits the lowest-health opposing unit in any lane; if none remain, hits the commander.
- All attacks are gathered from the same pre-damage board and applied simultaneously. A unit that is defeated in that exchange still gets its attack.
- First commander to zero loses; a simultaneous zero-health result is a draw. At the turn limit, higher commander health wins (equal health is a draw).

These are intentionally simple starter rules, not assertions about the final design. Change the style handlers in `scripts/core/attack_styles.gd`, battle flow in `scripts/core/battle_rules.gd`, and content in `data/` independently.

## Structure

```text
godot/
  project.godot
  scenes/main.tscn
  scripts/main.gd                 # screen composition + input only
  scripts/core/
    battle_rules.gd               # state/actions/combat, no Node dependencies
    attack_styles.gd              # explicit melee/ranged/magic behavior registry
    content_loader.gd             # JSON loading
  scripts/ui/
    card_view.gd                  # reusable card-in-hand widget
    lane_slot.gd                  # reusable lane / deploy target widget
    commander_bar.gd              # reusable health-bar widget
    ui_factory.gd                  # shared labels and StyleBox helpers
  data/
    cards.json                    # editable card definitions
    battle_setup.json             # editable encounter/decks/limits
  tests/test_battle_rules.gd      # headless rules regression suite
```

`BattleRules.apply_player_action(state, action)` returns a new state plus events or a structured error. Gameplay randomness is seeded and rules return data events; the renderer is not the authority for damage or victory. The **Debug State** toggle shows the exact state, seed, and action history. **Replay** re-runs those player actions from the same seed; `N` starts a fresh battle with a new seed.

## Test the rules without opening the UI

```sh
make godot-test
# equivalent: godot --headless --path godot -s res://addons/gut/gut_cmdln.gd -gexit
```

See [`LIBRARY_RESEARCH.md`](LIBRARY_RESEARCH.md) for the card UI/plugin comparison and the pinned GUT/GUTCheck dependency licenses. Dragging a hand card onto an open player lane uses Godot's native Control drag callbacks; click-to-select then click-lane remains supported. Both paths submit the same rules action.

GUT tests cover content validation, invalid-action safety, lane targeting, ranged commander damage, magic target selection, simultaneous combat, replay determinism, and drag/drop payload/drop-target validation. GUTCheck instruments `scripts/core/`, writes LCOV/Cobertura reports, and fails the run below 80% core line coverage. UI components have behavioral tests but are deliberately outside the core-rules coverage denominator.
