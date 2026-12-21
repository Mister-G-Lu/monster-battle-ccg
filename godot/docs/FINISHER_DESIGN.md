# Finisher Monster Design — Cost 6, Not 7

This note answers two questions about the player card pool:

1. Does each faction need a 6- or 7-crystal "boss monster"?
2. What can a cheap deck actually afford in normal play, and what should a
   player finisher look like?

Short answer: **give each faction one 6-cost finisher; do not add a 7-cost
tier.** In plain terms, a cheap low-curve deck plays on 2-3 crystals per turn:
4-cost is the top of normal play, 5-cost is a stretch, and 6-cost is the
saved-resources finisher tier. Cost 7 arrives too late for the current
3-crystals-per-round economy and has no cost-7 band in the design rules.

## Pool gap before this pass

Before the four new cards, only Nature had a cost-6 player monster. The top
monster cost in the other four factions was 4 or 5:

| Faction | Top monster cost before | Top-cost monsters before |
|---|---:|---|
| War | 4 | Triclops, Admiral Eagle, Red Dragon, Triglodite Marauders, Eagle Archer |
| Fortune | 5 | Lazydragon (c5, 7/2 magic) |
| Balance | 4 | Frosty, Fishmon, Murble, Rock Monster |
| Nature | 6 | Sabershark (c6, 9/5 melee, Thorns 2, Regenerate) |
| Chaos | 5 | Blue Dragon (c5, 7/2 magic) |

The high-cost "boss" experience was uneven: War and Balance stopped at cost
4, Fortune and Chaos at cost 5, and Nature alone had the 6-cost payoff. The
implemented finishers in this document close that gap.

## What a cheap deck can afford

Probe: `godot/tests/simulations/economy_probe.gd` uses the same combat engine and AI as
`tests/simulations/balance_sim.gd`. The "cheap" deck for each faction uses its 10 cheapest
distinct monsters, its 3 cheapest equips and 2 cheapest armors, plus Potion and
Dragon'S Tear. This is a low-cost curve (monster averages 1.8-2.7 crystals,
item average 1.57), not an optimized deck.

Each cheap deck played 125 games on the player side (25 seeds x 5 random
mono-faction opponents). The five factions together are 625 cheap games; a
random-deck control ran 625 games under the same conditions. Crystal totals
are taken at the start and end of each player preparation phase.

The AI plays greedily and does not plan to save for a big card. A human saving
policy was not simulated. The probe is a normal-play baseline, not optimal
banking.

| Turn | Cheap start avg | Cheap end avg | Cheap start >= 6 | Random start avg | Random start >= 6 |
|---|---:|---:|---:|---:|---:|
| Round 1 | 3.00 | 0.19 | 0.0% | 3.00 | 0.0% |
| Round 2 | 3.19 | 0.33 | 0.0% | 3.47 | 0.0% |
| Round 3 | 3.72 | 0.97 | 1.4% | 4.12 | 5.3% |
| Round 4 | 4.59 | 2.57 | 19.2% | 4.42 | 12.3% |
| Round 5 | 6.14 | 3.80 | 58.7% | 5.06 | 34.1% |
| Rounds 6-7 | 7.84 | 5.46 | 74.7% | 7.37 | 67.8% |
| Round 8+ | 18.69 | 17.49 | 94.9% | 26.13 | 93.8% |

Key findings:

- **Early play uses almost all income.** The cheap deck spends 2.57 crystals
  per turn on average (random deck: 2.52) and has 0.50 crystals left at the
  end of rounds 1-3 (random: 0.56).
- **6 crystals is a saved-resources cost.** The player starts with 6+ crystals
  in only 19% of round-4 turns (cheap) and 12% (random), 58.7% / 34.1% in
  round 5, and 74.7% / 67.8% in rounds 6-7. Without saving, the first reliable
  6-crystal turn is round 5. Playing one 2-cost card per turn leaves enough to
  reach 6 at round 4.
