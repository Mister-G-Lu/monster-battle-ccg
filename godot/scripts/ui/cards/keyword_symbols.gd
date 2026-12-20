extends RefCounted

## Keyword metadata and code-drawn symbols.
##
## Card faces and unit panels show only a compact symbol (plus its value) for
## each keyword. The full name and explanation live in the card/unit detail
## popup, opened by clicking the card (right-click in hand/draft, click in the
## equipment popup) or the unit's "?" button.
##
## Symbols are drawn with basic vector primitives so the project stays
## asset-free and needs no external icon licence.

const KEYWORDS := {
	"melee": {
		"name": "Melee",
		"desc": "Attacks the enemy front unit from the front slot. Deals its value as damage.",
	},
	"ranged": {
		"name": "Ranged",
		"desc": "A back-row unit shoots the enemy back slot, or the front unit if that slot is empty. Deals its value as damage. Aggro redirects it; back-row Stealth avoids it.",
	},
	"magic": {
		"name": "Magic",
		"desc": "Attacks the enemy unit opposite it, or the front-most unit. Deals its value as damage. Ignores Shield; Mshield reduces it; Reflect reduces it and hurts the caster; Silence stops it.",
	},
	"reach": {
		"name": "Reach",
		"desc": "Lets a back-row unit use its Melee attack from the back row.",
	},
	"thrash": {
		"name": "Thrash",
		"desc": "After a melee hit, deals its value as damage to the front-most enemy back-row unit.",
	},
	"trample": {
		"name": "Trample",
		"desc": "After a front-row melee hit, deals its value as damage to every enemy back-row unit.",
	},
	"cleave": {
		"name": "Cleave",
		"desc": "No extra effect in battles yet: armor overflow damage already carries through to HP.",
	},
	"flying": {
		"name": "Flying",
		"desc": "Not active in battles yet.",
	},
	"aggro": {
		"name": "Aggro",
		"desc": "Enemy ranged attacks must target this unit instead of their normal target. If several units have Aggro, the first one in slot order draws the shot.",
	},
	"charge": {
		"name": "Charge",
		"desc": "Gains +value Melee and Ranged strength for its first attack.",
	},
	"counter": {
		"name": "Counter",
		"desc": "When hit by a melee attack, deals half the attacker's damage back to it, rounded up.",
	},
	"thorns": {
		"name": "Thorns",
		"desc": "When hit by a melee attack, deals its value as damage back to the attacker.",
	},
	"reflect": {
		"name": "Reflect",
		"desc": "When hit by magic, reduces the damage by its value and deals that much damage back to the caster.",
	},
	"shield": {
		"name": "Shield",
		"desc": "Reduces incoming melee and ranged damage by its value.",
	},
	"mshield": {
		"name": "Mshield",
		"desc": "Reduces incoming magic damage by its value.",
	},
	"breaker": {
		"name": "Breaker",
		"desc": "Melee and ranged attacks deal 1.5x damage to armor.",
	},
	"drain_crystal": {
		"name": "Drain Crystal",
		"desc": "Gains +1 extra crystal when it kills an enemy.",
	},
	"disease": {
		"name": "Disease",
		"desc": "Melee and ranged hits apply Diseased for 2 rounds. Diseased units get -1 Melee, Ranged and Magic strength.",
	},
	"disease_all": {
		"name": "Disease All",
		"desc": "Applies Diseased for 2 rounds to every enemy unit.",
	},
	"demoralize": {
		"name": "Demoralize",
		"desc": "Enemy units get -value Melee and Ranged strength this round.",
	},
	"antimagic": {
		"name": "Antimagic",
		"desc": "Enemy units get -value Magic strength this round.",
	},
	"rally": {
		"name": "Rally",
		"desc": "Allied units get +value Melee and Ranged strength this round.",
	},
	"stealth": {
		"name": "Stealth",
		"desc": "Back-row Stealth cannot be targeted by ranged attacks.",
	},
	"regenerate": {
		"name": "Regenerate",
		"desc": "Survives a lethal hit at 1 HP once per battle.",
	},
	"immunity": {
		"name": "Immunity",
		"desc": "Cannot be targeted by enemy consume cards or affected by Silence, Demoralize, Antimagic, or Disease.",
	},
	"cautious": {
		"name": "Cautious",
		"desc": "This unit's Thorns and Counter do not trigger this round.",
	},
	"boost": {
		"name": "Boost",
		"desc": "Adds its value to the equipped unit's armor.",
	},
	"heal": {
		"name": "Heal",
		"desc": "Heals the target unit by its value HP.",
	},
	"heal_all": {
		"name": "Heal All",
		"desc": "Heals every unit on the target's side by its value HP.",
	},
	"damage": {
		"name": "Damage",
		"desc": "Deals its value as damage to the target unit.",
	},
	"damage_all": {
		"name": "Damage All",
		"desc": "Deals its value as damage to every unit on the target's side.",
	},
	"destroy": {
		"name": "Destroy",
		"desc": "Destroys the target's armor and removes its equipment.",
	},
	"disarm": {
		"name": "Disarm",
		"desc": "On a hit, destroys the target's armor and removes its equipment.",
	},
	"silence": {
		"name": "Silence",
		"desc": "Applies Silenced to every enemy unit for 1 round. Silenced units cannot use magic attacks.",
	},
	"entangle": {
		"name": "Entangle",
		"desc": "50% chance to apply Entangled to the target for 1 round. Entangled units cannot attack.",
	},
	"swap": {
		"name": "Swap",
		"desc": "Swaps the target side's front unit with a random back-row unit.",
	},
	"unsummon": {
		"name": "Unsummon",
		"desc": "Returns the target unit to its owner's monster deck.",
	},
	"crystal": {
		"name": "Crystal",
		"desc": "Gain its value crystals.",
	},
	"draft": {
		"name": "Draft",
		"desc": "Gain its value crystals (same as Crystal in battle).",
	},
	"chance": {
		"name": "Chance",
		"desc": "Deals a random hit to a random enemy unit: 70% to 130% of its value as damage.",
	},
}

