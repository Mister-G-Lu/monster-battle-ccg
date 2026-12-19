#!/usr/bin/env node
// Headless WASM parity: boot the real engine + web_bridge and exercise the
// recruit-draft API the browser chooser calls. Skips when fixtures / wasmoon
// are missing (run `python3 archive/legacy_lua/scripts/setup_test_env.py` from the
// repo root and `npm install` in web/).
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
import { LUA_STUBS_PRE, LUA_STUBS_TAIL, HEADLESS_USER_DEFAULT_STUB, BOOT_LUA } from '../src/lua_platform.js';

const WEB = path.dirname(path.dirname(fileURLToPath(import.meta.url)));
const ROOT = path.dirname(WEB);
const LEGACY = path.join(ROOT, 'archive', 'legacy_lua');
const DECRYPTED = path.join(LEGACY, 'decrypted');
const CSV = path.join(LEGACY, 'csv_plain');
const BRIDGE = path.join(LEGACY, 'web', 'lua', 'web_bridge.lua');

function skip(why) {
  console.log(`SKIP bridge_recruit.mjs (${why})`);
  process.exit(0);
}

if (!fs.existsSync(DECRYPTED) || !fs.existsSync(CSV)) {
  skip('no fixtures; run archive/legacy_lua/scripts/setup_test_env.py');
}

let LuaFactory;
try {
  ({ LuaFactory } = await import('wasmoon'));
} catch {
  skip('wasmoon not installed; run npm install in web/');
}

const factory = new LuaFactory();
async function mountDir(srcAbs, dstVfs, exts) {
  for (const ent of fs.readdirSync(srcAbs, { withFileTypes: true })) {
    const s = path.join(srcAbs, ent.name);
    const d = `${dstVfs}/${ent.name}`;
    if (ent.isDirectory()) await mountDir(s, d, exts);
    else if (exts.has(path.extname(ent.name))) {
      await factory.mountFile(d, fs.readFileSync(s));
    }
  }
}

const lua = await factory.createEngine();
await mountDir(DECRYPTED, '/game', new Set(['.lua']));
await mountDir(CSV, '/csv', new Set(['.csv']));
await factory.mountFile('/game/web_bridge.lua', fs.readFileSync(BRIDGE));

const bootstrap =
  LUA_STUBS_PRE + HEADLESS_USER_DEFAULT_STUB + LUA_STUBS_TAIL +
  "\n" + BOOT_LUA +
  `local campaign_service = require "manager.campaign_service"
local B = require "web_bridge"
assert(B.boot(), "boot failed")
local offline_server = require "manager.offline_server"
campaign_service.reset(offline_server:GetCampaignSave())
offline_server:Save()

assert(#B.recruit_offers("w1") == 0, "no offers before a first clear")
assert(B.skip_recruit() == false, "skip with nothing pending rejected")

local save = offline_server:GetCampaignSave()
campaign_service.apply_victory(save, campaign_service.node_by_id("w1"))
offline_server:Save()
local info = B.campaign_info()
assert(info.pending_recruit == "w1", "pending_recruit")
local offers = B.recruit_offers("w1")
assert(#offers == 3, "draft size "..tostring(#offers))
for i, o in ipairs(offers) do
  assert(type(o.name) == "string" and o.name ~= "" and not o.name:match("^Card "),
    "real name for offer "..i..": "..tostring(o.name))
  assert(o.type ~= nil and o.id ~= nil, "offer snapshot fields")
end
local before = info.collection_size
assert(B.recruit("w1", 999999) == false, "invalid pick rejected")
assert(B.campaign_info().pending_recruit == "w1", "pending survives a bad pick")
assert(B.recruit("w1", offers[1].id) == true, "recruit")
local after = B.campaign_info()
assert(after.pending_recruit == nil, "cleared")
assert(after.collection_size == before + 1, "collection grew")

campaign_service.apply_victory(offline_server:GetCampaignSave(), campaign_service.node_by_id("w2"))
offline_server:Save()
assert(B.campaign_info().pending_recruit == "w2", "w2 draft pending")
assert(B.skip_recruit() == true, "skip via server handler")
assert(B.campaign_info().pending_recruit == nil, "skip cleared pending")
assert(B.skip_recruit() == false, "second skip rejected")

assert(before == 12, "starter collection is 12")
print("RESULT offers=3 name="..offers[1].name.." collection="..after.collection_size)
print("OK web_bridge recruit draft in WASM")
`;

try {
  await lua.doString(bootstrap);
} catch (e) {
  console.error('BOOT ERROR:', e.message || e);
  process.exitCode = 1;
} finally {
  lua.global.close();
}