- **Ramp can make 6 crystals early.** Dragon'S Tear costs 1 and sacrifices for
  3 crystals (1 for a consume + 2 from Crystal), so it can turn 3 starting
  crystals into 6 on round 1. Sacrificing a monster from hand gives 2;
  sacrificing a monster on the board gives 1 and frees a slot. This is why a
  6-cost card can sometimes land on round 1-2, but it costs a card or a board
  unit.
- **Late-game crystals pile up because the board is full.** After round 8 the
  numbers balloon (end average 17.5 cheap / 25.1 random). That is unused
  capacity after the board has 3 monsters and 3 attached items, not proof that
  a 7-cost card is useful earlier.

### Castability check: same boss at cost 5, 6, and 7

A probe test monster with a 9 HP boss body and faction powers was placed
in the opening hand of each faction's cheap deck and tested at printed costs
5, 6, and 7 against the same 25-seed opponent set (125 games per cost). This measures when the AI can actually deploy a 6-cost body. The 9 HP probe
bodies and the cost-5/cost-7 variants are measurement tools only; the live
finishers below use distinct stat spreads.

| Faction test card | Median first deployment, c5 | c6 | c7 | Deployed at c6 | Deployed at c7 |
|---|---:|---:|---:|---:|---:|
| War (9/5 melee, trample, breaker) | 2 | 2 | 6 | 123/125 | 104/125 |
| Fortune (9/5 ranged, drain, stealth) | 3 | 5 | 8 | 90/125 | 85/125 |
| Balance (9/5 magic, antimagic, mshield) | 2 | 2 | 6 | 100/125 | 91/125 |
| Nature (9/5 melee, thorns 2, regenerate) | 2 | 3 | 7 | 116/125 | 108/125 |
| Chaos (9/4 magic, demoralize 2, disarm) | 2 | 5 | 8 | 106/125 | 93/125 |

Cost 6 is played in most games when in the opening hand, usually on rounds
2-5. Cost 7 slips to median rounds 6-8 and is deployed less often in every
faction. Win rates were lower at cost 6 than cost 5 for every faction, and
lower at cost 7 than cost 6 for four of five factions (War's 6.4% at c6 vs
10.4% at c7 is noise in a weak deck). A 7-cost card needs to be much stronger
to compensate for arriving after most fights are decided.

## Recommendation

**One cost-6 finisher for each faction.** War, Fortune, Balance and Chaos got
new player cards; Nature keeps Sabershark. Lazydragon and Blue Dragon stay at
cost 5 as stepping stones: they use different magic/control effects and give
Fortune and Chaos a cheaper bridge to their bosses. Do not introduce cost 7
now.

> Follow-up (2026-12-21): five cost-5 dual-faction bridge monsters now fill the
> cheaper stepping-stone tier for every faction pair; see `CARD_DESIGN.md`.
> The cost-6 finishers remain the top tier.

Why cost 6:

- It is expensive enough to be a real "save for it" decision: normal early
  turns leave 0-1 spare crystals.
- It arrives before the board fills and late game stalls out.
- It uses the cost-6 chassis band (`hp 8..10`, attack `1..5`,
  the chassis bands checked by `tests/unit/test_content.gd`). The band
  was widened from hp 9 only so the five finishers can have unique bodies. A
  cost-7 tier would need new band values and new validation rules, and the
  economy data gives no reason to add them.
- It gives the draft a high-excitement pick without making a cheap deck
  automatically strong. In the probe, replacing a cheap Nature monster with
  Sabershark moved the deck from 0.0% to 4.0-6.4% against random decks (125
  games per variant), but did not make the weak deck dominant.

## Implemented finishers

All five are live level-1 player cards in `godot/data/cards.json`
(`pool: "player"`). Each has its own stat spread and two non-attack
effects (the rarity floor). Every keyword already exists in that faction's
monster kit.

