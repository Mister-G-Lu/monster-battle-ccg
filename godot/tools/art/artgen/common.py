"""Shared helpers for the original card art generator."""
from __future__ import annotations

import hashlib
import json
import math
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
CARDS_PATH = ROOT / "data" / "cards.json"
OUT_DIR = ROOT / "art" / "cards"

INK = "#1c1722"
CREAM = "#f4e6c3"
GOLD = "#efc166"
STEEL = "#cfd7dc"
METAL_DARK = "#6f7d8a"
WOOD = "#8b623d"
LEATHER = "#8a5a3a"

FACTION_TINT = {
    "war": "#e06c60", "nature": "#58c78a", "balance": "#b48ae0",
    "chaos": "#e0a458", "fortune": "#5aa7e8", "all": "#9aa7bd",
}
NEUTRAL_TINT = "#a9b5c7"
QUALITY_RANK = {"normal": 0, "rare": 1, "rarity": 2, "epic": 3}

ENV_BASE = {
    "forest": ("#0d1b1b", "#1c4038", "#3d5c42"),
    "mountain": ("#101927", "#2c4258", "#6b7f8a"),
    "cave": ("#0d0d16", "#242033", "#3c3345"),
    "sea": ("#0a1b2c", "#15506a", "#3e8d95"),
    "sky": ("#17233f", "#4f6fa0", "#c1a98c"),
    "desert": ("#2a1c18", "#7a4933", "#d99a58"),
    "ruins": ("#11151f", "#32394a", "#707a78"),
    "astral": ("#100d2b", "#2e2560", "#6651a3"),
    "volcano": ("#180d10", "#4f1b1b", "#9a3c22"),
    "swamp": ("#111914", "#2e3d2a", "#5d6440"),
}


def _rgb(value):
    value = value.lstrip("#")
    if len(value) == 3:
        value = "".join(ch * 2 for ch in value)
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    ra, rb = _rgb(a), _rgb(b)
    t = max(0.0, min(1.0, t))
    return "#%02x%02x%02x" % tuple(round(ra[i] + (rb[i] - ra[i]) * t) for i in range(3))


def lighten(color, amount):
    return mix(color, "#ffffff", amount)


def darken(color, amount):
    return mix(color, "#070a10", amount)


def admiral_hat(g):
    g.ell(0, -62, 42, 9, "#27313f", INK, 2.6)
    g.path("M -28 -64 Q -28 -88 0 -88 Q 28 -88 28 -64 Z", "#f0e9d8", INK, 2.8)
    g.rect(-29, -70, 58, 8, "#27313f", 3, INK, 2.2)
    g.circ(0, -78, 6.0, GOLD, INK, 1.8)
    g.path("M 20 -84 Q 46 -100 58 -78 Q 40 -86 26 -74 Z", "#f7f0dc", INK, 2.0)


def body_colors(opts, pal, light_amount):
    """Return (body, accent, body highlight) from card options + palette."""
    body = opts.get("body", pal["body"])
    accent = opts.get("accent", pal["accent"])
    return body, accent, lighten(body, light_amount)


def star_points(cx, cy, outer, inner, points=4, rot=0.0):
    result = []
    for index in range(points * 2):
        radius = outer if index % 2 == 0 else inner
        angle = rot + index * math.pi / points - math.pi / 2
        result.append((cx + math.cos(angle) * radius, cy + math.sin(angle) * radius))
    return result


