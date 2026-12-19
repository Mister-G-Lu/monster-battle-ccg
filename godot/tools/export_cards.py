#!/usr/bin/env python3
"""Export the canonical CSV card tables into the two Godot card pools.

Mirrors archive/legacy_lua/src/manager/data_template.lua's LoadCardConfig():

* all_card_config.csv  -> card rows (id, name, type, kind, hp, cost, ...)
* all_power_config.csv -> power metadata (type, target_type) joined onto
  each card's p1n/p1v .. p3n/p3v slots as a power_list.

Kind strings ("war nature") become the same bit flags the Lua engine uses:
war=1<<1, fortune=1<<2, balance=1<<3, nature=1<<4, chaos=1<<5, all=1<<6.

Output (schema v3, see godot/docs/CARD_DESIGN.md):

* godot/data/cards_player.json - level-1 cards: the draftable player pool,
  after the balance pass below.
* godot/data/cards_enemy.json  - scripted tokens + every level > 1 card;
  enemies are allowed to break the player-facing rules.

Player-pool balance pass (rarity buys complexity, never raw power):

1. pools - player = level-1 cards with flags=1; the three flags=0
   tutorial/boss cards and every level > 1 card go to the enemy pool
   (archive/legacy_lua/docs/BALANCE_AUDIT.md), which is allowed to break the rules.
2. phantom passives - a non-attack power rolled value 0 (a no-op in the
   engine) is restored to 1 so the printed text is real.
3. kits - every keyword is re-checked against the card's data-derived
   faction kit intersected with the engine-read whitelist (REAL_PASSIVES):
   player cards never print a keyword the engine would ignore (cleave,
   flying, heal, chance, draft, ... are consume-path only).
4. rarity floor - rarity/epic monsters, equips and armors get a second
   effect picked from their faction kit.
5. repair - enforced strict dominance and exact clones are fixed by
   re-picking effects from the faction kit (attack powers, hp and cost are
   never touched; starter-deck cards are never modified). Enforced pairs
   are same-faction or either side neutral; color-vs-color stays exempt.
6. validation - bands, rarity floors, kits, dominance, clones and effect
   costs must be clean or the build fails. Effect costs come from
   godot/data/effect_costs.json; non-scaling keywords count once,
   whatever number is stored (see godot/docs/EFFECT_COST_DESIGN.md). Hand
   fixes belong in godot/tools/card_overrides.json (pool moves, full power
   rewrites, hp/cost tweaks).

Run from the repository root:

    python3 godot/tools/export_cards.py
"""

from __future__ import annotations

import csv
import json
import pathlib
import sys

from effect_cost import (
    EffectCostError,
    effective_cost as shared_effective_cost,
    load_table,
    presence_only,
)

ROOT = pathlib.Path(__file__).resolve().parents[2]
CSV_DIR = ROOT / "archive" / "legacy_lua" / "csv_data"
PLAYER_PATH = ROOT / "godot" / "data" / "cards_player.json"
ENEMY_PATH = ROOT / "godot" / "data" / "cards_enemy.json"
OVERRIDES_PATH = ROOT / "godot" / "tools" / "card_overrides.json"
BASELINE_PATH = ROOT / "godot" / "tools" / "neutral_baseline.json"
SETUP_PATH = ROOT / "godot" / "data" / "battle_setup.json"

# constants.CARD_KIND from web/dist/game/common/constants.lua: the flag is
# shifted by the enum value (war = 1 -> bit 1 -> 2, all = 6 -> bit 6 -> 64).
KIND_FLAGS = {
    "war": 1,
    "fortune": 2,
    "balance": 3,
    "nature": 4,
    "chaos": 5,
    "all": 6,
}

# Presentation tints per faction (no original art ships in this prototype).
KIND_TINTS = {
    "war": "#e06c60",
    "fortune": "#5aa7e8",
    "balance": "#b48ae0",
    "nature": "#58c78a",
    "chaos": "#e0a458",
    "all": "#9aa7bd",
}

CARD_TYPES = {"monster", "equip", "armor", "consume"}
ATTACK_POWERS = {"melee", "ranged", "magic"}

# Ordered faction kits for effect re-picks: every name is a real power used
# by that faction somewhere in the CSV, so the engine supports it. Order is
# flavor preference - the repair pass walks it top-down.
FACTION_KIT = {
    "war": [
        "shield", "counter", "thorns", "thrash", "charge", "breaker",
        "trample", "rally", "demoralize", "reach", "reflect", "antimagic",
        "cleave", "immunity", "disease", "entangle", "crystal", "flying",
    ],
    "fortune": [
        "stealth", "counter", "reflect", "charge", "drain_crystal", "reach",
        "breaker", "rally", "thrash", "mshield", "shield", "chance",
        "cleave", "immunity", "crystal", "flying", "entangle", "disease",
    ],
    "balance": [
        "shield", "counter", "reflect", "rally", "boost", "thorns",
        "mshield", "antimagic", "cautious", "reach", "immunity", "breaker",
        "thrash", "disease",
    ],
    "nature": [
        "thorns", "regenerate", "aggro", "shield", "reach", "heal", "rally",
        "boost", "crystal", "chance", "counter", "flying", "immunity",
        "entangle", "breaker", "cleave", "thrash", "drain_crystal",
    ],
    "chaos": [
        "demoralize", "disease", "disarm", "stealth", "drain_crystal",
        "thorns", "counter", "rally", "thrash", "mshield", "reach", "chance",
        "immunity", "cleave", "flying", "entangle", "breaker", "reflect",
    ],
    "all": [
        "rally", "shield", "thorns", "counter", "breaker", "reach",
        "reflect", "mshield", "chance", "crystal", "thrash", "disease",
        "immunity", "entangle", "flying", "cleave", "demoralize", "aggro",
        # Neutrals are keyword soup by design: they may borrow any keyword
        # the engine supports so the big 'all' groups stay collision-free.
        "regenerate", "stealth", "drain_crystal", "boost", "heal",
        "cautious", "antimagic", "charge", "trample", "disarm", "reach",
        "shield", "rally", "counter", "breaker",
    ],
}