const STATUS_INFO := {
	"entangled": {"name": "Entangled", "desc": "Cannot attack."},
	"silenced": {"name": "Silenced", "desc": "Cannot use magic attacks."},
	"diseased": {"name": "Diseased", "desc": "Diseased for 2 rounds: -1 Melee, Ranged and Magic strength."},  # dup-ok: status metadata rows share one shape
	"rallied": {"name": "Rallied", "desc": "+value Melee and Ranged strength this round."},
	"demoralized": {"name": "Demoralized", "desc": "-value Melee and Ranged strength this round."},
	"antimagicd": {"name": "Antimagic", "desc": "-value Magic strength this round."},
	"charged": {"name": "Charged", "desc": "+value Melee and Ranged strength for this attack."},
	"cautious": {"name": "Cautious", "desc": "This unit's Thorns and Counter do not trigger this round."},
	"painted": {"name": "Painted", "desc": "Not active in battles yet."},
}

const VALUE_STATUSES := ["rallied", "demoralized", "antimagicd", "charged"]

## Keywords the engine only reads from consume-card powers.
const CONSUME_ONLY := [
	"heal", "heal_all", "silence", "entangle", "swap", "chance", "draft",
	"destroy", "unsummon", "damage", "damage_all", "disease_all",
]

## Keywords the engine only reads from a deployed unit's merged powers.
const UNIT_ONLY := [
	"melee", "ranged", "magic", "reach", "thrash", "trample", "aggro", "charge",
	"counter", "thorns", "reflect", "shield", "mshield", "drain_crystal",
	"demoralize", "antimagic", "rally", "stealth", "regenerate", "immunity", "cautious",
]

## Keywords with no battle effect in the current engine.
const INACTIVE := ["cleave", "flying"]

## Keywords whose value is ignored by the engine (presence is enough).
const NON_SCALING := [
	"counter", "breaker", "drain_crystal", "aggro", "reach", "stealth",
	"regenerate", "immunity", "cautious", "disarm", "silence", "entangle", "swap",
	"disease", "cleave", "flying", "disease_all", "destroy", "unsummon",
]

const STATUS_ICONS := {
	"entangled": "entangle",
	"silenced": "silence",
	"diseased": "disease",
	"rallied": "rally",
	"demoralized": "demoralize",
	"antimagicd": "antimagic",
	"charged": "charge",
	"cautious": "cautious",
	"painted": "chance",
}


