# Game Design — Implemented Rules

This document describes gameplay that **is implemented in the current code and data**.
Authoritative implementation: `godot/scripts/core/battle_engine.gd` facade and its
`battle_combat_resolver.gd`, `battle_status_system.gd`, `battle_deployment_system.gd`
and `battle_encounter_system.gd` collaborators, plus `battle_model.gd`, `battle_ai.gd`,
`campaign_session.gd`, and `godot/data/*.json`.
Design rationale and balance history live in
[`godot/docs/CARD_DESIGN.md`](godot/docs/CARD_DESIGN.md),
[`EFFECT_COST_DESIGN.md`](godot/docs/EFFECT_COST_DESIGN.md),
[`FINISHER_DESIGN.md`](godot/docs/FINISHER_DESIGN.md) and
[`PVE_ROGUELITE_PLAN.md`](godot/docs/PVE_ROGUELITE_PLAN.md).

When a rule is unclear, this document marks it as **Uncertain / verify** instead of
inventing an answer.

## 1. High-level goal

- **Win condition:** wipe out every enemy monster in the enemy's draw pile, hand and
  board (`Actor.get_monster_total() <= 0`). You lose when your own monster total reaches
  zero. The player's wipeout is evaluated first if both are zero at the same check.
- **No hero or face damage:** creatures attack enemy creatures only. An attack with no
  valid blocker simply whiffs.
- **Stall limit:** the engine enforces the hardcoded `BattleEngine.MAX_ROUNDS = 50`.
  If the player ends preparation while `round >= 50`, the side with more monsters left
  wins; a tie goes to the player. `battle_setup.json` also contains `max_rounds: 50`;
  it is validated and used for the HUD's `/ NN` display, but the timeout check reads
  `MAX_ROUNDS` only. Changing the JSON value alone does not change the enforced limit
  (see §11 and `ARCHITECTURE.md` §8).
- **Surrender:** `handle_surrender()` immediately awards the win to `"enemy"`.
- Card economy is crystal-based; cards are grouped into **monsters** and **items**
  (`equip`, `armor`, `consume`).

## 2. Board, hand and deck setup

- **Battle slots:** 3 per side, positions 0..2. Position 0 is the front/melee slot;
  positions 1 and 2 are back-row/ranged slots. Slots stay left-filled: deaths and
  sacrifices compact remaining units toward 0.
- **Hand:** 4 slots per side. Slots 0 and 1 hold monsters; slots 2 and 3 hold items
  (equip/armor/consume). Empty slots stay empty.
- **Draw piles:** each side has a `monster_card` pile and an `item_card` pile, built from
  the deck lists, shuffled with the battle's seeded RNG, then the opening hand is drawn:
  2 monsters into hand slots 0–1 and 2 items into hand slots 2–3.
  - **Opening hand picks:** for the first campaign battle only, `CampaignSession.encounter`
    passes `opening_hand` (the first 2 starter monsters + first 2 starter items); the
    engine draws those specific cards from the shuffled piles if present, otherwise falls
    back to the pile front. Training and later battles draw randomly from the shuffled
    piles. `opening_hand` is passed only when `run.node == 0`.
- **Card instance:** each card in a battle is a dictionary copy with a unique `uid`
  (`player_###`/`enemy_###` for monsters, `player_i###`/`enemy_i###` for items), card
  definition fields, `id`, `cost`, `hp`, `kind` bitmask, `kind_list`, `power_list`,
  `user_id` and `hand_pos`. Cards missing from `cards` are skipped during deck loading.
- **Starting crystals:** player starts with
  `max(0, 3 + max(0, player_crystal_bonus) - max(0, player_crystal_penalty))`; enemy starts
  with `3`. Campaign encounters set the bonus from camp crystal boons plus the Crystal help
  option, and the penalty from the selected difficulty tier. Both sides gain `+3` crystals
  at the start of each new round. Unspent crystals carry over. (Constant names:
  `STARTING_CRYSTALS = 3`, `ROUND_CRYSTAL_GAIN = 3`.)
- **Opening deployment limit:** campaign node `w1` sets `openingDeployLimit: 1`, which
  `encounter()` maps to `enemy_opening_deploy_limit`. The AI limits enemy monster
  deployments on **round 1 only** to that count (`BattleAI.prep`); the player has no
  opening deploy limit.

## 3. Round and turn flow

`BattleEngine.handle_attack()` is the player's **End Turn** action and runs a full round
transition synchronously:

1. `BattleEngine.start()` sets `round = 1`, crystals, emits `start`, `init`, `round`,
   and enters the player's preparation (`is_sacrifice = true`).
2. **Round 1 preparation:** player may play cards, sacrifice once, then press End Turn.
   There is **no player attack phase on round 1**.
3. **End Turn (handled by `handle_attack`):**
   1. If the player has no creature on the board, apply the empty-board penalty (§4.6).
   2. If `round > 1`, run the player's attack phase.
   3. Begin the enemy's preparation (`enemy.is_sacrifice = true`, emit `cmd_battle_prepa`).
   4. Fire the encounter's scripted enemy power (§8).
   5. Run enemy AI preparation (§7).
   6. Run the enemy's attack phase.
   7. Increment `round`, grant both sides `+3` crystals, emit the new round and begin the
      player's next preparation.
4. Thus on rounds 2+ the order is: **player preparation → player attack phase → enemy
   preparation → enemy attack → next round**. On round 1 the enemy still prepares and
   attacks after the player first ends turn.
5. **Surrender** ends the battle immediately at any time `is_over` is false.

Attack phases collect all living board units at the start of that phase, including units
deployed during that side's preparation. Attackers act in slot order (`0`, `1`, `2`);
dead units are skipped.

## 4. Card categories, playing cards and timing

| Type | Hand pile | Played by | Target |
|---|---|---|---|
| `monster` | Monster (slots 0–1) | Deploy into own board | Own empty/first-empty slot or an occupied slot before it. |
| `equip` | Item (slots 2–3) | Attach to own monster | Own living monster whose `kind` matches the item's `kind` bits, or any monster if the item has the `all` flag (bit 6 = 64). |
| `armor` | Item (slots 2–3) | Attach to own monster | Same kind rule as `equip`. |
| `consume` | Item (slots 2–3) | Cast spell | Own/enemy monster slot depending on the card's first power target type. |

### 4.1 Cost and replacement draw

- A card can be played only if `actor.cur_crystal >= card.cost` and a legal target
  exists (`get_place_slots`). `can_play` is true when the legal target lists are not
  both empty.
- Playing a card deducts its cost, resolves its effect, then draws a replacement from the
  matching pile: **monster** for a played monster; **item** for a played equip/armor or
  consume. If that pile is empty, the hand slot becomes `null`.
- The player can act only while playback is idle and the battle is not over (enforced by
  `main.gd` input locking). The engine methods themselves do not carry an explicit phase
  enum check beyond `is_over`, `is_sacrifice` for sacrifices, and target/cost checks.
  **Uncertain / API note:** direct engine callers are responsible for calling actions in
  the intended order; tests and simulators drive the API explicitly.

### 4.2 Deploying monsters and positioning

- Legal deployment positions are `0..first empty slot` inclusive
  (`Actor.get_cur_monster_slot_pos()`). If the board is full (no empty slot),
  deployment is rejected (`battle_deploy_slot_full`).
- Deploying into an occupied slot **shifts residents right** to make room. Slots remain
  contiguous/left-filled. A unit deployed into slot 0 becomes the new front; a unit
  deployed at the first empty slot joins the back.
