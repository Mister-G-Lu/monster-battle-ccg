# Free assets and card art plan

Status: active design, first pass implemented (2026-12-19).

This note records how the project gets art without licence risk, which free
sources are worth using later, and how card illustrations are produced now.

## Goals and rules

- Every card must read at a glance: card type, faction, and a distinct subject.
- Card art must work in a 70x70 unit portrait, a narrow hand card, and a
  250x350 preview without redrawing the layout.
- The game stays free of runtime downloads. Generated or imported art is
  stored in the repository and shipped with the game.
- Rules and card data stay unchanged: art is presentation only. `art_key` in
  `data/cards.json` is the link from a card to its picture.
- Only assets with a clear licence are accepted. Prefer CC0 / public domain.
  Do not import NonCommercial (NC) or ShareAlike (SA) assets unless the
  project deliberately accepts those terms later. Record the author, source
  URL, licence, date, and any edits for every imported file.
- Keep the look consistent. A free pack that is technically usable but
  clashes with the warm storybook style is not a good trade.

## Options considered

| Option | Cost | Licence clarity | Style fit | Verdict |
|---|---|---|---|---|
| Commission or buy exclusive card art | High | Clear, negotiated | Best | Too slow and costly for the prototype. Revisit for a commercial launch or hero cards. |
| Bulk import a free fantasy card pack | Free | Mixed per pack | Medium | Risky for 191 named subjects; most packs do not match our card names, and one pack rarely covers creatures, weapons, armour, and spells. |
| Pull individual CC0 icons from several sources | Free | Good if logged per file | Low to medium | Useful for UI chrome, status icons, or background textures. Mixed silhouettes and outline weights need a style filter and manual cleanup. |
| Original in-repo SVG generator (current) | Free | Generated in-repo, no third-party inputs | Consistent | Chosen for card illustrations. It covers every `art_key` now, is deterministic, and can be refined without chasing licences. |
| Hybrid: generated card art + curated CC0 extras | Low | Good with a manifest | Good | Chosen long-term model. Generated art owns the card faces; CC0 packs can supply optional UI frames, cursors, ambience, or textures later. |

## Free source shortlist

Checked 2026-12-19. Licence pages and each downloaded item must be rechecked
before an import; free catalogues change over time.