# Consumes draw from the one-shot effect pool instead.
CONSUME_KIT = [
    "damage_all", "heal_all", "silence", "disease_all", "disease", "crystal",
    "entangle", "destroy", "unsummon", "swap", "draft", "heal", "damage",
    "breaker", "counter", "rally", "chance",
]

# Rarity floor: rarity/epic units and equipment carry >= 2 non-attack
# effects. Complexity, not power - stats stay inside the same bands as
# normal/rare cards.
RARITY_FLOOR = {"rarity": 2, "epic": 2}

# Player-pool chassis bands (see CARD_DESIGN.md). The three flags=0
# tutorial/boss cards are enemy-pool, so no exceptions are needed.
MONSTER_HP_BANDS = {
    1: (4, 4), 2: (3, 4), 3: (5, 5), 4: (6, 6), 5: (7, 7), 6: (8, 10),
}
MONSTER_ATK_MAX = {1: 1, 2: 3, 3: 2, 4: 3, 5: 2, 6: 5}
ARMOR_DUR_MAX = 6
EQUIP_ATK_MAX = 3

# The engine-read keyword whitelist: every name battle_engine.gd /
# battle_model.gd actually reads for units and items (combat + round code).
# Names like cleave, flying, heal, chance, draft or silence only resolve on
# the consume path (or not at all - cleave is a comment-only mention in
# src/manager/offline_battle.lua), so player cards never print them: text
# must be real. Consumes keep their own kit; the enemy pool keeps the
# original data, phantoms included.
REAL_PASSIVES = {
    "aggro", "antimagic", "boost", "breaker", "cautious", "charge",
    "counter", "demoralize", "disarm", "disease", "drain_crystal",
    "immunity", "mshield", "rally", "reach", "reflect", "regenerate",
    "shield", "stealth", "thorns", "thrash", "trample",
}

# Presence-only keywords are loaded from effect_costs.json (presence_only).
# Their stored pNv number is legacy label data: it is hidden in player card
# descriptions and costs once in the table, never value times CV.
BINARY_PASSIVES: set[str] = set()

# Machine-readable effect price table (see godot/docs/EFFECT_COST_DESIGN.md).
EFFECT_COSTS: dict = {}

# Keyword pools per (faction, card type) plus (faction, "*"), derived from
# the official CSV before any pass runs. A player card may only carry
# keywords its faction already uses on that card type somewhere in the data.
DATA_KITS: dict[tuple, set[str]] = {}


def read_csv(name: str) -> list[dict]:
    with open(CSV_DIR / name, newline="", encoding="utf-8-sig") as handle:
        return list(csv.DictReader(handle))


def to_int(value: str | None, default: int = 0) -> int:
    try:
        return int(str(value).strip())
    except (TypeError, ValueError):
        return default


def kind_bits(kind_str: str) -> tuple[int, list[str]]:
    flags = 0
    names: list[str] = []
    for token in kind_str.split():
        token = token.strip().lower()
        if token in KIND_FLAGS:
            flags |= 1 << KIND_FLAGS[token]
            names.append(token)
    return flags, names


def tint_for(names: list[str]) -> str:
    for name in names:
        if name != "all" and name in KIND_TINTS:
            return KIND_TINTS[name]
    return KIND_TINTS["all"]


def power_summary(power_list: list[dict], omit_binary: bool = False) -> str:
    parts = []
    for power in power_list:
        name = str(power["name"])
        label = name.replace("_", " ").title()
        value = int(power["value"])
        if omit_binary and name in BINARY_PASSIVES:
            parts.append(label)
        else:
            parts.append(f"{label} {value}" if value else label)
    return " · ".join(parts)


# ---------------------------------------------------------------------------
# Balance-pass helpers
# ---------------------------------------------------------------------------

POWER_META: dict[str, dict] = {}


def is_attack(power: dict) -> bool:
    return power["name"] in ATTACK_POWERS


def non_attack_pairs(card: dict) -> list[tuple[str, int]]:
    return [
        (p["name"], int(p["value"]))
        for p in card["power_list"]
        if not is_attack(p)
    ]


def effect_map(card: dict) -> dict[str, int]:
    out: dict[str, int] = {}
    for name, value in non_attack_pairs(card):
        # A present passive counts for at least 1: value-0 entries such as
        # destroy/unsummon are binary flags in the engine, not no-ops, and
        # must not read as "subset of every other effect".
        out[name] = max(out.get(name, 0), max(int(value), 1))
    return out


def attack_map(card: dict) -> dict[str, int]:
    out: dict[str, int] = {}
    for p in card["power_list"]:
        if is_attack(p):
            out[p["name"]] = max(out.get(p["name"], 0), int(p["value"]))
    return out