| Faction | Finisher | ID | Body | Effects | Build CV | Effective | Over c6 | Style |
|---|---|---|---|---|---:|---:|---:|---|
| War | Ironbound Warlord | `110201` | 10/4 melee | Trample 1, Breaker | 8.5 | 7.0 | +1.0 | Sturdy line-breaker: the highest HP, trades one attack for Trample and armor-breaking. |
| Fortune | Midas Wyrm | `120201` | 8/5 ranged | Drain Crystal, Stealth | 8.0 | 6.5 | +0.5 | Fast glass striker: highest attack in the set, protected by Stealth, and each kill pays +1 crystal. |
| Balance | Astral Archon | `130201` | 9/3 magic | Antimagic 1, Mshield 2 | 7.5 | 6.0 | +0.0 | Patient control: lowest attack, but layered anti-magic defenses make it hard to remove. |
| Nature | Sabershark (existing) | `140131` | 9/5 melee | Thorns 2, Regenerate | 9.0 | 7.5 | +1.5 | The existing bruiser and the ceiling example. Do not add more effects. |
| Chaos | Abyss Sovereign | `150201` | 10/3 magic | Demoralize 2, Disarm | 8.5 | 7.0 | +1.0 | Tough disruptor: low magic attack, high HP, and it weakens and strips the enemy line. |

The five HP/attack pairs are 10/4, 8/5, 9/3, 9/5 and 10/3: none repeats. HP
uses 8, 9 and 10; attack uses 3, 4 and 5. Each body shows the faction's plan
before a single keyword is read.

**Pricing decision (legacy tolerance).** The committed pool uses the 1.5 CV
legacy monster discount and allows up to +1.5 CV over printed cost. On the raw
`card_price(build_cv)` scale these cards would be 8-9 crystals and would not
fit a 6-cost tier. These cards follow the existing pool convention instead:
War/Chaos sit at +1.0 over printed, Fortune at +0.5, Balance at +0.0, and
Nature's existing Sabershark is at the +1.5 ceiling. None goes past the limit.
If new cards later move to raw build pricing, that is a whole-pool pricing
change; do not mix the two scales on one card.

The statlines fit the player-pool rules checked by `tests/unit/test_content.gd`:

- HP 8-10 and attack 3-5 are inside the cost-6 band (`hp 8..10`, attack
  `1..5`).
- Rarity floor: each has two non-attack effects.
- Cost tolerance: +0.0 to +1.0 over printed, inside the +1.5 limit.
- Faction kits: every effect is already used by a monster of that faction.
- No clones, name clashes or enforced dominance pairs.

## Rules for a player finisher

- **6 cost, 8-10 HP, 1-5 attack, two real effects.** Give each new finisher a
  stat spread that matches its style; do not clone a 9/5 template. Watch the
  +1.5 cost tolerance when adding stronger effects.
- **Protect itself or change the board.** A plain vanilla body loses tempo to
  two cheaper plays. Use Regenerate, Mshield, Stealth, Demoralize, Disarm,
  Trample, or a similar immediate effect.
- **Use the faction's own keywords.** War sweeps with Trample; Fortune drains
  crystals; Balance suppresses magic; Nature regenerates and reflects melee;
  Chaos weakens and strips gear.
- **Treat it as a one-of in a 10-monster deck.** Cost 6 competes with two
  cheaper cards, and the board has only 3 slots. It should be a payoff for
  saving, not the automatic best play every game.
- **Do not add cost 7 unless the economy changes.** If round income, starting
  crystals, or board slots increase, rerun the probe before adding a cost-7
  band.

## Reproduce the probe

From `godot/`:

```sh
godot --headless --path . \
  -s res://tests/simulations/economy_probe.gd -- --seeds 25
```

The probe prints the cheap-deck cost averages, the per-round crystal buckets,
the Sabershark comparison, and the cost-5/6/7 castability results above.
