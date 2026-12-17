#!/usr/bin/env python3
"""Export the canonical CSV card tables into godot/data/cards.json.

Mirrors src/manager/data_template.lua's LoadCardConfig():

* all_card_config.csv  -> card rows (id, name, type, kind, hp, cost, ...)
* all_power_config.csv -> power metadata (type, target_type) joined onto
  each card's p1n/p1v .. p3n/p3v slots as a power_list.

Kind strings ("war nature") become the same bit flags the Lua engine uses:
war=1<<1, fortune=1<<2, balance=1<<3, nature=1<<4, chaos=1<<5, all=1<<6.

Run from the repository root:

    python3 godot/tools/export_cards.py

The generated godot/data/cards.json is committed; re-run after CSV edits.
"""

from __future__ import annotations

import csv
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
CSV_DIR = ROOT / "csv_data"
OUT_PATH = ROOT / "godot" / "data" / "cards.json"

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


def power_summary(power_list: list[dict]) -> str:
    parts = []
    for power in power_list:
        label = str(power["name"]).replace("_", " ").title()
        value = int(power["value"])
        parts.append(f"{label} {value}" if value else label)
    return " · ".join(parts)


def main() -> int:
    power_meta: dict[str, dict] = {}
    for row in read_csv("all_power_config.csv"):
        name = (row.get("name") or "").strip()
        if not name:
            continue
        power_meta[name] = {
            "type": (row.get("type") or "passive").strip(),
            "target_type": (row.get("target_type") or "").strip(),
        }

    cards: list[dict] = []
    skipped_unknown_power = 0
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
            meta = power_meta.get(raw_name)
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
        card = {
            "id": card_id,
            "name": (row.get("name") or card_id).strip(),
            "type": card_type,
            "quality": (row.get("quality") or "normal").strip(),
            "kind": flags,
            "kind_list": kind_names,
            "level": to_int(row.get("level"), 1),
            "cost": to_int(row.get("cost")),
            "hp": to_int(row.get("hp")),
            "score": to_int(row.get("score")),
            "art_key": (row.get("res_path") or "").strip(),
            "tint": tint_for(kind_names),
            "power_list": power_list,
            "description": power_summary(power_list),
        }
        cards.append(card)

    # Scripted-power tokens (mirrors content/campaign_data.json TOKENS).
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
            }
        )

    doc = {
        "schema_version": 2,
        "source": "csv_data/all_card_config.csv + csv_data/all_power_config.csv",
        "cards": cards,
    }
    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(doc, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    print(
        f"wrote {OUT_PATH.relative_to(ROOT)}: {len(cards)} cards "
        f"({skipped_unknown_power} unknown power slots skipped)"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