def stats(card: dict) -> tuple[int, int]:
    return int(card["hp"]), sum(attack_map(card).values())


def cost_effect_map(card: dict) -> dict[str, int]:
    """Effect values used for cost math: binary keywords count once."""
    return {
        name: (1 if name in BINARY_PASSIVES else value)
        for name, value in effect_map(card).items()
    }


def legacy_effective_cost(card: dict) -> float:
    """Effective crystal cost used to audit the existing player pool."""
    return shared_effective_cost(card, EFFECT_COSTS)


def faction_key(card: dict) -> tuple[str, ...]:
    return tuple(sorted(card["kind_list"]))


def build_kits(cards: list[dict]) -> None:
    """Derive keyword pools from the unmodified CSV state of every card."""
    DATA_KITS.clear()
    for card in cards:
        if card["type"] == "consume":
            continue
        fkey = faction_key(card)
        same_type = DATA_KITS.setdefault((fkey, card["type"]), set())
        wide = DATA_KITS.setdefault((fkey, "*"), set())
        for name, _value in non_attack_pairs(card):
            same_type.add(name)
            wide.add(name)


def kit_for(card: dict) -> list[str]:
    """Ordered keyword candidates for a card (flavor preference first).

    Intersects the card's data-derived faction pool with REAL_PASSIVES so a
    player card can only ever print a keyword the engine reads. Monsters
    stay on their own faction's monster keywords; equips and armors may use
    anything their faction uses on a non-consume card, since items grant
    keywords to the holder through the same engine path.
    """
    if card["type"] == "consume":
        return list(CONSUME_KIT)
    fkey = faction_key(card)
    faction = card["kind_list"][0] if card["kind_list"] else "all"
    if card["type"] == "monster":
        allowed = set(DATA_KITS.get((fkey, "monster"), set())) & REAL_PASSIVES
    else:
        allowed = set(DATA_KITS.get((fkey, "*"), set())) & REAL_PASSIVES
    preference = FACTION_KIT.get(faction, FACTION_KIT["all"])
    order: list[str] = []
    for name in preference:
        if name in allowed and name not in order:
            order.append(name)
    for name in sorted(allowed):
        if name not in order:
            order.append(name)
    return order


def set_effects(card: dict, pairs: list[tuple[str, int]]) -> None:
    """Replace the non-attack half of a card's power list (attacks kept)."""
    attacks = [p for p in card["power_list"] if is_attack(p)]
    rebuilt: list[dict] = []
    for name, value in pairs:
        meta = POWER_META[name]
        rebuilt.append(
            {
                "name": name,
                "value": int(value),
                "target_type": meta["target_type"],
                "type": meta["type"],
            }
        )
    card["power_list"] = attacks + rebuilt


def dominates(a: dict, b: dict) -> bool:
    """True when a is strictly better than b at the same or lower cost.

    Only meaningful inside a faction: factions have different chassis
    identities (color rules), so cross-faction pairs are reported but not
    enforced. Cost counts toward strictness: an identical cheaper card is
    still a strictly better deal.
    """
    if int(a["cost"]) > int(b["cost"]):
        return False
    sa, sb = stats(a), stats(b)
    if sa[0] < sb[0] or sa[1] < sb[1]:
        return False
    ea, eb = effect_map(a), effect_map(b)
    for name, value in eb.items():
        if ea.get(name, 0) < value:
            return False
    strict = (
        sa != sb
        or set(ea) != set(eb)
        or any(ea[name] > value for name, value in eb.items())
        or int(a["cost"]) < int(b["cost"])
    )
    return strict


def clone_key(card: dict) -> tuple:
    return (
        card["type"],
        faction_key(card),
        int(card["cost"]),
        stats(card),
        tuple(sorted(attack_map(card).items())),
        tuple(sorted(effect_map(card).items())),
    )


def scan_dominance(pool: list[dict]) -> list[tuple[dict, dict]]:
    """Enforced dominance pairs: same faction, or either side neutral.

    Neutral ('all') cards are legal in every deck, so being strictly worse
    than a color card makes them dead picks - those pairs are enforced.
    Color-vs-color pairs are exempt (faction identities differ).
    """
    groups: dict[str, list[dict]] = {}
    for card in pool:
        groups.setdefault(card["type"], []).append(card)
    viols: list[tuple[dict, dict]] = []
    for group in groups.values():
        sigs = {card["id"]: _card_sig(card) for card in group}
        for i, a in enumerate(group):
            for b in group[i + 1:]:
                if not _pair_enforced(a, b):
                    continue
                if _sig_dominates(sigs[a["id"]], sigs[b["id"]]):
                    viols.append((a, b))
                elif _sig_dominates(sigs[b["id"]], sigs[a["id"]]):
                    viols.append((b, a))
    return viols


def scan_cross_faction(pool: list[dict]) -> list[tuple[dict, dict]]:
    """Color-vs-color pairs (both sides non-neutral) - informational only.

    These compare two different faction identities, not two picks inside one
    deck, so they are reported but exempt by the color rules.
    """
    groups: dict[str, list[dict]] = {}
    for card in pool:
        groups.setdefault(card["type"], []).append(card)
    viols: list[tuple[dict, dict]] = []
    for group in groups.values():
        for i, a in enumerate(group):
            for b in group[i + 1:]:
                fa, fb = faction_key(a), faction_key(b)
                if fa == fb or "all" in fa or "all" in fb:
                    continue
                if dominates(a, b):
                    viols.append((a, b))
                elif dominates(b, a):
                    viols.append((b, a))
    return viols