static func has_keyword(keyword: String) -> bool:
	return KEYWORDS.has(keyword) or STATUS_INFO.has(keyword)


static func display_name(keyword: String) -> String:
	if KEYWORDS.has(keyword):
		return str(KEYWORDS[keyword].get("name", keyword.capitalize()))
	if STATUS_INFO.has(keyword):
		return str(STATUS_INFO[keyword].get("name", keyword.capitalize()))
	return keyword.replace("_", " ").capitalize()


## Whether the keyword does anything on the given card type. "unit" means a
## deployed monster with its attached item merged in; "" is the generic
## default used by tests and fallback callers.
static func is_active(keyword: String, card_type: String = "", has_item: bool = false) -> bool:
	if keyword in INACTIVE:
		return false
	if card_type.is_empty():
		return true
	if card_type == "unit":
		if keyword == "crystal":
			return false
		if keyword == "boost":
			return has_item
		if keyword in CONSUME_ONLY:
			return false
		return true
	if keyword == "crystal":
		return true
	if keyword == "boost":
		return card_type != "consume"
	if keyword == "breaker":
		return card_type != "consume"
	if keyword in CONSUME_ONLY:
		return card_type == "consume"
	if keyword in UNIT_ONLY:
		return card_type != "consume"
	return true


## Whether the number beside the symbol is meaningful for this card type.
static func uses_value(keyword: String, card_type: String = "", has_item: bool = false) -> bool:
	if STATUS_INFO.has(keyword):
		return keyword in VALUE_STATUSES
	if not KEYWORDS.has(keyword):
		return true
	if keyword in NON_SCALING:
		return false
	if keyword == "crystal":
		return card_type != "unit"
	return is_active(keyword, card_type, has_item)


static func explanation(
	keyword: String,
	card_type: String = "",
	has_item: bool = false,
	lone_crystal: bool = false
) -> String:
	if STATUS_INFO.has(keyword):
		return str(STATUS_INFO[keyword].get("desc", ""))
	if not KEYWORDS.has(keyword):
		return "No description available."
	if keyword in INACTIVE:
		if keyword == "cleave":
			return str(KEYWORDS[keyword].get("desc", ""))
		return "Not active in battles yet."
	if keyword == "crystal":
		if card_type == "unit":
			return "No effect while equipped or on the board; adds its value crystals if the card is sacrificed from hand."
		if card_type == "consume":
			if lone_crystal:
				return "Cannot be cast. Sacrificing this card gives its value extra crystals."
			return "Gain its value crystals when cast."
		return "Adds its value to the crystals gained when this card is sacrificed from hand."
	if keyword == "boost":
		if card_type == "consume":
			return "Not active on this card type yet."
		if card_type == "monster" or (card_type == "unit" and not has_item):
			return "Adds its value to armor once this unit is equipped with an item."
		return "Adds its value to the equipped unit's armor."
	if keyword == "disarm" and card_type == "consume":
		return "Destroys the target's armor and removes its equipment."
	if keyword == "disease" and card_type == "consume":
		return "Applies Diseased for 2 rounds: the target gets -1 Melee, Ranged and Magic strength."
	if not is_active(keyword, card_type, has_item):
		return "Not active on this card type yet."
	return str(KEYWORDS[keyword].get("desc", ""))


## Merge monster + item power lists by name, preserving first-seen order.
static func merge_powers(card: Dictionary, item: Dictionary = {}) -> Array:
	var order: Array[String] = []
	var totals: Dictionary = {}
	for source in [card, item]:
		for power in source.get("power_list", []):
			if not power is Dictionary:
				continue
			var pname := str(power.get("name", ""))
			if pname.is_empty():
				continue
			if not totals.has(pname):
				order.append(pname)
				totals[pname] = 0
			totals[pname] = int(totals[pname]) + int(power.get("value", 0))
	var result: Array = []
	for pname in order:
		result.append({"name": pname, "value": int(totals[pname])})
	return result


## Normalize status data into display rows. Only value statuses keep a
## numeric value; other statuses show their symbol alone.
static func status_items(statuses: Dictionary) -> Array:
	var items: Array = []
	for name in statuses:
		var value := 0
		var entry = statuses[name]
		if entry is Dictionary and str(name) in VALUE_STATUSES:
			value = int(entry.get("value", 0))
		items.append({"name": str(name), "value": value})
	return items


