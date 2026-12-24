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
- **Timeout (stall limit):** the engine enforces the hardcoded `BattleEngine.MAX_ROUNDS = 50`.
  If the player ends preparation while `round >= 50`, the timeout compares remaining
  monster totals (hand + draw pile + board). The player wins when their total is greater
  than or equal to the enemy's (outnumber or tie; a tie counts as surviving). If the
  enemy has more monsters, the player loses and must retry the encounter. `cmd_battle_over`
  carries `"reason": "timeout"` and `BattleEngine.end_reason == "timeout"`; the playback
  banner and result overlay heading show `TIME LIMIT REACHED`, and the battle log, status
  text and overlay line show `Time limit reached` wording instead of wipeout text. In a
  campaign timeout loss, **Retry encounter** on the result overlay calls `retry_current()`
  and restarts the same encounter in place; training timeout losses show the same label
  and start a rematch. `battle_setup.json` also contains `max_rounds: 50`;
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
  definition fields, `id`, `cost`, `kind` bitmask, `kind_list`, `power_list`,
  `user_id` and `hand_pos`. `hp` is kept in the instance only when the definition
  defines it; Shield `220172` and Rock Armor `220252` omit `hp`, so their hand and
  board copies have no durability field. Cards missing from `cards` are skipped
  during deck loading.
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
    merged monster+item powers. `hp` is optional for equipment: a card without `hp`
    (Shield `220172`, Rock Armor `220252`) starts with `cur_ad = 0` and no durability
    display on its card face.
  - The item's `power_list` is merged with the monster's into `power_map` (values sum by
    power name). Power names found on both stack.
  - `item_decay` is set from the merged `decay` value. Replacing an item resets it; an
    item without Decay has `item_decay = 0`.
  - If a monster already had an item, the new item **replaces** it; the old item is
    discarded (not returned to hand or deck) and its powers disappear. In the player UI,
    `main.gd` shows a confirmation dialog before overwriting an existing item.
- **Armor (`cur_ad`)** is durability, not a permanent stat: it absorbs melee/ranged
  damage (§6), decreases by the amount absorbed, and when it reaches 0 the item is
  removed (`clean_item` rebuilds powers). It does not refresh each round.
- **Decay (`decay` X):** an equipped item counts down at the start of its controller's
  preparation (player or enemy). When the count reaches 0, `clean_item()` removes the
  item, rebuilds powers, and the engine emits a `destroy` event in a non-fight
  `cmd_battle_attack` command so playback shows `SHATTERED`. Decay 1 (used by Shield
  `220172` and Rock Armor `220252`) therefore protects through one full round: the item
  stays active for the opponent's next turn and breaks at the start of its controller's
  next preparation. An item without `hp` still merges its other powers (for
  example Shield 2 and Mshield 1) until Decay removes it. Decay is active on armor/equip
  cards and on equipped units, not on monsters or consume cards. `destroy`/`disarm`
  check for any attached item (`Slot.has_item()`), so zero-durability equipment is
  still removed by those effects as well as by Decay or replacement.
- Monster-side `boost` contributes only once an item is attached (per keyword metadata;
  `cur_ad` is only set by `set_item` or consume `boost` effects).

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
  (single target, removes Disease first, then heals HP up to max HP), `damage_all`
  (every unit on the anchored target side), `heal_all` (every healable unit on that side,
  removes Disease first, then heals HP).
