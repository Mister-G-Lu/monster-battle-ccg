#!/usr/bin/env python3
"""Generate original SVG card illustrations for every art_key in the card pools.

Reads data/cards.json, builds one illustration
per unique art_key, and writes art/cards/<art_key>.svg. Deterministic output:
the same card data and generator always produce identical files.

Run from the repository root:
    python3 godot/tools/art/generate_card_art.py
"""
from __future__ import annotations

import sys
from pathlib import Path

TOOLS_DIR = Path(__file__).resolve().parent
GODOT_DIR = Path(__file__).resolve().parents[2]
if str(TOOLS_DIR) not in sys.path:
    sys.path.insert(0, str(TOOLS_DIR))

from artgen.common import OUT_DIR, Canvas, load_records, make_palette, pick_env, rng_for
from artgen.items import draw_item
from artgen.monsters import draw_monster
from artgen.scenes import build_defs, draw_environment, draw_particles, finish, item_aura


def render_card(record):
    rng = rng_for(record)
    pal = make_palette(record)
    env = pick_env(record)
    defs = build_defs(env, pal)
    art = Canvas()
    draw_environment(art, env, pal, rng)
    subject = Canvas()
    if record["type"] == "monster":
        draw_monster(subject, pal, rng, record["key"])
        # Keep tall hats, halos, antlers, and wings inside the wide hand-card
        # crop (roughly y 64..256 of this 320 square).
        scale = 0.74 if record["token"] else 0.80
        if record["key"] in ("beast_whelp", "tok_whelp", "naughty_imp", "notarat"):
            scale *= 0.9
        rot = rng.uniform(-1.8, 1.8)
        art.raw(
            f'<g transform="translate(160 162) scale({scale:.3f}) rotate({rot:.1f})">'
            f"{subject.render()}</g>"
        )
    else:
        item_aura(art, pal, rng, strong=record["quality"] >= 3)
        draw_item(subject, pal, rng, record["key"])
        rot = rng.uniform(-2.0, 2.0)
        art.raw(f'<g transform="translate(160 160) scale(1.0) rotate({rot:.1f})">{subject.render()}</g>')
    draw_particles(art, env, pal, rng)
    finish(art, env)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="320" viewBox="0 0 320 320">'
        f"{defs}{art.render()}</svg>\n"
    )


def main():
    records = load_records()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    written = set()
    for index, record in enumerate(records, start=1):
        svg = render_card(record)
        path = OUT_DIR / f"{record['key']}.svg"
        path.write_text(svg, encoding="utf-8", newline="\n")
        written.add(path.name)
        print(f"[{index:3d}/{len(records)}] {record['key']} ({record['type']}) {len(svg)} bytes")
    removed = 0
    for stale in OUT_DIR.glob("*.svg"):
        if stale.name not in written:
            stale.unlink()
            removed += 1
    print(f"Wrote {len(written)} card illustrations to {OUT_DIR.relative_to(GODOT_DIR)}"
          + (f" (removed {removed} stale)" if removed else ""))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
