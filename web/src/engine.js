// engine.js — load the real Lua game engine into WebAssembly (wasmoon) and
// expose the web_bridge API to the rest of the app. No game logic lives here;
// this is the platform shim (the "device") the engine expects.

import { LuaFactory } from 'wasmoon';
// Let Vite resolve/serve the wasm binary and hand wasmoon an explicit URL,
// instead of relying on wasmoon's default path resolution in the browser.
import wasmUrl from 'wasmoon/dist/glue.wasm?url';
import { luaList } from './lua_list.js';
import { LUA_STUBS_PRE, LUA_STUBS_TAIL, WEB_USER_DEFAULT_STUB, BOOT_LUA } from './lua_platform.js';

// The decrypted Lua tree + plain CSVs are copied into /public by
// scripts/prepare_web.py and served statically. We fetch a manifest of the
// files, mount them into the WASM VFS, then boot.

const BASE = import.meta.env.BASE_URL || '/';
function assetUrl(path) {
  const prefix = BASE.endsWith('/') ? BASE : `${BASE}/`;
  return prefix + String(path).replace(/^\//, '');
}

async function fetchText(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`fetch ${url} -> ${r.status}`);
  return r.text();
}

// The platform stubs (mirrors archive/legacy_lua/tests/campaign_battle_test.lua — the "device").
// Shared with tests/bridge_recruit.mjs so headless and browser stubs match.
const PLATFORM_STUBS = LUA_STUBS_PRE + WEB_USER_DEFAULT_STUB + LUA_STUBS_TAIL;

const BOOTSTRAP = BOOT_LUA + '_G.__bridge = require "web_bridge"\n_G.__bridge.boot()\nreturn "ok"\n';

export class Engine {
  constructor() {
    this.lua = null;
    this.bridge = null;
  }

  async init(onProgress = () => {}) {
    onProgress('Loading WASM Lua runtime…');
    const factory = new LuaFactory(wasmUrl);
    this.lua = await factory.createEngine();

    onProgress('Fetching game files…');
    const manifest = await (await fetch(assetUrl('game-manifest.json'))).json();

    onProgress(`Mounting ${manifest.lua.length} Lua files…`);
    for (const rel of manifest.lua) {
      const content = await fetchText(assetUrl(`game/${rel}`));
      await factory.mountFile(`/game/${rel}`, content);
    }
    // the bridge itself
    await factory.mountFile('/game/web_bridge.lua', await fetchText(assetUrl('web_bridge.lua')));

    onProgress(`Mounting ${manifest.csv.length} data tables…`);
    for (const rel of manifest.csv) {
      const content = await fetchText(assetUrl(`csv/${rel}`));
      await factory.mountFile(`/csv/${rel}`, content);
    }

    // restore persisted save
    const saved = localStorage.getItem('mb_save');
    this.lua.global.set('_WEB_STORE', saved ? JSON.parse(saved) : {});

    onProgress('Installing platform shim…');
    await this.lua.doString(PLATFORM_STUBS);

    onProgress('Booting engine…');
    await this.lua.doString(BOOTSTRAP);

    this.bridge = this.lua.global.get('__bridge');
    onProgress('Ready');
    return this;
  }

  _persist() {
    // flush the localStorage-backed UserDefault if the engine wrote to it
    if (this.lua.global.get('_WEB_STORE_DIRTY')) {
      const store = this.lua.global.get('_WEB_STORE');
      localStorage.setItem('mb_save', JSON.stringify(store));
      this.lua.global.set('_WEB_STORE_DIRTY', false);
    }
  }

  campaignInfo() { const r = this.bridge.campaign_info(); this._persist(); return r; }
  startBattle(id) { const r = this.bridge.start_battle(id); this._persist(); return r; }
  battleState() { return this.bridge.battle_state(); }
  sacrifice(pos) { this.bridge.sacrifice(pos); }
  playCard(pos) { return this.bridge.play_card(pos); }
  endTurn() { this.bridge.end_turn(); this._persist(); }
  recruitOffers(id) { return luaList(this.bridge.recruit_offers(id)); }
  recruit(id, card) { const r = this.bridge.recruit(id, card); this._persist(); return r; }
  skipRecruit() { const r = this.bridge.skip_recruit(); this._persist(); return r; }
}