| Source | Typical licence | Good for | Notes |
|---|---|---|---|
| [Kenney](https://kenney.nl/assets) — e.g. [Fantasy UI Borders](https://kenney.nl/assets/fantasy-ui-borders), [Board Game Icons](https://kenney.nl/assets/board-game-icons), [UI Pack](https://kenney.nl/assets/ui-pack) | CC0 1.0 | UI frames, buttons, cursors, board icons | No attribution required; credit is optional. Consistent, polished vector/PNG sets. Good first stop for UI chrome if the code-drawn theme needs a refresh. |
| [OpenGameArt](https://opengameart.org/) — filter by CC0, e.g. [50+ Monsters Pack 2D](https://opengameart.org/content/50-monsters-pack-2d) (CC0, isaiah658), [Fantasy UI Borders](https://opengameart.org/content/fantasy-ui-borders) (CC0, Kenney), [Fantasy Action Icons and Card Design](https://opengameart.org/content/fantasy-action-icons-and-card-design) (CC0, zonked/Wolfo) | Per asset: CC0, CC BY, CC BY-SA, sometimes mixed | Monster sprites, icons, card frames | The site is mixed-licence. Check the exact item page, not the site as a whole. Skip anything NC, SA, or with unclear authorship. Keep the item's licence text beside the files. |
| [game-icons.net](https://game-icons.net/) — e.g. [creature icons](https://game-icons.net/tags/creature.html) | CC BY 3.0 | Keyword symbols, faction/status glyphs, item icons | About 4,000+ monochrome SVGs. Credit the individual author, for example `Icons made by {author}. Available on https://game-icons.net`. Attribution must be reachable in the game or credits file. Current keyword symbols are code-drawn, so this is optional. |
| [itch.io free assets](https://itch.io/game-assets/free) — e.g. [cafeDraw Fantasy Card Assets](https://cafedraw.itch.io/fantasy-card-assets) | Per pack; often royalty-free or CC0, sometimes CC BY | Card frames, backs, portraits | No site-wide licence. Read each pack's description and bundled licence file, including whether credit is required. Do not assume "free" means CC0. |
| [Poly Haven](https://polyhaven.com/) and [ambientCG](https://ambientcg.com/) | CC0 | Paper/parchment/stone textures, ambient backdrops | Overkill for card images; useful later for table textures or promotional art. |
| [Google Fonts](https://fonts.google.com/) | Mostly SIL Open Font License 1.1 | Display and card fonts | The OFL notice must ship with the font. Do not sell the font by itself. Recheck the individual family page. |
| Freesound | Per sound: CC0, CC BY, sometimes NC | UI clicks, impacts, ambience | NC items are not usable. Keep a per-file credit list for CC BY items. |

Avoid Fab/Unity Asset Store bundles, ripped or franchise art, AI-generated
images with unclear provenance, and images found through image search without
a licence page. When a source's licence text is contradictory or missing, do
not import it.

## Chosen approach

### 1. Original generated card illustrations (implemented)

`tools/art/generate_card_art.py` reads the player and enemy card pools, groups them
by `art_key`, and writes one original SVG per key to `art/cards/<art_key>.svg`.
The same key always produces the same file. All cards in both pools use these
keys, so the current output covers every card in the game (191 keys: 188
player-pool keys plus 3 enemy tokens; the ten 2026-12-21 two-faction bridge
keys blend two faction colours, and four 2026-12-22 War package keys use
custom palettes).

- Style: storybook cut-paper vector art. Layered coloured silhouettes with
  dark ink outlines, a soft glow behind the subject, an environment that
  reflects the card theme, and small sparkles or particles.
- Faction colour drives the sky/glow accent. Creature palettes come from the
  subject's element (red dragon, blue dragon, ice, lava, gold, etc.). Items
  shared by several factions use a neutral backdrop so the card border still
  carries the faction colour.
- Subject archetypes are picked from the card name and key (dragon, bird,
  mammal, reptile, insect, fish, plant, humanoid, golem, ooze, spirit, weapon,
  armour, potion, and so on). A deterministic seed from the key varies pose,
  proportions, particles, and decoration so no two keys are identical.
- Composition is 320x320 with subjects scaled into the central safe band
  (roughly y 64-256) so tall hats, halos, antlers, and wings survive the wide
  hand-card crop; the unit panel shows the full square portrait. Both views
  crop with "keep aspect covered".
- No third-party files, no attribution needed, no network access. The art is
  generated in-repo from original vector shapes, with no third-party inputs.

`scripts/ui/cards/card_art_library.gd` loads SVGs at runtime with
`FileAccess.get_file_as_string` and `Image.load_svg_from_string`, then caches
the texture. It mounts a non-interactive `TextureRect` over the procedural
`CardIllustration` in `CardView` and `UnitView`. If a key is missing, invalid,
or fails to load, the procedural illustration remains visible as the fallback.

Regenerate the card art after changing the generator, or after adding cards
with new `art_key` values:

```sh
python3 godot/tools/art/generate_card_art.py
```

The GUT suite checks that every card in the player pool points at an existing
SVG and that the loader, cache, fallback, and UI overlay paths behave.

### 2. Optional CC0 extras (later, only when needed)

The prototype already draws its title backdrop, battle clearing, keyword
symbols, faction crests, and UI chrome in code. Add an external pack only when
it replaces a concrete weakness and passes the intake checklist below.
Suggested order if that happens:

1. Kenney CC0 UI borders/icons for card frames or buttons.
2. A few CC0 spell/impact sounds from Freesound or OpenGameArt for feedback.
3. One OFL display font if the default font limits readability.
4. Hand-retouched or commissioned illustrations for faction finishers and
   bosses, replacing generated art for those few keys without changing the
   `art_key` contract.

Pre-made creature packs are not planned for card faces. They rarely match our
card names, and mixing packs would break the single-style look.

## Intake checklist for an external asset

1. Open the asset's own page and read its licence. Confirm commercial use,
   modification, and attribution rules. Reject NC, SA (unless accepted),
   no-derivatives, and "free for personal use" terms.
2. Download only the files that will be imported. Prefer SVG or PNG sources
   that can be recoloured or cropped cleanly.
3. Add an entry to `art/ASSET_MANIFEST.md` (create it on the first import)
   with: local path, source URL, author, licence, download date, what changed,
   and the required credit text.
4. Save the original licence text under `art/licenses/<pack-name>.txt`.
5. If the licence requires credit (CC BY, OFL, royalty-free attribution), add
   the credit to the in-game credit area or a repository `CREDITS.md` before
   release. Never strip attribution notices.
6. Keep imported files in their own folder (for example `art/third_party/`)
   so generated and imported assets stay separate.
7. Run the test suite and check the changed-line coverage gate.

## Art key rules

- `art_key` is stored on each card in `godot/data/cards.json`, the single
  source of truth; edit it there.
- A file is `art/cards/<art_key>.svg`. Keys use lowercase letters, digits, and
  underscores only. `CardArtLibrary` rejects path separators and other
  characters before touching the filesystem.
- Several cards may share one key (for example the same weapon across
  factions). Shared keys use neutral art; the UI border and type label still
  show the card's own faction and type.
- Adding new cards with a new `art_key` means editing `cards.json` and
  running `tools/art/generate_card_art.py`.

## Current status and follow-ups

- [x] Written source/licence comparison and intake rules.
- [x] Generator, runtime loader, overlay, fallback, and tests.
- [x] Card art populated for every existing card key.
- [ ] Optional: review generated art in the running game and tune any weak
      subjects by adding a name rule in the generator.
- [ ] Optional: curated CC0 UI/audio pack with manifest and credits.
- [ ] Optional: bespoke art for finishers and bosses before a commercial
      release.
