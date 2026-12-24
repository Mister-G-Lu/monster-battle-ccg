"""Monster key dispatch: every creature art key in the card pools."""
from __future__ import annotations

from .common import CREAM, GOLD, INK, STEEL, Canvas, lighten
from .scaled import draw_bird, draw_dragon, draw_reptile, eye
from .mammal import draw_mammal
from .insects import draw_insect
from .aquatic import draw_fish
from .plants import draw_plant
from .golems import draw_golem, draw_object_monster, draw_ooze, draw_spirit
from .humanoid import draw_humanoid


def _bat(g, pal, rng):
    accent = "#f0c766"
    g.ell(0, 40, 74, 62, lighten(accent, 0.3), op=0.14)
    for side in (-1, 1):
        g.path(f"M {side * 10} 6 Q {side * 48} -66 {side * 104} -50 Q {side * 78} -34 {side * 90} -8 Q {side * 62} -18 {side * 54} 12 Q {side * 32} 0 {side * 10} 22 Z", accent, INK, 3.2)
        g.path(f"M {side * 18} 4 Q {side * 48} -42 {side * 86} -42", None, lighten(accent, 0.35), 2.2, 0.55)
    g.ell(0, 28, 34, 38, "#8a6a4a", INK, 3.2)
    g.ell(0, 36, 21, 24, "#d9c09a", op=0.75)
    for side in (-1, 1):
        g.poly([(side * 10, -56), (side * 28, -100), (side * 32, -50)], "#8a6a4a", INK, 3.0)
        g.poly([(side * 14, -62), (side * 25, -88), (side * 26, -56)], "#d9a0a0", op=0.75)
    g.ell(0, -28, 30, 27, "#8a6a4a", INK, 3.0)
    eye(g, -11, -32, 5.6, accent)
    eye(g, 11, -32, 5.6, accent)
    g.poly([(-8, -18), (-4, -6), (0, -18)], CREAM, INK, 1.8)
    g.poly([(8, -18), (4, -6), (0, -18)], CREAM, INK, 1.8)
    g.path("M -30 56 Q 0 74 30 56", None, INK, 2.4, 0.7)
    for x, y, r in ((-58, -44, 5.4), (54, 46, 4.6)):
        g.star(x, y, r, GOLD, op=0.85)


def _snake(g, pal, rng):
    accent = "#8fd9a8"
    body = "#5f9a7a"
    g.ell(0, 40, 74, 64, lighten(accent, 0.3), op=0.14)
    for side in (-1, 1):
        g.path(f"M {side * 20} -10 Q {side * 56} -72 {side * 94} -56 Q {side * 70} -38 {side * 78} -16 Q {side * 52} -26 {side * 38} 0 Z", lighten(body, 0.34), INK, 3.0)
        g.path(f"M {side * 26} -12 Q {side * 48} -46 {side * 78} -48", None, lighten(accent, 0.35), 2.2, 0.55)
    loop = "M -54 68 Q -78 34 -34 20 Q 22 4 44 38 Q 58 68 10 76 Q -30 82 -28 50 Q -24 26 18 28 Q 44 30 30 2 Q 20 -22 8 -48"
    g.path(loop, None, INK, 30)
    g.path(loop, None, body, 22)
    g.path(loop, None, lighten(body, 0.32), 7, 0.5)
    g.ell(0, -56, 28, 22, body, INK, 3.0)
    g.ell(-2, -36, 26, 17, body, INK, 2.8)
    eye(g, -10, -60, 5.4, accent, slit=True)
    eye(g, 10, -60, 5.4, accent, slit=True)
    g.path("M -10 -46 L -22 -34 M -10 -46 L 0 -34", None, "#d95a5a", 2.6)
    for x, y in ((-44, 42), (18, 68), (34, 8)):
        g.ell(x, y, 8, 4.4, lighten(body, 0.4), op=0.6, rot=20)
    for x, y, r in ((-56, -40, 5.4), (58, -36, 4.6)):
        g.star(x, y, r, GOLD, op=0.85)