class Canvas:
    """Tiny SVG element collector with rounded, ink-friendly defaults."""

    def __init__(self):
        self.parts = []

    def raw(self, text):
        self.parts.append(text)
        return self

    def render(self):
        return "".join(self.parts)

    def group(self, transform, inner):
        body = inner.render() if isinstance(inner, Canvas) else inner
        self.parts.append(f'<g transform="{transform}">{body}</g>')
        return self

    def poly(self, points, fill, stroke=None, sw=3.0, op=1.0):
        coords = " ".join(f"{x:.1f},{y:.1f}" for x, y in points)
        text = f'<polygon points="{coords}" fill="{fill or "none"}"'
        if stroke:
            text += f' stroke="{stroke}" stroke-width="{sw:.1f}" stroke-linejoin="round"'
        if op < 1.0:
            text += f' opacity="{op:.2f}"'
        self.parts.append(text + "/>")
        return self

    def path(self, d, fill=None, stroke=None, sw=3.0, op=1.0, cap="round", dash=None):
        text = f'<path d="{d}" fill="{fill or "none"}"'
        if stroke:
            text += f' stroke="{stroke}" stroke-width="{sw:.1f}" stroke-linecap="{cap}" stroke-linejoin="round"'
        if dash:
            text += f' stroke-dasharray="{dash}"'
        if op < 1.0:
            text += f' opacity="{op:.2f}"'
        self.parts.append(text + "/>")
        return self

    def ell(self, cx, cy, rx, ry, fill, stroke=None, sw=3.0, op=1.0, rot=0.0):
        text = f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{fill or "none"}"'
        if stroke:
            text += f' stroke="{stroke}" stroke-width="{sw:.1f}"'
        if op < 1.0:
            text += f' opacity="{op:.2f}"'
        if rot:
            text += f' transform="rotate({rot:.1f} {cx:.1f} {cy:.1f})"'
        self.parts.append(text + "/>")
        return self

    def circ(self, cx, cy, radius, fill, stroke=None, sw=3.0, op=1.0):
        return self.ell(cx, cy, radius, radius, fill, stroke, sw, op)

    def rect(self, x, y, width, height, fill, rx=0.0, stroke=None, sw=3.0, op=1.0, rot=0.0):
        text = (
            f'<rect x="{x:.1f}" y="{y:.1f}" width="{width:.1f}" height="{height:.1f}"'
            f' rx="{rx:.1f}" fill="{fill or "none"}"'
        )
        if stroke:
            text += f' stroke="{stroke}" stroke-width="{sw:.1f}"'
        if op < 1.0:
            text += f' opacity="{op:.2f}"'
        if rot:
            text += f' transform="rotate({rot:.1f} {x + width / 2:.1f} {y + height / 2:.1f})"'
        self.parts.append(text + "/>")
        return self

    def line(self, x1, y1, x2, y2, stroke, sw=3.0, op=1.0, dash=None):
        return self.path(f"M {x1:.1f} {y1:.1f} L {x2:.1f} {y2:.1f}", None, stroke, sw, op, dash=dash)

    def star(self, cx, cy, outer, fill, op=1.0, rot=0.0, inner=None):
        return self.poly(star_points(cx, cy, outer, inner if inner else outer * 0.3, 4, rot), fill, op=op)


ELEMENT_RULES = [
    (("dread_vanguard",), "#6a3b42", "#f0a45a"),
    (("shieldwall_veteran",), "#7a3d36", "#e6c46a"),
    (("bloodied_champion",), "#7a302c", "#ff9a4a"),
    (("trophy_plate",), "#7a3530", "#f0cf7a"),
    (("briar_oathkeeper",), "#4f7a4a", "#e08a5a"),
    (("thornwrit_oracle",), "#5c5fa8", "#8fd68a"),
    (("ledger_sphinx",), "#4f5aa8", "#f0cf7a"),
    (("mirage_corsair",), "#356a94", "#f0b45a"),
    (("cinderbrand_reaver",), "#6a3b36", "#ff9a4a"),
    (("spoils_bombardier",), "#8a4a3e", "#f0c766"),
    (("bastion_justicar",), "#4f568f", "#f0cf7a"),
    (("gilded_thornseer",), "#4f7a4a", "#ffd76a"),
    (("blightroot_behemoth",), "#4a6238", "#c9d96a"),
    (("entropy_magister",), "#4f3a78", "#ff8a6a"),
    (("red_dragon", "red dragon"), "#c7473b", "#f48755"),
    (("blue_dragon", "blue dragon"), "#3b6fd0", "#7fd7f4"),
    (("sky_drake",), "#4a90c9", "#bfe8ff"),
    (("lazydragon", "lazy dragon"), "#5d9a5f", "#d7e89c"),
    (("midas_wyrm",), "#d6a23f", "#ffe38c"),
    (("aeon",), "#7158cf", "#f2d37c"),
    (("abyss",), "#55387a", "#e86ba8"),
    (("ironbound",), "#783b34", "#f0a04e"),
    (("astral_archon",), "#686cd2", "#ffe4a2"),
    (("lava", "molten"), "#d9552b", "#ffd35a"),
    (("toxic", "poison"), "#6da344", "#d8ef6f"),
    (("disease", "infectious", "brittle"), "#7d9548", "#d6d86c"),
    (("medusa",), "#4b9878", "#d5e278"),
    (("excalibur",), "#d3a548", "#fff0b2"),
    (("twilight",), "#5d4da4", "#efb9df"),
    (("dragons_blood", "dragons blood"), "#952132", "#ff7a66"),
    (("dragons_tear", "dragon's tear"), "#4c8ed2", "#c9f3ff"),
    (("heal", "rejuvenat"), "#4b9f78", "#c8f4c1"),
    (("soothing", "music", "sound"), "#608bcf", "#dbe9ff"),
    (("frost", "ice", "polar", "cryeel", "snow", "sharp_flake", "spiked_flake", "squidiver"), "#5d9fc4", "#c9f0fb"),
    (("shark",), "#59778d", "#d8e8ef"),
    (("eelectric", "electric"), "#d1a63a", "#fff29a"),
    (("lucky",), "#d2a13e", "#ffe89a"),
    (("skeleton", "bone", "skull", "headless"), "#cdc4af", "#fff5d8"),
    (("snail",), "#8d8a5a", "#d8cf9a"),
    (("mush", "mushr"), "#b65a55", "#f0cfae"),
    (("turkey",), "#9a5b3c", "#e6a05a"),
    (("snooze", "lazy"), "#6f7fc9", "#d7dcf4"),
    (("wolf",), "#6e7885", "#d5dde4"),
    (("ninja",), "#3b3d55", "#d66a5a"),
    (("croc",), "#4f8260", "#b7d68f"),
    (("turtle",), "#5e8a55", "#c0d68e"),
    (("courage",), "#c28d3d", "#ffe09a"),
    (("plaster", "murble", "marble"), "#cfcabc", "#f5f0e2"),
    (("rock", "golem", "ston", "staglamite"), "#74788a", "#d4cfc0"),
    (("ghost", "wraith", "whisp", "boocan", "spirit"), "#8ba7c9", "#e2f0ff"),
    (("dark", "shadow", "night", "void"), "#514a78", "#b6a5e8"),
    (("sapling", "cacti", "plant", "forest", "oak", "leaf"), "#55965c", "#c6e08b"),
    (("dwarf", "demon", "imp", "dungeon", "gloat"), "#8c4d49", "#ef9a6b"),
    (("penguin", "tux"), "#3f5266", "#f2ead6"),
]

