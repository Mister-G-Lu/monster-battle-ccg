#!/usr/bin/env python3
"""Shared crystal-value (CV) helpers for godot/data/effect_costs.json.

Single source of truth for effect pricing, chassis CV, presence-only
keywords, legacy effective cost and dynamic upgrade pricing. The exporter,
the audit script and any future upgrade UI/tool import this module.

See godot/docs/EFFECT_COST_DESIGN.md for the design decisions.
"""

from __future__ import annotations

import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[3]
TABLE_PATH = ROOT / "godot" / "data" / "effect_costs.json"
ATTACK_POWERS = {"melee", "ranged", "magic"}
CHASSIS_KEYS = (
    "monster_hp",
    "monster_attack",
    "armor_durability",
    "equip_base",
    "equip_attack",
)
LEGACY_KEYS = ("monster_discount", "over_tolerance")


class EffectCostError(ValueError):
    """Raised when the effect cost table is malformed."""


def load_table(path: pathlib.Path = TABLE_PATH) -> dict:
    try:
        table = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise EffectCostError(f"cannot read {path}: {exc}") from exc
    validate_table(table)
    return table


def _is_number(value: object) -> bool:
    return isinstance(value, (int, float)) and not isinstance(value, bool)


def validate_table(table: object) -> None:
    if not isinstance(table, dict):
        raise EffectCostError("table root must be an object")
    if table.get("schema_version") != 1:
        raise EffectCostError("schema_version must be 1")
    if table.get("unit") != "crystal":
        raise EffectCostError("unit must be 'crystal'")
    if table.get("rounding") != "ceil":
        raise EffectCostError("rounding must be 'ceil'")

    chassis = table.get("chassis")
    if not isinstance(chassis, dict):
        raise EffectCostError("chassis must be an object")
    for key in CHASSIS_KEYS:
        if not _is_number(chassis.get(key)) or float(chassis[key]) <= 0:
            raise EffectCostError(f"chassis.{key} must be a positive number")

    legacy = table.get("legacy")
    if not isinstance(legacy, dict):
        raise EffectCostError("legacy must be an object")
    for key in LEGACY_KEYS:
        if not _is_number(legacy.get(key)) or float(legacy[key]) < 0:
            raise EffectCostError(f"legacy.{key} must be a non-negative number")

    effects = table.get("effects")
    if not isinstance(effects, dict) or not effects:
        raise EffectCostError("effects must be a non-empty object")
    for name, row in effects.items():
        if not isinstance(row, dict):
            raise EffectCostError(f"effects.{name} must be an object")
        if not _is_number(row.get("cv")) or float(row["cv"]) < 0:
            raise EffectCostError(f"effects.{name}.cv must be a non-negative number")
        if not isinstance(row.get("scales"), bool):
            raise EffectCostError(f"effects.{name}.scales must be true or false")

    presence = table.get("presence_only")
    if not isinstance(presence, list) or not presence:
        raise EffectCostError("presence_only must be a non-empty list")
    if len(set(presence)) != len(presence):
        raise EffectCostError("presence_only must not contain duplicates")
    for name in presence:
        if not isinstance(name, str) or name not in effects:
            raise EffectCostError(f"presence_only keyword missing from effects: {name}")
        if effects[name]["scales"] is not False:
            raise EffectCostError(
                f"presence_only keyword must have scales=false: {name}"
            )


def presence_only(table: dict) -> set[str]:
    return set(table["presence_only"])


def attack_value(card: dict) -> int:
    return sum(
        int(power["value"])
        for power in card.get("power_list", [])
        if power.get("name") in ATTACK_POWERS
    )


def effect_cv(card: dict, table: dict) -> float:
    """Crystal value of the card's non-attack effects."""
    effects = table["effects"]
    total = 0.0
    for power in card.get("power_list", []):
        name = power.get("name")
        if name in ATTACK_POWERS:
            continue
        row = effects.get(name)
        if row is None:
            raise EffectCostError(f"missing effect cost for keyword {name}")
        value = int(power.get("value", 0))
        total += float(row["cv"]) * (value if row["scales"] else 1)
    return total


def build_cv(card: dict, table: dict) -> float:
    """Raw chassis + effect CV used for new cards and dynamic upgrades.

    Attack powers on armor are priced at the same per-point rate as equip
    attack (the engine merges item attack powers on armor too).
    """
    chassis = table["chassis"]
    hp = int(card.get("hp", 0))
    attack = attack_value(card)
    cv = effect_cv(card, table)
    card_type = card.get("type")
    if card_type == "monster":
        return (
            float(chassis["monster_hp"]) * hp
            + float(chassis["monster_attack"]) * attack
            + cv
        )
    if card_type == "armor":
        return (
            float(chassis["armor_durability"]) * hp
            + float(chassis["equip_attack"]) * attack
            + cv
        )
    if card_type == "equip":
        return (
            float(chassis["equip_base"])
            + float(chassis["equip_attack"]) * attack
            + cv
        )
    raise EffectCostError(f"unsupported card type for cost: {card_type}")


def effective_cost(card: dict, table: dict) -> float:
    """Effective cost for auditing existing cards.

    Monsters get the documented legacy discount; armor and equipment use
    build_cv unchanged.
    """
    value = build_cv(card, table)
    if card.get("type") == "monster":
        value -= float(table["legacy"]["monster_discount"])
    return value


def card_price(cv: float) -> int:
    """Round a CV total to crystals with the table's ceil rule."""
    return int(math.ceil(cv - 1e-9))


def upgrade_cost(old_card: dict, new_card: dict, table: dict) -> int:
    """Crystal cost of a dynamic upgrade between two card states.

    The delta telescopes: total paid equals price(final) - price(initial),
    and half-crystal rounding headroom is preserved.
    """
    return max(
        0,
        card_price(build_cv(new_card, table))
        - card_price(build_cv(old_card, table)),
    )