static func icon_key(keyword: String) -> String:
	return str(STATUS_ICONS.get(keyword, keyword))


static func draw_icon(canvas: CanvasItem, keyword: String, center: Vector2, radius: float, color: Color) -> void:
	if radius <= 0.0:
		return
	var key := icon_key(keyword)
	match key:
		"melee":
			_line(canvas, center, radius, [Vector2(-0.12, 0.12), Vector2(0.55, -0.55)], color, 0.24)
			_line(canvas, center, radius, [Vector2(0.42, -0.42), Vector2(0.68, -0.68)], color, 0.12)
			_line(canvas, center, radius, [Vector2(-0.4, 0.02), Vector2(0.02, 0.44)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.2, 0.2), Vector2(-0.55, 0.55)], color, 0.16)
			_dot(canvas, center, radius, -0.58, 0.58, 0.1, color)
		"ranged":
			canvas.draw_arc(_pt(center, radius, -0.35, 0.0), radius * 0.7, -1.0, 1.0, 20, color, maxf(1.4, radius * 0.16), true)
			_line(canvas, center, radius, [Vector2(0.03, -0.59), Vector2(0.03, 0.59)], color, 0.1)
			_line(canvas, center, radius, [Vector2(-0.45, 0.0), Vector2(0.55, 0.0)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.35, -0.18), Vector2(0.55, 0.0), Vector2(0.35, 0.18)], color, 0.14)
		"magic":
			_star(canvas, center, radius, 4, 0.2, 0.72, color)
			_dot(canvas, center, radius, 0.48, -0.48, 0.1, color)
		"reach":
			_line(canvas, center, radius, [Vector2(-0.6, 0.6), Vector2(0.45, -0.45)], color, 0.14)
			_poly(canvas, center, radius, [Vector2(0.68, -0.68), Vector2(0.24, -0.5), Vector2(0.5, -0.24)], color)
			_line(canvas, center, radius, [Vector2(-0.52, 0.2), Vector2(-0.2, 0.52)], color, 0.12)
		"thrash":
			_line(canvas, center, radius, [Vector2(-0.62, 0.3), Vector2(-0.12, -0.2)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.38, 0.58), Vector2(0.12, 0.08)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.14, 0.86), Vector2(0.36, 0.36)], color, 0.16)
		"trample":
			_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.0, 0.22)], color, 0.2)
			_poly(canvas, center, radius, [Vector2(-0.36, 0.08), Vector2(0.36, 0.08), Vector2(0.0, 0.52)], color)
			_line(canvas, center, radius, [Vector2(-0.62, 0.66), Vector2(-0.28, 0.66)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.28, 0.66), Vector2(0.62, 0.66)], color, 0.14)
		"cleave":
			_line(canvas, center, radius, [Vector2(-0.55, 0.55), Vector2(0.3, -0.3)], color, 0.14)
			_poly(canvas, center, radius, [Vector2(0.08, -0.62), Vector2(0.62, -0.62), Vector2(0.74, -0.12), Vector2(0.48, 0.14), Vector2(0.32, -0.14), Vector2(0.42, -0.36), Vector2(0.12, -0.36)], color)
		"flying":
			_line(canvas, center, radius, [Vector2(-0.62, 0.32), Vector2(-0.3, -0.16), Vector2(0.1, -0.46), Vector2(0.58, -0.56)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.46, 0.5), Vector2(-0.1, 0.04), Vector2(0.3, -0.2), Vector2(0.66, -0.26)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.26, 0.66), Vector2(0.06, 0.26), Vector2(0.4, 0.06), Vector2(0.7, 0.04)], color, 0.14)
		"aggro":
			_ring(canvas, center, radius, 0.0, 0.0, 0.55, color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.82, 0.0), Vector2(-0.34, 0.0)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.34, 0.0), Vector2(0.82, 0.0)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.0, -0.82), Vector2(0.0, -0.34)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.0, 0.34), Vector2(0.0, 0.82)], color, 0.14)
			_dot(canvas, center, radius, 0.0, 0.0, 0.12, color)
		"charge":
			_poly(canvas, center, radius, [Vector2(0.16, -0.76), Vector2(-0.46, 0.06), Vector2(-0.06, 0.06), Vector2(-0.2, 0.76), Vector2(0.46, -0.1), Vector2(0.06, -0.1)], color)
		"counter":
			canvas.draw_arc(center, radius * 0.55, -0.6, 4.0, 24, color, maxf(1.4, radius * 0.16), true)
			_poly(canvas, center, radius, [Vector2(-0.15, -0.6), Vector2(-0.5, -0.56), Vector2(-0.24, -0.28)], color)
		"thorns":
			_star(canvas, center, radius, 8, 0.3, 0.72, color)
		"reflect":
			_line(canvas, center, radius, [Vector2(0.16, -0.68), Vector2(0.16, 0.68)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.66, 0.46), Vector2(0.08, 0.0), Vector2(-0.66, -0.46)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.42, -0.46), Vector2(-0.66, -0.46), Vector2(-0.66, -0.22)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.42, 0.46), Vector2(-0.66, 0.46), Vector2(-0.66, 0.22)], color, 0.14)
		"shield":
			_shield(canvas, center, radius, color)
		"mshield":
			_shield(canvas, center, radius, color)
			_star(canvas, center, radius, 4, 0.1, 0.32, color)
		"breaker":
			_line(canvas, center, radius, [Vector2(-0.52, 0.56), Vector2(0.12, -0.08)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.04, -0.46), Vector2(0.54, -0.04)], color, 0.34)
		"drain_crystal":
			_gem(canvas, center, radius, color)
			_line(canvas, center, radius, [Vector2(0.42, 0.2), Vector2(0.42, 0.62)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.22, 0.42), Vector2(0.62, 0.42)], color, 0.14)
		"disease":
			_virus(canvas, center, radius, 0.0, 0.0, 0.46, color)
		"disease_all":
			_virus(canvas, center, radius, -0.42, 0.32, 0.26, color)
			_virus(canvas, center, radius, 0.42, 0.32, 0.26, color)
			_virus(canvas, center, radius, 0.0, -0.38, 0.26, color)
		"demoralize":
			_line(canvas, center, radius, [Vector2(-0.52, -0.38), Vector2(0.0, 0.04), Vector2(0.52, -0.38)], color, 0.18)
			_line(canvas, center, radius, [Vector2(-0.52, 0.08), Vector2(0.0, 0.5), Vector2(0.52, 0.08)], color, 0.18)
		"antimagic":
			_star(canvas, center, radius, 4, 0.2, 0.66, color)
			_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"rally":
			_line(canvas, center, radius, [Vector2(-0.36, -0.68), Vector2(-0.36, 0.68)], color, 0.14)
			_poly(canvas, center, radius, [Vector2(-0.36, -0.62), Vector2(0.58, -0.4), Vector2(-0.36, -0.1)], color)
		"stealth":
			_eye(canvas, center, radius, color)
			_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"regenerate":
			_line(canvas, center, radius, [Vector2(-0.5, 0.05), Vector2(-0.5, -0.25), Vector2(-0.3, -0.45), Vector2(-0.1, -0.4), Vector2(0.0, -0.25), Vector2(0.1, -0.4), Vector2(0.3, -0.45), Vector2(0.5, -0.25), Vector2(0.5, 0.05), Vector2(0.0, 0.65), Vector2(-0.5, 0.05)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.0, -0.2), Vector2(0.0, 0.26)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.23, 0.03), Vector2(0.23, 0.03)], color, 0.14)
		"immunity":
			_ring(canvas, center, radius, 0.0, 0.0, 0.6, color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.34, 0.0), Vector2(-0.1, 0.28), Vector2(0.4, -0.3)], color, 0.2)
		"cautious":
			_eye(canvas, center, radius, color)
		"boost":
			_shield(canvas, center, radius, color)
			_line(canvas, center, radius, [Vector2(0.0, -0.28), Vector2(0.0, 0.28)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.28, 0.0), Vector2(0.28, 0.0)], color, 0.14)
		"heal":
			_plus(canvas, center, radius, 0.0, 0.0, 0.62, color, 0.26)
		"heal_all":
			_plus(canvas, center, radius, 0.0, 0.0, 0.36, color, 0.18)
			_plus(canvas, center, radius, -0.56, 0.42, 0.2, color, 0.12)
			_plus(canvas, center, radius, 0.56, 0.42, 0.2, color, 0.12)
		"damage":
			_star(canvas, center, radius, 8, 0.3, 0.72, color)
		"damage_all":
			_star(canvas, center, radius, 6, 0.12, 0.3, color, -0.42, 0.32)
			_star(canvas, center, radius, 6, 0.12, 0.3, color, 0.42, 0.32)
			_star(canvas, center, radius, 6, 0.12, 0.3, color, 0.0, -0.38)
		"destroy":
			_shield(canvas, center, radius, color)
			_line(canvas, center, radius, [Vector2(-0.28, -0.22), Vector2(0.28, 0.32)], color, 0.16)
			_line(canvas, center, radius, [Vector2(0.28, -0.22), Vector2(-0.28, 0.32)], color, 0.16)
		"silence":
			_poly(canvas, center, radius, [Vector2(-0.62, -0.2), Vector2(-0.32, -0.2), Vector2(-0.06, -0.5), Vector2(-0.06, 0.5), Vector2(-0.32, 0.2), Vector2(-0.62, 0.2)], color)
			canvas.draw_arc(_pt(center, radius, -0.04, 0.0), radius * 0.34, -0.85, 0.85, 16, color, maxf(1.4, radius * 0.14), true)
			_line(canvas, center, radius, [Vector2(-0.66, 0.66), Vector2(0.66, -0.66)], color, 0.18)
		"entangle":
			_ellipse(canvas, center, radius, -0.24, 0.2, 0.46, 0.24, -0.7, color, 0.14)
			_ellipse(canvas, center, radius, 0.24, -0.2, 0.46, 0.24, -0.7, color, 0.14)
		"swap":
			_line(canvas, center, radius, [Vector2(-0.56, -0.26), Vector2(0.56, -0.26)], color, 0.16)
			_line(canvas, center, radius, [Vector2(0.34, -0.48), Vector2(0.56, -0.26), Vector2(0.34, -0.04)], color, 0.16)
			_line(canvas, center, radius, [Vector2(0.56, 0.26), Vector2(-0.56, 0.26)], color, 0.16)
			_line(canvas, center, radius, [Vector2(-0.34, 0.04), Vector2(-0.56, 0.26), Vector2(-0.34, 0.48)], color, 0.16)
		"unsummon":
			_line(canvas, center, radius, [Vector2(-0.52, 0.18), Vector2(-0.52, 0.62), Vector2(0.52, 0.62), Vector2(0.52, 0.18)], color, 0.14)
			_line(canvas, center, radius, [Vector2(0.0, 0.36), Vector2(0.0, -0.5)], color, 0.18)
			_poly(canvas, center, radius, [Vector2(-0.32, -0.28), Vector2(0.32, -0.28), Vector2(0.0, -0.68)], color)
		"crystal":
			_gem(canvas, center, radius, color)
		"draft":
			_line(canvas, center, radius, [Vector2(-0.56, -0.44), Vector2(0.24, -0.44), Vector2(0.24, 0.56), Vector2(-0.56, 0.56), Vector2(-0.56, -0.44)], color, 0.14)
			_line(canvas, center, radius, [Vector2(-0.26, -0.62), Vector2(0.56, -0.62), Vector2(0.56, 0.38), Vector2(0.24, 0.38)], color, 0.14)
		"chance":
			_line(canvas, center, radius, [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5), Vector2(-0.5, -0.5)], color, 0.14)
			_dot(canvas, center, radius, -0.24, -0.24, 0.1, color)
			_dot(canvas, center, radius, 0.24, 0.24, 0.1, color)
			_dot(canvas, center, radius, 0.0, 0.0, 0.1, color)
		_:
			_ring(canvas, center, radius, 0.0, 0.0, 0.55, color, 0.14)
			_dot(canvas, center, radius, 0.0, 0.0, 0.12, color)