def scan_clones(pool: list[dict]) -> list[tuple[dict, dict]]:
    seen: dict[tuple, dict] = {}
    viols: list[tuple[dict, dict]] = []
    for card in pool:
        key = clone_key(card)
        if key in seen:
            viols.append((seen[key], card))
        else:
            seen[key] = card
    return viols


def normalize_kits(pool: list[dict]) -> int:
    """Re-pick any keyword outside the card's real, data-derived kit.

    Phantom keywords (engine never reads them on units/items) are replaced
    with a real keyword at value 1 - the old text did nothing, so anything
    is a strict improvement, and the value cap keeps it honest.
    """
    replaced = 0
    for card in pool:
        if card["type"] == "consume":
            continue
        kit = kit_for(card)
        pairs = non_attack_pairs(card)
        used: set[str] = set()
        fresh_pairs: list[tuple[str, int]] = []
        changed = False
        for name, value in pairs:
            if name in used:
                changed = True  # duplicate keyword on one card: drop it
                continue
            if name not in kit:
                fresh = next((n for n in kit if n not in used), None)
                if fresh is None:
                    fresh_pairs.append((name, value))  # kit exhausted: keep
                    used.add(name)
                    continue
                fresh_pairs.append((fresh, 1))
                used.add(fresh)
                replaced += 1
                changed = True
                continue
            fresh_pairs.append((name, value))
            used.add(name)
        if changed:
            set_effects(card, fresh_pairs)
    return replaced


def restore_phantoms(pool: list[dict]) -> int:
    """Un-noop value-0 passives (they print but do nothing in the engine)."""
    fixed = 0
    for card in pool:
        if card["type"] == "consume":
            continue  # binary effects (destroy/unsummon) - value is cosmetic
        for power in card["power_list"]:
            if not is_attack(power) and int(power["value"]) == 0:
                power["value"] = 1
                fixed += 1
    return fixed


def add_rarity_complexity(pool: list[dict]) -> int:
    """rarity/epic units and equipment gain a second effect from the kit."""
    added = 0
    for card in pool:
        if card["type"] == "consume":
            continue
        floor = RARITY_FLOOR.get(card["quality"], 0)
        pairs = non_attack_pairs(card)
        if len(pairs) >= floor:
            continue
        used = {name for name, _ in pairs}
        changed = False
        while len(pairs) < floor:
            fresh = next((n for n in kit_for(card) if n not in used), None)
            if fresh is None:
                break
            pairs.append((fresh, 1))
            used.add(fresh)
            added += 1
            changed = True
        if changed:
            set_effects(card, pairs)
    return added


def _candidates(card: dict, other: dict | None, kind: str) -> list[list[tuple[str, int]]]:
    """Ordered effect-set replacements for the repair pass."""
    pairs = non_attack_pairs(card)
    used = {name for name, _ in pairs}
    kit = kit_for(card)
    out: list[list[tuple[str, int]]] = []
    floor = 0
    if card["type"] != "consume":
        floor = RARITY_FLOOR.get(card["quality"], 0)

    if kind == "dominance" and other is not None:
        # Break the superset first: swap a shared name for a fresh one.
        other_map = effect_map(other)
        for index, (name, _) in enumerate(pairs):
            if name in other_map:
                for fresh in kit:
                    if fresh in used:
                        continue
                    replaced = list(pairs)
                    replaced[index] = (fresh, pairs[index][1])
                    out.append(replaced)
    if len(pairs) < floor:
        for fresh in kit:
            if fresh in used:
                continue
            out.append(pairs + [(fresh, 1)])
    for index in range(len(pairs)):
        for fresh in kit:
            if fresh in used:
                continue
            replaced = list(pairs)
            replaced[index] = (fresh, pairs[index][1])
            out.append(replaced)
    if not pairs:
        for fresh in kit:
            out.append([(fresh, 1)])
    # Value axis: same names at different magnitudes break subset relations
    # when name swaps are exhausted (bump when dominated, drop when the
    # dominator). Guarded by the effect-value cap.
    cap = max(4, int(card["cost"]) + 2)
    for index, (name, value) in enumerate(pairs):
        for new_value in (value + 1, value - 1):
            if new_value < 1:
                continue
            replaced = list(pairs)
            replaced[index] = (name, new_value)
            if sum(v for _, v in replaced) > cap:
                continue
            if replaced == pairs:
                continue
            out.append(replaced)
    return out


def _pair_enforced(a: dict, b: dict) -> bool:
    """Pairs that must never strictly dominate: same faction, or neutral."""
    fa = faction_key(a)
    fb = faction_key(b)
    return fa == fb or "all" in fa or "all" in fb


def _card_sig(card: dict) -> tuple:
    return (
        int(card["cost"]),
        stats(card),
        effect_map(card),
        tuple(sorted(attack_map(card).items())),
    )


def _sig_dominates(sig_a: tuple, sig_b: tuple) -> bool:
    cost_a, stats_a, eff_a, _ = sig_a
    cost_b, stats_b, eff_b, _ = sig_b
    if cost_a > cost_b:
        return False
    if stats_a[0] < stats_b[0] or stats_a[1] < stats_b[1]:
        return False
    for name, value in eff_b.items():
        if eff_a.get(name, 0) < value:
            return False
    strict = (
        stats_a != stats_b
        or set(eff_a) != set(eff_b)
        or any(eff_a[name] > value for name, value in eff_b.items())
        or cost_a < cost_b
    )
    return strict