- A slot's monster and attached item share one `Slot`; when deployed, `set_monster`
  initializes `cur_hp` to the card's `hp`, clears the item, armor durability, statuses and
  one-shot flags, then rebuilds merged powers.
- A monster's attack mode priority (`Slot.rebuild_powers`) is **magic > melee > ranged**;
  `attack_type` is set to the first present and is used by `add_attack` and display.

### 4.3 Equipment, armor and replacement

- Equip/armor cards can target only the acting side's own deployed monster (enemy
  equipment moves are rejected in engine: `equip_target_card_is_null`). Every set bit of
  the item's `kind` must be present in the monster's `kind` (`(monster_kind & kind) == kind`),
  unless `kind & 64` (all) is set; otherwise the move is rejected
  (`battle_monster_kind_not_match`).
- Attaching an item calls `Slot.set_item(card)`:
  - `cur_ad` (armor durability) = item `hp` + the **boost** power value from the unit's
    merged monster+item powers.
  - The item's `power_list` is merged with the monster's into `power_map` (values sum by
    power name). Power names found on both stack.
  - If a monster already had an item, the new item **replaces** it; the old item is
    discarded (not returned to hand or deck) and its powers disappear. In the player UI,
    `main.gd` shows a confirmation dialog before overwriting an existing item.
- **Armor (`cur_ad`)** is durability, not a permanent stat: it absorbs melee/ranged
  damage (§6), decreases by the amount absorbed, and when it reaches 0 the item is
  removed (`clean_item` rebuilds powers). It does not refresh each round.
- Monster-side `boost` contributes only once an item is attached (per keyword metadata;
  `cur_ad` is only set by `set_item` or consume `armor`/`boost` effects).

### 4.4 Consume cards and powers

- **Legal target side:** `get_place_slots()` reads the **first power's** `target_type`:
  `"enemy"` offers enemy occupied slots, `"own"` offers own occupied slots, `"all"` offers
  both sides' occupied slots. Immune targets (`immunity` power) are excluded from legal
  targets.
- **Gating (`BattleDeploymentSystem.consume_gating_error`):**
  - A consume whose only power is `crystal` is rejected: `extra_crystal_use_desc`
    ("sacrifice fuel only").
  - The cast must match a power's side: any power with `target_type "enemy"` for an
    enemy-targeted cast, `"own"` for own-targeted, or `"all"` for either. If none matches,
    `battle_consume_deploy_target_fail`.
  - The target slot must exist and be occupied; immune targets are rejected with
    `battle_immunity_consume_card`.
- **Resolution:** all powers in `power_list` are applied in order to the chosen target
  slot/side (`_apply_card_powers`). After paying cost and drawing a replacement item, a
  `cmd_battle_move` is emitted; non-empty effect events are emitted in a following
  `cmd_battle_attack` (`is_fight_stage: false`), then `check_game_over()`. A consume cast
  can therefore end the battle.
- **Damage/heal powers** (`BattleCombatResolver.apply_damage_heal_power`): `damage` (single target), `heal`
  (single target, capped at max HP), `damage_all` (every unit on the anchored target
  side), `heal_all` (every unit on that side), `chance` (random victim on that side,
  70%–130% of value, minimum 1).
- **Control/utility powers** (`BattleCombatResolver.apply_control_power`):
  - `entangle`: 50% roll; applies Entangled for 1 round if not already entangled.
  - `silence`: applies Silenced for 1 round to every non-immune unit on the anchored
    side.
  - `crystal` / `draft`: grant the caster `value` crystals.
  - `swap`: swap the anchored side's front unit (slot 0) with a random occupied back-row
    unit (slots 1–2); no-op without both.
  - `destroy`: only when target `cur_ad > 0`, clears `cur_ad` and removes the item
    (emits a `destroy` event).
  - `disarm`: only when target `cur_ad > 0`, removes the item and emits `destroy`.
  - For both `destroy` and `disarm`, an attached item with `cur_ad == 0` is left in place.
  - `unsummon`: removes the target monster from the board, compacts slots and appends it
    to its owner's `monster_card` pile (so it stays alive in the wipeout count and can be
    drawn again; it does not count as a kill).
  - `disease`: applies Diseased for 2 rounds unless target has `immunity`.
  - `disease_all`: applies Diseased for 2 rounds to every non-immune unit on the anchored
    side.
  - `boost` / `armor`: add `value` to the target's `cur_ad` (engine support; current card
    data uses `boost` on equipment/monsters, not as a consume power — see §11).
- Consume damage is dealt with `damage_type = "others"` and no source slot; see §6 for
  the consequences (shields/armor/reflect/warding do not reduce it).

### 4.5 Sacrifice (immolation)

- Once per preparation while `actor.is_sacrifice` is true (both sides reset it at the
  start of their preparation; the player gets one sacrifice per turn):
  - **Hand card:** gain crystals by card type: monster **2**, armor/equip/consume **1**,
    plus any `crystal` power value on the card. The sacrificed card is replaced by
    drawing the next card of the same pile (`monster` or `item`).
  - **Own board monster:** gain **1** crystal (`"battle": 1`). The monster and its
    attached item are removed; remaining units compact left. No replacement hand card is
    drawn. This lowers the owner's wipeout counter and can trigger an immediate loss if
    it was the last monster.
- A hand sacrifice does not lower the board; removing a hand monster can still reduce the
  monster total if not replaced by a drawn monster.
- **Spoils:** when a card is sacrificed from hand or board, each living unit on
  that side with `spoils` deals 1 damage to the opponent's front unit. This uses
  `damage_type = "others"` with no source slot (ignores Shield, Mshield,
  Reflect, armor and Warding), emits a `spoils` animation event and damage
  events on `cmd_battle_attack` after `cmd_battle_discard`, and resolves before
  `check_game_over()`. A carrier that is itself the sacrificed board unit does
  not trigger. The forced empty-board penalty in §4.6 does not trigger Spoils.
- After either sacrifice, `check_game_over()` runs.
- AI follows the same one-sacrifice-per-prep rule. Its sacrifice scorer adds a
  Spoils bonus when living carriers can damage the enemy front; `_ai_sacrifice`
  emits the Spoils events and calls `check_game_over()`.

### 4.6 Empty-board penalty (skipped turn)

When the player ends the turn with no creature on their board (`_get_front_slot(own) == null`),
the engine forcibly sacrifices one card from the player's side before continuing:

1. first card in the monster draw pile (`from: "monster_deck"`), else
2. first card in the item draw pile (`from: "item_deck"`), else
3. a monster from hand (first found), else any hand card (`from: "hand"`; hand slot is
   cleared).

No crystals are gained for this penalty (unlike voluntary sacrifice), and it can trigger
a wipeout loss immediately. If the monster pile was popped, the monster total drops by
1; emptying the hand also drops the count if it held a monster. The +3 round income still
applies if the battle continues. The enemy is not subject to this penalty separately: its
AI prepares before attacking.

## 5. Combat resolution

Each side's attack phase runs `_prepare_attack_auras(actor)` (facade to
`BattleStatusSystem.prepare_attack_auras`, which clears round buffs on both sides and
reapplies auras, activating charge for the attacking side), then collects living board
slots in order and calls `BattleCombatResolver.slot_attack` for each. A unit attacks with **one**
mode, chosen in this order:

