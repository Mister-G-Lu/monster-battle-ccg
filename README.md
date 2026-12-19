# Monster Battle CCG

## Try the Godot client

The standalone Godot client is in [`godot/`](godot/). Godot 4.7.1 for Windows is included under `godot/tools/`.

- Double-click [`godot/open_editor.bat`](godot/open_editor.bat) to open the editor, then press **F5** to play and experiment with the project.
- Double-click [`godot/play.bat`](godot/play.bat) to open the campaign menu or training battle.

These launchers keep Godot settings and logs in the ignored `godot/.userdata/` folder. See [`godot/README.md`](godot/README.md) for controls and project details.

In battle, open **Settings** to change battle speed and turn sound effects on or off. Training battles end with a **Rematch** button, and a lost campaign encounter can be retried from the route map. Each card, unit and equipment tab shows its faction colour around the whole border (war red, nature green, balance purple, chaos gold, fortune blue, neutral silver), and the battle backdrop is an illustrated forest clearing. Every card has an original generated SVG illustration in `godot/art/cards/`; the free-asset sourcing and licence plan is in [`godot/docs/ART_ASSET_PLAN.md`](godot/docs/ART_ASSET_PLAN.md).

## Avoid duplicate code

Shared helpers live in modules such as `web/src/lua_platform.js` and the Godot modules in the table at [`godot/README.md`](godot/README.md#reuse-before-you-write). Legacy APK/Lua helpers live under `archive/legacy_lua/scripts/`. Run `make hooks` once per clone to enable the pre-commit (staged duplicate + sanity) and pre-push (full duplicate + sanity + GUT + coverage) checks.

## Legacy Lua and Android APK

Legacy Lua source and tests, the Python APK build scripts, game data, docs, and the installable APK are grouped under [`archive/legacy_lua/`](archive/legacy_lua/). The Godot client uses its own GDScript implementation and JSON card data; the active browser build in `web/` loads the archived Lua engine into WebAssembly.