def repair(pool: list[dict], starters: set[str]) -> tuple[int, list[str]]:
    """Resolve enforced dominance/clones by re-picking effects.

    Modifies only non-attack effects, never starter-deck cards. Each accepted
    fix strictly lowers the violation count that involves the modified card
    (and no other pair changes), so the loop terminates. Unsolvable pairs are
    skipped and reported for the override file. Color-vs-color pairs are not
    scanned here (see scan_cross_faction).
    """
    by_type: dict[str, list[dict]] = {}
    for card in pool:
        by_type.setdefault(card["type"], []).append(card)
    fixes = 0
    unsolvable: list[str] = []
    skipped: set[tuple] = set()

    def vkey(item: tuple[str, dict, dict]) -> tuple:
        kind, a, b = item
        return kind, str(a["id"]), str(b["id"])

    def all_violations() -> list[tuple[str, dict, dict]]:
        out: list[tuple[str, dict, dict]] = []
        for group in by_type.values():
            sigs = {card["id"]: _card_sig(card) for card in group}
            for i, a in enumerate(group):
                for b in group[i + 1:]:
                    if not _pair_enforced(a, b):
                        continue
                    if _sig_dominates(sigs[a["id"]], sigs[b["id"]]):
                        out.append(("dominance", a, b))
                    elif _sig_dominates(sigs[b["id"]], sigs[a["id"]]):
                        out.append(("dominance", b, a))
        out.extend(("clone", a, b) for a, b in scan_clones(pool))
        return out

    for _ in range(20000):
        viols = [v for v in all_violations() if vkey(v) not in skipped]
        if not viols:
            return fixes, unsolvable
        kind, a, b = viols[0]
        # Prefer repairing the dominated/clone-lesser card, then try the
        # other side; protected starters are skipped on both ends.
        progress = False
        for target, other in ((b, a), (a, b)):
            if str(target["id"]) in starters:
                continue
            group = by_type[target["type"]]
            other_sigs = {
                c["id"]: _card_sig(c)
                for c in group
                if c["id"] != target["id"]
            }
            other_clone_keys = {
                c["id"]: clone_key(c) for c in pool if c["id"] != target["id"]
            }

            def count_involving() -> int:
                target_sig = _card_sig(target)
                count = 0
                for other_card in group:
                    if other_card["id"] == target["id"]:
                        continue
                    if not _pair_enforced(target, other_card):
                        continue
                    o_sig = other_sigs[other_card["id"]]
                    if _sig_dominates(target_sig, o_sig) or _sig_dominates(
                        o_sig, target_sig
                    ):
                        count += 1
                target_key = clone_key(target)
                count += sum(
                    1 for key in other_clone_keys.values() if key == target_key
                )
                return count

            before = count_involving()
            for candidate in _candidates(target, other, kind):
                saved = list(target["power_list"])
                set_effects(target, candidate)
                if count_involving() < before:
                    fixes += 1
                    progress = True
                    break
                target["power_list"] = saved
            if progress:
                break
        if not progress and kind == "clone":
            # Equal-chassis twins cannot be split by a single-card move: any
            # one-sided change either superset-dominates the twin or inherits
            # its name's collisions. Move both cards at once instead.
            if _try_clone_pair_move(a, b, by_type, pool):
                fixes += 1
                progress = True
        if not progress:
            skipped.add(vkey(viols[0]))
            unsolvable.append(
                f"{kind}: {a['id']} {a['name']} vs {b['id']} {b['name']} "
                "(no kit pick resolves it)"
            )
    unsolvable.append("repair did not converge in 20000 passes")
    return fixes, unsolvable


def _try_clone_pair_move(
    a: dict, b: dict, by_type: dict[str, list[dict]], pool: list[dict]
) -> bool:
    """Break a clone by rewriting both twins to disjoint effect sets."""
    if a["type"] != b["type"]:
        return False
    group = by_type[a["type"]]
    by_id = {card["id"]: card for card in pool}
    other_group = [c for c in group if c["id"] not in (a["id"], b["id"])]
    other_pool = [c for c in pool if c["id"] not in (a["id"], b["id"])]
    group_sigs = {c["id"]: _card_sig(c) for c in other_group}
    pool_clone_keys = {c["id"]: clone_key(c) for c in other_pool}

    def total() -> int:
        sig_a, sig_b = _card_sig(a), _card_sig(b)
        key_a, key_b = clone_key(a), clone_key(b)
        count = 0
        for other in other_group:
            o_sig = group_sigs[other["id"]]
            if _pair_enforced(a, other) and (
                _sig_dominates(sig_a, o_sig) or _sig_dominates(o_sig, sig_a)
            ):
                count += 1
            if _pair_enforced(b, other) and (
                _sig_dominates(sig_b, o_sig) or _sig_dominates(o_sig, sig_b)
            ):
                count += 1
        if _pair_enforced(a, b) and (
            _sig_dominates(sig_a, sig_b) or _sig_dominates(sig_b, sig_a)
        ):
            count += 1
        if key_a == key_b:
            count += 1
        count += sum(1 for key in pool_clone_keys.values() if key == key_a)
        count += sum(1 for key in pool_clone_keys.values() if key == key_b)
        return count

    before = total()
    pairs_a = non_attack_pairs(a)
    pairs_b = non_attack_pairs(b)
    used_a = {name for name, _ in pairs_a}
    used_b = {name for name, _ in pairs_b}
    cands_a = _candidates(a, b, "clone")
    cands_b = _candidates(b, a, "clone")
    for fresh in kit_for(a):
        if fresh not in used_a:
            cands_a.append(pairs_a + [(fresh, 1)])
    for fresh in kit_for(b):
        if fresh not in used_b:
            cands_b.append(pairs_b + [(fresh, 1)])

    # Full re-picks that DROP the shared keyword: the shared name ties both
    # twins to every low-cost user of it, so each side may need a
    # two-keyword set the other side's cards never contain.
    for kit, cands, card in (
        (kit_for(a), cands_a, a),
        (kit_for(b), cands_b, b),
    ):
        floor = 0
        if card["type"] != "consume":
            floor = RARITY_FLOOR.get(card["quality"], 0)
        if floor <= 2:
            for x in kit:
                for y in kit:
                    if x != y:
                        cands.append([(x, 1), (y, 1)])

    saved_a = list(a["power_list"])
    saved_b = list(b["power_list"])
    for cand_a in cands_a:
        set_effects(a, cand_a)
        for cand_b in cands_b:
            set_effects(b, cand_b)
            if total() < before:
                return True
        a["power_list"] = saved_a
    a["power_list"] = saved_a
    b["power_list"] = saved_b
    return False