ENV_OVERRIDES = {
    "red_dragon": "volcano", "lava_ooze": "volcano", "molten_crossbow": "volcano",
    "bomb": "volcano", "wolf_bombs": "volcano", "blue_dragon": "sky",
    "sky_drake": "sky", "lazydragon": "forest", "midas_wyrm": "astral",
    "aeon": "astral", "chromatic_hydra": "astral", "tok_hydra_war": "astral",  # dup-ok: flat override table rows share one mapping shape
    "tok_hydra_nature": "astral", "tok_hydra_fortune": "astral",
    "tok_hydra_balance": "astral", "tok_hydra_chaos": "astral",  # dup-ok: flat override table rows share one mapping shape
    "abyss_sovereign": "cave", "ironbound_warlord": "ruins",
    "dread_vanguard": "ruins",
    "shieldwall_veteran": "ruins",
    "bloodied_champion": "volcano",
    "trophy_plate": "ruins",
    "astral_archon": "astral", "beast_whelp": "forest", "tok_whelp": "forest",
    "tok_sapling": "forest", "tok_wraith": "ruins", "sabershark": "sea",
    "squidiver": "sea", "cryeel": "sea", "eelectric": "sea", "pirate_lobster": "sea",
    "fisher_monger": "sea", "fishcat": "sea", "fishmon": "sea", "belican": "sea",
    "summitwitch": "mountain", "frosty": "mountain", "polar_lizard": "mountain",
    "whiterabbit": "mountain", "archmage": "astral", "acolyte": "ruins",
    "dungeonmaster": "cave", "skeleton": "ruins", "wraithguard": "ruins",
    "headless": "ruins", "flying_carpet": "sky", "magic_carpet": "astral",
    "kamicron": "astral", "whisp": "swamp", "cloudy": "sky", "snoozemon": "sky",
    "calamity": "astral", "crocodime": "swamp", "mad_crocodime": "swamp",
    "frock": "swamp", "snailmail": "forest", "snail_garder": "forest",
    "excalibur": "ruins", "twilight": "astral", "dragons_tear": "astral",
    "elixir_all": "astral", "healing_vial": "forest", "healing_flute": "forest",
    "heal_staff": "forest", "healmushrhum": "forest", "rejuvenating_sound": "sky",
    "soothing_music": "sky", "toxic_blade": "swamp", "poison_dagger": "swamp",
    "poison_shot": "swamp", "ring_of_poison": "swamp", "pendant_of_disease": "swamp",
    "infectious_armor": "swamp", "brittle_ointment": "swamp", "medusa_shield": "swamp",
    "triglodite": "swamp", "bloglodyte": "swamp", "mushrhum": "forest",
    "kingmushrhum": "forest", "sapling": "forest", "gerbip": "forest",
    "briar_oathkeeper": "forest", "thornwrit_oracle": "astral",
    "ledger_sphinx": "astral", "mirage_corsair": "sea",
    "cinderbrand_reaver": "volcano",
    "spoils_bombardier": "desert", "bastion_justicar": "ruins",
    "gilded_thornseer": "forest", "blightroot_behemoth": "swamp",
    "entropy_magister": "astral",
}
ENV_RULES = [
    ("volcano", ("lava", "molten", "volcano", "ember", "forge")),
    ("sea", ("fish", "shark", "squid", "lobster", "eel", "pelican", "fisher", "pirate")),
    ("desert", ("dust", "dune", "desert", "maiden", "boomerang")),
    ("swamp", ("ooze", "sludge", "frog", "frock", "swamp", "pileogoo", "infectious", "disease", "toxic", "poison", "brittle", "snail", "gloat")),
    ("forest", ("mush", "sapling", "cacti", "spider", "worm", "plant", "furry", "gerbip", "wolf", "fox", "rabbit", "tiger", "rat", "monkey", "chimp", "bear", "oak", "hunt", "leather", "fur", "lapia")),
    ("cave", ("dragon", "golem", "rock", "staglamite", "dwarf", "dungeon", "abyss", "demon", "imp", "plaster", "murble", "cave")),
    ("astral", ("astral", "aeon", "archon", "moon", "twilight", "arcane", "kamicron", "calamity", "whisp", "ring", "pendant", "tiara", "shuriken", "magic", "archmage", "acolyte", "skeleton", "ghost", "wraith", "boocan", "tear", "elixir", "mirror")),
    ("sky", ("sky", "cloud", "carpet", "drake", "eagle", "griffin", "owl", "turk", "butterbat", "flight", "flute", "music", "sound", "horn", "herald", "lucky")),
    ("ruins", ("ruin", "knight", "warlord", "headless", "shield", "helm", "armor", "armour", "sword", "axe", "hammer", "spear", "blade", "dagger", "knife", "excalibur", "captain", "barrier", "guard", "protector", "ironbound", "breaker", "book", "staff", "relic")),
]


