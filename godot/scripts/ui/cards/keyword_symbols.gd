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

const KeywordIconDrawer = preload("res://scripts/ui/cards/keyword_icon_drawer.gd")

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
	"fear": {
		"name": "Fear",
		"desc": "Once per battle, when this unit's Melee attack leaves its target alive, swaps the enemy front unit with their lowest-HP back-row unit (earliest slot on ties).",
	},
	"spoils": {
		"name": "Spoils",
		"desc": "When you sacrifice a card during preparation, each unit with Spoils deals 1 damage to the enemy front unit.",
	},
	"onslaught": {
		"name": "Onslaught",
		"desc": "Once per round, when this unit's Melee attack kills its target, it immediately attacks the enemy front unit again with Melee.",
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
		"desc": "Melee and ranged hits apply Diseased for 2 rounds. Diseased units get -1 Melee, Ranged and Magic strength and cannot activate Demoralize while Diseased; active Demoralize stays. Heal or Heal All removes Disease first.",
	},
	"disease_all": {
		"name": "Disease All",
		"desc": "Applies Diseased for 2 rounds to every enemy unit. Diseased units get -1 Melee, Ranged and Magic strength and cannot activate Demoralize while Diseased; active Demoralize stays. Heal or Heal All removes Disease first.",
	},
	"demoralize": {
		"name": "Demoralize",
		"desc": "Activates when this unit's side attacks: enemy units get -value Melee and Ranged strength until that side's next attack. A Diseased unit cannot activate Demoralize while Diseased; Disease does not end an active Demoralize.",
	},
	"antimagic": {
		"name": "Antimagic",
		"desc": "Enemy units get -value Magic strength this round.",
	},
	"rally": {
		"name": "Rally",
		"desc": "Activates when this unit's side attacks: allied units get +value Melee and Ranged strength until that side's next attack.",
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
	"decay": {
		"name": "Decay",
		"desc": "Destroyed after X turns. Counts down at the start of its controller's turn while equipped.",
	},
	"heal": {
		"name": "Heal",
		"desc": "Heals the target unit by its value HP, but removes Disease from it first.",
	},
	"heal_all": {
		"name": "Heal All",
		"desc": "Heals every unit on the target's side by its value HP, but removes Disease from each unit first.",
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
	"hexed": {
		"name": "Hexed",
		"desc": "Magic attacks deal double damage to this unit. Mshield and Reflect reduce the damage after it doubles.",
	},
	"unhealable": {
		"name": "Unhealable",
		"desc": "This unit cannot be healed by Heal, Heal All, or other healing effects. Healing cannot remove its Disease.",
	},
}

const STATUS_INFO := {
	"entangled": {"name": "Entangled", "desc": "Cannot attack."},
	"silenced": {"name": "Silenced", "desc": "Cannot use magic attacks."},
	"diseased": {"name": "Diseased", "desc": "Diseased for 2 rounds: -1 Melee, Ranged and Magic strength. Cannot activate Demoralize while Diseased; active Demoralize stays. Heal or Heal All removes Disease first."},  # dup-ok: status metadata rows share one shape
	"rallied": {"name": "Rallied", "desc": "+value Melee and Ranged strength until that side's next attack phase."},
	"demoralized": {"name": "Demoralized", "desc": "-value Melee and Ranged strength until the source side's next attack phase."},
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
	"fear", "spoils", "onslaught", "hexed", "unhealable",
]

## Keywords with no battle effect in the current engine.
const INACTIVE := ["cleave", "flying"]

## Keywords whose value is ignored by the engine (presence is enough).
const NON_SCALING := [
	"counter", "breaker", "drain_crystal", "aggro", "reach", "stealth",
	"regenerate", "immunity", "cautious", "disarm", "silence", "entangle", "swap",
	"disease", "cleave", "flying", "disease_all", "destroy", "unsummon",
	"fear", "spoils", "onslaught", "hexed", "unhealable",
]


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
	if keyword == "decay":
		if card_type == "unit":
			return has_item
		return card_type == "armor" or card_type == "equip"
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
		return "Applies Diseased for 2 rounds: the target gets -1 Melee, Ranged and Magic strength and cannot activate Demoralize while Diseased. Heal or Heal All removes Disease first."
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


## Icon mapping and vector drawing live in keyword_icon_drawer.gd; these
## wrappers preserve the public KeywordSymbols API used by icons and tests.

static func icon_key(keyword: String) -> String:
	return KeywordIconDrawer.icon_key(keyword)


static func draw_icon(canvas: CanvasItem, keyword: String, center: Vector2, radius: float, color: Color) -> void:
	KeywordIconDrawer.draw_icon(canvas, keyword, center, radius, color)