- **Control/utility powers** (`BattleCombatResolver.apply_control_power`):
  - `silence`: applies Silenced for 1 round to every non-immune unit on the anchored
    side.
  - `crystal`: grants the caster `value` crystals.
  - `destroy`: when the target has an attached item (`Slot.has_item()`), removes it
    (`clean_item` clears armor and Decay) and emits a `destroy` event.
  - `disarm`: when the target has an attached item, removes it and emits `destroy`.
  - For both `destroy` and `disarm`, zero-durability equipment is removed too; a unit
    with no attached item is unchanged and emits no event.
  - `unsummon`: removes the target monster from the board, compacts slots and appends it
    to its owner's `monster_card` pile (so it stays alive in the wipeout count and can be
    drawn again; it does not count as a kill).
  - `disease`: applies Diseased for 2 rounds unless target has `immunity`.
  - `disease_all`: applies Diseased for 2 rounds to every non-immune unit on the anchored
    side.
  - `boost`: adds `value` to the target's `cur_ad`. Current card data uses `boost`
    on equipment/monsters, not as a consume power — see §11.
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
`BattleStatusSystem.prepare_attack_auras`, which refreshes per-phase auras and activates
only the attacking side's Rally/Demoralize effects and Charge), then collects living board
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
  - `disarm` (attacker's power): if the target has an attached item (`Slot.has_item()`),
    removes it (including zero-durability armor) and emits a `destroy` event.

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
   - Any other damage type (`"others"`, used by consume direct damage,
     `flamewave`, etc.): **no shield, mshield, reflect or warding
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
6. **Healing:** `heal`/`heal_all` apply to Disease first: a healable Diseased target loses
   Disease, then restores HP up to the monster's printed `hp` with the heal's full value.
   A full-HP target is still cured, and events use the actual healed amount. Heal does not
   revive the dead or restore armor. `unhealable` blocks both the Disease cleanse and HP healing.
7. **Armor events and `destroy`:** armor-granting effects (`boost` consume
   powers, item attachment UI) update `cur_ad`; `destroy`/`disarm` remove any attached
   item (`Slot.has_item()`), including zero-durability armor. Event type `armor_block`
   is handled by presentation tests but is **not emitted** by the current engine.

## 7. Statuses and auras

Status map: each slot has `status_map[name] = {"round": int, "value": int}`. Active
`demoralized` entries also keep `"sources": {source_slot_id: value}` so a source that leaves
or loses Demoralize can be removed without touching units that were not there at activation.
**Round buffs** are `rallied`, `demoralized`, `antimagicd`, `charged`, `cautious`
(`Model.ROUND_BUFFS`); they are skipped by normal duration expiry. At each attack phase
(`_prepare_attack_auras`), `antimagicd`, `charged` and `cautious` (`Model.PHASE_AURAS`) are
cleared for both sides and recomputed (with `charge` activated only for the attacking side).
`rallied` and `demoralized` activate only when their own side attacks and stay on the units
they touched until that side's next attack phase.

| Status / power | Effect in current engine | Duration / timing |
|---|---|---|
| `silenced` | Unit cannot use magic attacks (`_slot_attack_magic` returns false, so it can fall through to melee/ranged). | 1 round, applied by `silence` to every non-immune unit on the anchored side. |
| `diseased` | `-1` Melee, `-1` Ranged and `-1` Magic strength (floored at 0), from `Slot.is_diseased`/strength getters. Disease does not remove active `demoralize`; a Diseased unit cannot activate `demoralize` while Disease remains. | 2 rounds; applied by `disease`/`disease_all` (consume or on-hit for melee/ranged attackers) and on-hit `disease` power. `immunity` blocks. `heal`/`heal_all` on a healable unit remove Disease first, then heal HP. |
| `rallied` | `+value` Melee and Ranged strength. | Round buff; activates when its side attacks and applies to living allies of the source (source must be alive on board) until that side's next attack phase. Takes max value among aura sources, not sum. |
| `demoralized` | `-value` Melee and Ranged strength. | Round buff; activates when its side attacks and applies to all non-immune foes **present then** until that side's next attack phase. Takes max value; each target records its contributing sources. A Diseased source cannot activate Demoralize while Diseased, but Disease does not clear an already-active one; removing, unsummoning or disarming a source clears only its contribution at once, and a unit deployed after that side's last attack is not affected until that side attacks again. |
| `antimagicd` | `-value` Magic strength. | Round buff; applied by `antimagic` aura to all non-immune foes. Takes max value. |
| `charged` | `+value` Melee and Ranged strength. | Round buff; `charge` power triggers once per battle per slot when its side is attacking (`used_charge` flag). Applies only once. |
| `cautious` | Unit's own `thorns`/`counter` do **not** trigger. | Round buff; applied by the unit's own `cautious` power each preparation/attack aura refresh. |

Additional status notes:

- **Aura sources** (`BattleStatusSystem._apply_side_auras` and `_apply_shared_auras`) are
  the board units' powers: `rally` (living allies, acting side only), `demoralize`
  (non-immune foes present at activation, acting side only, skipped when the source is
  Diseased), `antimagic` (non-immune foes, refreshed for both sides each attack phase),
  `charge` (self, once per battle, only when `activate_charge` is true), `cautious` (self,
  refreshed for both sides each attack phase).
- **Aura refresh timing:** `_prepare_attack_auras(attacking_actor)` clears and recomputes
  `antimagicd`/`charged`/`cautious` for both sides (charge activates only for the attacker).
  It clears `rallied` only from the attacking side's units and `demoralized` only from the
  defending side's units, then applies the attacking side's Rally and Demoralize auras.
  Demoralize records each contributing source on the foes present then. The defending side's
  Rally and Demoralize effects stay until that side's next attack phase.
- **Demoralize cleanup:** `refresh_demoralize_from(source_actor)` filters each target's
  recorded Demoralize sources to living sources that still have `demoralize`, then recomputes
  the max or clears the status when none remain. It runs when a unit is killed, unsummoned,
  sacrificed, or loses an item (destroy, disarm, decay, armor break, or replacement). Disease
  does not call it: an active contribution stays until that side's next attack phase. It
  never adds Demoralize to a unit that had no active entry.
- **Disease and Demoralize:** Disease blocks Demoralize activation while the source is
  Diseased; it does not remove an active Demoralize. A Diseased source skips Demoralize at
  each attack phase until healed or Disease expires. Healing removes Disease first, so the
  source activates Demoralize normally at its next attack phase.
- **Non-round statuses** (`silenced`, `diseased`) decrement at the end of
  the affected side's attack phase (`BattleStatusSystem.advance_attack_statuses(actor)`), after its attacks
  and damage events have been emitted. Statuses with `round` reaching 0 are removed.
- **Immunity power:** blocks consume targeting on both sides (legal target lists exclude
  immune units and `BattleDeploymentSystem.move_consume` rejects them). It also blocks `silence`, `disease`,
  `disease_all`, and aura `demoralize`/`antimagic`. It does not by itself block
  `destroy`, `disarm`, `unsummon` or attack/damage; note that a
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
       damage_all, heal, heal_all (including the Disease cleanse), unsummon,
       destroy/disarm, silence, boost, disease/disease_all against the target
       unit(s).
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
`SUPPORTED_POWERS = ["muster", "plunder", "bloodlust", "overgrowth", "flamewave", "warding"]`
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

**Round shift:** an optional `enemy_power.round_shift` (default 0; Tiers 3-5 set 1) moves
the first trigger round earlier: `muster` uses rounds `max(1, 3 - shift)` and the next
round; `plunder` starts at `max(1, 2 - shift)`; `bloodlust` starts at
`max(1, 4 - shift)`; `flamewave` first hits at
`max(1, 3 - shift)` and then every third round; `overgrowth` reaches two Saplings from
`max(1, 5 - shift)`; `warding` is passive and unchanged.

Token cards are defined in `godot/data/cards.json` and duplicate definitions/tokens in
`campaign.json`; token UIDs use `tok_<key>_<round>_<rand 1000..9999>`. Board-changing
scripted powers emit `cmd_battle_sync`; direct damage/crystal effects emit
`cmd_battle_attack` (`is_fight_stage: false`).

### 8.3 Post-game boss: Chromatic Hydra

After the first Fangmaster Vex (`s4`) clear, the RUN COMPLETE screen offers one
optional **Challenge Chromatic Hydra** attempt per completed run. The Hydra is a
special encounter built by `CampaignEncounterBuilder.build_hydra_encounter()`
(`enemy_power.id = "hydra"`, `hydra_fight: true`), not a normal `SUPPORTED_POWERS`
entry. `BattleEngine._prepare_hydra_board()` starts `990001` Chromatic Hydra on
the enemy front slot and leaves the enemy hand/deck empty. The boss has 100 HP
(5 colored heads x 20 HP), cost 0, white tint `#f2eee2`, **Melee 5**, **Rally 2**
(7 attack after its own Rally) and **Immunity**; damage persists on the profile
between runs.

`BattleEncounterSystem.fire_hydra()` runs before the enemy AI prep each round.
On enemy turns from round 2 (setup turn `round - 1 >= 1`), it summons one head
in the cycle War, Nature, Fortune, Balance, Chaos until 2 heads live:

- `tok_hydra_war`: 2 HP, Melee 2, Reach.
- `tok_hydra_nature`: 2 HP, Melee 1, Reach, Thorns 1.
- `tok_hydra_fortune`: 2 HP, Ranged 2.
- `tok_hydra_balance`: 2 HP, Magic 1, Shield 1.
- `tok_hydra_chaos`: 2 HP, Melee 1, Reach, Disease.

A full brood upgrades every living head +1 attack/+1 HP on even setup turns
(every 2 turns). Newer summons arrive with `clamp((setup_turn - 1) / 2, 0, 3)`
attack and HP. At <=75 HP the boss gains Trample 2, at <=50 HP it fires one
Flame Wave 1 (armor first), and at <=25 HP it gains +2 Melee; each phase is
one-shot and skipping a threshold fires all skipped phases once. Killing the
boss ends the battle as a win (`hydra_slain`) even if heads remain. Round 50
timeout is always a loss, even when the player has more monsters. `finish_hydra_battle()`
commits damage and `hydra_attempted` on any result, but leaves the normal campaign
phase and node untouched; a kill sets `hydra_hp` 0, increments `hydra_clears`,
and keeps the Hydra slain permanently. **Balance note:** Melee 3 / Rally 1 made
the Hydra too squishy and got it killed in 2 test runs; the shipped Melee 5 /
Rally 2 line uses the post-Vex 13-deck simulation (38.8 average damage per
fight, 3.16 fights to kill vs 91.2 and 1.60 for 3/1). See
`godot/docs/PVE_ROGUELITE_PLAN.md`.

## 9. Campaign structure and run rules (`The Shadow Road`)

Campaign data lives in `godot/data/campaign.json`; starter decks and identities in
`godot/data/factions.json`.

### 9.1 Acts and nodes

| Act | Region | Faction theme | Nodes (in order) |
|---|---|---|---|
| I | Whispering Woods | nature | `w1` skirmish (pool, opening limit 1), `w2` skirmish (pool), `w3` skirmish (pool), `w4` elite (fixed Boarlord's Vanguard deck, power `muster`), `w5` boss (seeded choices: Hollow King fixed 8M+1I Fortune deck, no power, or Boarlord Gruff fixed 8M+1I deck, power `muster`) |
| II | Sunken Caverns | chaos | `c1` skirmish (pool), `c2` skirmish (pool), `c3` skirmish (fixed, chaos + Fortune bandits), `c4` elite (choices: Ember Colossus seeded War/mixed pool with `flamewave`, or Lazydragon boss deck with `plunder`), `c5` boss (fixed Verdant Tyrant deck, power `overgrowth`) |
| III | Emberpeak | war | `e1` skirmish (pool), `e2` skirmish (pool), `e3` skirmish (fixed), `e4` elite (choices: Flamehide Alpha fixed deck, or Kamicron / Red Dragon boss decks; power `bloodlust`), `e5` boss (fixed 9M+3I deck, no power) |
| IV | Shadowspire | balance | `s1` skirmish (pool), `s2` skirmish (pool), `s3` elite (choices: Vault Sentinel fixed deck, or Frosty / Murble / Fishmon / Blue Dragon / Archmage boss decks; power `warding`), `s4` boss (fixed 11M+5I deck, final, power `plunder`) |

- **19 main route steps, 26 node definitions.** Every node uses a fixed `deckIds`
  list, a seeded `pool`, or (for authored choices) a hand-built `bossDeck`; fixed
  decks keep their exact authored monsters/items (no random item fallback).
- **Branching routes:** seven skirmish steps (`w2`, `w3`, `c2`, `c3`, `e2`, `e3`,
  `s2`) author one alternate node (`w2b`, `w3b`, `c2b`, `c3b`, `e2b`, `e3b`, `s2b`)
  in their `branch` array. Each alternate reuses a prior tuned skirmish pool and
  HP/exp budget. `all_nodes()` returns all 26 definitions; `node_options()` lists the
  main node plus alternates; `choose_route_node(id)` stores the pick in
  `run.route_path` keyed by step; `current_node()` resolves `run.route_path` for the
  active step, so route preview, scout, battle and retry see the same variant. The
  route header shows compact `PATH FORK` pills and swaps the active map seal on the
  pick. `--route first|seeded|alternate` in `campaign_sim.gd` exercises main-only,
  seeded or alternate picks.
  - **`w5` seeded boss choices and fixed decks:** the Act I boss `w5` authors two
    `bossChoices`. Hollow King uses eight level-4 Fortune monsters (`120134,
    120074, 120064, 120104, 120054, 120044, 120014, 120024`; 61 total HP) plus
    Fortune armor Monk Armor `22011` (8M+1I, no scripted power; its dossier tip
    is the generic `No scripted power: trade cleanly and bring back-row
    attackers.`). Boarlord Gruff uses an all-level-4 fixed 8M deck (`140014,
    140024, 140024, 140044, 140054, 140074, 140104, 150184`) plus Nature armor
    Plain Clothes `240011` (8M+1I) and `muster` ("On enemy turns 3 and 4, the
    Boarlord calls a Beast Whelp (2/2, Reach) into an empty lane. If all lanes
    are full, all enemy creatures gain +1 attack."). The level-4 Griffin
    `120134` and Ninjafox `120074` upgrades were the earlier Hollow King buff;
    Monk Armor `22011` and the seeded Boarlord option landed on 2026-12-24.
    `w5` has no pool and no top-level power.
  - **`c5` fixed deck:** the Act II boss Verdant Tyrant uses eight level-4 monsters
    (seven Nature plus Naughty Imp `150184`) and three Nature items: Protector
    `240272`, Excalibur `340292` and Heralds Bow `340232`. It keeps the
    `overgrowth` power ("Overgrowth": grows up to two 1/1 Saplings in empty lanes,
    two at once from round 5, and cannot replace them). `c5` has no pool, so no
    campaign pool draws Fortune enemy equipment any more; the other Fortune nodes
    are fixed decks or use chaos-kind pools.
  - **`c4` Ember Colossus mixed guard pool:** the Act II elite authors 12 `monsterIds`
    candidates: six War guards plus six other-faction monsters that fit the magma
    chamber (Lava Ooze, Naughty Imp, Demon Dwarf, Rock Monster, Flying Carpet,
    Butterbat). It draws 7 guards, so Magic and Reach creatures use the back row
    instead of sitting idle. Its four items are capped at item level 1, cost 3 and
    score 210; top gear such as Excalibur, Armor of Darkness and Protector never
    appears. `kinds` stays War for the item filter, so War-only gear fits the six War
    guards and neutral gear fits any guard.
  - **`e5` boss and `s4` final boss:** Shadow Sovereign moved up one act to `e5`
    with its fixed deck (nine monsters including Kingmushrhum L4 `140154`, and
    three items), no scripted power and title `BOSS — The Road Ends`. Fangmaster
    Vex became the `s4` final boss with its fixed deck (11 monsters including Aeon
    L4 `150154`, plus five reserved Fortune items), `plunder` ("Plunder") and title
    `FINAL BOSS — The Road Ends`. Shadow Sovereign's old Umbral Toll (`toll`) power
    stays removed.
  - **Mixed area rosters:** `e1` and `e2` also use `monsterIds` (six War guards for
    `e1` and seven for `e2`, plus mixed-faction monsters), so every Emberpeak deck
    has back-row Magic or Reach attackers. `e1` (18 candidates, draws 8) adds
    Naughty Imp `150183`, Mad Dwarf `150193`, Butterbat `140043`, Flying Carpet
    `120103`, Lava Ooze `150044`, Sharp Flake `130013`, Captain Cacti `110084`,
    Fisher Monger `110134`, Snoozemon `110154`, Demon Dwarf `150084`, Giantrat
    `150124` and Cat Knight `110144`. `e2` (16 candidates, draws 8) fields seven War guards plus Triclops
    `110034`, Fisher Monger `110134`, Fr. Silence `110164`, Acolyte `150074`,
    Arcane Garbage `150164`, Snakecharmer `130044`, Flying Carpet `120104`,
    Mad Dwarf `150194` and Skeleton `150064`. Fixed decks add area-fit monsters
    from extra factions too: a Chaos imp and an Eelectric in `w4`, three Fortune
    bandits in the all-level-4 `c3` Gilded Fang deck (Tux Shooter, Dust Maiden
    and Flying Carpet), and Emberpeak monsters in `e3`/`e4` (Butterbat, Naughty
    Imp and Sharp Flake in `e3`; Butterbat, Naughty Imp, Furryspider and Rock
    Monster in `e4`). Every raw pool and fixed-deck encounter roster includes at least three
    back-row-capable monsters, and every pool has at least a quarter of its
    candidates able to attack from the back row; hand-built boss decks keep at
    least two fixed back-row core units and at least a quarter of the fielded
    deck (see the 2026-12-22 mono-melee fix and elite audit in
    `godot/docs/PVE_ROGUELITE_PLAN.md`).
  - **Skirmish pools:** `enemy_deck_for` draws monsters from the enemy pool matching
  `kinds`, level range (`lvMin..lvMax`), optional `maxCost` and `maxScore`, excluding
  tokens, `bossOnly` cards, `elite` cards and cards with `flags == 0`; draws up to `pool.size` monsters by cycling if the
  pool is smaller. An optional non-empty `monsterIds` list replaces those monster caps
  and draws monsters only from the listed card ids (used by `w1`, `c1`, `c2`, `e1`, `e2`,
  `s2` and `c4`); curated allowlists may include high-score 640-800 cards that the
  generic caps exclude. Items come from
  pool-compatible equip/armor (matching pool kinds; neutral `all` items always fit) and
  consume cards (any faction), filtered by optional `itemMaxLevel`/`itemMaxCost`/
  `itemMaxScore`, up to `itemCount` (`_pool_item_fits` allows `TYPE_CONSUME` too).
  Fixed decks add only the card ids listed in `deckIds`; random items are added only
  when no items were authored and a pool exists.
- **Elite choices and hand-built boss decks (`w4`, `c4`, `e4`, `s3`; boss choices on `w5`):** every elite node
  (`w4`, `c4`, `e4`, `s3`), every authored variant and every fixed core uses the single
  tier name **Elite**; the Dossier groups its roster under `ELITE` and `BOSS`. A node may author
  `bossChoices` with overrides (`enemyName`, `bossTitle`, `desc`, `power`, `bossDeck`).
  `CampaignSession.current_node()` picks one choice with a seeded RNG
  (`battle_seed(run_seed, node_index)`), merges it over the node and removes the
  list, so route preview, scout, battle and retry see the same variant. A `bossDeck`
  ignores `deckIds`/`pool`: it fields `bossId` and fixed `eliteCore` first, then
  shuffles `supportMonsterIds` and adds unique support monsters while their score
  fits `supportValueBudget` and the deck stays within `maxMonsters`, plus fixed
  `items`. `bossOnly` cards (all enemy copies of Frosty, Murble, Fishmon, Kamicron,
  Red Dragon, Blue Dragon, Lazydragon and Archmage) and `elite` cards
  (`110074` Hexed Admiral L4, `110194` Eagle Archer L4, `150154` Aeon L4, plus
  equipment `220172` Shield, `220252` Rock Armor, `320022` Short Bow, `320242`
  Crossbow, `320301` Molten Crossbow and `350252` Staff of Flight) never enter
  random pools; fixed elite decks, fixed elite cores and the `s4` final deck can
  use them.
  `c4`: Ember Colossus (seeded War/mixed pool above, `flamewave` "Molten
  Core") or Lazydragon (`120094`, elite core Tux Shooter
  `120043` and Notarat `120033`, budget 800, cap 7, four level-1 items: Light
  Tiara `22018`, Captains Shield `22021`, neutral Wooden Bracers `26029` and
  Crossbow `32024`, `plunder` "Hoard Toll"). Both choices field seven creatures
  and four items. `e4`: Flamehide Alpha, Kamicron (`110124`, elite core Hexed Admiral
  L4 `110074` and Eagle Archer L4 `110194`, budget 300, cap 6, item `210072`), or Red
  Dragon (`110094`, elite core `110074` and `110194`, budget 500, cap 7, 27-card
  War support pool, no items, `bloodlust` "Inferno Roar"). `s3`: Vault Sentinel,
  Frosty (`130064`, elite core
  `130024`, `130014`, budget 900, cap 9), Murble (`130114`, elite core `130044`,
  `130034`, budget 900, cap 9), Fishmon (`130194`, elite core `130043`, `130023`,
  budget 900, cap 9), Blue Dragon (`150144`, elite core Naughty Imp `150184` and
  Sky Drake `150104`, budget 1500, cap 8, all-caster Chaos support, item Staff of
  Flight `350252`, `warding` "Storm Ward") or Archmage (`130154`, elite core Snakecharmer `130044` and
  Fishcat `130054`, budget 600, cap 8, no items, `warding` "Arcane Ward"). `w4`:
  Boarlord's Vanguard, fixed 8M+0I all-level-4 deck with `muster`. `w5`: seeded
  boss choices, Hollow King or Boarlord Gruff (fixed decks above). All four acts
  keep their elite immediately before their boss (`w4→w5`, `c4→c5`, `e4→e5`,
  `s3→s4`).
- **Shield and Rock Armor Decay nerf (2026-12-23):** Shield `220172` and Rock Armor
  `220252` drop their `hp` durability and gain `Decay 1` (`Shield 2 · Mshield 1 · Decay 1`),
  lowered from the initial Decay 3 follow-up. Decay 1 protects for one round: the armor
  is active during the opponent's next turn and breaks at the start of its controller's
  next preparation. Destroy/Disarm still remove any attached item (`Slot.has_item()`),
  so removing `hp` does not make these cards immune to stripping. In the
  400-campaign Standard audit before the boss rotation below, clears are 59/400
  (14.75%), battle wins are 4596/4937 (93.09%), losses are 341, and average
  rounds are 12.01; `c4` Fangmaster Vex losses are 110/172 (64.0%), essentially
  flat vs 109/172 (63.4%) at Decay 3. That audit made Vex the main Act II wall
  and triggered the rotation below.
- **Boss rotation (2026-12-23):** after the Decay 1 audit still showed Fangmaster
  Vex as the main loss source, the late bosses rotated one act: `c4` now fields
  Ember Colossus (seeded War/mixed pool, `flamewave` "Molten Core") as the default
  elite choice and keeps Lazydragon as the alternate; Shadow Sovereign moved up
  from `s4` to `e5` (fixed 9M+3I deck, no scripted power, `BOSS — The Road Ends`);
  Fangmaster Vex became the `s4` final boss (fixed 11M+5I deck with Aeon L4 and
  the five reserved Fortune items, `plunder` "Plunder", `FINAL BOSS — The Road
  Ends`). Node names, types, `final: true` on `s4` and `hp`/`exp` metadata stay
  in place. New 400-campaign Standard audit (same 4 seeds x 20 runs x 5 primary
  factions, `--camp cycle --draft pick`, seeds 20261219-20261222): 32/400 clears
  (8.00%), 5079/5447 battle wins (93.24%), 368 losses and 12.44 average rounds;
  Elite 143/1092 (13.1%), Boss 102/949 (10.7%). `c4` losses drop from Vex's
  110/172 (64.0%) to Ember Colossus 30/172 (17.4%) / Lazydragon 4/164 (2.4%),
  but `s4` Vex loses 50/82 (61.0%) as the final boss and overall clears fall from
  59/400 (14.75%) to 32/400 (8.00%). That audit triggered the Lazydragon buff
  below; the comparison table uses the latest post-buff audit, and earlier
  audits remain in `godot/docs/PVE_ROGUELITE_PLAN.md` and
  `godot/docs/TO_UPDATE_LIST.md`.
- **Lazydragon c4 buff (2026-12-23):** Lazydragon now matches Ember Colossus's
  7-creature/4-item deck shape: `maxMonsters` 7, `supportValueBudget` 800 (so
  all four support slots fill) and four level-1 items (Light Tiara `22018`,
  Captains Shield `22021`, neutral Wooden Bracers `26029`, Crossbow `32024`:
  Rally 4 total plus Mshield, Charge and a ranged attacker). In the new
  400-campaign Standard audit (same seeds and setup), `c4` Lazydragon losses rise
  from 4/164 (2.4%) to 19/164 (11.6%) against Ember Colossus's 30/172 (17.4%);
  combined `c4` losses are 49/336 (14.6%). Overall 30/400 campaigns clear
  (7.50%), 4983/5353 battles are won (93.09%), with 370 losses and 12.43 average
  rounds; Elite 150/1076 (13.9%), Boss 102/926 (11.0%), and `s4` Fangmaster Vex
  is 51/81 (63.0%). The next two bullets record the later boss swaps and Act I
  changes, and the table below uses the latest audit.
- **Boarlord regular / Hollow King–Verdant boss swap (2026-12-24):** Boarlord Gruff
  moves back to regular play on `w4` as a fixed 8M+0I skirmish with no scripted
  power (Muster removed; the node name and icon stay in place). Hollow King moves
  from `c5` to the Act I boss `w5` with its fixed Fortune deck upgraded to all
  level-4 monsters (Griffin `120134`, Ninjafox `120074`; 61 total HP, 8M+0I) and
  still has no scripted power. Verdant Tyrant moves from `w5` to the Act II boss
  `c5`, keeps `overgrowth` and gets a fixed 8M+3I deck of level-4 monsters
  (seven Nature plus Naughty Imp `150184`) with Nature items Protector `240272`,
  Excalibur `340292` and Heralds Bow `340232`. Node names/icons and hp/exp stay
  in place; Act I then had no elite, and Acts II–IV keep theirs. In the new
  400-campaign Standard audit (same seeds/setup), `w5` Hollow King loses
  14/379 (3.7% loss = 96.3% pass), `c5` Verdant Tyrant loses 34/303
  (11.2% loss = 88.8% pass), and `w4` Boarlord Gruff loses 7/386
  (1.8% loss = 98.2% pass). Overall 42/400 campaigns clear (10.50%),
  5014/5372 battles are won (93.34%), with 358 losses and 12.04 average
  rounds.
- **W4 Vanguard elite and W5 seeded bosses (2026-12-24):** Boarlord Gruff moves
  into the `w5` seeded boss choices alongside Hollow King, and `w4` returns to
  an elite encounter led by Boarlord's Vanguard. `w4` keeps the node name
  "Boarlord's Camp", the 🛡️ icon, its hp/exp and fixed all-level-4 8M deck,
  adds `muster` and is an `elite`. `w5` authors `bossChoices`: Hollow King
  keeps his fixed 8M Fortune deck plus Fortune armor Monk Armor `22011` (no
  power); Boarlord Gruff fields the upgraded all-level-4 fixed 8M deck plus
  Nature armor Plain Clothes `240011` and `muster`. In the new 400-campaign
  Standard audit (same seeds/setup), `w4` Boarlord's Vanguard loses 73/386
  (18.9% loss = 81.1% pass, target below 85%), and `w5` averages 27/313 losses
  (8.6% loss = 91.4% pass, target average below 95% win): Hollow King 8/151
  (5.3% loss = 94.7% pass) and Boarlord Gruff 19/162 (11.7% loss = 88.3% pass).
  Overall 33/400 campaigns clear (8.25%), 4284/4651 battles are won (92.11%),
  with 367 losses and 12.21 average rounds.
- **Regular skirmish ramp (2026-12-24):** all eleven skirmish nodes scale in
  campaign order from a 5%+ floor to 15% at `s2`, following the
  6/7/8/9/10/11/12/15% ladder within 2 percentage points. `w1` draws 8 monsters
  and 5 items from an 8-card Nature L1-L2 allowlist (maxCost 4, item level 2);
  `w2` draws 7 monsters and 5 items; `w3` draws 8 monsters and 6 items; `c1`
  adds Musculard, Dungeonmaster, Acolyte and Demon Dwarf to an 18-card chaos L4
  allowlist; `c2` draws 9 monsters and 5 level-3/cost-4 items from its 20-card
  allowlist; `c3` is a fixed 10M+5I all-level-4 chaos/Fortune Gilded Fang deck;
  `e1` adds Cat Knight `110144` to an 18-card War/mixed allowlist; `e2` keeps
  its 16-card allowlist; `e3` drops Unused Gloves `210072`, so the fixed
  16-monster deck fields 4 War items; `s1` draws 7 monsters and 2 items from
  the balance L4 pool; `s2` keeps its curated 15-card balance/chaos L4
  allowlist with 8 monsters and 5 items. In the 400-campaign Standard audit
  (seeds 20261219-20261222): regular loss rates are `w1` 27/400 (6.8%), `w2`
  24/373 (6.4%), `w3` 21/349 (6.0%), `c1` 15/254 (5.9%), `c2` 17/239 (7.1%),
  `c3` 14/222 (6.3%), `e1` 14/166 (8.4%), `e2` 18/152 (11.8%), `e3` 17/134
  (12.7%), `s1` 11/84 (13.1%) and `s2` 12/73 (16.4%); every ladder target from
  `c1` to `s2` is within 2 percentage points (`c3` is 1.7 points below 8%,
  `e2` 1.8 points above 10%). Elite is 16.5% (118/714) and boss 12.6%
  (75/596) in the same audit; overall 17/400 campaigns clear (4.25%),
  3373/3756 battles are won (89.80%), with 383 losses and 14.09 average
  rounds. See `godot/docs/TO_UPDATE_LIST.md` section 22.
- **Elite vs Boss comparison (2026-12-24):** the Elite tier has 4 nodes with 12
  authored variants; the Boss tier has 4 nodes with 5 variants (`w5` seeds two
  choices). Latest 400-campaign Standard audit (after the regular skirmish 5% floor
  and 6-15% ladder ramp,
  with the current Red Dragon deck; 4 seeds x 20 runs x 5 primary factions,
  opening starter, `--camp cycle --draft pick`, seeds 20261219-20261222; the bot
  stops at its first loss, so a loss rate is losses divided by battles reaching
  that node; rerun with `campaign_sim.gd --stats 1` to print the per-variant
  counts):

| Tier | Nodes / variants | Losses | Loss rate |
|---|---:|---:|---:|
| **Elite** | 4 / 12 | 118/714 | **16.5%** |
| **Boss** | 4 / 5 | 75/596 | **12.6%** |
| All elite and boss fights | 8 / 17 | 193/1310 | **14.7%** |

| Tier | Node | Variant | Scripted power | Deck shape | Fixed core (boss + `eliteCore`) | Losses |
|---|---|---|---|---|---|---:|
| Elite | `w4` | Boarlord's Vanguard | Muster (`muster`) | Fixed 8M+0I | — | 53/328 (16.2%) |
| Elite | `c4` | Ember Colossus | Molten Core (`flamewave`) | Seeded pool 7M+4I | — | 17/110 (15.5%) |
| Elite | `c4` | Lazydragon | Hoard Toll (`plunder`) | Elite deck, core 3, cap 7, budget 800, 4 items | Lazydragon, Tux Shooter, Notarat | 10/98 (10.2%) |
| Elite | `e4` | Flamehide Alpha | Bloodlust (`bloodlust`) | Fixed 20M+4I | — | 8/30 (26.7%) |
| Elite | `e4` | Kamicron | War Chorus (`bloodlust`) | Elite deck, core 3, cap 6, budget 300, 1 item | Kamicron, Hexed Admiral L4, Eagle Archer L4 | 8/46 (17.4%) |
| Elite | `e4` | Red Dragon | Inferno Roar (`bloodlust`) | Elite deck, core 3, cap 7, budget 500, 27-card War support pool, 0 items | Red Dragon, Hexed Admiral L4, Eagle Archer L4 | 5/41 (12.2%) |
| Elite | `s3` | Vault Sentinel | Warding (`warding`) | Fixed 12M+0I | — | 5/15 (33.3%) |
| Elite | `s3` | Frosty | Frozen Ward (`warding`) | Elite deck, core 3, cap 9, budget 900, 0 items | Frosty, Ghostshield, Sharp Flake | 3/12 (25.0%) |
| Elite | `s3` | Murble | Mirror Ward (`warding`) | Elite deck, core 3, cap 9, budget 900, 0 items | Murble, Snakecharmer, Bookworm | 2/8 (25.0%) |
| Elite | `s3` | Fishmon | Tide Ward (`warding`) | Elite deck, core 3, cap 9, budget 900, 0 items | Fishmon, Snakecharmer, Ghostshield | 3/10 (30.0%) |
| Elite | `s3` | Blue Dragon | Storm Ward (`warding`) | Elite deck, core 3, cap 8, budget 1500, 1 item (Staff of Flight) | Blue Dragon, Naughty Imp, Sky Drake | 0/8 (0.0%) |
| Elite | `s3` | Archmage | Arcane Ward (`warding`) | Elite deck, core 3, cap 8, budget 600, 0 items | Archmage, Snakecharmer, Fishcat | 4/8 (50.0%) |
| Boss | `w5` | Hollow King | None | Fixed 8M+1I | — | 6/133 (4.5%) |
| Boss | `w5` | Boarlord Gruff | Muster (`muster`) | Fixed 8M+1I | — | 15/142 (10.6%) |
| Boss | `c5` | Verdant Tyrant | Overgrowth (`overgrowth`) | Fixed 8M+3I | — | 15/181 (8.3%) |
| Boss | `e5` | Shadow Sovereign | None | Fixed 9M+3I | — | 12/96 (12.5%) |
| Boss | `s4` | Fangmaster Vex | Plunder (`plunder`) | Fixed 11M+5I | — | 27/44 (61.4%) |

- In the latest audit Elite is 118/714 (16.5%) and Boss is 75/596 (12.6%).
  `s4` final boss Fangmaster Vex is still the main gate at 27/44 (61.4%)
  losses; `w4` Boarlord's Vanguard is 53/328 (16.2% loss = 83.8% pass), below
  the 85% pass target; `w5` seeded bosses average 21/275 (7.6% loss = 92.4%
  pass), below the 95% win target (Hollow King 6/133 = 95.5% pass, Boarlord
  Gruff 15/142 = 89.4% pass); `c5` Verdant Tyrant is 15/181 (8.3% loss =
  91.7% pass). The full audit trail is in `godot/docs/PVE_ROGUELITE_PLAN.md`
  and `godot/docs/TO_UPDATE_LIST.md` sections 11-22.
- **Enemy card levels stop at 4 (2026-12-22):** all 220 level 5–8 enemy monsters
  were removed as dead data: the campaign tops out at level 4, and difficulty
  tiers only change rule modifiers (§9.6). Shadow Sovereign (now the `e5` boss)
  uses the level-4 Kingmushrhum `140154`. Every remaining card is level 1–4; the
  shared SVG art keys stay.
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
  `STARTER_MAX_ITEMS`); when a pile is at its deck limit, the pick goes to
  `run.reserve` instead. Reserve cards never count toward the deck limit, and the
  deck editor swaps cards between deck and reserve. The 5 partner cards already meet
  `MIXED_DECK_MIN_CARDS`, so a duo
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
  and a known card. Recruited cards append to the deck's monster or item pile while
  that pile is below `deck_editor_limit(pile)` (15 starter, 12 pack); a card taken at
  the cap goes to `run.reserve` instead. `can_add_recruit(id)` only checks that the
  card is known, so draft offers always stay enabled and never disable a full pile.
  The draft shows a compact gold deck/reserve count line and explains that extra
  recruits go to the reserve for swapping in the deck editor. `remove_card` can remove
  a deck copy or a reserve copy, and the remove screen lists `collection_card_ids()`
  in both modes. A `recruit` log event is recorded when the card is added, with the
  source (`victory` or `camp`).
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
`choose_camp_option` offers one of four choices; a camp does not consume a route node:

- **Rest (`rest`):** enters phase `"remove"` with `remove_source="camp"` and up to
  `camp_rest_removals()` removals: `max(1, 2 + help_rest)` (base 2, +1 with the
  Camp Rest help option). Each valid `remove_card` removes one matching id and
  records a `remove` event with source `camp`. In pack mode Rest removes from the whole
  collection (deck first, then reserve). After the second removal, or when the collection
  is empty, `_finish_camp("rest")` runs. Leaving remove with no removal returns to phase
  `"camp"`; leaving after at least one removal commits the rest and returns to route.
- **Recruit (`recruit`):** opens a bonus recruit draft (`draft_source="camp"`); choosing
  one card finishes the camp, skipping returns to camp.
- **Crystal (`crystal`):** increments `run.boons.start_crystals` by
  `CAMP_CRYSTAL_GAIN` (2, stackable across camps), clamped to ≥0 for old/corrupt
  saves. Every later player battle starts with
  `starting_crystals() = max(0, 3 + camp_crystal_bonus + help_crystal + mixed_deck_bonus - tier_crystal_penalty)`
  crystals. Finishes the camp immediately. The +2 gain is the balance knob that
  keeps the Crystal camp useful beside the Forge camp and lifts the fixed-seed
  clear rate.
- **Forge (`forge`):** enters phase `"forge"` and shows one eligible owned creature,
  equip or armor card from `collection_card_ids()` (deck or reserve) with positive HP
  that has not been forged yet. `upgrade_card(id)` records
  `run.card_upgrades[id] = 1` and `run.camp_forged = id`, then finishes the camp. All
  copies of that card gain +2 HP (`FORGED_HP_BONUS`) and cost 1 less
  (`FORGED_COST_DISCOUNT`, never below 0) in every later battle this run. The
  encounter includes `player_upgrades`; `BattleEngine._forged_card_def` applies the
  bonus while loading player cards, and `card_for_display` shows it in deck, draft
  and forge card views. `cancel_forge()` returns to camp without spending the choice.
  When no card is eligible, the camp offers Crystal instead.
- Camp log event records node (reward node), current act id, option and detail
  (`+2 starting crystals`, `removed N cards`, or `forged X (+2 HP, -1 cost)`).
  Finishing any camp clears draft/remove/camp/forge fields and returns phase to
  `"route"`.

### 9.5 Loss, retry, completion, persistence

- Losing a battle sets `battle_active=false`, `return_to_route=true`, logs a `battle`
  event with `won: false` and rounds, sets phase `"failed"`, and does **not** advance the
  node. `retry_current()` (only in `"failed"`) returns phase to `"route"` with the same
  deck/node/seed; the next launch rebuilds the same encounter. A timeout loss (enemy
  outnumbers the player at round 50) follows the same failed-run path and records the
  defeat; its result overlay offers **Retry encounter**, which calls `retry_current()` and
  restarts the same encounter in place. Other losses show **Continue** and reach
  **Retry encounter** from the RUN ENDED screen.
- Winning the final node (`s4`) sets phase `"complete"` and records the clear in the
  persistent profile (once per run): `clears` increases, `best_tier_cleared` updates, and
  `highest_tier_unlocked` rises by one tier up to the tier count. The run-end menu shows
  completion, the profile progress line, and (once `clears > 0`) the post-game Hydra
  status with **Challenge Chromatic Hydra** while `hydra_available()` is true.
- Hydra battles: `begin_hydra_battle()` sets `battle_active` and `hydra_battle_active`;
  `finish_hydra_battle(won, rounds, remaining_hp)` commits profile damage and total rounds,
  marks `run.hydra_attempted = true`, logs a `hydra` event, sets `return_to_route = true`,
  and never advances the campaign node or phase. A failed profile write leaves HP and the
  attempt unchanged. The Hydra timeout is always a loss and never restarts in place;
  its result primary button is **Return to Shadow Road**.
- Run save: `user://shadow_road.json` stores `run` (version 1) as formatted JSON; a new
  campaign replaces it. Pack mode saves `opening`, `reserve` and `opening_packs` with the
  deck, so build/editor state survives reload. Enabled legacy upgrade maps old `"opening"`
  phase to `"faction"`, defaults missing `faction`/`secondary_faction`/`draft_faction`/
  `camp_removed`, clears a partner when the primary is missing/invalid, the partner equals
  the primary, or the partner is unknown, defaults missing or invalid `opening` to
  `"starter"`, normalizes malformed `reserve`/`opening_packs`
  to empty piles/array, and resets old opening drafts (partner cleared too).
  Save fields `tier` (clamped to unlocked tiers), `help` (`crystal`, `rest` booleans),
  `route_path` (mapping step index to chosen node id), `card_upgrades` (card id to 1)
  and `camp_forged` default to empty values on old or corrupt saves; unknown card ids
  are dropped and `profile_recorded` is normalized to count a profile clear once.
  `secondary_faction` records the chosen partner for the warband name and draft hint;
  the mixed deck bonus itself is computed from `run.deck`, so it needs no save field.
  Save failures set `CampaignSession.save_error` (shown on the home screen) and clear on
  the next successful save. Missing/invalid/version-mismatched saves are ignored on load.
- Run log: `user://run_log.json` (version 1, `MAX_ENTRIES = 64`), written by
  `CampaignRunLog`; each new run removes and rewrites it; entries are appended and the
  oldest dropped past 64. Events logged today: `battle` (node, node_id, node_type, won,
  rounds), `battle_start`, `recruit` (card, source, node), `remove` (card, source, node),
  `camp` (act, option, node, detail), `hydra` (won, rounds, damage, hp_before,
  hp_after), plus faction set at run creation.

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
moves earlier, and passive warding shows no shift note. Difficulty tiers never field
level 5–8 cards or change card levels: every enemy monster is level 1–4, and tiers
only add HP, shift timed powers earlier or reduce starting crystals.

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

`user://shadow_road_profile.json` (version 5, overridable via
`CampaignSession.profile_path` for tests and the simulator) stores `version`, `clears`,
`best_tier_cleared` (starts at -1), `highest_tier_unlocked` (starts at 0),
`discovered_cards` (player-pool card ids, starts empty), `faction_clears` (map of
faction id to clear count, starts empty), `hydra_hp` (100 default, clamped 0-100),
`hydra_clears` (0 default), `defeats`, `total_rounds` and `run_history`. Versions 1-4
profiles load and migrate with their clears, unlocked tier, discoveries, run history
(version >= 3) and Hydra fields (version >= 4) kept; `faction_clears` defaults empty.
A clear increments `faction_clears` for the run's primary faction once. Missing,
broken or newer-version profiles load as defaults. Values are clamped and discovered ids are filtered to valid player-pool
cards without duplicates. Profile writes use the same `save_error` message path as run
saves; a failed discovery or Hydra write leaves the in-memory change unchanged.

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

**Region Boss Dossier:** the home **Boss Dossier** button (beside Card Explorer) and
the route header **BOSS DOSSIER** button open `campaign_boss_dossier_screen.gd`, fed by
`CampaignSession.boss_dossier()` and the pure `campaign_boss_dossier.gd` builder. Four
region tabs (Whispering Woods, Sunken Caverns, Emberpeak, Shadowspire) group every
Elite and Boss option of that act, including each authored random `bossChoices`
variant. Each entry shows its `ELITE`/`BOSS`/`FINAL BOSS` title, encounter name,
`POWER  ·  <name>` or `NO SCRIPTED POWER`, a counter `TIP`, a `DECK` summary
(fixed deck, seeded pool, or `Elite deck · fixed core ...` with cap and budget) and up to five
clickable key `CardView`s (the boss and signature creatures). The detail makes clear
when a choice is a `RANDOM VARIANT n OF m`. Opened from the route it starts on the current act and the
resolved variant; the back button reads `Back to route` there and `Main menu` from
home. The dossier is informational only and never changes encounters.
`profile_progress_text()` reports "No campaign cleared yet.", "Best clear: ... - Next
tier unlocked: ..." or "Best clear: ... - All difficulty tiers cleared."

**Permanent goals and titles:** six goals read only the profile: **First Light**
(clear a campaign, title Road Walker), **Road Regular** (clear 3 campaigns),
**Tier Climber** (clear Tier 1 or higher), **Five Banners** (clear with all five
factions, title Five-Banner Champion), **Collector** (discover 100 cards) and
**Hydra Slayer** (defeat the Chromatic Hydra). `permanent_goals()` returns each goal
with `progress`, `target` and `done`; `completed_goal_count()` counts completed goals.
`profile_title()` returns the highest earned title in priority order Hydra Slayer,
Five-Banner Champion, Tier Climber, Road Regular, Collector, Road Walker, or "Legend
of the Shadow Road" when all six are done; with no goal done it returns "Wanderer".
The Profile screen shows `WARBAND TITLE · <title upper>` and a 3x2 goal grid with
`DONE · <title>` or `progress / target`.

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
  rematch in place (`_rematch()` → `_start_battle()`; timeout losses label it **Retry
  encounter**); the secondary action returns to the main menu.

## 11. Explicit uncertainties and inactive/edge rules

These are places where the implementation, data, or metadata do not fully agree. Treat
them as verification items before changing behavior or documenting new rules elsewhere:

- **Inactive or unused keywords (resolved 2026-12-24):** the inactive keywords
  `cleave` and `flying`, the inactive `painted` status, and the unused powers
  `draft`, `chance`, `entangle`, `swap` (plus the hidden consume `armor` alias)
  were removed from code, metadata and tests. Every `KNOWN_POWERS` entry is now
  used by at least one card. See `godot/docs/DESIGN_ARCHIVE.md` for the archive
  and rejected designs.
- **Consume `boost`:** `boost` is present in card data on gear and monsters and
  the consume path accepts it, while keyword metadata marks boost inactive on
  consume cards. No consume card currently carries boost; verify intent before
  adding one.
- **Consume target side uses only the first power for legal targets** (`get_place_slots`)
  while `BattleDeploymentSystem.consume_gating_error` scans all powers for a matching side. Cards whose powers
  disagree on target side could highlight targets that gating rejects or allow casts
  with a different anchor than the first power suggests. Current data uses consistent
  consume layouts; keep it that way or add validation.
- **Consume damage bypasses defenses:** direct `damage`/`damage_all` and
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
