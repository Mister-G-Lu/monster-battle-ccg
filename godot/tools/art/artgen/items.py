"""Item key dispatch: every equipment, armor and consume art key."""
from __future__ import annotations

from . import items_magic as magic
from . import items_weapons as weapons
from . import items_armor as armor
from . import items_gems as gems
from .common import GOLD, STEEL


def draw_item(g, pal, rng, key):
    if key in ("short_sword", "long_sword", "excalibur", "toxic_blade", "twilight"):
        opts = {
            "short_sword": {"length": 0.82},
            "long_sword": {"length": 1.12},
            "excalibur": {"blade": "#f2d67a", "guard": GOLD, "gem": "#6bc6e8", "glow": "#ffe9a0", "rays": True, "stars": True, "spark": GOLD},
            "toxic_blade": {"blade": "#b8d98a", "guard": "#6f8f4a", "gem": "#9fe06a", "glow": "#9fe06a", "bubbles": True, "spark": "#c8f08a"},
            "twilight": {"blade": "#9a8fe0", "guard": "#d9c7f2", "gem": "#f2c6ef", "glow": "#b49ae8", "stars": True, "spark": "#e6d4ff", "rot": 20},
        }[key]
        weapons.weapon_sword(g, pal, rng, opts)
        return
    if key in ("throwing_knife", "ceremonial_knife", "poison_dagger"):
        opts = {
            "throwing_knife": {"short": True, "length": 0.62, "ring_pommel": True, "rot": 28},
            "ceremonial_knife": {"short": True, "length": 0.68, "blade": "#e8dcc0", "guard": GOLD, "gem": "#d95a5a", "glow": "#ffb0a0", "ribbon": "#b73545"},
            "poison_dagger": {"short": True, "length": 0.64, "blade": "#b8d98a", "guard": "#6f8f4a", "gem": "#9fe06a", "glow": "#9fe06a", "bubbles": True, "spark": "#c8f08a"},
        }[key]
        weapons.weapon_sword(g, pal, rng, opts)
        return
    if key in ("short_bow", "hunters_bow", "heralds_bow", "poison_shot", "crossbow", "molten_crossbow"):
        opts = {
            "short_bow": {"wood": "#a47647"},
            "hunters_bow": {"wood": "#7a5a3a", "feather": "#8fb07a"},
            "heralds_bow": {"wood": "#c9a25a", "wings": True, "rings": True, "stars": True},
            "poison_shot": {"wood": "#6f7f4a", "drip": "#8fd95a", "glow": "#7dbb4e"},
            "crossbow": {"crossbow": True, "wood": "#8b623d"},
            "molten_crossbow": {"crossbow": True, "wood": "#5a3a2e", "metal": "#8a5a4a", "glow": "#ff8a3e", "embers": True},
        }[key]
        weapons.weapon_bow(g, pal, rng, opts)
        return
    if key in ("oak_staff", "ebony_staff", "combat_staff", "heal_staff", "staff_of_flight"):
        opts = {
            "oak_staff": {"orb_color": "#8fc57a", "leafy": True},
            "ebony_staff": {"shaft": "#3a2c3f", "orb_color": "#b48ae0", "glow": "#7a5bd6", "stars": True},
            "combat_staff": {"shaft": "#7a5a3a", "combat": True},
            "heal_staff": {"shaft": "#8b6a45", "orb_color": "#8fd9a8", "glow": "#8fd9a8", "rings": True, "stars": True, "spark": "#d8f7c9"},
            "staff_of_flight": {"shaft": "#b8c4d0", "orb_color": "#cfe8ff", "winged": True, "feathers": True, "glow": "#9fc8e8", "rings": True},
        }[key]
        weapons.weapon_staff(g, pal, rng, opts)
        return
    if key == "battle_axe":
        weapons.weapon_axe(g, pal, rng, {"double": True, "runes": True, "long": True, "sparks": True})
        return
    if key == "hammer":
        weapons.weapon_hammer(g, pal, rng, {})
        return
    if key in ("long_spear", "obsidian_spear"):
        opts = {"long_spear": {}, "obsidian_spear": {"blade": "#5d4d78", "glow": "#b48ae0", "stars": True}}[key]
        weapons.weapon_spear(g, pal, rng, opts)
        return
    if key in ("shield", "mirror_shield", "captains_shield", "medusa_shield", "protector"):
        opts = {
            "shield": {"style": "kite", "color": "#8a5a3a", "rim": STEEL, "emblem": GOLD},
            "mirror_shield": {"style": "mirror", "color": "#9fc3d4", "rim": "#e8f3f8", "emblem": "#dff6ff"},
            "captains_shield": {"style": "star", "color": "#315a80", "rim": GOLD, "emblem": "#f2c14e", "stars": True},
            "medusa_shield": {"style": "medusa", "color": "#4f6b55", "rim": GOLD, "emblem": "#d7e37a", "snakes": True},
            "protector": {"style": "kite", "color": "#3d5380", "rim": GOLD, "emblem": "#ffe59a", "wings": True, "stars": True},
        }[key]
        weapons.item_shield(g, pal, rng, opts)
        return
    if key in ("plain_clothes", "thief_cloak", "fur_armor", "leather_armor", "chain_mail", "monk_armor",
               "spiked_armor", "rock_armor", "armor_of_darkness", "infectious_armor", "repair_plate",
               "trophy_plate"):
        style = {
            "plain_clothes": "plain", "thief_cloak": "thief", "fur_armor": "fur", "leather_armor": "leather",
            "chain_mail": "chain", "monk_armor": "monk", "spiked_armor": "spiked", "rock_armor": "rock",
            "armor_of_darkness": "darkness", "infectious_armor": "infectious", "repair_plate": "repair",
            "trophy_plate": "trophy",
        }[key]
        armor.item_armor(g, pal, rng, {"style": style})
        return
    if key in ("metal_cap", "feather_cap", "spiked_helmet", "ferocious_mask", "light_tiara", "battle_tiara"):
        style = {
            "metal_cap": "cap", "feather_cap": "feather", "spiked_helmet": "spiked",
            "ferocious_mask": "mask", "light_tiara": "light", "battle_tiara": "battle",
        }[key]
        armor.item_headgear(g, pal, rng, {"style": style})
        return
    if key == "spiked_leggings":
        armor.item_legs(g, pal, rng, {})
        return
    if key in ("violent_boots", "light_shoes", "lucky_shoes"):
        armor.item_boots(g, pal, rng, {"style": {"violent_boots": "violent", "light_shoes": "light", "lucky_shoes": "lucky"}[key]})
        return
    if key in ("heavy_gloves", "unused_gloves6", "fighting_gloves", "stalagmite_gloves"):
        gems.item_gloves(g, pal, rng, {"style": {"heavy_gloves": "heavy", "unused_gloves6": "unused",
                                                "fighting_gloves": "fighting", "stalagmite_gloves": "stalagmite"}[key]})
        return
    if key in ("sight_bracers", "ranged_barcers", "wooden_bracers"):
        gems.item_bracer(g, pal, rng, {"style": {"sight_bracers": "sight", "ranged_barcers": "ranged", "wooden_bracers": "wood"}[key]})
        return
    if key in ("ring_of_poison", "balance_ring", "ring_of_mages"):
        gems.item_ring(g, pal, rng, {"style": {"ring_of_poison": "poison", "balance_ring": "balance", "ring_of_mages": "mages"}[key]})
        return
    if key in ("pendant_of_courage", "pendant_of_disease"):
        gems.item_pendant(g, pal, rng, {"style": "courage" if key == "pendant_of_courage" else "disease"})
        return
    if key == "horn_of_ages":
        gems.item_horn(g, pal, rng, {})
        return
    if key == "healing_flute":
        gems.item_flute(g, pal, rng, {})
        return
    if key in ("healing_vial", "potion", "elixir_all", "brittle_ointment", "dragons_blood", "dragons_tear"):
        opts = {
            "healing_vial": {"style": "heal", "liquid": "#e35d5a"},
            "potion": {"style": "round", "liquid": "#4fc2a8"},
            "elixir_all": {"style": "elixir"},
            "brittle_ointment": {"style": "ointment"},
            "dragons_blood": {"style": "blood"},
            "dragons_tear": {"style": "tear"},
        }[key]
        magic.item_potion(g, pal, rng, opts)
        return
    if key in ("bomb", "wolf_bombs"):
        magic.item_bomb(g, pal, rng, {"wolf": key == "wolf_bombs"})
        return
    if key == "boomerang":
        magic.item_boomerang(g, pal, rng, {})
        return
    if key == "shuriken":
        magic.item_shuriken(g, pal, rng, {})
        return
    if key in ("soothing_music", "rejuvenating_sound"):
        magic.item_music(g, pal, rng, {"style": "soothing" if key == "soothing_music" else "rejuvenating"})
        return
    raise ValueError("No item drawing for " + key)