1. **Magic** — if `get_magic_strength() > 0` and not Silenced.
   - Target: the enemy unit in the **same slot position**, or else the front-most
     occupied enemy slot. If no target exists, the attack whiffs.
   - A unit with positive magic returns `true` from the magic attempt even if it has no
     target, so it does not fall through to melee/ranged that phase.
   - Magic is reduced by Mshield and can be partially reflected (§6); Shield and armor do
     not apply to magic.
2. **Melee** — if `get_melee_strength() > 0` and the unit is in slot 0 **or** has `reach`.
   - Target: enemy slot 0 if occupied, else the front-most occupied enemy slot; whiffs if
     none.
   - After the primary hit: `thrash` deals its value to the first occupied enemy
     back-row slot if the primary target survived; `trample` (only when attacker is in
     slot 0) deals its value to every back-row unit.
   - **Fear:** after the primary hit (and after Thrash/Trample), if the target
     survived, the attacker is still alive, has `fear`, and has not used it this
     battle, swap the
     enemy front unit with the occupied enemy back-row slot that has the lowest
     current HP (tie: lower slot index) and mark the attacker's `used_fear`. A
     lethal hit or an empty back row does not consume Fear.
   - **Onslaught:** if the Melee attack killed the target, the attacker has
     `onslaught`, is alive, and has not used it this round, mark `used_onslaught`
     and immediately make one more Melee attack against the enemy front. The
     extra attack is not recursive. `prepare_attack_auras` clears
     `used_onslaught` at the start of each attack phase; a new unit also starts
     with fresh flags (`set_monster`).
3. **Ranged** — if not melee/magic-attacking, `get_ranged_strength() > 0`, and unit is in
   a back-row slot (position 1 or 2; slot 0 does not use ranged).
   - Natural target: diagonal opposite back slot — position 1 targets enemy position 2;
     position 2 targets enemy position 1. If that slot is empty, falls back to the
     front-most enemy slot.
   - **Aggro:** if any living enemy has `aggro`, the first such unit in slot order draws
     the shot instead.
   - **Stealth:** if the final target has `stealth` and is not in slot 0, the shot is
     redirected to the front-most enemy slot.
   - Whiffs if no target exists. (Ranged has no "ranged" fallback if the unit is in slot 0.)

**Entangled** units skip their entire attack (`Slot.can_attack()` returns false).

**On-hit resolution (`BattleCombatResolver.after_hit`):** `strike_target` emits the attack
animation event, applies damage via `_damage_slot` (facade to `damage_slot`), then calls
`after_hit`. `after_hit` first checks
whether the target is dead (or gone):

- If the target died, and the attacker has `drain_crystal`, the attacker gains +1 extra
  crystal and emits a `crystal` event. (Killer's generic +1 crystal from `_damage_slot`
  already happened for any source-headed attack; see §6.)
