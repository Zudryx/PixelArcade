-- Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
-- The mock WoW client and addon loader, shared by the harness and the snapshot tool.
unpack = unpack or table.unpack
local ADDON = "PixelArcade"
local passed = 0
local function check(cond, msg)
  if not cond then error("FAILED: " .. msg, 2) end
  passed = passed + 1
end
MOCK_CHECKS = function() return passed end
---------------------------------------------------------------- the mock game client

local inCombat = false
local sounds = {}
local chat = {}
local frames = {}

local function newObject(kind)
  local o = { __kind = kind, __shown = true, __scripts = {}, __points = {}, __children = {} }
  return setmetatable(o, { __index = function(t, k)
    local m = rawget(t, "__methods_" .. k)
    if m then return m end
    return function() end   -- any other call is accepted and ignored
  end })
end

local Methods = {}
function Methods.Show(o) o.__shown = true; local s = o.__scripts.OnShow; if s then s(o) end end
function Methods.Hide(o)
  local was = o.__shown
  o.__shown = false
  if was then local s = o.__scripts.OnHide; if s then s(o) end end
end
function Methods.IsShown(o) return o.__shown end
function Methods.SetScript(o, name, fn) o.__scripts[name] = fn end
function Methods.GetScript(o, name) return o.__scripts[name] end
function Methods.SetSize(o, w, h) o.__w, o.__h = w, h end
function Methods.GetSize(o) return o.__w, o.__h end
function Methods.SetPoint(o, ...) o.__points[#o.__points + 1] = { ... } end
function Methods.ClearAllPoints(o) o.__points = {} end
function Methods.GetPoint(o, i) local p = o.__points[i or 1]; if p then return unpack(p) end end
function Methods.SetScale(o, s) o.__scale = s end
function Methods.SetFrameLevel(o, l) o.__level = l end
function Methods.GetFrameLevel(o) return rawget(o, "__level") or 1 end
function Methods.SetAlpha(o, a) o.__alpha = a end
function Methods.EnableKeyboard(o, on) o.__keyboard = on end
function Methods.SetPropagateKeyboardInput(o, on)
  if inCombat then error("SetPropagateKeyboardInput is protected in combat") end
  o.__propagate = on
end
function Methods.SetTexCoord(o, ...) o.__coord = { ... } end
function Methods.SetVertexColor(o, ...) o.__color = { ... } end
function Methods.SetTexture(o, ...) o.__texture = { ... } end
function Methods.CreateTexture(o, name, layer)
  local t = newObject("Texture")
  for k, v in pairs(Methods) do t["__methods_" .. k] = v end
  t.__layer = layer
  o.__textures = rawget(o, "__textures") or {}
  o.__textures[#o.__textures + 1] = t
  return t
end
function Methods.CreateFontString(o) return Methods.CreateTexture(o) end
function Methods.StartMoving() end
function Methods.StopMovingOrSizing() end

function CreateFrame(kind, name, parent)
  local f = newObject(kind)
  for k, v in pairs(Methods) do f["__methods_" .. k] = v end
  f.__name, f.__parent = name, parent
  if name then _G[name] = f end
  frames[#frames + 1] = f
  return f
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent:SetSize(1920, 1080)
function Methods.GetWidth(o) return rawget(o, "__w") or 0 end
function Methods.GetHeight(o) return rawget(o, "__h") or 0 end
for k, v in pairs(Methods) do UIParent["__methods_" .. k] = v end
local cursorX, cursorY = 0, 0
function GetCursorPosition() return cursorX, cursorY end
function SetMockCursor(x, y) cursorX, cursorY = x, y end
math.atan2 = math.atan2 or function(y, x) return math.atan(y, x) end
function Methods.GetCenter(o) return rawget(o, "__cx") or 0, rawget(o, "__cy") or 0 end
function Methods.GetEffectiveScale() return 1 end
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
Minimap.__cx, Minimap.__cy = 1800, 960
local onTaxi = false
function UnitOnTaxi() return onTaxi end
function MockTaxi(v) onTaxi = v end
GameTooltip = CreateFrame("Frame", "GameTooltip", UIParent)
function UnitName() return "Zudryx" end
function GetNormalizedRealmName() return "Forever" end
UISpecialFrames = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
SlashCmdList = {}
function PlaySoundFile(path) sounds[#sounds + 1] = path end
function InCombatLockdown() return inCombat end
local clock = 1000
function GetTime() return clock end
function time() return 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end

---------------------------------------------------------------- load the addon

local ns = {}
local toc = io.open(ADDON .. "/" .. ADDON .. ".toc"):read("*a")
for line in toc:gmatch("[^\r\n]+") do
  if not line:match("^##") and line:match("%.lua$") then
    local path = ADDON .. "/" .. line:gsub("\\", "/")
    local chunk = assert(loadfile(path))
    chunk(ADDON, ns)
  end
end
-- report any sprite the code asks for that the sheet does not have
local missing = {}
setmetatable(ns.ATLAS, { __index = function(_, k) missing[k] = true end })

local function fire(event, ...)
  for _, f in ipairs(frames) do
    local s = f.__scripts.OnEvent
    if s then s(f, event, ...) end
  end
end
fire("ADDON_LOADED", ADDON)
check(ns.db and PixelArcadeDB == ns.db, "settings loaded")
check(#ns.games == 4 and ns.games.drift and ns.games.outlaws and ns.games.rally and ns.games.deatholme, "all four games registered")

-- a scripted controller: hold and press actions by name
local function pad(held, pressed)
  held, pressed = held or {}, pressed or {}
  return {
    Held = function(_, a) return held[a] == true end,
    Pressed = function(_, a) return pressed[a] == true end,
  }
end
local idle = pad()
local function run(def, s, seconds, input)
  local result
  for _ = 1, math.floor(seconds * 60) do
    result = def.Update(s, input or idle, ns.STEP)
    if result then return result end
  end
end


MOCK_NS, MOCK_FIRE, MOCK_PAD, MOCK_RUN, MOCK_IDLE, MOCK_FRAMES = ns, fire, pad, run, idle, frames
MOCK_STATE = { sounds = sounds, chat = chat, missing = missing, combat = function(v) inCombat = v end }