def _power_entries(pairs_raw: list) -> list[dict]:
    rebuilt = []
    for name, value in pairs_raw:
        meta = POWER_META[str(name)]
        rebuilt.append(
            {
                "name": str(name),
                "value": int(value),
                "target_type": meta["target_type"],
                "type": meta["type"],
            }
        )
    return rebuilt


def apply_neutral_baseline(pool_by_id: dict[str, dict]) -> set[str]:
    """Pin neutral equipment/armor/consume to the committed baseline powers.

    Neutral cards are compared against every faction during repair, so an
    unrelated faction edit can otherwise re-roll them. Pinning the baseline
    after normalization and before repair lets repair adjust the faction card
    instead while neutral output stays stable.
    """
    if not BASELINE_PATH.exists():
        return set()
    baseline = json.loads(BASELINE_PATH.read_text(encoding="utf-8"))
    pinned: set[str] = set()
    for card_id, pairs_raw in baseline.items():
        card = pool_by_id.get(card_id)
        if card is None:
            continue
        card["power_list"] = _power_entries(pairs_raw)
        pinned.add(card_id)
    return pinned


def apply_overrides(pool_by_id: dict[str, dict], phase: str) -> int:
    """Apply godot/tools/card_overrides.json.

    phase "pool"  -> {"pool": "enemy"} moves (run before the balance pass)
    phase "cards" -> content fixes: powers/hp/cost/attack/quality (run before
    repair; overridden cards are protected so repair adapts the rest around them)
    phase "post"  -> entries with "post": true, applied after repair. Use this
    for cost/staleness fixes that would otherwise disturb repair's equilibrium
    and rewrite unrelated cards; validation still runs on the result.
    """
    if not OVERRIDES_PATH.exists():
        return 0
    overrides = json.loads(OVERRIDES_PATH.read_text(encoding="utf-8"))
    applied = 0
    for card_id, ops in overrides.items():
        card = pool_by_id.get(card_id)
        if card is None:
            continue  # enemy-only or unknown id - pool moves handle it
        if phase == "pool" and "pool" in ops:
            card["pool"] = str(ops["pool"])
            applied += 1
        elif (phase == "cards" and not ops.get("post")) or (
            phase == "post" and ops.get("post")
        ):
            changed = False
            if "powers" in ops:
                pairs = [(str(n), int(v)) for n, v in ops["powers"]]
                attacks = [p for p in card["power_list"] if is_attack(p)]
                for name, _value in pairs:
                    if name not in POWER_META:
                        raise SystemExit(f"override {card_id}: unknown power {name}")
                rebuilt = _power_entries(pairs)
                # Full rewrite: attack powers come from the override too when
                # listed; otherwise keep the card's original attacks.
                override_names = {n for n, _ in pairs}
                for power in attacks:
                    if power["name"] not in override_names:
                        rebuilt.insert(0, power)
                card["power_list"] = rebuilt
                changed = True
            if "hp" in ops:
                card["hp"] = int(ops["hp"])
                changed = True
            if "cost" in ops:
                card["cost"] = int(ops["cost"])
                changed = True
            if "attack" in ops:
                for power in card["power_list"]:
                    if is_attack(power) and power["name"] in ops["attack"]:
                        power["value"] = int(ops["attack"][power["name"]])
                        changed = True
            if "quality" in ops:
                card["quality"] = str(ops["quality"])
                changed = True
            if changed:
                applied += 1
    return applied