# --------------------------------------------------------------- draw helpers

static func _pt(center: Vector2, radius: float, x: float, y: float) -> Vector2:
	return center + Vector2(x, y) * radius


static func _line(canvas: CanvasItem, center: Vector2, radius: float, points: Array, color: Color, width: float = 0.16) -> void:
	var out := PackedVector2Array()
	for point in points:
		out.append(_pt(center, radius, point.x, point.y))
	canvas.draw_polyline(out, color, maxf(1.4, radius * width), true)


static func _poly(canvas: CanvasItem, center: Vector2, radius: float, points: Array, color: Color) -> void:
	var out := PackedVector2Array()
	for point in points:
		out.append(_pt(center, radius, point.x, point.y))
	canvas.draw_colored_polygon(out, color)


static func _dot(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, dot_radius: float, color: Color) -> void:
	canvas.draw_circle(_pt(center, radius, x, y), maxf(1.0, radius * dot_radius), color)


static func _ring(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, ring_radius: float, color: Color, width: float = 0.14) -> void:
	canvas.draw_arc(_pt(center, radius, x, y), radius * ring_radius, 0.0, TAU, 24, color, maxf(1.4, radius * width), true)


static func _star(canvas: CanvasItem, center: Vector2, radius: float, points: int, inner: float, outer: float, color: Color, offset_x: float = 0.0, offset_y: float = 0.0) -> void:
	var out := PackedVector2Array()
	for index in range(points * 2):
		var angle := -PI * 0.5 + float(index) * PI / float(points)
		var reach := outer if index % 2 == 0 else inner
		out.append(_pt(center, radius, offset_x + cos(angle) * reach, offset_y + sin(angle) * reach))
	canvas.draw_colored_polygon(out, color)


