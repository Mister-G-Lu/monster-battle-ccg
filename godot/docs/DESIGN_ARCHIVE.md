# Potential and Archived Designs

This file keeps retired powers and parked design ideas in one place. A power
listed as retired is not in `KNOWN_POWERS`, `KeywordSymbols.KEYWORDS`,
`STATUS_INFO` or `godot/data/cards.json`. Do not put a retired name back into
card data without a new design, cost in `effect_costs.json`, cards and tests.

## Removed inactive keywords and unused powers (2026-12-24)

Before this cleanup the only inactive keywords were `cleave` and `flying`.
`painted` was an inactive status. Six power names had metadata or engine code
but zero cards: `cleave`, `flying`, `draft`, `chance`, `entangle` and `swap`.
The hidden consume `armor` alias was also unused: it was not in `KNOWN_POWERS`
and no card used it. All of these names, plus their icons, status hooks, AI
scoring, engine branches and tests, were removed.

| Name | Last state | Why removed | Potential use |
|---|---|---|---|
| `cleave` | Inactive keyword | Its text said armor overflow already carries through to HP, so it had no effect. No card used it. | If armor overflow needs a bonus, design a new explicit keyword with a price and tests. Do not restore dead metadata. |
| `flying` | Inactive keyword | No battle effect and no card used it. A 50% dodge roll would add coin-flip defense. | A deterministic evasion keyword (for example, one ranged miss per battle) needs a full card package first. |
| `draft` | Unused consume power | Duplicate alias of `crystal`; no card used it. Recruit draft is a campaign phase, not a battle power. | Use `crystal`. |
| `chance` | Unused consume power | Random target hit for 70%-130% damage. No card used it; random burst is swingy and clashes with fixed battle outcomes. | None planned. Keep damage deterministic. |
| `entangle` | Unused consume power and `entangled` status | 50% roll to skip the target's whole attack. No card used it; repeatable attack lock is frustrating and too strong. | Parked. A future delay effect must not skip a full attack without a counter or immunity. |
| `swap` | Unused consume power | Random front/back shuffle; no card used it. | Fear keeps the controlled swap. A future swap should pick targets, not roll at random. |
| `armor` | Hidden consume alias | Not in `KNOWN_POWERS`; no card used it. | Use `boost` for live armor gain. |
| `painted` | Inactive status | Placeholder status tied to `chance`; no battle effect. | None planned. |

## Too broken to revive (rejected designs)

- **Crystal Drain (unbounded or enemy-drain version): too broken.** Crystal
  Drain and similar resource-denial designs were too strong. Taking crystals
  from the opponent or gaining more than +1 crystal per kill snowballs into a
  lockout: the losing side cannot cast, and one kill can end the match. Do not
  add enemy crystal drain, repeatable drain, or value-scaled drain.
  The live `drain_crystal` keyword is the safe, bounded version: presence-only,
  +1 crystal to the attacker when its attack kills a unit, stored values above
  1 ignored (`NON_SCALING` and `effect_costs.json` `presence_only`).
- **Uncapped random burst (`chance`): too swingy.** A lucky 130% roll on a
  random target can decide a fight. Keep card damage fixed and visible.
- **Hard attack lock (`entangle`): too frustrating.** A 50% roll that skips an
  entire attack removes player agency. Park it unless a weaker, visible version
  is designed.
- **Random board shuffle (`swap`): too disruptive.** Randomly moving the front
  unit changes target math without player choice. Fear already gives one
  controlled, once-per-battle swap.

## Potential designs (not implemented)

These are ideas only. They need card data, cost table rows, icon metadata,
engine rules, AI scoring and tests before they can ship.

- **Cleave bonus:** an explicit front-line cleave that adds damage to a second
  target, priced separately from the built-in armor overflow.
- **Deterministic Flying:** once-per-battle avoidance of one ranged attack,
  priced near `regenerate`.
- **Crystal pressure without lockout:** at most +1 crystal on a kill, or a
  one-shot bonus after a sacrifice. Never touch the opponent's crystal pool.