def validate(pool: list[dict], starters: set[str]) -> list[str]:
    errors: list[str] = []

    for a, b in scan_dominance(pool):
        errors.append(
            f"[dominance] {a['id']} {a['name']} (c{a['cost']} {stats(a)} "
            f"{effect_map(a)}) strictly dominates {b['id']} {b['name']} "
            f"(c{b['cost']} {stats(b)} {effect_map(b)})"
        )
    for a, b in scan_clones(pool):
        errors.append(
            f"[clone] {a['id']} {a['name']} and {b['id']} {b['name']} are "
            f"identical ({clone_key(a)})"
        )

    for card in pool:
        card_id = str(card["id"])
        if card["type"] == "consume":
            continue
        if card["type"] in ("equip", "armor") and not card["power_list"]:
            errors.append(f"[empty] {card_id} {card['name']} has no powers")
        floor = RARITY_FLOOR.get(card["quality"], 0)
        count = len(non_attack_pairs(card))
        if count < floor:
            errors.append(
                f"[rarity] {card_id} {card['name']} is {card['quality']} "
                f"with {count} effect(s), needs >= {floor}"
            )
        if card["type"] == "monster":
            band = MONSTER_HP_BANDS.get(int(card["cost"]))
            if band is not None:
                hp = int(card["hp"])
                if not band[0] <= hp <= band[1]:
                    errors.append(
                        f"[band] {card_id} {card['name']} hp {hp} outside "
                        f"{band} for cost {card['cost']}"
                    )
            atk_max = MONSTER_ATK_MAX.get(int(card["cost"]))
            atk = stats(card)[1]
            if atk_max is not None and not 1 <= atk <= atk_max:
                errors.append(
                    f"[band] {card_id} {card['name']} atk {atk} outside "
                    f"1..{atk_max} for cost {card['cost']}"
                )
        elif card["type"] == "armor":
            dur = int(card["hp"])
            if not 1 <= dur <= ARMOR_DUR_MAX:
                errors.append(
                    f"[band] {card_id} {card['name']} durability {dur} "
                    f"outside 1..{ARMOR_DUR_MAX}"
                )
        elif card["type"] == "equip":
            atk = stats(card)[1]
            if not 0 <= atk <= EQUIP_ATK_MAX:
                errors.append(
                    f"[band] {card_id} {card['name']} atk {atk} outside "
                    f"0..{EQUIP_ATK_MAX}"
                )
        eff_cap = max(4, int(card["cost"]) + 2)
        eff_total = sum(cost_effect_map(card).values())
        if eff_total > eff_cap:
            errors.append(
                f"[cap] {card_id} {card['name']} effect value {eff_total} "
                f"exceeds {eff_cap} for cost {card['cost']}"
            )
        effective = legacy_effective_cost(card)
        over = effective - int(card["cost"])
        tolerance = float(EFFECT_COSTS["legacy"]["over_tolerance"])
        if over > tolerance + 1e-9:
            errors.append(
                f"[cost] {card_id} {card['name']} effective cost "
                f"{effective:.1f} exceeds printed {card['cost']} by "
                f"{over:.1f} (max {tolerance:.1f})"
            )
        if card["type"] != "consume":
            kit = set(kit_for(card))
            for name in effect_map(card):
                if name not in kit:
                    errors.append(
                        f"[kit] {card_id} {card['name']} keyword {name} is "
                        f"outside its faction kit"
                    )

    # The committed starter deck must live entirely in the player pool.
    setup = json.loads(SETUP_PATH.read_text(encoding="utf-8"))
    pool_ids = {str(c["id"]) for c in pool}
    for side in ("player_deck",):
        for group in ("monsters", "items"):
            for card_id in setup[side][group]:
                if str(card_id) not in pool_ids:
                    errors.append(
                        f"[deck] starter card {card_id} missing from player pool"
                    )

    return errors