def draw_monster(g, pal, rng, key):
    H = lambda **kw: draw_humanoid(g, rng, pal, kw)
    D = lambda o: draw_dragon(g, rng, pal, o)
    B = lambda **kw: draw_bird(g, rng, pal, kw)
    M = lambda **kw: draw_mammal(g, rng, pal, kw)
    R = lambda **kw: draw_reptile(g, rng, pal, kw)
    I = lambda **kw: draw_insect(g, rng, pal, kw)
    F = lambda **kw: draw_fish(g, rng, pal, kw)
    P = lambda **kw: draw_plant(g, rng, pal, kw)
    G = lambda **kw: draw_golem(g, rng, pal, kw)
    S = lambda **kw: draw_spirit(g, rng, pal, kw)

    if key in ("red_dragon", "blue_dragon", "sky_drake", "lazydragon", "midas_wyrm", "aeon", "beast_whelp", "tok_whelp", "chromatic_hydra", "tok_hydra_war", "tok_hydra_nature", "tok_hydra_fortune", "tok_hydra_balance", "tok_hydra_chaos"):
        o = {
            "red_dragon": {"body": "#c7473b", "accent": "#f48755"},
            "blue_dragon": {"body": "#3b6fd0", "accent": "#7fd7f4"},
            "sky_drake": {"body": "#4a90c9", "accent": "#bfe8ff"},
            "lazydragon": {"sleepy": True, "body": "#5d9a5f", "accent": "#d7e89c"},
            "midas_wyrm": {"crown": True, "body": "#d6a23f", "accent": "#ffe38c"},
            "aeon": {"body": "#7158cf", "accent": "#f2d37c"},
            "chromatic_hydra": {"crown": True, "body": "#e8e1d0", "accent": "#f0c35a"},  # dup-ok: palette rows mirror the faction colour table
            "tok_hydra_war": {"body": "#c7473b", "accent": "#f48755"},  # dup-ok: palette rows mirror the faction colour table
            "tok_hydra_nature": {"body": "#5d9a5f", "accent": "#d7e89c"},  # dup-ok: palette rows mirror the faction colour table
            "tok_hydra_fortune": {"body": "#3b6fd0", "accent": "#7fd7f4"},  # dup-ok: palette rows mirror the faction colour table
            "tok_hydra_balance": {"body": "#7a5abf", "accent": "#d0b8f4"},  # dup-ok: palette rows mirror the faction colour table
            "tok_hydra_chaos": {"body": "#c98a3a", "accent": "#ffe08a"},  # dup-ok: palette rows mirror the faction colour table
        }.get(key, {"body": "#7a9a5c", "accent": "#d9e89c"})
        D(o)
    elif key in ("admiral_eagle", "griffin", "kurtey", "vigilant_turkey", "belican", "tux_shooter", "boocan"):
        B(**{
            "admiral_eagle": {"kind": "eagle", "admiral": True},
            "griffin": {"kind": "griffin"},
            "kurtey": {"kind": "turkey"},
            "vigilant_turkey": {"kind": "turkey", "helmet": True, "spear": True, "vigilant": True},
            "belican": {"kind": "pelican"},
            "tux_shooter": {"kind": "penguin", "pistol": True},
            "boocan": {"kind": "owl", "ghost": True, "eye": GOLD},
        }[key])
    elif key in ("whiterabbit", "lapia", "gerbip", "notarat", "giantrat", "tiker", "ninjafox", "chimpbow", "moonkey", "abobinable", "frosty", "zombull"):
        M(**{
            "whiterabbit": {"kind": "rabbit", "body": "#efe9dc", "accent": "#e6a0a0"},
            "lapia": {"kind": "rabbit", "body": "#d9b38c", "accent": "#e8a0a8"},
            "gerbip": {"kind": "gerbil", "body": "#c9a36a", "accent": "#e8c89a"},
            "notarat": {"kind": "rat", "body": "#8a8f96", "accent": "#e0a8a8"},
            "giantrat": {"kind": "rat", "body": "#70757e", "accent": "#d98a8a", "angry": True},
            "tiker": {"kind": "tiger", "body": "#d9873e", "accent": "#f2c14e"},
            "ninjafox": {"kind": "fox", "ninja": True, "body": "#d9823e", "accent": "#f2e6c8"},
            "chimpbow": {"kind": "chimp", "bow": True, "body": "#6f4f3a", "accent": "#d9b08a"},
            "moonkey": {"kind": "moonkey", "body": "#6f6a9a", "accent": "#e8c66a"},
            "abobinable": {"kind": "yeti", "body": "#d4e0e8", "accent": "#8fd0e8"},
            "frosty": {"kind": "yeti", "frosty": True, "body": "#9fc9dd", "accent": "#e8f8ff"},
            "zombull": {"kind": "bull", "zombie": True, "body": "#6f8f5a", "accent": "#c9b88a"},
        }[key])
    elif key in ("leezard", "polar_lizard", "qigong_leezard", "musculard", "crocodime", "mad_crocodime", "ninjutsurtle", "frock"):
        R(**{
            "leezard": {"kind": "lizard", "body": "#78a45c", "accent": "#e8d27a"},
            "polar_lizard": {"kind": "lizard", "polar": True, "body": "#79b7d4", "accent": "#e7f9ff"},
            "qigong_leezard": {"kind": "lizard", "qigong": True, "body": "#7fa86a", "accent": "#d9ef8a"},
            "musculard": {"kind": "muscular", "body": "#7a9a68", "accent": "#f0c66a"},
            "crocodime": {"kind": "croc", "body": "#4f8260", "accent": "#b7d68f"},
            "mad_crocodime": {"kind": "croc", "mad": True, "body": "#4a7a58", "accent": "#d9c86a"},
            "ninjutsurtle": {"kind": "turtle", "ninja": True, "body": "#5e8a55", "accent": "#d95a4a"},
            "frock": {"kind": "frog", "body": "#6f9a55", "accent": "#d9c86a"},
        }[key])
    elif key in ("furryspider", "armor_spider", "snailmail", "snail_garder", "bookworm", "magic_worm", "pirate_lobster", "cryeel", "eelectric"):
        I(**{
            "furryspider": {"kind": "spider", "body": "#8a6a55", "accent": "#d9b08a", "eye": "#ffe17a"},
            "armor_spider": {"kind": "spider", "armored": True, "body": "#6f7a86", "accent": "#d9c27a", "eye": "#ff8a6a"},
            "snailmail": {"kind": "snail", "mail": True, "body": "#9a8f5a", "accent": "#e0c48a"},
            "snail_garder": {"kind": "snail", "flower": True, "body": "#7f9a6a", "accent": "#e8a0a8"},
            "bookworm": {"kind": "worm", "book": True, "body": "#7a9a55", "accent": "#e8c66a"},
            "magic_worm": {"kind": "worm", "magic": True, "body": "#8a6fc9", "accent": "#f2c6ef"},
            "pirate_lobster": {"kind": "lobster", "body": "#c85a45", "accent": "#e8a25a"},
            "cryeel": {"kind": "eel", "ice": True, "body": "#79b7d4", "accent": "#d9f4fb"},
            "eelectric": {"kind": "eel", "electric": True, "body": "#d9b44a", "accent": "#fff29a"},
        }[key])
    elif key in ("fishcat", "fishmon", "sabershark", "squidiver"):
        F(**{
            "fishcat": {"kind": "fishcat", "body": "#e0a05a", "accent": "#f2d27a"},
            "fishmon": {"kind": "fishmon", "body": "#5f8a9a", "accent": "#d9c86a"},
            "sabershark": {"kind": "shark", "body": "#6d8798", "accent": "#d8e8ef"},
            "squidiver": {"kind": "squid", "diver": True, "body": "#8a6a9a", "accent": "#e8c66a"},
        }[key])
    elif key in ("mushrhum", "kingmushrhum", "healmushrhum", "captain_cacti", "sapling", "tok_sapling"):
        P(**{
            "mushrhum": {"kind": "mushroom", "body": "#b65a55", "accent": "#f0cfae"},
            "kingmushrhum": {"kind": "mushroom", "king": True, "body": "#9a4a5a", "accent": "#f2c14e"},
            "healmushrhum": {"kind": "mushroom", "heal": True, "body": "#55967a", "accent": "#c8f4c1"},
            "captain_cacti": {"kind": "cactus", "captain": True, "body": "#5b9a5f", "accent": "#f2c14e"},
            "sapling": {"kind": "sapling", "body": "#55965c", "accent": "#c6e08b"},
            "tok_sapling": {"kind": "sapling", "body": "#5b9c62", "accent": "#d4e89a"},
        }[key])
    elif key in ("rock_monster", "plaster", "murble", "arcane_garbage", "big_pliers", "staglamite", "sharp_flake", "spiked_flake", "kamicron", "triclops"):
        G(**{
            "rock_monster": {"kind": "rock", "body": "#757b85", "accent": "#b9d07a"},
            "plaster": {"kind": "statue", "body": "#d2ccba", "accent": "#e8a25a"},
            "murble": {"kind": "marble", "body": "#dcd7ca", "accent": "#7fb0d9"},
            "arcane_garbage": {"kind": "trash", "body": "#6f5a9a", "accent": "#b48ae0"},
            "big_pliers": {"kind": "pliers", "body": "#8a97a6", "accent": "#ffcf6a"},
            "staglamite": {"kind": "staglamite", "body": "#7a6a8a", "accent": "#b7e6f2"},
            "sharp_flake": {"kind": "crystal", "body": "#9fd0e0", "accent": "#e7f9ff"},
            "spiked_flake": {"kind": "crystal", "body": "#b9a8e0", "accent": "#e8d9ff"},
            "kamicron": {"kind": "kamicron"},
            "triclops": {"kind": "rock", "one_eye": True, "body": "#9a8a6a", "accent": "#ffe17a"},
        }[key])
    elif key in ("pileogoo", "lava_ooze"):
        if key == "pileogoo":
            G0 = lambda: draw_ooze(g, rng, pal, {"kind": "pile", "body": "#7a9a55", "accent": "#c9d96a"})
            G0()
        else:
            draw_ooze(g, rng, pal, {"kind": "lava", "body": "#d9542b", "accent": "#ffd35a"})
    elif key in ("whisp", "cloudy", "snoozemon", "calamity", "ghostshield", "dust_maiden"):
        S(**{
            "whisp": {"kind": "whisp", "body": "#c9b86a", "accent": "#ffe17a"},
            "cloudy": {"kind": "cloud", "body": "#d4d8e0", "accent": "#7fb5d8"},
            "snoozemon": {"kind": "snooze", "body": "#7f8fc9", "accent": "#f2c14e"},
            "calamity": {"kind": "calamity", "body": "#514a78", "accent": "#e86ba8"},
            "ghostshield": {"kind": "shield_ghost", "body": "#9fb8d0", "accent": "#d9f0ff"},
            "dust_maiden": {"kind": "dust", "body": "#c9a67a", "accent": "#e0b05a"},
        }[key])
    elif key in ("lost_drums", "flying_carpet", "magic_carpet"):
        draw_object_monster(g, rng, pal, {"kind": "drums" if key == "lost_drums" else "carpet",
                                          "body": "#8a4a3a" if key == "lost_drums" else ("#7a3a4a" if key == "flying_carpet" else "#4a3a8a"),
                                          "accent": pal["accent"]})
    elif key in ("butterbat",):
        _bat(g, pal, rng)
    elif key in ("flying_snake",):
        _snake(g, pal, rng)
    else:
        opts = {
            "triglodite": {"body": "#7a6a4a", "skin": "#8fa36a", "beard": True, "beard_color": "#3f3a2e", "weapon": "club", "bare_arms": True, "angry": True, "bald": True},
            "gloat": {"body": "#6f5a3a", "skin": "#8fb06a", "weapon": "dagger", "grin": True, "bald": True, "bare_arms": True},
            "lost_explorer": {"headgear": "pith", "body": "#a68a5c", "weapon": "torch", "beard": True, "skin": "#e2b38c"},
            "wolf_rider": {"headgear": "hood", "hood_color": "#6e7885", "hood_ears": True, "body": "#5f6b78", "skin": "#d9a882", "weapon": "spear", "cape": True, "tail": True, "angry": True, "glow_eyes": True, "eye_color": "#ffd35a"},
            "headless": {"headless": True, "body": "#3d4452", "weapon": "axe", "cape": True, "cape_color": "#6b2f33", "angry": True},
            "twinaxe": {"headgear": "horned", "weapon": "twin_axes", "cape": True, "body": "#7a3d36", "skin": "#d9a17a", "bare_arms": True, "angry": True},
            "cat_knight": {"headgear": "cat_helm", "cat_whiskers": True, "tail": True, "weapon": "sword", "offhand": "shield", "body": "#a8784a", "skin": "#e2b38c", "shield_color": "#7a5a3a", "shield_style": "kite"},
            "barrier_knight": {"headgear": "helmet", "plume": True, "weapon": "sword", "offhand": "shield", "shield_scale": 0.86, "shield_x": -44, "shield_color": "#355a80", "shield_style": "star", "shield_rim": GOLD, "shield_emblem": "#ffe59a", "body": "#4a5a73", "angry": True},
            "eagle_archer": {"headgear": "beak_hood", "weapon": "bow", "body": "#7c6a4a", "feather": "#e9e1cd", "skin": "#d9b18a", "cape": True, "cape_color": "#596a55"},
            "breaker": {"headgear": "helmet", "weapon": "hammer", "bare_arms": True, "body": "#5c4a44", "skin": "#d9a17a", "angry": True, "plume": True, "plume_color": "#8a5a3a"},
            "snakecharmer": {"headgear": "turban", "weapon": "flute", "snake": True, "robe": True, "body": "#b0703e", "sash": "#d9b24e", "skin": "#c9926a"},
            "summitwitch": {"headgear": "wizard", "robe": True, "weapon": "staff", "body": "#4a3f6e", "hat_color": "#3b315e", "sash": "#8fb0c8", "skin": "#e8c3a8", "orb_color": "#bfe8ff", "trim": True},
            "archmage": {"headgear": "wizard", "robe": True, "weapon": "staff", "beard": True, "long_beard": True, "old": True, "body": "#4c4a9a", "hat_color": "#383680", "sash": GOLD, "skin": "#e2b38c", "orb_color": "#ffe38c", "halo": True, "trim": True},
            "acolyte": {"headgear": "hood", "robe": True, "weapon": "dagger", "offhand": "orb", "body": "#4a3a55", "hood_color": "#342a40", "skin": "#d9c0a8", "glow_eyes": True, "orb_color": "#b48ae0", "sash": "#8f6fbf", "trim": True},
            "demon_dwarf": {"headgear": "horned", "horns": True, "beard": True, "long_beard": True, "weapon": "axe", "body": "#6f3a34", "skin": "#b3574a", "angry": True, "bare_arms": True, "horn_color": "#f2d0a0", "glow_eyes": True, "eye_color": "#ffb45a"},
            "mad_dwarf": {"headgear": "helmet", "beard": True, "long_beard": True, "old": True, "beard_color": "#d9d0bc", "weapon": "hammer", "body": "#7a5a3a", "skin": "#d9a17a", "angry": True},
            "dungeonmaster": {"headgear": "horned", "robe": True, "weapon": "staff", "cape": True, "body": "#40305a", "cape_color": "#2a2038", "skin": "#c9a88a", "glow_eyes": True, "eye_color": "#ff7b6a", "orb_color": "#ff8a6a", "horn_color": "#d9c7b0", "sash": "#b48ae0", "trim": True},
            "naughty_imp": {"horns": True, "weapon": "trident", "wings": True, "tail": True, "grin": True, "body": "#8c3f3a", "skin": "#c95a4a", "angry": True, "glow_eyes": True, "eye_color": "#ffe17a", "bare_arms": True, "bald": True},
            "ironbound_warlord": {"headgear": "horned", "plume": True, "cape": True, "weapon": "axe", "body": "#5c3532", "cape_color": "#7d2a2a", "angry": True, "glow_eyes": True, "eye_color": "#ffb45a", "horn_color": "#e0c9a0", "blade": "#b9c2c8", "glow": "#ff9a4a"},
            "astral_archon": {"headgear": "hood", "robe": True, "weapon": "staff", "halo": True, "glow_eyes": True, "eye_color": "#fff2c2", "body": "#5a5fc0", "hood_color": "#44489a", "sash": GOLD, "skin": "#d9c9b0", "orb_color": "#ffe38c", "trim": True, "cape": True, "cape_color": "#3c3f8a"},
            "abyss_sovereign": {"headgear": "crown", "horns": True, "tentacles": True, "cape": True, "robe": True, "glow_eyes": True, "eye_color": "#ff6aa8", "body": "#3f2c5c", "skin": "#7d5a9a", "weapon": "staff", "orb_color": "#e86ba8", "sash": "#8a4d9a", "horn_color": "#d9b8e8"},
            "skeleton": {"skeleton": True, "headgear": "none", "weapon": "sword", "offhand": "shield", "body": "#544e58", "shield_color": "#5a4a3e", "shield_scale": 0.56},
            "wraithguard": {"headgear": "helmet", "ghost_tail": True, "weapon": "spear", "offhand": "shield", "body": "#5b7a94", "helm_color": "#8fb0c4", "glow_eyes": True, "eye_color": "#d9f4ff", "blade": "#cfe8f2", "skin": "#9fb8c9", "cape": True, "cape_color": "#3f5a70"},
            "tok_wraith": {"headgear": "helmet", "ghost_tail": True, "weapon": "spear", "offhand": "shield", "body": "#54708a", "helm_color": "#86a8bc", "glow_eyes": True, "eye_color": "#d9f4ff", "blade": "#cfe8f2", "skin": "#9fb8c9", "cape": True, "cape_color": "#3a5266"},
            "fisher_monger": {"headgear": "souwest", "weapon": "rod", "beard": True, "robe": True, "body": "#4f7a8a", "sash": "#d9b24e", "skin": "#d9a882", "cape": True, "cape_color": "#3a5a66"},
            "triglodite_marauders": {"body": "#7a6a4a", "skin": "#8fa36a", "beard": True, "beard_color": "#3f3a2e", "weapon": "club", "bare_arms": True, "angry": True, "extra_heads": True, "bald": True},
            "fr_silence": {"headgear": "hood", "robe": True, "body": "#7a7468", "hood_color": "#5c564d", "skin": "#d9c4a8", "raised_finger": True, "sash": "#e0d2b4", "trim": True},
            "bloglodyte": {"headgear": "bandana", "band_color": "#d9b24e", "body": "#4f7a6a", "skin": "#6f9a86", "beard": True, "beard_color": "#2f4a44", "weapon": "club", "bare_arms": True, "angry": True, "grin": True},
            "briar_oathkeeper": {"headgear": "crown", "horns": True, "horn_color": "#d9c27a", "weapon": "spear", "offhand": "shield", "body": "#4f7a4a", "skin": "#93a86a", "cape": True, "cape_color": "#7d2a2a", "shield_color": "#4f6a3f", "shield_style": "kite", "angry": True},
            "thornwrit_oracle": {"headgear": "hood", "robe": True, "weapon": "staff", "leafy": True, "offhand": "orb", "body": "#4f7f5a", "hood_color": "#3f3566", "skin": "#d9c0a8", "sash": "#b48ae0", "trim": True, "glow_eyes": True, "eye_color": "#c8f4c1", "orb_color": "#b7e6a8", "cape": True, "cape_color": "#3a3a6a"},
            "ledger_sphinx": {"headgear": "crown", "wings": True, "tail": True, "cat_whiskers": True, "offhand": "book", "robe": True, "body": "#4f4a9a", "hood_color": "#3b3578", "skin": "#e0c08a", "sash": GOLD, "book_color": "#5aa7e8", "glow_eyes": True, "eye_color": "#ffe38c", "trim": True, "cape": True, "cape_color": "#2f3778"},
            "mirage_corsair": {"headgear": "bandana", "band_color": "#e0a458", "weapon": "sword", "cape": True, "cape_color": "#1f4a6a", "body": "#356a94", "skin": "#d9a882", "grin": True, "blade": "#d8e8ef", "guard": GOLD, "sash": "#e0a458"},
            "cinderbrand_reaver": {"headgear": "horned", "horns": True, "plume": True, "plume_color": "#e06c60", "weapon": "twin_axes", "cape": True, "cape_color": "#7a2a2a", "body": "#6a3b36", "skin": "#b98a6a", "angry": True, "glow_eyes": True, "eye_color": "#ffb45a", "horn_color": "#e0c9a0", "blade": "#d9b26a", "glow": "#ff9a4a"},
            "spoils_bombardier": {"headgear": "bandana", "band_color": GOLD, "weapon": "crossbow", "cape": True, "cape_color": "#7a2a2a", "body": "#8a4a3e", "skin": "#d9a882", "grin": True, "sash": "#e0a458", "glow_eyes": True, "eye_color": "#ffe38c"},
            "bastion_justicar": {"headgear": "plume_helm", "plume": True, "plume_color": "#e06c60", "weapon": "sword", "offhand": "shield", "shield_color": "#4f568f", "shield_style": "star", "shield_rim": GOLD, "shield_emblem": "#f0cf7a", "body": "#4f568f", "skin": "#d9b18a", "cape": True, "cape_color": "#3f3566", "angry": True},
            "gilded_thornseer": {"headgear": "hood", "robe": True, "weapon": "staff", "leafy": True, "offhand": "orb", "body": "#4f7a4a", "hood_color": "#3f5a3a", "skin": "#e0c08a", "sash": GOLD, "trim": True, "glow_eyes": True, "eye_color": "#ffe38c", "orb_color": "#ffd76a", "cape": True, "cape_color": "#2f4a3a"},
            "blightroot_behemoth": {"headgear": "none", "bald": True, "horns": True, "horn_color": "#c9d96a", "weapon": "club", "bare_arms": True, "angry": True, "tusks": True, "body": "#4a6238", "skin": "#86a05a", "glow_eyes": True, "eye_color": "#d6d86c", "cape": True, "cape_color": "#2e3a28"},
            "entropy_magister": {"headgear": "hood", "robe": True, "weapon": "staff", "winged_staff": True, "offhand": "orb", "body": "#4f3a78", "hood_color": "#2f2448", "skin": "#c9a88a", "sash": "#8f6fbf", "glow_eyes": True, "eye_color": "#ff8a6a", "orb_color": "#ff8a6a", "trim": True, "cape": True, "cape_color": "#2a1c36"},
            "dread_vanguard": {"headgear": "horned", "horns": True, "weapon": "sword", "offhand": "shield", "shield_style": "kite", "shield_color": "#5c2f2f", "shield_rim": GOLD, "shield_emblem": "#ffb45a", "cape": True, "cape_color": "#3f2a33", "body": "#6a3b42", "skin": "#c9a08a", "angry": True, "glow_eyes": True, "eye_color": "#ffb45a", "horn_color": "#e0c9a0", "blade": "#cfd7dc"},
            "shieldwall_veteran": {"headgear": "helmet", "plume": True, "plume_color": "#e06c60", "weapon": "sword", "offhand": "shield", "shield_scale": 0.86, "shield_x": -44, "shield_color": "#7a3530", "shield_style": "kite", "shield_rim": GOLD, "shield_emblem": "#ffd98a", "body": "#7a3d36", "cape": True, "cape_color": "#4f2a2c", "skin": "#d9a17a", "angry": True},
            "bloodied_champion": {"headgear": "horned", "weapon": "axe", "double_axe": True, "blade": "#d7dfe4", "glow": "#ff7a4a", "cape": True, "cape_color": "#5c1f24", "body": "#6f2f2c", "skin": "#c9926a", "bare_arms": True, "angry": True, "glow_eyes": True, "eye_color": "#ffd35a", "horn_color": "#e8d2aa"},
        }.get(key)
        if opts is None:
            raise ValueError("No monster drawing for " + key)
        H(**opts)