- Only if the target **survived** do reactive/on-hit effects run:
  - `thorns`: if target is not `cautious` and attack is **melee**, deals thorns value
    back to the attacker (`damage_type="melee"`).
  - `counter`: if target is not `cautious` and attack is **melee**, deals
    `max(1, ceil(attack_damage * 0.5))` back to the attacker (only if the attacker is
    still alive). `attack_damage` is the attack strength passed into `after_hit` before
    target mitigation, not the final HP damage dealt.
  - `disease` (attacker's power): if attack is **melee or ranged** and target is not
    immune to disease (`immunity`), applies Diseased for 2 rounds (value 1) and emits a
    `status` event.
  - `disarm` (attacker's power): if target has `cur_ad > 0`, clears the item and emits a
    `destroy` event.

**Attack timing/edge cases to verify before changing:**

- `trample` runs after the primary hit's damage/death/compaction, so the units occupying
  back-row slots when trample resolves are evaluated after any death compaction. The
  engine tests cover much of combat but this ordering is subtle.
- `BattleCombatResolver.after_hit` only fires reactive effects if the primary target survived; a lethal hit
  does not trigger the dead target's thorns/counter/disease/disarm.
- `Aggro` uses the first aggro unit in slot order; multiple aggro units do not stack.
- `Thrash` hits only the first occupied back slot; `trample` hits every occupied
  back-row slot (positions 1–2 after compaction).
- A unit with both magic and melee/ranged uses magic first and does not also melee/ranged
  in the same phase.

## 6. Damage, mitigation, armor and death

`_damage_slot(slot, damage, events, src_slot = null, damage_type = "others")` resolves
damage in this order:

1. **Warding (enemy power):** if the target is on the enemy side, has a source slot
   (`src_slot != null`), damage type is `melee`/`ranged`/`magic`, and incoming damage is
   **≥ 3**, reduce damage by 1 before other mitigation.
2. **Type defenses:**
   - `magic`: **Reflect** — if target has reflect value `r > 0` and `src_slot != null`,
     reflects `min(damage, r)` back to the caster as recursive `"magic"` damage with no
     source slot, subtracts that amount from incoming damage; then **Mshield** subtracts
     its value (floored at 0). Shield/armor do not affect magic.
   - `melee` or `ranged`: **Shield** subtracts its value (floored at 0).
   - Any other damage type (`"others"`, used by consume direct damage, `chance`,
     `flamewave`, `toll`, etc.): **no shield, mshield, reflect or warding
     mitigation**. It goes to HP, except that Flame Wave applies armor first (step 3).
3. **Armor (`melee`/`ranged`, plus Flame Wave via `armor_first`):** if `cur_ad > 0`, compute `armor_dmg`:
   - normally equal to remaining damage;
   - if the source slot has `breaker`, `floor(damage * 1.5)`.
   - `absorbed = min(cur_ad, armor_dmg)`; subtract from `cur_ad`; emit `armor` event
     with negative value; track dealt; if `cur_ad <= 0`, remove the item (`clean_item`);
     subtract absorbed from the incoming damage. If remaining damage ≤ 0, stop (no HP
     damage). Overflow continues to HP using the remaining incoming damage (breaker does
     not add extra HP damage; it only chews armor durability faster).
4. **HP loss:** `cur_hp -= damage`; emit `damage` event with remaining damage.
5. **Death or survival:**
   - If `cur_hp <= 0` and the unit has `regenerate` not yet used this battle, set
     `used_regenerate = true` and `cur_hp = 1` (survives at 1 HP once per battle per slot;
     no death event). This applies to any damage type.
   - Otherwise emit `dead`, remove the slot, compact the owner's board, increment
     `dead_num`, and if `src_slot != null` (an attack or reactive source) grant the
     source unit's side **+1 crystal** and emit a `crystal` event. Consume/scripted damage
     with no source slot does not grant killer crystal. `drain_crystal` grants an
     additional +1 on a kill in `after_hit` for attack kills.
6. **Healing:** `heal`/`heal_all` restore HP up to the monster's printed `hp`; events use
   actual healed amount. Heal does not revive the dead or restore armor.
7. **Armor events and `destroy`:** armor-granting effects (`boost`/`armor` consume
   powers, item attachment UI) update `cur_ad`; `destroy`/`disarm` clear item/armor only
   when target `cur_ad > 0`. Event type `armor_block` is handled by presentation tests
   but is **not emitted** by the current engine.

## 7. Statuses and auras

Status map: each slot has `status_map[name] = {"round": int, "value": int}`. **Round buffs**
are `rallied`, `demoralized`, `antimagicd`, `charged`, `cautious` (`Model.ROUND_BUFFS`).
They are cleared on all units at the start of each attack phase (`_prepare_attack_auras`),
then recomputed from current powers/auras for both sides, with `charge` activated only
for the attacking side.

| Status / power | Effect in current engine | Duration / timing |
|---|---|---|
| `entangled` | Unit cannot attack (`can_attack` false). | 1 round, applied by `entangle` power on a 50% roll; decremented after owner's attack phase. |
| `silenced` | Unit cannot use magic attacks (`_slot_attack_magic` returns false, so it can fall through to melee/ranged). | 1 round, applied by `silence` to every non-immune unit on the anchored side. |
| `diseased` | `-1` Melee, `-1` Ranged and `-1` Magic strength (floored at 0), from `Slot.is_diseased`/strength getters. | 2 rounds; applied by `disease`/`disease_all` (consume or on-hit for melee/ranged attackers) and on-hit `disease` power. `immunity` blocks. |
| `rallied` | `+value` Melee and Ranged strength. | Round buff; applied by `rally` aura to all allies of the source (source must be alive on board). Takes max value among aura sources, not sum. |
| `demoralized` | `-value` Melee and Ranged strength. | Round buff; applied by `demoralize` aura to all non-immune foes. Takes max value. |
| `antimagicd` | `-value` Magic strength. | Round buff; applied by `antimagic` aura to all non-immune foes. Takes max value. |
| `charged` | `+value` Melee and Ranged strength. | Round buff; `charge` power triggers once per battle per slot when its side is attacking (`used_charge` flag). Applies only once. |
| `cautious` | Unit's own `thorns`/`counter` do **not** trigger. | Round buff; applied by the unit's own `cautious` power each preparation/attack aura refresh. |
| `painted` | No battle effect. | Defined in `BattleModel`/`KeywordSymbols` with description "Not active in battles yet." |

Additional status notes:

- **Aura sources** (`BattleStatusSystem.apply_auras`) are the attacking/defending board units' powers:
  `rally` (allies), `demoralize`/`antimagic` (foes, skipped if foe has `immunity`),
  `charge` (self, once per battle, only when `activate_charge` is true), `cautious`
  (self).
- **Aura refresh timing:** `_prepare_attack_auras(attacking_actor)` clears all
  `ROUND_BUFFS` from both sides' units, then applies auras for `own` and `enemy`; only
  the side currently attacking gets `charge` activated. So round buffs last through the
  next attack-phase refresh, not across rounds indefinitely.
- **Non-round statuses** (`entangled`, `silenced`, `diseased`) decrement at the end of
  the affected side's attack phase (`BattleStatusSystem.advance_attack_statuses(actor)`), after its attacks
  and damage events have been emitted. Statuses with `round` reaching 0 are removed.
- **Immunity power:** blocks consume targeting on both sides (legal target lists exclude
  immune units and `BattleDeploymentSystem.move_consume` rejects them). It also blocks `silence`, `disease`,
  `disease_all`, and aura `demoralize`/`antimagic`. It does not by itself block
  `entangle`, `destroy`, `disarm`, `unsummon`, `swap` or attack/damage; note that a
  consume card carrying those effects cannot target an immune unit because consume
  targeting itself is blocked.
- **Disease on-hit:** `disease` power on an attacker applies Diseased to a surviving target
  of a melee or ranged hit; it does not apply on magic hits or lethal hits.

## 8. Enemy behavior

### 8.1 Preparation AI (`godot/scripts/core/battle_ai.gd`)

- `prep(actor, foe, opening_limit)` runs up to **12 iterations**. Each iteration:
  1. Pick the highest-scoring affordable play from hand (`_ai_best_action`) using a
     heuristic score divided by `1 + cost * 0.25`.
     - Monsters: scored from HP, attack role (magic/melee/ranged, reach), other powers,
       and slot-fit effects of shifting existing units; placed in any slot from front up
       to the first empty slot. Fear, Onslaught and Spoils receive explicit power
       weights in `_ai_monster_score`.
     - Equip/armor: scored by armor value and added powers versus the current item, for
       matching-kind monsters (or all-kind items); can replace an existing item.
     - Consume: skips empty powers or lone `crystal`; picks the side allowed by the first
       power's `target_type` (and `_ai_spell_target_allowed` filters harmful effects from
       own side and healing from enemy side); skips immune targets; scores damage,
       damage_all, heal, heal_all, unsummon, destroy/disarm, entangle, silence,
       armor/boost, swap, disease/disease_all against the target unit(s).
  2. If the actor still has its one sacrifice and a hand card sacrifice improves the best
     projected score after opportunity cost (plus the Spoils bonus when living
     carriers can hit the enemy front), sacrifice that card (gain per §4.5) and
     re-evaluate. At most one sacrifice per preparation. The AI emits Spoils events
     and checks game over after an AI sacrifice.
  3. If no play scores positive, stop; otherwise execute the play through engine helpers
     (`_deploy_monster`, `_equip_item`, or `_apply_card_powers`) and emit the normal
     `cmd_battle_move` / `cmd_battle_attack` command stream. Stop early if
     `check_game_over()` becomes true.
- **Opening limit:** `opening_limit` (from `opts.enemy_opening_deploy_limit`) is applied
  only when `eng.round == 1`; counted deployed monsters cannot exceed it on round 1. On
  later rounds `allow_monsters` is unrestricted.
- The AI is heuristic/greedy, not search/minimax. It uses the engine's RNG for random
  powers/effects but its scoring itself is deterministic. There is no fog-of-war model:
  the engine calls it with the live `own` and `enemy` Actors, and the heuristics read
  the state they are given.

### 8.2 Scripted encounter powers

Enemy powers are configured by `enemy_power.id` in `campaign.json` or
`battle_setup.json`, passed through `CampaignSession.encounter()` (only IDs in
`SUPPORTED_POWERS = ["muster", "plunder", "bloodlust", "overgrowth", "flamewave", "warding", "toll"]`
are kept), and fired once per round by `BattleEncounterSystem.fire_enemy_power()` (called
by the `BattleEngine` facade) **immediately before enemy AI preparation** (after the
player's attack phase on rounds >1). Warding is passive and applied by
`BattleEncounterSystem.reduce_incoming_damage()` when `BattleCombatResolver.damage_slot()`
resolves a hit.

`start_total` is captured at engine construction as `max(1, enemy.get_monster_total())`
from the opening enemy deck (before tokens). **Below half** means
`enemy.get_monster_total() * 2 < start_total`; board tokens count in the current total.

| ID | Trigger and effect (current values) | Notes |
|---|---|---|
| `muster` | On enemy rounds **3 and 4**, summon one **Beast Whelp** (`tok_whelp`: 2/2 melee with Reach, nature) into the first empty enemy slot. If the enemy board is full, permanently give all enemy board units +1 attack instead. | Can trigger once per eligible round. Reach lets the Whelp attack from a back slot. The full-board rally uses the same attack buff as `bloodlust`. Pushes board sync if any token spawned or any unit was buffed. |
| `plunder` | From round **2**, if the player has at least 1 crystal, steal 1 crystal: player −1, enemy +1; emit crystal event. | Fires every enemy prep from round 2 onward. |
| `bloodlust` | From round **4**, once per battle, permanently give all enemy board units +1 attack (their current `attack_type`; adds/updates a power entry in the card's `power_list`). | `used` flag is set even if the enemy board is empty and no unit is buffed. Pushes board sync if any unit was buffed. |
| `overgrowth` | Each enemy prep: if enemy still has cards anywhere in monster deck, item deck, or hand ("fed"), summon 1 Sapling (`tok_sapling`: 1/1 melee, nature); from round **5** summon up to 2. Total Saplings grown per battle is capped at **2**. | If board is full or no slots remain, summoning stops; grown count only increments on successful summon. Pushes board sync if any token spawned. |
| `flamewave` | On rounds **>= 3** divisible by **3**, deal 1 damage to every player board unit; armor absorbs first. Additionally, once when enemy is below half, permanently give all enemy board units +1 attack. | Damage ignores shield/mshield/reflect/warding, but armor durability takes the hit first (the 1-damage wave is fully absorbed while any armor remains; no breaker bonus because there is no source unit). Below-half buff is one-shot (`enraged` flag). Pushes board sync if the buff applied. |
| `warding` | Passive: whenever an enemy unit is damaged by a source-headed attack (`src_slot != null`) of type melee/ranged/magic for **≥ 3** damage, reduce that damage by 1 before other mitigation. | Does not reduce consume/`others` damage. |
| `toll` | From round **3**, deal 1 to the player's front unit; if any damage was dealt, heal the enemy's most wounded unit by 1 (capped at max HP). Once when enemy is below half, summon up to two **Wraithguard** (`tok_wraith`: 2/2 melee, balance) into empty enemy slots. | Final boss power on `s4`. "Most wounded" = largest missing HP; no heal if no front target or zero damage. Pushes board sync if any Wraithguard spawned. |

**Round shift:** an optional `enemy_power.round_shift` (default 0; Tiers 3-5 set 1) moves
the first trigger round earlier: `muster` uses rounds `max(1, 3 - shift)` and the next
round; `plunder` starts at `max(1, 2 - shift)`; `bloodlust` starts at
`max(1, 4 - shift)`; `toll` starts at `max(1, 3 - shift)` (3 without shift); `flamewave` first hits at
`max(1, 3 - shift)` and then every third round; `overgrowth` reaches two Saplings from
`max(1, 5 - shift)`; `warding` is passive and unchanged.

Token cards are defined in `godot/data/cards.json` and duplicate definitions/tokens in
`campaign.json`; token UIDs use `tok_<key>_<round>_<rand 1000..9999>`. Board-changing
scripted powers emit `cmd_battle_sync`; direct damage/crystal effects emit
`cmd_battle_attack` (`is_fight_stage: false`).

## 9. Campaign structure and run rules (`The Shadow Road`)

Campaign data lives in `godot/data/campaign.json`; starter decks and identities in
`godot/data/factions.json`.

### 9.1 Acts and nodes

| Act | Region | Faction theme | Nodes (in order) |
|---|---|---|---|
| I | Whispering Woods | nature | `w1` skirmish (pool, opening limit 1), `w2` skirmish (pool), `w3` skirmish (pool), `w4` elite (fixed, power `muster`), `w5` boss (fixed, power `overgrowth`) |
| II | Sunken Caverns | chaos | `c1` skirmish (pool), `c2` skirmish (pool), `c3` skirmish (fixed, chaos + Fortune bandits), `c4` elite (fixed, power `plunder`), `c5` boss (fixed Fortune deck, no power) |
| III | Emberpeak | war | `e1` skirmish (pool), `e2` skirmish (pool), `e3` skirmish (fixed), `e4` elite (fixed, power `bloodlust`), `e5` boss (pool, power `flamewave`) |
| IV | Shadowspire | balance | `s1` skirmish (pool), `s2` skirmish (pool), `s3` elite (fixed, power `warding`), `s4` boss (fixed, final, power `toll`) |

- **19 nodes total.** Every node uses either a fixed `deckIds` list or a seeded `pool`;
  fixed decks keep their exact authored monsters/items (no random item fallback).
  - **`c5` fixed deck:** the Act II boss The Drowned Throne uses eight Fortune monsters
    with no items (`120133, 120073, 120064, 120104, 120054, 120044, 120014, 120024`;
    59 total HP) and has no scripted power (its `hunger` power was removed on
    2026-12-22). `c5` has no pool, so no campaign pool draws Fortune enemy equipment
    any more; the other Fortune nodes are fixed decks or use chaos-kind pools.
  - **`e5` mixed guard pool:** the Act III boss authors 12 `monsterIds` candidates:
    six War guards plus six other-faction monsters that fit the magma chamber (Lava
    Ooze, Naughty Imp, Demon Dwarf, Rock Monster, Lazydragon, Butterbat). It draws 7
    guards, so Magic and Reach creatures use the back row instead of sitting idle.
    Its four items are capped at item level 1, cost 3 and score 210; top gear such as
    Excalibur, Armor of Darkness and Protector never appears. `kinds` stays War for
    the item filter, so War-only gear fits the six War guards and neutral gear fits any
    guard.
  - **Mixed area rosters:** `e1` and `e2` also use `monsterIds` (six War guards plus
    six Emberpeak-fit monsters from other factions: `e1` adds Naughty Imp, Mad
    Dwarf, Butterbat, Lazydragon, Lava Ooze and Sharp Flake; `e2` adds Naughty
    Imp, Demon Dwarf, Butterbat, Lazydragon, Lava Ooze and Rock Monster), so
    every Emberpeak deck has back-row Magic or Reach attackers. Fixed decks add
    area-fit monsters from extra factions too: a Chaos imp on `w4` and `w5` (plus
    an Eelectric in `w4`), three Fortune bandits in `c3` (the Gilded Fang's
    shortcut), and Emberpeak monsters in `e3`/`e4` (Butterbat, Naughty Imp and
    Sharp Flake in `e3`; Butterbat, Naughty Imp, Furryspider and Rock Monster in
    `e4`). Every encounter roster now includes at least three back-row-capable
    monsters, and every pool has at least a quarter of its candidates able to
    attack from the back row (see the 2026-12-22 mono-melee fix in
    `godot/docs/PVE_ROGUELITE_PLAN.md`).
  - **Skirmish pools:** `enemy_deck_for` draws monsters from the enemy pool matching
  `kinds`, level range (`lvMin..lvMax`), optional `maxCost` and `maxScore`, excluding
  tokens and cards with `flags == 0`; draws up to `pool.size` monsters by cycling if the
  pool is smaller. An optional non-empty `monsterIds` list replaces those monster caps
  and draws monsters only from the listed card ids (used by `e1`, `e2` and `e5`). Items come from
  pool-compatible equip/armor (matching pool kinds; neutral `all` items always fit) and
  consume cards (any faction), filtered by optional `itemMaxLevel`/`itemMaxCost`/
  `itemMaxScore`, up to `itemCount` (`_pool_item_fits` allows `TYPE_CONSUME` too).
  Fixed decks add only the card ids listed in `deckIds`; random items are added only
  when no items were authored and a pool exists.
- **Encounter seeding:** `battle_seed(run_seed, node_index) = run_seed + node_index * 1009`;
  used both for `enemy_deck_for` and passed as the battle RNG seed. Retrying a node
  therefore reproduces the same enemy roster and shuffle.
- **Enemy scout preview:** the route screen calls `CampaignSession.enemy_preview()`, which
  builds the exact seeded enemy deck for the current node and returns up to three distinct
  actual card definitions (two monsters plus one item, or three monsters when the deck
  has no items) plus the deck's total creature/item counts. The UI renders those cards
  as scaled `CardView`s (click to inspect keywords) instead of listing names or deck
  names. The recruit draft header names only the next encounter and act, and its
  `SCOUT ENEMY` button opens a popup with the same visual three-card preview.

### 9.2 Faction start, opening modes and opening hand

- New run starts in phase `"faction"` with a random seed (`1..MAX_RUN_SEED-1`).
  `new_run()` uses opening mode `"starter"`; `new_run("pack")` or
  `set_opening_mode("pack")` (faction phase only) selects the optional pack draft.
  The mode is stored in `run.opening`; unknown values fall back to `"starter"`.
- **Two-faction starter pick:** starter mode uses two steps in phase `"faction"`.
  `choose_primary_faction(primary_id)` validates the starter and its duo split and
  stores `run.faction`, then the UI asks for the second faction
  (`awaiting_second_faction()` is true while `run.faction` is set,
  `run.secondary_faction` is empty and the opening is `"starter"`).
  `choose_secondary_faction(partner_id)` rejects the same or an unknown faction and an
  incomplete partner starter or duo split, stores `run.secondary_faction`, builds the deck and
  enters `"route"`. `clear_primary_faction()` returns to the first pick before the deck
  exists. Pack draft opens all five faction packs, so it stays one pick:
  `choose_primary_faction` delegates to `choose_faction` there.
- **Starter validity and duo mix:** every faction in `factions.json` must have exactly
  10 valid player-pool monsters and 7 valid player-pool items (invalid/incomplete
  starters are rejected). Each faction also has an explicit `duo` block:
  `duo.core` names the 7 creatures + 3 faction items kept by the primary, and
  `duo.partner` names the 3 creatures + 2 faction items the faction adds as partner
  (`DUO_SECONDARY_MONSTERS` = 3, `DUO_SECONDARY_ITEMS` = 2, `DUO_SECONDARY_CARDS` = 5,
  `STARTER_SHARED_ITEMS` = 2). Duo validation requires those counts, ids from the
  faction's starter (core items must be that faction's items), and no duplicate inside
  a group; missing or invalid duo data rejects the pick. `duo_partner_cards(faction_id)`
  exposes the validated partner package (used by the picker tooltip). The duo deck
  keeps 10 creatures + 7 items: primary `duo.core` + partner `duo.partner` + the 2
  shared `all` items from the primary starter. Every duo deck therefore has 10
  primary-faction cards, 5 partner cards and 2 shared cards.
  `run.deck = {"monsters": [...], "items": [...]}`. Recruit picks grow
  the starter deck up to 15 monsters and 15 items (`STARTER_MAX_MONSTERS`/
  `STARTER_MAX_ITEMS`); a pick for a full pile still finishes the reward but does not
  add the card. The 5 partner cards already meet `MIXED_DECK_MIN_CARDS`, so a duo
  starter starts every battle with 4 crystals (base 3 + mixed bonus 1).
- `run.opening_hand` stores the first 2 monsters and first 2 items of the deck (primary
  cards in a duo starter); it is passed to the first battle only (`node == 0`), then
  cleared as the run advances.
- **Direct solo start:** `choose_faction(faction_id)` still builds a solo starter deck
  directly (legacy path, pack draft and simulator `--duo solo`). The starter UI uses
  `choose_primary_faction` then `choose_secondary_faction`, so players always pick two
  factions in starter mode. A solo run keeps the existing `"<Faction> warband"` name;
  a duo run uses `warband_name()` = `"<Primary> + <Partner> warband"`.
- Starter lists are ordered for a varied opening hand. Every faction starter offers melee,
  ranged and magic answers across its monsters and items; its monsters use at least two
  attack types with no type above 80%, its items add at least two attack choices with no
  type above 70%, and no attack type is more than 70% of all attacking cards. The opening
  2 monsters + 2 items show at least two attack types including a non-melee option
  (covered by `test_starter_decks_offer_varied_attack_choices`).
- **Pack draft opening (optional):** in `"pack"` mode `choose_faction` opens one seeded
  pack per faction instead of the starter deck. The chosen faction pack has 4 monsters +
  4 items (3 faction items + 1 neutral gear); each other pack has 3 monsters + 3 items
  (2 faction items + 1 neutral gear), for 32 cards (16 monsters + 16 items). Every card is
  in the player pool and costs at most 4; each card id appears at most twice across all
  packs; each pack has one faction equip, one faction armor, one neutral `all` equip or
  armor (non-consume), at least one monster costing 2 or less, and at least two monster
  attack types. `CampaignPackSystem.generate_packs()` is deterministic from the run seed.
- All 32 pack cards start in `run.reserve`; `run.deck` starts empty and phase becomes
  `"build"`. `move_to_deck`/`move_to_reserve` move one copy. During build the deck is
  capped at 10 monsters and 10 items (`BUILD_DECK_MONSTERS`/`BUILD_DECK_ITEMS`), and
  `finish_build()` requires exactly 10 + 10 to enter `"route"`. `auto_build_deck()`
  fills from deck + reserve with the highest-score cards (card `score` descending, id
  ascending): the top 10 + 10 in build, or the top 12 + 12 in the deck editor
  (`MAX_DECK_MONSTERS`/`MAX_DECK_ITEMS` are 12), so after the run starts the pack deck
  can grow from 10 + 10 to 12 + 12 with reserve cards and recruits. In pack mode the
  opening hand is the first 2 monsters and first 2 items of the built deck when
  `node == 0`; build/editor changes at node 0 refresh it.
- **Deck editor:** on the route, `open_deck_editor()` enters phase `"deck"` and
  `close_deck_editor()` returns to `"route"`. Both opening modes can edit their deck:
  the editor cap is 12 + 12 in pack mode and 15 + 15 for starter decks
  (`deck_editor_limit()`). The editor may leave fewer than its cap (pack mode cannot
  remove the last monster); both build and editor screens expose **Auto-build**, and
  `auto_build_deck()` works in `"build"` and `"deck"` phases. Starter deck edits at
  node 0 refresh the opening hand. Starter recruit capacity counts deck + reserve, so
  the owned collection stays capped at 15 + 15. A read-only **View deck** popup is
  available from the route, reward draft and camp screens.
- Phase becomes `"route"`, run is saved, and the run log is initialised with the faction.
- Deck copy limit during recruitment is **2 copies** of any card id (`MAX_CARD_COPIES`).

### 9.3 Recruit draft after each victory

- Winning a battle increments `run.node`. If that reaches `nodes().size()`, phase becomes
  `"complete"`; otherwise phase becomes `"draft"` (victory reward).
- `draft_offers_for(faction_id)` builds three deterministic offers for a faction tab:
  - one random available **monster** (player pool, faction in `kind_list`, fewer than 2
    copies in deck);
  - one random available **item** (player pool, faction in `kind_list`, not monster,
    fewer than 2 copies; includes equip/armor/consume);
  - a third offer from the remaining monsters+items, shuffled;
  - on fixed cadence nodes **3, 8, 13, 18** (`neutral_draft_due`), if the first two
    offers exist, the third slot is instead a shared neutral **armor or equip** with
    `all` in `kind_list` (player pool, fewer than 2 copies; neutral consumes are
    excluded). The same neutral card is shown on every faction tab; the seed only picks
    which neutral card. Offers are sorted/shuffled deterministically with run seed + node
    and faction index (neutral uses a salt).
  - If copy limits exhaust a faction's available pool, fewer than three offers can be
    returned (including zero); the draft UI handles partial/empty offer lists.
  - **Dual-faction cards:** the ten cost-5 bridge cards (`190101`-`190110`) cover all
    ten faction pairs and carry two entries in `kind_list` (for example `["war", "nature"]`). They appear in either
    parent faction's offer pool, share one two-copy limit across both tabs, and carry a
    `lore` field shown in `CardDetailPopup`. Packs still exclude them because packs cap
    cost at 4.
- **Mixed deck bonus and second-faction hint:** the faction picker explains the
  two-faction starter and the mixed bonus, and says every reward draft still offers all
  five factions. Reward drafts are never limited to the starter's two factions: a
  Fortune + Nature player can still pick the War tab and take War cards. The recruit
  draft shows a gold hint built from owned cards (deck plus reserve in pack mode):
  a duo run says `Duo <Primary> + <Partner>: N card(s) with another faction. All five
  tabs stay open for rewards; check them for gaps: ...`; a legacy pure deck says
  `No second faction yet...`; a mixed solo deck shows `Mixed deck: N card(s) with
  another faction beside <starter>...`. A dual-faction card counts once, even when it
  includes the starter. All name what the other factions add (Reach/Rally, crystals,
  Reflect, Regeneration, disruption). A second gold line shows the bonus state:
  `MIXED DECK BONUS · Deck: N/4 cards from another faction for +1 starting crystal
  each battle` or `MIXED DECK BONUS · +1 starting crystal each battle`. The hint does
  not change offers or saves; the bonus changes only the player's starting crystals.
- **Mixed deck bonus rule:** `mixed_deck_card_count()` counts cards in `run.deck`
  (monsters and items) whose `kind_list` has a real faction other than `run.faction`;
  neutral `all` does not count and a dual card counts once. With at least 4
  (`MIXED_DECK_MIN_CARDS`), `mixed_deck_crystal_bonus()` returns 1
  (`MIXED_DECK_CRYSTAL_BONUS`). `starting_crystal_bonus()` adds it to camp Crystal
  boons and the Crystal help option; reserve cards do not count. `setup_summary()` adds
  `Mixed deck +1` while active. The bonus is computed from the deck, so it needs no
  extra save field.
- The player may preview all five faction tabs (`choose_draft_faction`) before choosing;
  recruiting (`choose_recruit(id)`) requires the id to be in the current draft offers
  and a known card. In starter mode recruited cards append to the deck's monster or item
  pile while that pile is below 15; `can_add_recruit(id)` reports whether it has room,
  and the draft disables offers for a full starter pile. If a full-pile pick reaches the
  API anyway, the reward still finishes without adding the card. In pack mode recruits
  always go to `run.reserve`, and the deck editor moves them into the 12 + 12 deck. A
  `recruit` log event is recorded when the card is added, with the source (`victory` or
  `camp`).
- **Skipping a victory recruit** (`skip_recruit`) declines the reward without a
  deck-thinning step: the draft clears and the reward finishes with the deck unchanged.
  Deck changes happen through the route deck editor. Legacy saves already in phase
  `"remove"` with `remove_source = "victory"` still resolve through `remove_card` or
  `cancel_remove`.
- After a victory recruit finishes (`_finish_reward`), phase becomes `"camp"` if the next
  node is an act boundary (5, 10, 15), else `"route"`.
- **Camp bonus recruit:** if draft source is `"camp"`, choosing a card calls
  `_finish_camp("recruit")` and returns to route; skipping (`Back to camp`) clears the
  draft and returns to phase `"camp"` without consuming the camp choice.

### 9.4 Inter-act camps

After the victory draft that opens Acts II, III and IV (run node index 5, 10, 15),
`choose_camp_option` offers one of three choices; a camp does not consume a route node:

- **Rest (`rest`):** enters phase `"remove"` with `remove_source="camp"` and up to
  `camp_rest_removals()` removals: `max(1, 2 + help_rest)` (base 2, +1 with the
  Camp Rest help option). Each valid `remove_card` removes one matching id and
  records a `remove` event with source `camp`. In pack mode Rest removes from the whole
  collection (deck first, then reserve). After the second removal, or when the collection
  is empty, `_finish_camp("rest")` runs. Leaving remove with no removal returns to phase
  `"camp"`; leaving after at least one removal commits the rest and returns to route.
- **Recruit (`recruit`):** opens a bonus recruit draft (`draft_source="camp"`); choosing
  one card finishes the camp, skipping returns to camp.
- **Crystal (`crystal`):** increments `run.boons.start_crystals` by 1 (stackable across
  camps), clamped to ≥0 for old/corrupt saves. Every later player battle starts with
  `starting_crystals() = max(0, 3 + camp_crystal_bonus + help_crystal + mixed_deck_bonus - tier_crystal_penalty)`
  crystals. Finishes the camp immediately.
- Camp log event records node (reward node), current act id, and option. Finishing any
  camp clears draft/remove/camp fields and returns phase to `"route"`.

### 9.5 Loss, retry, completion, persistence

- Losing a battle sets `battle_active=false`, `return_to_route=true`, logs a `battle`
  event with `won: false` and rounds, sets phase `"failed"`, and does **not** advance the
  node. `retry_current()` (only in `"failed"`) returns phase to `"route"` with the same
  deck/node/seed; the next launch rebuilds the same encounter.
- Winning the final node (`s4`) sets phase `"complete"` and records the clear in the
  persistent profile (once per run): `clears` increases, `best_tier_cleared` updates, and
  `highest_tier_unlocked` rises by one tier up to the tier count. The run-end menu shows
  completion and the profile progress line.
- Run save: `user://shadow_road.json` stores `run` (version 1) as formatted JSON; a new
  campaign replaces it. Pack mode saves `opening`, `reserve` and `opening_packs` with the
  deck, so build/editor state survives reload. Enabled legacy upgrade maps old `"opening"`
  phase to `"faction"`, defaults missing `faction`/`secondary_faction`/`draft_faction`/
  `camp_removed`, clears a partner when the primary is missing/invalid, the partner equals
  the primary, or the partner is unknown, defaults missing or invalid `opening` to
  `"starter"`, normalizes malformed `reserve`/`opening_packs`
  to empty piles/array, and resets old opening drafts (partner cleared too).
  Save fields `tier` (clamped to unlocked tiers), `help` (`crystal`, `rest` booleans) and
  `profile_recorded` (profile counted once) are normalized on load for old saves.
  `secondary_faction` records the chosen partner for the warband name and draft hint;
  the mixed deck bonus itself is computed from `run.deck`, so it needs no save field.
  Save failures set `CampaignSession.save_error` (shown on the home screen) and clear on
  the next successful save. Missing/invalid/version-mismatched saves are ignored on load.
- Run log: `user://run_log.json` (version 1, `MAX_ENTRIES = 64`), written by
  `CampaignRunLog`; each new run removes and rewrites it; entries are appended and the
  oldest dropped past 64. Events logged today: `battle` (node, node_id, node_type, won,
  rounds), `recruit` (card, source, node), `remove` (card, source, node), `camp` (act,
  option, node), plus faction set at run creation.

### 9.6 Difficulty tiers

`campaign.json` `difficultyTiers` defines five optional cumulative tiers. Tier 0 is
**Standard**; each tier adds its modifiers to the previous tier. Tiers unlock one at a
time on campaign completion: `highest_tier_unlocked` starts at 0, a clear unlocks
`min(tier_count, cleared_tier + 1)`. A new run starts on Standard; the player picks an
unlocked tier on the faction screen before choosing a faction (`set_tier`, faction phase
only), and the choice is saved with the run. Help options do not restrict unlocks.

| Tier | Name | Cumulative rule modifiers |
|---|---|---|
| 0 | Standard | none |
| 1 | Hardened Elite | `elite_hp: 1` - elite deck monsters start with +1 HP |
| 2 | Iron Bosses | plus `boss_hp: 1` - boss deck monsters start with +1 HP |
| 3 | Early Powers | plus `power_shift: 1` - timed enemy powers start 1 round earlier (warding unchanged; overgrowth reaches two Saplings sooner) |
| 4 | Scarce Start | plus `start_crystal_delta: -1` - player starts each battle with 1 less crystal |
| 5 | Total Assault | plus `skirmish_hp: 1` - skirmish deck monsters also start with +1 HP (all enemy deck creatures have +1 HP) |

`CampaignEncounterBuilder.build_encounter()` maps the selected tier modifiers to
`enemy_hp_bonus` (elite via `elite_hp`, boss via `boss_hp`, skirmishes via `skirmish_hp`),
`enemy_power.round_shift` (only when the node has a supported power) and
`player_crystal_penalty`. `BattleEngine` adds
`enemy_hp_bonus` to enemy monster card HP while loading the enemy deck (tokens and player
cards are unchanged) and subtracts `player_crystal_penalty` from the player's starting
crystals. `CampaignEncounterBuilder.power_shift_note()` is the single source for the route
note: active timed powers name the earlier start, overgrowth says its two-Sapling round
moves earlier, and passive warding shows no shift note.

### 9.7 Optional help options

Help options are per-run toggles on the faction screen, not permanent stats. They never
change the player's profile or unlocks. Both persist in the run save (`run.help`) and are
locked once the run starts (faction phase only):

- **Crystal Cache (`crystal`, caption "Crystal +1"):** adds 1 to every battle's starting
  crystal bonus (`starting_crystal_bonus = camp_crystal_bonus + 1`).
- **Camp Rest +1 (`rest`, caption "Camp Rest +1"):** adds 1 to `camp_rest_removals()`.

`CampaignSession.setup_summary()` lists the selected tier and active help for the route
roster line. The camp screen shows `starting_crystals()` as the total
("STARTING CRYSTALS  ·  N each battle") and the dynamic Rest caption/description.

### 9.8 Persistent profile

`user://shadow_road_profile.json` (version 2, overridable via
`CampaignSession.profile_path` for tests and the simulator) stores `version`, `clears`,
`best_tier_cleared` (starts at -1), `highest_tier_unlocked` (starts at 0) and
`discovered_cards` (player-pool card ids, starts empty). Version 1 profiles load with
their clears and unlocked tier kept and empty discoveries; missing, broken or
other-version profiles load as defaults. Values are clamped and discovered ids are
filtered to valid player-pool cards without duplicates. Profile writes use the same
`save_error` message path as run saves; a failed discovery write reverts the in-memory
change.

A card becomes discovered when the player first owns it in a run: all starter deck cards
(including the 5 partner cards) when the starter is completed, every card in the opening
packs in pack mode, and the chosen card of
a recruit draft. Entering Training battle also discovers the cards in its fixed player
deck. Discoveries persist across runs and profile clears. The home **Card Explorer**
shows player-pool cards only: discovered cards render at full colour while undiscovered
cards stay greyed out and remain clickable for details. Filter pills cover All, each
faction (dual cards match both parent factions), Neutral and Dual; sort pills cover
Faction (pure factions in `factions.json` order, then dual, then neutral; cost ascending
inside each group) and Crystal (cost ascending, then faction rank). This lets
developers check faction rosters and spot gaps quickly.
`profile_progress_text()` reports "No campaign cleared yet.", "Best clear: ... - Next
tier unlocked: ..." or "Best clear: ... - All difficulty tiers cleared."

## 10. Training battle (standalone)

`godot/data/battle_setup.json` defines the standalone training encounter:

- **Title/ID:** `Training Glade` (`battle_id: training_glade`), subtitle "Wipe out the
  enemy deck before they wipe out yours."
- **Decks:** fixed player deck `Your Warband` (10 monsters, 7 items) and enemy deck
  `Thicket Prowlers` (10 monsters, 6 items); no drafting, boons or campaign progression.
- **Enemy power:** `muster` — Beast Whelps (2/2, Reach) answer the horn on rounds 3 and 4. If the enemy board is full, all enemy units gain +1 attack instead.
- **Limits:** `max_rounds: 50` (shown in the HUD; the enforced limit is `MAX_ROUNDS`,
  see §1).
- **Flow:** the menu's Training battle sets `CampaignSession.battle_active = false` and
  switches to `main.tscn`; `main.gd` seeds the battle randomly with
  `randi() % CampaignSession.MAX_RUN_SEED`. The result overlay's primary action starts a
  rematch in place (`_rematch()` → `_start_battle()`); the secondary action returns to
  the main menu.

## 11. Explicit uncertainties and inactive/edge rules

These are places where the implementation, data, or metadata do not fully agree. Treat
them as verification items before changing behavior or documenting new rules elsewhere:

- **Inactive or unused keywords:** `cleave` and `flying` are explicitly inactive in
  `KeywordSymbols.INACTIVE`; `painted` is defined as a status but has no battle effect.
  Metadata says `"Not active in battles yet."`
- **Engine supports powers not present in current card data:** `entangle`, `swap`,
  `chance`, and consume `armor` exist in engine/metadata, but the current `cards.json`
  power distribution does not use `entangle`, `swap`, `chance` or `armor` as a power
  name. `boost` is present in data (on gear/monsters), while keyword metadata says boost
  is not active on consume cards even though the engine's control-power handler accepts
  `"boost"`/`"armor"` for consume effects. Verify intent before adding such cards.
- **Consume target side uses only the first power for legal targets** (`get_place_slots`)
  while `BattleDeploymentSystem.consume_gating_error` scans all powers for a matching side. Cards whose powers
  disagree on target side could highlight targets that gating rejects or allow casts
  with a different anchor than the first power suggests. Current data uses consistent
  consume layouts; keep it that way or add validation.
- **Consume damage bypasses defenses:** direct `damage`/`damage_all`/`chance` and
  scripted `others` damage use `damage_type="others"` with no source slot, so shields,
  mshield, reflect, warding and armor do not reduce them, and no killer crystal is
  awarded. This is implemented behavior, not merely missing documentation.
- **Unsummon does not reduce the monster total** (monster returns to its owner's
  `monster_card` pile). The UI playback handler temporarily adds +1 to the visible
  monster total and relies on end-of-playback sync to restore it; do not treat the HUD
  delta as a rule.
- **`bloodlust` one-shot flag on an empty board:** `used` is set at trigger time even if
  no enemy unit was present to receive +1 attack. This is an engine edge case; confirm if
  it is intended before changing.
- **Trample and death compaction ordering:** `trample` resolves after the primary hit's
  death/compaction, affecting which units occupy back-row slots. Re-test carefully
  before changing combat order.
- **AI visibility and scores:** the AI reads both sides' state and uses heuristic scores;
  it is not a rules oracle. Do not infer balance rules from AI preferences.
- **Reserved/unused plumbing:** `cmd_battle_standby` is handled as a no-op by playback
  but not emitted; `armor_block` event is handled by playback/tests but not emitted by
  the engine; `surrender_button` is constructed hidden in the battle layout and
  `main._surrender()` is not exposed by a visible control (tests call engine/main paths
  directly). Confirm desired UX before exposing or removing.
- **Round limit option:** `BattleEngine.MAX_ROUNDS = 50` is enforced; the JSON
  `max_rounds` is validated and shown in the HUD but not read by the timeout check
  (see §1).
- **Godot version metadata:** documentation targets Godot 4.7.x, but `project.godot`
  currently contains both `"4.8"` (`[application] config/features`) and `"4.7"`
  (`[config] features`). A human should decide the supported version and align metadata.
