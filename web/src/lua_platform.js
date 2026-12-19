// Shared Lua platform stubs for the browser engine and the headless bridge test.
// Keep them in one module so the browser and test harness cannot drift apart.

export const LUA_STUBS_PRE = `
package.path = "/game/?.lua;" .. package.path

local bit = {}
local function band(a,b) local r,p=0,1 while (a>0 or b>0) and p<=2^31 do if a%2==1 and b%2==1 then r=r+p end a=math.floor(a/2) b=math.floor(b/2) p=p*2 end return r end
bit.band=band
function bit.bor(a,b) local r,p=0,1 while (a>0 or b>0) and p<=2^31 do if a%2==1 or b%2==1 then r=r+p end a=math.floor(a/2) b=math.floor(b/2) p=p*2 end return r end
function bit.bxor(a,b) local r,p=0,1 while (a>0 or b>0) and p<=2^31 do if (a%2)~=(b%2) then r=r+p end a=math.floor(a/2) b=math.floor(b/2) p=p*2 end return r end
function bit.bnot(a) return 0xFFFFFFFF - band(a,0xFFFFFFFF) end
function bit.lshift(a,n) return band(a*2^n,0xFFFFFFFF) end
function bit.rshift(a,n) return math.floor(band(a,0xFFFFFFFF)/2^n) end
package.loaded["bit"]=bit

aandm = {}
function aandm.loadConfig(name)
  local base = string.match(name, "([^/\\\\]+)%.csv$") or name
  local f = io.open("/csv/"..base..".csv","r"); if not f then return "" end
  local c = f:read("*a"); f:close(); return c
end
function aandm.getDataFromFile() return nil end

socket={}; crypt={}
package.loaded["socket"]=socket; package.loaded["crypt"]=crypt
protobuf={register=function() end, encode=function() return "" end, decode2=function() return {} end}
package.loaded["utils.protobuf"]=protobuf

cc={}; cc.LANGUAGE_ENGLISH=0; cc.LANGUAGE_CHINESE=1; cc.PLATFORM_OS_WINDOWS=4
cc.Application={getInstance=function() return {getCurrentLanguage=function() return 0 end, getTargetPlatform=function() return 4 end} end}
cc.FileUtils={getInstance=function() return {getWritablePath=function() return "/save/" end} end}
`;

export const WEB_USER_DEFAULT_STUB = `-- localStorage-backed UserDefault so campaign progress persists across reloads
local _store = _WEB_STORE or {}
cc.UserDefault={getInstance=function() return {
  getStringForKey=function(_,k,d) return _store[k] or d or "" end,
  getIntegerForKey=function(_,k,d) return tonumber(_store[k]) or d or 0 end,
  getBoolForKey=function(_,k,d) if _store[k]==nil then return d or false end return _store[k]=="true" end,
  getDoubleForKey=function(_,k,d) return tonumber(_store[k]) or d or 0 end,
  setStringForKey=function(_,k,v) _store[k]=tostring(v); _WEB_STORE_DIRTY=true end,
  setIntegerForKey=function(_,k,v) _store[k]=tostring(v); _WEB_STORE_DIRTY=true end,
  setBoolForKey=function(_,k,v) _store[k]=tostring(v); _WEB_STORE_DIRTY=true end,
  setDoubleForKey=function(_,k,v) _store[k]=tostring(v); _WEB_STORE_DIRTY=true end,
  flush=function() _WEB_STORE_DIRTY=true end } end}
`;

export const HEADLESS_USER_DEFAULT_STUB = `cc.UserDefault={getInstance=function() return {
  getStringForKey=function() return "" end, getIntegerForKey=function(_,d) return d or 0 end,
  getBoolForKey=function(_,d) return d or false end, getDoubleForKey=function(_,d) return d or 0 end,
  setStringForKey=function() end, setIntegerForKey=function() end, setBoolForKey=function() end,
  setDoubleForKey=function() end, flush=function() end } end}
`;

export const LUA_STUBS_TAIL = `cc.Director={getInstance=function() return {getScheduler=function() return {scheduleScriptFunc=function() return 1 end, unscheduleScriptEntry=function() end} end,getRunningScene=function() return nil end,replaceScene=function() end,endToLua=function() end,getTextureCache=function() return {} end} end}
cc.size=function(w,h) return {width=w,height=h} end
cc.p=function(x,y) return {x=x,y=y} end
cc.DEGREES_TO_RADIANS=function(d) return d*math.pi/180 end
ccui={}
path = "res/data/"
`;

export const BOOT_LUA = `
local time = require "manager.time"; time:Init()
require "common.ext.init"
local data_template = require "manager.data_template"; data_template:Init()
local guard=0
while not data_template.is_load_complete and guard<50 do data_template:LoadFromCSV(); guard=guard+1 end
`;