def load_records():
    """One record per art_key, with canonical metadata from the card database."""
    cards = json.loads(CARDS_PATH.read_text(encoding="utf-8"))["cards"]
    groups = {}
    order = []
    for card in cards:
        key = str(card.get("art_key", "")).strip()
        if not key:
            continue
        pool = str(card.get("pool", "player"))
        if key not in groups:
            groups[key] = {"canonical": card, "pool": pool, "cards": []}
            order.append(key)
        groups[key]["cards"].append(card)
    records = []
    for index, key in enumerate(order):
        group = groups[key]
        card = group["canonical"]
        seen = {}
        dual = False
        for entry in group["cards"]:
            kinds = entry.get("kind_list") or ["all"]
            if len(kinds) > 1:
                dual = True
            rank = QUALITY_RANK.get(str(entry.get("quality", "normal")), 0)
            for kind in kinds:
                seen[str(kind)] = rank
        factions = list(seen.keys())
        if len(factions) == 1 and factions[0] in FACTION_TINT:
            tint = FACTION_TINT[factions[0]]
        elif dual and len(factions) == 2 and all(f in FACTION_TINT for f in factions):
            tint = mix(FACTION_TINT[factions[0]], FACTION_TINT[factions[1]], 0.5)
        else:
            tint = NEUTRAL_TINT
        quality = max(seen.values()) if seen else 0
        name = str(card.get("name", key)).strip()
        ctype = str(card.get("type", "monster"))
        seed = int(hashlib.sha256(key.encode("utf-8")).hexdigest()[:12], 16)
        records.append({
            "key": key, "name": name, "type": ctype, "tint": tint,
            "quality": quality, "seed": seed, "order": index,
            "text": (key + " " + name.lower()).replace("-", " "),
            "faction": factions[0] if len(factions) == 1 else "mixed",
            "token": key.startswith("tok_"),
        })
    return records


def make_palette(record):
    text = record["text"]
    base = accent = None
    for words, rule_base, rule_accent in ELEMENT_RULES:
        if any(word in text for word in words):
            base, accent = rule_base, rule_accent
            break
    tint = record["tint"]
    if base is None:
        base = mix(tint, "#62586a", 0.35)
        accent = lighten(tint, 0.34)
    if accent is None:
        accent = lighten(tint, 0.34)
    return {
        "tint": tint, "base": base, "accent": accent,
        "body": base, "body_light": lighten(base, 0.30), "body_dark": darken(base, 0.26),
        "glow": lighten(accent, 0.35),
    }


def pick_env(record):
    key = record["key"]
    if key in ENV_OVERRIDES:
        return ENV_OVERRIDES[key]
    text = record["text"]
    for env, roots in ENV_RULES:
        if any(root in text for root in roots):
            return env
    fallback = {
        "consume": ["astral", "forest", "sky", "ruins", "swamp"],
        "armor": ["ruins", "cave", "forest", "mountain", "sky"],
        "equip": ["ruins", "mountain", "forest", "sky", "swamp", "astral"],
    }.get(record["type"], ["forest", "mountain", "ruins", "cave", "sky", "desert", "swamp"])
    return fallback[record["seed"] % len(fallback)]


def rng_for(record):
    return random.Random(record["seed"])