def main() -> int:
    global POWER_META, EFFECT_COSTS, BINARY_PASSIVES
    try:
        EFFECT_COSTS = load_table()
    except EffectCostError as exc:
        print(f"effect cost table FAILED: {exc}", file=sys.stderr)
        return 1
    missing_costs = sorted(REAL_PASSIVES - set(EFFECT_COSTS["effects"]))
    if missing_costs:
        print(
            f"effect cost table FAILED: missing keywords: {', '.join(missing_costs)}",
            file=sys.stderr,
        )
        return 1
    BINARY_PASSIVES = presence_only(EFFECT_COSTS)
    for row in read_csv("all_power_config.csv"):
        name = (row.get("name") or "").strip()
        if not name:
            continue
        POWER_META[name] = {
            "type": (row.get("type") or "passive").strip(),
            "target_type": (row.get("target_type") or "").strip(),
        }

    setup = json.loads(SETUP_PATH.read_text(encoding="utf-8"))
    starters: set[str] = set()
    for group in ("monsters", "items"):
        for card_id in setup["player_deck"][group]:
            starters.add(str(card_id))

    cards: list[dict] = []
    skipped_unknown_power = 0
    boss_moved: list[str] = []
    for row in read_csv("all_card_config.csv"):
        card_id = (row.get("ID") or "").strip()
        if not card_id.isdigit():
            continue  # type/unit header rows
        card_type = (row.get("type") or "").strip().lower()
        if card_type not in CARD_TYPES:
            continue
        flags, kind_names = kind_bits(row.get("kind") or "")
        power_list: list[dict] = []
        for suffix in ("1", "2", "3"):
            raw_name = (row.get(f"p{suffix}n") or "").strip()
            if not raw_name:
                continue
            power_name = raw_name.lower()
            meta = POWER_META.get(raw_name)
            if meta is None:
                skipped_unknown_power += 1
                continue  # data_template.lua skips these too
            power_list.append(
                {
                    "name": power_name,
                    "value": to_int(row.get(f"p{suffix}v")),
                    "target_type": meta["target_type"],
                    "type": meta["type"],
                }
            )
        level = to_int(row.get("level"), 1)
        flags_value = (row.get("flags") or "1").strip()
        # Player pool = level-1 collectible cards. flags=0 marks the three
        # tutorial/boss cards (archive/legacy_lua/docs/BALANCE_AUDIT.md) - they break the rules
        # on the enemy side instead.
        is_player = level == 1 and flags_value != "0"
        if level == 1 and flags_value == "0":
            boss_moved.append(f"{card_id} {(row.get('name') or card_id).strip()}")
        card = {
            "id": card_id,
            "name": (row.get("name") or card_id).strip(),
            "type": card_type,
            "quality": (row.get("quality") or "normal").strip(),
            "kind": flags,
            "kind_list": kind_names,
            "level": level,
            "cost": to_int(row.get("cost")),
            "hp": to_int(row.get("hp")),
            "score": to_int(row.get("score")),
            "art_key": (row.get("res_path") or "").strip(),
            "tint": tint_for(kind_names),
            "power_list": power_list,
            "description": power_summary(power_list),
            "pool": "player" if is_player else "enemy",
        }
        cards.append(card)

    # Scripted-power tokens (mirrors archive/legacy_lua/content/campaign_data.json TOKENS).
    # They never appear in decks; the engine summons them by id.
    tokens = [
        ("tok_sapling", "Sapling", "nature", 1, 1, 1),
        ("tok_whelp", "Beast Whelp", "nature", 1, 1, 2),
        ("tok_wraith", "Wraithguard", "balance", 3, 2, 2),
    ]
    for token_id, token_name, token_kind, cost, attack, hp in tokens:
        flags, kind_names = kind_bits(token_kind)
        cards.append(
            {
                "id": token_id,
                "name": token_name,
                "type": "monster",
                "quality": "normal",
                "kind": flags,
                "kind_list": kind_names,
                "level": 1,
                "cost": cost,
                "hp": hp,
                "score": 0,
                "art_key": token_id,
                "tint": tint_for(kind_names),
                "power_list": [
                    {
                        "name": "melee",
                        "value": attack,
                        "target_type": "enemy",
                        "type": "active",
                    }
                ],
                "description": f"Melee {attack}",
                "token": True,
                "pool": "enemy",
            }
        )

    by_id = {c["id"]: c for c in cards}
    build_kits(cards)  # keyword pools from the unmodified CSV state
    pool_moves = apply_overrides(by_id, "pool")

    player_pool = [c for c in cards if c.get("pool") == "player"]
    enemy_pool = [c for c in cards if c.get("pool") != "player"]

    phantoms = restore_phantoms(player_pool)
    normalized = normalize_kits(player_pool)
    additions = add_rarity_complexity(player_pool)
    neutral_pinned = apply_neutral_baseline(by_id)
    content_overrides = apply_overrides(by_id, "cards")
    if OVERRIDES_PATH.exists():
        override_data = json.loads(OVERRIDES_PATH.read_text(encoding="utf-8"))
        override_pinned = {
            cid
            for cid, ops in override_data.items()
            if cid in by_id and not ops.get("post")
        }
    else:
        override_pinned = set()
    fixes, unsolvable = repair(player_pool, starters | neutral_pinned | override_pinned)
    post_overrides = apply_overrides(by_id, "post")
    content_overrides += post_overrides

    # Descriptions follow the (possibly rewritten) power lists. Player card
    # text never prints a number for presence-only keywords.
    for card in cards:
        card["description"] = power_summary(
            card["power_list"], omit_binary=(card["pool"] == "player")
        )

    errors = validate(player_pool, starters)
    cross = scan_cross_faction(player_pool)

    if errors:
        print("card balance validation FAILED:", file=sys.stderr)
        for line in errors:
            print(f"  {line}", file=sys.stderr)
        return 1
    if unsolvable:
        print(f"note: {len(unsolvable)} repair pair(s) resolved by overrides")

    player_doc = {
        "schema_version": 3,
        "source": "archive/legacy_lua/csv_data/all_card_config.csv + archive/legacy_lua/csv_data/all_power_config.csv",
        "pool": "player",
        "cards": player_pool,
    }
    enemy_doc = {
        "schema_version": 3,
        "source": "archive/legacy_lua/csv_data/all_card_config.csv + archive/legacy_lua/csv_data/all_power_config.csv",
        "pool": "enemy",
        "cards": enemy_pool,
    }
    PLAYER_PATH.parent.mkdir(parents=True, exist_ok=True)
    PLAYER_PATH.write_text(
        json.dumps(player_doc, indent=1, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    ENEMY_PATH.write_text(
        json.dumps(enemy_doc, indent=1, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    print(
        f"wrote {PLAYER_PATH.relative_to(ROOT)}: {len(player_pool)} cards, "
        f"{ENEMY_PATH.relative_to(ROOT)}: {len(enemy_pool)} cards "
        f"({skipped_unknown_power} unknown power slots skipped)"
    )
    print(
        f"balance pass: {phantoms} phantom passives restored, "
        f"{normalized} out-of-kit keywords re-picked, "
        f"{additions} rarity effects added, "
        f"{fixes} dominance/clone repairs, "
        f"{pool_moves} pool moves, {content_overrides} content overrides"
    )
    if boss_moved:
        print(f"flags=0 boss cards moved to enemy pool: {', '.join(boss_moved)}")
    print(
        f"cross-faction dominance pairs (informational, exempt by color "
        f"rules): {len(cross)}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