static func _plus(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, size: float, color: Color, width: float = 0.2) -> void:
	_line(canvas, center, radius, [Vector2(x, y - size), Vector2(x, y + size)], color, width)
	_line(canvas, center, radius, [Vector2(x - size, y), Vector2(x + size, y)], color, width)


static func _shield(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_line(canvas, center, radius, [Vector2(0.0, -0.7), Vector2(0.56, -0.44), Vector2(0.56, 0.06), Vector2(0.3, 0.46), Vector2(0.0, 0.7), Vector2(-0.3, 0.46), Vector2(-0.56, 0.06), Vector2(-0.56, -0.44), Vector2(0.0, -0.7)], color, 0.16)


static func _eye(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_line(canvas, center, radius, [Vector2(-0.7, 0.0), Vector2(-0.32, -0.34), Vector2(0.32, -0.34), Vector2(0.7, 0.0), Vector2(0.32, 0.34), Vector2(-0.32, 0.34), Vector2(-0.7, 0.0)], color, 0.14)
	_dot(canvas, center, radius, 0.0, 0.0, 0.18, color)


static func _gem(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.5, -0.16), Vector2(0.3, 0.56), Vector2(-0.3, 0.56), Vector2(-0.5, -0.16), Vector2(0.0, -0.68)], color, 0.14)
	_line(canvas, center, radius, [Vector2(-0.5, -0.16), Vector2(0.5, -0.16)], color, 0.1)
	_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(-0.18, 0.56)], color, 0.1)
	_line(canvas, center, radius, [Vector2(0.0, -0.68), Vector2(0.18, 0.56)], color, 0.1)


static func _virus(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, size: float, color: Color) -> void:
	_ring(canvas, center, radius, x, y, size, color, 0.14)
	for index in range(6):
		var angle := float(index) * TAU / 6.0
		var inner := Vector2(x + cos(angle) * size, y + sin(angle) * size)
		var outer := Vector2(x + cos(angle) * size * 1.45, y + sin(angle) * size * 1.45)
		_line(canvas, center, radius, [inner, outer], color, 0.12)
	_dot(canvas, center, radius, x - size * 0.3, y - size * 0.2, size * 0.16, color)
	_dot(canvas, center, radius, x + size * 0.3, y + size * 0.2, size * 0.16, color)


static func _ellipse(canvas: CanvasItem, center: Vector2, radius: float, x: float, y: float, rx: float, ry: float, rotation: float, color: Color, width: float = 0.14) -> void:
	var out := PackedVector2Array()
	for index in range(25):
		var angle := float(index) * TAU / 24.0
		var local := Vector2(cos(angle) * rx, sin(angle) * ry).rotated(rotation)
		out.append(_pt(center, radius, x + local.x, y + local.y))
	canvas.draw_polyline(out, color, maxf(1.4, radius * width), true)
