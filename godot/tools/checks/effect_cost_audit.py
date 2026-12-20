#!/usr/bin/env python3
"""Audit the player card pool against godot/data/effect_costs.json.

The effect cost table prices extra effects in crystals. Presence-only
keywords (listed in the table's `presence_only`) count once, whatever
number is stored: the engine ignores that number and player card text
hides it. This tool reports the effective cost of every non-consume player
card, lists cards over the legacy cost tolerance, lists the most
under-budget cards as future review candidates, and self-checks the
dynamic upgrade formula.

See godot/docs/EFFECT_COST_DESIGN.md for the rules.

Run from the repository root:

    python3 godot/tools/checks/effect_cost_audit.py
    python3 godot/tools/checks/effect_cost_audit.py --over-tolerance 1.5
"""

from __future__ import annotations

import argparse
import json
import pathlib
import statistics
import sys

from effect_cost import (
    EffectCostError,
    build_cv,
    card_price,
    effective_cost,
    load_table,
    upgrade_cost,
)

ROOT = pathlib.Path(__file__).resolve().parents[3]
CARDS_PATH = ROOT / "godot" / "data" / "cards.json"


def self_check(table: dict) -> list[str]:
    """Verify the worked Thorns-on-a-3/3 example from the design doc."""
    errors: list[str] = []
    thorns = float(table["effects"]["thorns"]["cv"])
    states = []
    for thorns_value in range(5):
        powers = [{"name": "melee", "value": 3}]
        if thorns_value:
            powers.append({"name": "thorns", "value": thorns_value})
        states.append({"type": "monster", "hp": 3, "power_list": powers})
    expected_prices = [3, 4, 4, 5, 5]
    for thorns_value, state in enumerate(states):
        cv = build_cv(state, table)
        if abs(cv - (3.0 + thorns_value * thorns)) > 1e-9:
            errors.append(f"3/3 thorns{thorns_value} cv={cv:.2f}")
        price = card_price(cv)
        if price != expected_prices[thorns_value]:
            errors.append(
                f"3/3 thorns{thorns_value} price={price}, expected={expected_prices[thorns_value]}"
            )
        if thorns_value:
            delta = upgrade_cost(states[thorns_value - 1], state, table)
            expected_delta = max(
                0, expected_prices[thorns_value] - expected_prices[thorns_value - 1]
            )
            if delta != expected_delta:
                errors.append(
                    f"upgrade thorns{thorns_value - 1}->{thorns_value} = {delta}, expected={expected_delta}"
                )
    # Armor and equipment chassis spot checks.
    armor = {"type": "armor", "hp": 4, "power_list": []}
    expected_armor = float(table["chassis"]["armor_durability"]) * 4
    if abs(build_cv(armor, table) - expected_armor) > 1e-9:
        errors.append("armor durability chassis check failed")
    equip = {
        "type": "equip",
        "hp": 0,
        "power_list": [{"name": "melee", "value": 1}, {"name": "thorns", "value": 1}],
    }
    chassis = table["chassis"]
    expected_equip = (
        float(chassis["equip_base"]) + float(chassis["equip_attack"]) + thorns
    )
    if abs(build_cv(equip, table) - expected_equip) > 1e-9:
        errors.append("equip chassis check failed")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--over-tolerance",
        type=float,
        default=None,
        help="maximum allowed effective cost over printed cost (default: table legacy.over_tolerance)",
    )
    parser.add_argument(
        "--list-weak",
        type=int,
        default=6,
        help="how many under-budget cards per type to list (default: 6)",
    )
    args = parser.parse_args()

    try:
        table = load_table()
    except EffectCostError as exc:
        print(f"effect cost table FAILED: {exc}", file=sys.stderr)
        return 1
    cards = [
        card
        for card in json.loads(CARDS_PATH.read_text(encoding="utf-8"))["cards"]
        if card.get("pool") == "player"
    ]
    tolerance = (
        float(args.over_tolerance)
        if args.over_tolerance is not None
        else float(table["legacy"]["over_tolerance"])
    )

    rows: dict[str, list[tuple[float, float, dict]]] = {
        "monster": [], "armor": [], "equip": []
    }
    for card in cards:
        card_type = card["type"]
        if card_type == "consume":
            continue
        effective = effective_cost(card, table)
        rows[card_type].append((effective - int(card["cost"]), effective, card))

    failures: list[str] = []
    for card_type, items in rows.items():
        diffs = [diff for diff, _effective, _card in items]
        print(
            f"{card_type}: n={len(items)} mean={statistics.mean(diffs):+.2f} "
            f"median={statistics.median(diffs):+.2f} "
            f"over={sum(d > tolerance + 1e-9 for d in diffs)} "
            f"under={sum(d < -tolerance - 1e-9 for d in diffs)}"
        )
        for diff, effective, card in sorted(items, key=lambda row: -row[0]):
            if diff > tolerance + 1e-9:
                failures.append(
                    f"[over] {card['id']} {card['name']} ({card_type} c{card['cost']}) "
                    f"effective={effective:.1f} over={diff:+.1f} "
                    f"{[(p['name'], p['value']) for p in card['power_list']]}"
                )
        weak = sorted(items, key=lambda row: row[0])[: max(args.list_weak, 0)]
        for diff, effective, card in weak:
            if diff < -tolerance - 1e-9:
                print(
                    f"  under {diff:+.1f} c{card['cost']} eff={effective:.1f} "
                    f"{card['id']} {card['name']} "
                    f"{[(p['name'], p['value']) for p in card['power_list']]}"
                )

    table_errors = self_check(table)
    if table_errors:
        print("\nEffect cost self-check errors:")
        for error in table_errors:
            print(f"  {error}")
    if failures:
        print(f"\nCards over tolerance {tolerance:+.1f}:")
        for failure in failures:
            print(f"  {failure}")
    else:
        print(f"\nAll player cards are within +{tolerance:.1f} CV of printed cost.")
    return 1 if failures or table_errors else 0


if __name__ == "__main__":
    sys.exit(main())
