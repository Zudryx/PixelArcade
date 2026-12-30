-- Copyright (C) 2026 Zudryx. Part of Pixel Arcade, licensed under the GNU GPL v3 or later.
-- SPDX-License-Identifier: GPL-3.0-or-later
--
-- Pixel Arcade test harness: a small stand-in for the WoW interface API, then
-- tests that play both games step by step and drive the arcade window.
-- Run from the repository root:  texlua test/harness.lua   (or lua5.1 / 5.3)

unpack = unpack or table.unpack
local ADDON = "PixelArcade"
local passed = 0
local function check(cond, msg)
  if not cond then error("FAILED: " .. msg, 2) end
  passed = passed + 1
end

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

---------------------------------------------------------------- numbers and scores

local r1, r2 = ns.Random(42), ns.Random(42)
for _ = 1, 20 do check(r1() == r2(), "seeded random repeats") end
local r = ns.Random(7)
for _ = 1, 200 do local v = r(3, 5); check(v >= 3 and v <= 5, "random whole numbers stay in range") end
check(ns.Wrap(-1, 256) == 255 and ns.Wrap(257, 256) == 1, "wrap-around")
check(ns.SubmitScore("drift", 500) == 1, "first score is first place")
check(ns.SubmitScore("drift", 900) == 1 and ns.Best("drift") == 900, "a better score takes first place")
for i = 1, 12 do ns.SubmitScore("drift", 100 + i) end
check(#ns.Scores("drift") == 10, "ten scores kept")
check(ns.SubmitScore("drift", 1) == nil, "a score below the table is not kept")
check(ns.Scores("drift")[1].name == "Zudryx-Forever", "a score is filed under the character who played")
check(ns.ShowName("Zudryx-Forever") == "ZUDRYX" and ns.ShowName("Ëlf-Realm") == "LF", "names are drawn in capitals, without the realm")
-- the shared table: each player once, at their best
ns.db.scores = {}
check(ns.AddShared("drift", "Grom-Forever", 800, 3), "a guildmate's score is kept")
check(not ns.AddShared("drift", "Grom-Forever", 500, 2), "their worse score is not")
check(ns.AddShared("drift", "Grom-Forever", 1200, 4) and #ns.Shared("drift") == 1, "their better one replaces it")
check(not ns.AddShared("drift", "Bad-Forever", -5) and not ns.AddShared("drift", "Bad-Forever", 1e12), "nonsense scores are ignored")
ns.SubmitScore("drift", 1000, 2)
local board = ns.Board("drift")
check(#board == 2 and board[1].name == "Grom-Forever" and board[2].mine, "the guild and group table mixes their best with ours")
ns.db.scores, ns.db.shared = {}, {}

---------------------------------------------------------------- Fel Drift

local D = ns.games.drift
local L = D.logic
do
  local s = D.New(3)
  check(s.wave == 1 and #s.rocks == 4, "wave 1 has four big rocks")
  for _, rk in ipairs(s.rocks) do
    check(not ns.Hit(rk.x, rk.y, 0, s.ship.x, s.ship.y, 70), "rocks start away from the fighter")
  end
  -- turn and thrust
  local a0 = s.ship.a
  run(D, s, 0.25, pad({ right = true }))
  check(s.ship.a > a0, "right turns clockwise")
  s.ship.a, s.ship.vx, s.ship.vy = 0, 0, 0
  run(D, s, 0.25, pad({ up = true }))
  check(s.ship.vy < 0 and math.abs(s.ship.vx) < 1e-6, "thrust pushes the way the fighter faces")
  -- a bolt splits a big rock into two middle ones
  s.rocks = { { x = s.ship.x, y = s.ship.y - 50, vx = 0, vy = 0, size = 3, v = 0 } }
  s.ship.vx, s.ship.vy, s.ship.a, s.ship.safe = 0, 0, 0, 5
  D.Update(s, pad(nil, { fire = true }), ns.STEP)
  check(#s.bolts == 1, "fire launches a bolt")
  run(D, s, 0.3)
  check(#s.rocks == 2 and s.rocks[1].size == 2 and s.rocks[2].size == 2, "a big rock splits in two")
  check(s.score == 20, "a big rock is worth 20")
  -- small rocks crumble
  s.rocks = { { x = s.ship.x, y = s.ship.y - 30, vx = 0, vy = 0, size = 1, v = 0 } }
  s.bolts = {}
  D.Update(s, pad(nil, { fire = true }), ns.STEP)
  run(D, s, 0.3)
  check(#s.rocks == 0 and s.score == 120, "a small rock crumbles for 100")
  -- only four bolts at once
  s.rocks = { { x = 5, y = 5, vx = 0, vy = 0, size = 3, v = 0 } }
  s.bolts = {}
  for _ = 1, 6 do D.Update(s, pad(nil, { fire = true }), ns.STEP) end
  check(#s.bolts == 4, "four bolts at most")
  -- things wrap at the edges
  local o = { x = 255, y = 10, vx = 120, vy = 0 }
  s.rocks = { { x = 255, y = 10, vx = 120, vy = 0, size = 1, v = 0 } }
  s.bolts = {}
  D.Update(s, idle, ns.STEP)
  check(s.rocks[1].x < 10, "a rock leaving the right edge comes in on the left")
  check(L.WrapHit(1, 100, 3, 255, 100, 3), "hits count across the wrap")
end

do -- losing fighters, coming back, game over
  local s = D.New(9)
  s.rocks = { { x = s.ship.x, y = s.ship.y, vx = 0, vy = 0, size = 3, v = 0 } }
  s.ship.safe = 0
  D.Update(s, idle, ns.STEP)
  check(not s.ship.alive and s.lives == 2, "touching a rock costs a fighter")
  s.rocks = { { x = 10, y = 10, vx = 0, vy = 0, size = 1, v = 0 } }
  run(D, s, 2.5)
  check(s.ship.alive and s.ship.safe > 0, "a new fighter arrives, briefly safe")
  s.lives = 1
  s.ship.safe = 0
  s.rocks = { { x = s.ship.x, y = s.ship.y, vx = 0, vy = 0, size = 3, v = 0 } }
  local result = run(D, s, 4)
  check(result == "over" and s.lives == 0, "the last fighter lost ends the game")
end

do -- the next wave, the imp, an extra life
  local s = D.New(5)
  s.rocks = {}
  run(D, s, 1.6)
  check(s.wave == 2 and #s.rocks == 5, "clearing the rocks starts a bigger wave")
  s.impTimer = 0
  s.ship.safe = 99
  run(D, s, 3)
  check(s.imp ~= nil or #s.ebolts > 0, "the imp raids")
  local shots = 0
  for _ = 1, 600 do D.Update(s, idle, ns.STEP); if #s.ebolts > 0 then shots = shots + 1 end end
  check(shots > 0, "the imp shoots back")
  local lives = s.lives
  s.score = 9990
  s.rocks = { { x = s.ship.x, y = s.ship.y - 30, vx = 0, vy = 0, size = 1, v = 0 } }
  s.ship.a, s.ship.vx, s.ship.vy, s.imp, s.ebolts = 0, 0, 0, nil, {}
  D.Update(s, pad(nil, { fire = true }), ns.STEP)
  run(D, s, 0.3)
  check(s.lives == lives + 1, "an extra fighter every 10000")
end

---------------------------------------------------------------- Tanaris Outlaws

local O = ns.games.outlaws
local T = O.logic
-- most tests start past the opening wanted poster
local function NewOutlaws(seed)
  local s = O.New(seed)
  s.wanted = nil
  return s
end
do
  local s = NewOutlaws(4)
  s.quiet = true
  local p = s.player
  local x0, y0 = p.x, p.y
  run(O, s, 0.3, pad({ left = true, up = true }))
  check(s.player.x < x0 and s.player.y < y0, "the rifleman walks")
  -- the two-button controls: B (fireL) up-left, A (fireR) up-right, both straight
  local function volley(held, steps)
    s.shots = {}
    s.player.cool, s.player.held = 0, 0
    for _ = 1, steps or 6 do O.Update(s, pad(held), ns.STEP); if #s.shots > 0 then break end end
    return s.shots
  end
  -- he turns to face where he shoots, then back to facing up the street
  for _, case in ipairs({ { { fireL = true }, "L" }, { { fireR = true }, "R" }, { { fireL = true, fireR = true }, "U" } }) do
    O.Update(s, pad(case[1]), ns.STEP)
    check(s.player.aim == case[2], "firing " .. case[2] .. " turns him that way")
    check(ns.ATLAS["out_hero" .. case[2] .. "0"] and ns.ATLAS["out_hero" .. case[2] .. "1"], "pose " .. case[2] .. " has both walk frames")
  end
  O.Update(s, pad({ fireR = true }), ns.STEP)
  run(O, s, 0.5, pad({}))
  check(s.player.aim == "U", "he faces up again once he stops shooting")
  local DIAG = math.sqrt(0.5)
  for _, case in ipairs({ { { fireL = true }, -1, "B fires up and to the left" },
                          { { fireR = true }, 1, "A fires up and to the right" },
                          { { fireL = true, fireR = true }, 0, "A and B together fire straight ahead" } }) do
    local shots = volley(case[1])
    check(#shots == 2, case[3] .. ": both guns, twin shots")
    for _, sh in ipairs(shots) do
      local speed = math.sqrt(sh.vx * sh.vx + sh.vy * sh.vy)
      if case[2] == 0 then
        check(math.abs(sh.vx) < 1e-9 and sh.vy < 0, case[3])
      else
        check(sh.vx * case[2] > 0 and math.abs(math.abs(sh.vx) / speed - DIAG) < 1e-6, case[3] .. " at 45 degrees")
      end
    end
    local a1, b1 = shots[1], shots[2]
    local gap = math.sqrt((a1.x - b1.x) ^ 2 + (a1.y - b1.y) ^ 2)
    check(gap >= 10, case[3] .. ": a real gap between the twin shots (" .. gap .. ")")
  end
  -- pressing A a moment after B still fires straight, with no stray diagonal first
  s.shots = {}
  s.player.cool, s.player.held = 0, 0
  O.Update(s, pad({ fireL = true }), ns.STEP)
  O.Update(s, pad({ fireL = true, fireR = true }), ns.STEP)
  check(#s.shots == 2 and math.abs(s.shots[1].vx) < 1e-9, "A pressed just after B fires straight, nothing diagonal first")
  -- shots carry only so far; the rifle carries them further, bullets fly faster
  local function reach()
    local shots = volley({ fireL = true, fireR = true })
    local sh, y0, steps = shots[1], shots[1].y, 0
    s.foes, s.snipers = {}, {}
    while s.shots[1] == sh and steps < 400 do O.Update(s, idle, ns.STEP); steps = steps + 1 end
    return y0 - sh.y, math.abs(sh.vy)
  end
  s.player.y = 200
  local r0, v0 = reach()
  check(r0 > 80 and r0 < 120, "shots carry only so far (" .. math.floor(r0) .. ")")
  s.rifles = 2
  local r2 = reach()
  check(r2 > r0 + 40, "rifles carry shots further (" .. math.floor(r2) .. ")")
  s.rifles, s.bullets = 0, 2
  local _, v2 = reach()
  check(v2 > v0 + 40, "bullets make shots fly faster")
  s.bullets = 0
  -- buildings and things in the street block the way
  s.buildings, s.blocks, s.water = { { side = "left", kind = "store0", y0 = s.dist + 20, h = 200, windows = {} } }, {}, {}
  s.player.x, s.player.y = 128, 150
  for _ = 1, 300 do O.Update(s, pad({ left = true }), ns.STEP) end
  check(s.player.x >= 62 + 5 and s.player.x < 80, "the rifleman can't walk into a building")
  s.buildings = {}
  for _ = 1, 300 do O.Update(s, pad({ left = true }), ns.STEP) end
  check(s.player.x <= 12, "with nothing at the side, he can walk to the edge")
  s.player.x = 128
  s.blocks = { { kind = "out_fence", x = 128, y = s.dist + (224 - s.player.y) + 30, w = 38, h = 8 } }
  for _ = 1, 120 do O.Update(s, pad({ up = true }), ns.STEP) end
  local fy = T.ScreenY(s, s.blocks[1].y)
  check(s.player.y + 4 >= fy + 3, "a fence in the street stops him")
  s.blocks = {}
  s.player.x = 128
  -- a shot drops a bandit
  s.foes = { { kind = "bandit", x = s.player.x + 4, y = s.player.y - 40, hp = 1, stopAt = 999, wait = 0, vx = 0, shot = false, t = 0 } }
  s.shots, s.eshots, s.spawn, s.goblinSpawn, s.barrelSpawn = {}, {}, 99, 99, 99
  s.player.cool = 0
  local before = s.score
  for _ = 1, 4 do O.Update(s, pad({ fireL = true, fireR = true }), ns.STEP) end
  run(O, s, 0.4)
  check(#s.foes == 0 and s.score == before + 100, "a bandit is worth 100")
  -- a barrel takes three shots and drops something
  s.foes = { { kind = "barrel", x = s.player.x + 4, y = s.player.y - 30, hp = 3, flash = 0 } }
  for _ = 1, 3 do
    s.player.cool, s.player.held = 0, 0
    O.Update(s, pad({ fireL = true, fireR = true }), ns.STEP)
    run(O, s, 0.2)
  end
  check(#s.foes == 0 and #s.items == 1, "a barrel breaks open on the third shot")
  -- pick-ups
  s.items = { { kind = "out_boots", x = s.player.x, y = s.player.y, life = 9 } }
  O.Update(s, idle, ns.STEP)
  check(s.speedUps == 1 and #s.items == 0, "boots make the rifleman faster")
  s.items = { { kind = "out_rifle", x = s.player.x, y = s.player.y, life = 9 } }
  O.Update(s, idle, ns.STEP)
  check(s.rifles == 1, "a rifle is picked up")
  s.items = { { kind = "out_bullets", x = s.player.x, y = s.player.y, life = 9 } }
  O.Update(s, idle, ns.STEP)
  check(s.bullets == 1, "bullets are picked up")
  local lives = s.lives
  s.items = { { kind = "out_mug", x = s.player.x, y = s.player.y, life = 9 } }
  O.Update(s, idle, ns.STEP)
  check(s.lives == lives + 1, "ale is an extra life")
end

do -- the town: buildings, alleys, window riflemen
  local s = NewOutlaws(12)
  for _ = 1, 60 * 40 do
    s.player.safe = 5
    O.Update(s, idle, ns.STEP)
  end
  -- like the old Western shooters' stages, the street is mostly open: for
  -- every map, measure how much of its length has scenery at neither side,
  -- one side, or both
  for i, map in ipairs(ns.OUTLAW_MAPS) do
    local L, R = {}, {}
    for _, e in ipairs(map.scenery) do
      local t = e.side == "left" and L or R
      for y = e.y, e.y + ns.BUILDINGS[e.kind].h - 1, 8 do t[math.floor(y / 8)] = true end
    end
    for _, b in ipairs(map.blocks) do
      if b.kind:find("mesa") then
        local t = b.x < 128 and L or R
        for y = b.y - 48, b.y + 48, 8 do t[math.floor(y / 8)] = true end
      end
    end
    local open, both, rows = 0, 0, 0
    for r = 0, math.floor(map.length / 8) do
      rows = rows + 1
      if not L[r] and not R[r] then open = open + 1 elseif L[r] and R[r] then both = both + 1 end
    end
    check(open / rows > 0.3, ("map %d: much of the street is open (%d%%)"):format(i, math.floor(open * 100 / rows)))
    check(both / rows < 0.3, ("map %d: built up on both sides only here and there (%d%%)"):format(i, math.floor(both * 100 / rows)))
    check(#map.blocks + #(map.water or {}) * 2 >= 6, "map " .. i .. ": things stand in the street")
    check(#map.barrels >= 8, "map " .. i .. ": barrels along the way")
  end
  check(#ns.OUTLAW_MAPS[3].water >= 3, "the docks are crossed by water channels")
  for _, wt in ipairs(ns.OUTLAW_MAPS[3].water) do check(#wt.bridges >= 1, "every channel has a bridge") end
  -- a tumbleweed rolls across now and then, then is gone
  local rolled = false
  for _ = 1, 60 * 30 do
    s.player.safe = 5
    O.Update(s, idle, ns.STEP)
    if s.tumble then rolled = true end
    if rolled and not s.tumble then break end
  end
  check(rolled and s.tumble == nil, "a tumbleweed rolls across the street and away")
  -- a rifleman leans out of a window on screen, shoots, and can be shot
  s.snipers, s.eshots, s.foes = {}, {}, {}
  s.quiet = true
  s.buildings[#s.buildings + 1] = { side = "left", kind = "store0", y0 = s.dist + 40, h = 112, windows = ns.BUILDINGS.store0.windows }
  local sn = T.SpawnSniper(s)
  check(sn and sn.y > 18 and sn.y < 224 and (sn.x == ns.BUILDINGS.store0.lean or sn.x == 256 - 1 - ns.BUILDINGS.store0.lean), "a rifleman appears in a window")
  local fired = false
  for _ = 1, 80 do O.Update(s, idle, ns.STEP); if #s.eshots > 0 then fired = true end end
  check(fired, "the window rifleman shoots")
  s.snipers = {}
  sn = T.SpawnSniper(s)
  sn.t = 0.5
  local before = s.score
  s.shots = { { x = sn.x, y = sn.y + 2, vx = 0, vy = 0 } }
  O.Update(s, idle, ns.STEP)
  check(#s.snipers == 0 and s.score == before + 200, "a window rifleman is worth 200")
  -- the diagonals reach the windows: for every height a rifleman can appear
  -- at, on both sides, some spot on the street lets a held diagonal hit him
  for _, side in ipairs({ "left", "right" }) do
    local sx = side == "left" and ns.BUILDINGS.store0.lean or 256 - 1 - ns.BUILDINGS.store0.lean
    for sy = 18 + 24, 224 - 90, 8 do
      local reached = false
      for px = 64 + 10, 256 - 64 - 10, 4 do
        for py = 18 + 40, 224 - 18, 8 do
          if py > sy + 10 then
            local t = NewOutlaws(3)
            t.spawn, t.goblinSpawn, t.barrelSpawn, t.sniperSpawn, t.alleySpawn, t.tumbleSpawn = 99, 99, 99, 99, 99, 99
            t.dist = 3000                  -- past the march: nothing scrolls
            t.chief = { x = -999, y = -999, hp = 1e9, max = 1e9, dir = 0, fire = 1e9, summon = 1e9, flash = 0 }
            t.player.x, t.player.y, t.player.safe = px, py, 99
            local fake = { y0 = 0, h = 0 }
            t.snipers = { { b = fake, wy = 0, t = 0.5, shot = true, x = sx, y = sy } }
            -- keep the rifleman at his window while the shots fly
            for _ = 1, 90 do
              if t.snipers[1] then t.snipers[1].t = 0.5; t.snipers[1].y = sy end
              t.player.x, t.player.y = px, py
              T.Fire(t, side == "left" and "fireL" or "fireR")
              if #t.snipers == 0 then reached = true break end
            end
          end
          if reached then break end
        end
        if reached then break end
      end
      check(reached, ("a %s window rifleman at height %d can be shot diagonally"):format(side, sy))
    end
  end
  -- bandits step out of alleys
  local found = false
  for _ = 1, 60 * 30 do
    s.player.safe = 5
    s.foes = {}
    if T.SpawnFromAlley(s) then found = true break end
    O.Update(s, idle, ns.STEP)
  end
  check(found, "an alley on screen lets a bandit out")
  local f = s.foes[1]
  local startX = f.x
  for _ = 1, 30 do O.Update(s, idle, ns.STEP) end
  check(math.abs(f.x - 128) < math.abs(startX - 128), "the alley bandit walks into the street")
end

do -- bombs, bullets, losing boosts
  local s = NewOutlaws(6)
  s.spawn, s.goblinSpawn, s.barrelSpawn = 99, 99, 99
  s.player.safe = 0
  s.speedUps, s.rifles, s.bullets = 2, 2, 2
  s.bombs = { { x0 = 100, y0 = 40, x1 = s.player.x, y1 = s.player.y, t = 0, dur = 0.5 } }
  run(O, s, 0.6)
  check(not s.player.alive and s.lives == 2, "a bomb landing on him costs a life")
  check(s.speedUps == 1 and s.rifles == 1 and s.bullets == 1, "a lost life costs one of each pick-up")
  run(O, s, 2.5)
  check(s.player.alive, "the rifleman comes back")
  s.player.safe = 0
  s.eshots = { { x = s.player.x, y = s.player.y, vx = 0, vy = 0 } }
  O.Update(s, idle, ns.STEP)
  check(not s.player.alive, "an outlaw's bullet costs a life")
end

do -- the march, the chief, the next stage
  local s = NewOutlaws(8)
  -- without the wanted poster the street just goes on
  for _ = 1, 60 * 160 do
    s.player.safe = 5       -- untouchable, to see the whole stage
    s.hidden = nil          -- and never finds the poster
    O.Update(s, idle, ns.STEP)
    if s.chief then break end
  end
  check(not s.chief and s.dist > 3000 and s.lapEnd == 6000, "no poster, no boss: the town goes on")
  check(s.bannerText == "NO WANTED POSTER", "he is told why")
  s.hasPoster = true
  local reached = false
  for _ = 1, 60 * 160 do
    s.player.safe = 5
    O.Update(s, idle, ns.STEP)
    if s.chief then reached = true break end
  end
  check(reached and s.dist >= 6000, "with the poster, the boss waits at the end of the street")
  local c = s.chief
  run(O, s, 3)
  check(c.y >= 48, "the chief walks in")
  s.foes, s.eshots, s.bombs = {}, {}, {}
  s.player.safe = 999
  s.player.x = c.x
  local hits = 0
  for _ = 1, 60 * 60 do
    s.player.x = s.chief and s.chief.x or s.player.x
    s.player.y = 140
    O.Update(s, pad({ fireL = true, fireR = true }), ns.STEP)
    if not s.chief then break end
  end
  check(s.chief == nil and s.cleared, "the chief falls")
  check(s.score >= 5000, "the chief is worth 5000")
  run(O, s, 3.5)
  check(s.stage == 2 and s.dist < 50, "on to stage 2")
  check(s.wanted and not s.hasPoster and s.hidden, "stage 2 opens on a new poster, and hides a new copy")
end

do -- the wanted poster: read at the start, hidden on the street, shot loose
  local s = O.New(21)
  check(s.wanted and s.wanted > 3, "a stage opens on the boss's wanted poster")
  local dist = s.dist
  run(O, s, 0.3, pad({ fireL = true, fireR = true }))
  check(s.wanted and s.dist == dist, "the poster holds the stage, and can't be skipped by accident")
  run(O, s, 0.5, pad({ fireL = true, fireR = true }))
  check(not s.wanted, "fire skips the poster once it has been up a moment")
  local name, reward = T.Boss(s)
  check(name == "GORRUK" and reward == 5000, "stage 1's boss and his price")
  s.stage = 2
  check(T.Boss(s) == "TUSKS MCGRAW", "a different outlaw each stage")
  s.stage = 1
  check(s.hidden.y >= 1000 and s.hidden.y <= 2000, "the poster is hidden along the middle of the stage")
  -- walk up to it and shoot its patch of ground three times
  s.quiet = true
  s.dist = s.hidden.y - 140
  local hd = s.hidden
  local hy = T.ScreenY(s, hd.y)
  local hits = 0
  for _ = 1, 3 do
    s.shots = { { x = hd.x, y = hy + 3, vx = 0, vy = -60, left = 50 } }
    T.Fire(s, "none")
    hits = hits + 1
  end
  local poster
  for _, it in ipairs(s.items) do if it.kind == "out_wanted" then poster = it end end
  check(s.hidden == nil and poster, "three shots on the right spot turn up the poster")
  s.shots = { { x = 20, y = 100, vx = 0, vy = -60, left = 50 } }
  s.player.x, s.player.y = poster.x, poster.y
  T.Fire(s, "none")
  check(s.hasPoster, "he picks up the poster")
  check(ns.ATLAS.out_wanted and ns.ATLAS["font_24"], "the poster and the $ sign are on the sheet")
  -- the poster screen draws
  local scr = ns.NewScreen(UIParent)
  local s2 = O.New(3)
  scr:Begin(); O.Draw(s2, scr); scr:End()
  check(true, "the wanted poster screen draws")
end

do -- water is crossed on bridges; the scrolling street shoves him aside
  local s = NewOutlaws(4)
  s.quiet = true
  s.buildings, s.blocks = {}, {}
  s.player.x, s.player.y = 60, 180
  s.water = { { y = s.dist + (224 - 150), h = 64, bridges = { 128 } } }
  for _ = 1, 90 do O.Update(s, pad({ up = true }), ns.STEP); s.water[1].y = s.dist + (224 - 150) end
  check(s.player.y + 4 >= 150 - 1, "water stops him away from the bridge")
  s.player.x = 128
  for _ = 1, 200 do O.Update(s, pad({ up = true }), ns.STEP); s.water[1].y = s.dist + (224 - 150) end
  check(s.player.y < 86, "the bridge takes him across")
  -- a fence comes down onto him at the bottom of the screen: he is shoved sideways
  local t = NewOutlaws(4)
  t.quiet = true
  t.buildings, t.water = {}, {}
  t.player.x, t.player.y, t.player.safe = 128, 224 - 18, 99
  t.blocks = { { kind = "out_fence", x = 128, y = t.dist + 18 + 20, w = 38, h = 8 } }
  for _ = 1, 60 * 3 do O.Update(t, idle, ns.STEP) end
  check(math.abs(t.player.x - 128) >= 19 and t.player.alive, "pinned at the bottom, he is shoved clear of the fence")
end

do -- outlaws keep out of the water: they cross on the bridge
  local s = NewOutlaws(4)
  s.quiet = true
  s.buildings, s.blocks = {}, {}
  s.player.safe = 99
  -- a channel across the middle of the screen, bridged at x 160
  s.water = { { y = s.dist + (224 - 150), h = 64, bridges = { 160 } } }
  local f = { kind = "bandit", x = 90, y = 40, hp = 1, stopAt = 210, wait = 0, vx = 0, shot = false, t = 0 }
  s.foes = { f }
  local wet, crossed = false, false
  for _ = 1, 60 * 12 do
    O.Update(s, idle, ns.STEP)
    s.water[1].y = s.dist + (224 - 150)       -- hold the channel still on screen
    if f.y > 86 and f.y < 150 and math.abs(f.x - 160) > 14 then wet = true end
    if f.y > 160 then crossed = true end
    if not s.foes[1] then break end
  end
  check(not wet, "a bandit never walks through the water")
  check(crossed, "he crosses on the bridge instead")
  check(T.WetAt(s, 90, 120) and not T.WetAt(s, 160, 120), "the bridge is dry, the channel isn't")
end

do -- the maps are fixed: the same street every run
  local function street(seed)
    local s = NewOutlaws(seed)
    s.quiet = true
    local out = {}
    for _ = 1, 60 * 30 do
      O.Update(s, idle, ns.STEP)
      s.player.safe, s.lives = 1, 3
    end
    for _, b in ipairs(s.buildings) do out[#out + 1] = b.side .. b.kind .. b.y0 end
    for _, pr in ipairs(s.props) do out[#out + 1] = pr.kind .. pr.y end
    return table.concat(out, ","), s.hidden and (s.hidden.x .. "/" .. s.hidden.y)
  end
  local a, pa = street(101)
  local b, pb = street(202)
  check(a == b and #a > 0, "two runs walk down the same street")
  check(pa == pb, "with the poster hidden in the same place")
  local function waves(seed)
    local s = NewOutlaws(seed)
    local seen = {}
    for _ = 1, 60 * 40 do
      O.Update(s, idle, ns.STEP)
      s.player.safe, s.lives = 1, 3
      for _, f in ipairs(s.foes) do
        if not f.logged then f.logged = true; seen[#seen + 1] = f.kind .. math.floor(s.dist / 5) end
      end
    end
    return table.concat(seen, ",")
  end
  check(waves(5) == waves(77), "and the same outlaws come at the same places")
  for i, map in ipairs(ns.OUTLAW_MAPS) do
    for _, e in ipairs(map.scenery) do
      if not ns.BUILDINGS[e.kind] then check(false, "map " .. i .. ": unknown scenery " .. e.kind) end
    end
    for _, key in ipairs({ "decor", "blocks" }) do
      for _, e in ipairs(map[key]) do
        if not ns.ATLAS[e.kind] then check(false, "map " .. i .. ": unknown " .. key .. " " .. e.kind) end
      end
    end
    for _, key in ipairs({ "scenery", "decor", "blocks", "barrels" }) do
      local lastY = -1e9
      for _, e in ipairs(map[key]) do
        if e.y < lastY then check(false, "map " .. i .. ": " .. key .. " out of order") end
        lastY = e.y
      end
    end
    for _, b in ipairs(map.barrels) do
      if b.item ~= "empty" and not ({ boots = 1, rifle = 1, bullets = 1, ale = 1, horse = 1 })[b.item] then
        check(false, "map " .. i .. ": a barrel holds " .. tostring(b.item))
      end
    end
    local last = 0
    for _, w in ipairs(map.waves) do
      if w[1] < last then check(false, "map " .. i .. ": waves out of order at " .. w[1]) end
      last = w[1]
    end
    check(map.poster.y > 0 and map.poster.y < map.length, "map " .. i .. " hides its poster along the street")
  end
end

do -- five places, five bosses, then round again
  local s = NewOutlaws(9)
  local names = {}
  for st = 1, 6 do
    s.stage = st
    names[st] = T.Level(s).name
    local boss, reward, weapon, sprite = T.Boss(s)
    check(boss and weapon and ns.ATLAS[sprite] and ns.ATLAS[sprite .. "hit"], "stage " .. st .. " has a boss with art")
    check(reward == 5000 * st, "stage " .. st .. "'s reward")
  end
  check(names[1] ~= names[2] and names[5] ~= names[1] and names[6] == names[1], "five places, then the first again")
  check(#T.LEVELS == 5, "five levels")
  -- each place's outlaws wear its colours
  for st = 1, 5 do
    s.stage = st
    for _, n in ipairs({ "out_bandit0", "out_bandit1", "out_banditaim", "out_brute0", "out_brute1", "out_bruteaim", "out_sniper" }) do
      check(ns.ATLAS[n .. T.Colors(s)], n .. T.Colors(s) .. " is on the sheet")
    end
  end
  s.stage = 6
  check(T.Colors(s) == "", "round 2's town wears the town's colours again")
  -- each boss fights his own way
  local kinds = {}
  for st = 1, 5 do
    local b = NewOutlaws(10 + st)
    b.stage = st
    b.quiet = true
    b.player.safe = 999
    b.hasPoster, b.dist = true, b.lapEnd
    O.Update(b, idle, ns.STEP)
    check(b.chief and b.chief.attack == T.LEVELS[st].boss.attack, "boss " .. st .. " walks in")
    local most, seen = 0, {}
    local scr = ns.NewScreen(UIParent)
    for _ = 1, 60 * 9 do
      O.Update(b, idle, ns.STEP)
      b.player.safe = 999
      most = math.max(most, #b.eshots)
      for _, e in ipairs(b.eshots) do
        if e.axe then seen.axe = true end
        if e.big then seen.big = true end
        if e.back then seen.back = true end
      end
      scr:Begin(); O.Draw(b, scr); scr:End()
    end
    check(most > 0, T.LEVELS[st].boss.name .. " shoots")
    kinds[st] = { most = most, seen = seen }
  end
  check(kinds[2].seen.axe and kinds[2].seen.back, "the axes turn and come back")
  check(kinds[3].seen.big, "the cannon fires cannonballs")
  check(kinds[3].most >= 8, "which burst into shot")
  check(kinds[5].most > kinds[1].most * 2, "the gatling gun fills the street")
  for _, n in ipairs({ "out_axe0", "out_axe1", "out_cannonball" }) do check(ns.ATLAS[n], n .. " is on the sheet") end
  -- beating the fifth boss: the victory screen, then round 2
  local v = NewOutlaws(30)
  v.stage = 5
  v.quiet = true
  v.hasPoster, v.dist = true, v.lapEnd
  O.Update(v, idle, ns.STEP)
  run(O, v, 4)
  v.chief.hp = 1
  v.player.safe = 999
  v.shots = { { x = v.chief.x, y = v.chief.y + 4, vx = 0, vy = -10, left = 50 } }
  O.Update(v, idle, ns.STEP)
  check(v.victory and not v.chief, "the fifth boss falls: victory")
  local scr = ns.NewScreen(UIParent); scr:Begin(); O.Draw(v, scr); scr:End()
  run(O, v, 9)
  check(v.stage == 6 and T.Level(v).name == T.LEVELS[1].name and T.Round(v) == 2 and not v.victory, "then round 2, back in the town")
  check(v.wanted, "starting with a new poster")
end

do -- the horse
  local s = NewOutlaws(5)
  s.quiet = true
  local p = s.player
  p.safe = 0
  local walk = p.x
  run(O, s, 0.5, pad({ right = true }))
  local onFoot = p.x - walk
  s.eshots = { { x = 10, y = 10, vx = 0, vy = 0 }, { x = 30, y = 30, vx = 0, vy = 0 } }
  s.items = { { kind = "out_horse", x = p.x, y = p.y, life = 9 } }
  T.Fire(s, "none")
  check(p.horse == 3, "catching a horse: it takes three hits")
  check(#s.eshots == 0, "catching a horse sweeps the bullets off the street")
  p.x = 128
  run(O, s, 0.5, pad({ right = true }))
  check(p.x - 128 > onFoot * 1.5, "riding is much faster than walking")
  for k = 1, 2 do
    p.safe = 0
    T.HurtPlayer(s)
    check(p.alive and p.horse == 3 - k, "the horse takes hit " .. k)
  end
  p.safe = 0
  T.HurtPlayer(s)
  check(p.alive and not p.horse and p.safe >= 1.9, "the third hit fells the horse, and he gets a moment's grace")
  p.safe = 0
  T.HurtPlayer(s)
  check(not p.alive, "on foot again, a hit costs a life")
  -- riding into a barrel smashes it and hurts the horse
  local s2 = NewOutlaws(6)
  s2.quiet = true
  local p2 = s2.player
  p2.safe, p2.horse = 0, 3
  s2.foes = { { kind = "barrel", x = p2.x, y = p2.y, hp = 3, flash = 0 } }
  T.Fire(s2, "none")
  check(#s2.foes == 0 and p2.horse == 2, "riding into a barrel smashes it and costs the horse a hit")
  -- a horse waits in one barrel on every map
  for i, map in ipairs(ns.OUTLAW_MAPS) do
    local horses = 0
    for _, b in ipairs(map.barrels) do if b.item == "horse" then horses = horses + 1 end end
    check(horses == 1, "map " .. i .. " hides one horse")
  end
  local s3 = NewOutlaws(7)
  local found
  for _ = 1, 60 * 90 do
    O.Update(s3, idle, ns.STEP)
    s3.player.safe, s3.lives = 1, 3
    for _, f in ipairs(s3.foes) do if f.kind == "barrel" and f.item == "horse" then found = f end end
    if found then break end
  end
  check(found, "the horse's barrel comes into view where the map says")
  for _, n in ipairs({ "out_rideU0", "out_rideU1", "out_rideL0", "out_rideL1", "out_rideR0", "out_rideR1", "out_horse" }) do
    check(ns.ATLAS[n], n .. " is on the sheet")
  end
end

do -- the road and every building are on the sheet
  local s = NewOutlaws(2)
  local seen = {}
  for row = 0, 200 do for col = 2, 13 do seen[T.Ground(s, col, row)] = true end end
  check(seen.out_dirt0 and seen.out_dirt1, "both dirt patches are used")
  local kinds = 0
  for kind, info in pairs(ns.BUILDINGS) do
    kinds = kinds + 1
    check(ns.ATLAS["out_bld_" .. kind] ~= nil, kind .. " building on the sheet")
    check(ns.ATLAS["out_bld_" .. kind][4] == info.h + (info.top or 0), kind .. " building height matches, roof included")
  end
  check(kinds == 30, "every place's scenery is on the sheet")
  for _, level in ipairs(T.LEVELS) do
    for _, k in ipairs(level.types) do check(ns.BUILDINGS[k], level.name .. ": " .. k .. " scenery") end
    for _, k in ipairs(level.props) do check(ns.ATLAS[k], level.name .. ": " .. k .. " prop") end
    for _, k in ipairs(level.ground) do check(ns.ATLAS[k], level.name .. ": " .. k .. " street") end
  end
  for _, prop in ipairs({ "out_hitch", "out_trough", "out_crates", "out_barrels", "out_wheel", "out_signpost", "out_tumble0", "out_tumble1" }) do
    check(ns.ATLAS[prop] ~= nil, prop .. " on the sheet")
  end
  -- mirrored drawing swaps the left and right texture edges
  local scr2 = ns.NewScreen(UIParent)
  scr2:Begin()
  local t = scr2:SpriteFlip("out_bld_store0", 184, 0, "BORDER")
  check(t.__coord[1] > t.__coord[2], "the far side's buildings are mirrored")
end

do -- the gang: the muscle in the middle of a group, and out of the alleys
  local s = NewOutlaws(11)
  local seen = {}
  for _ = 1, 60 * 40 do
    O.Update(s, pad({}), ns.STEP)
    s.player.safe, s.lives = 1, 3
    for _, f in ipairs(s.foes) do if f.kind == "bandit" then seen[f.look or "bandit"] = true end end
  end
  check(seen.bandit and seen.brute, "both kinds of bandit turn up")
  for _, n in ipairs({ "out_brute0", "out_brute1", "out_bruteaim", "out_bandit0", "out_banditaim" }) do
    check(ns.ATLAS[n], n .. " is on the sheet")
  end
end

---------------------------------------------------------------- long random runs, drawn every step

local screen = ns.NewScreen(UIParent)
for _, def in ipairs(ns.games) do
  for seed = 1, 4 do
    local rnd = ns.Random(seed * 101)
    local s = def.New(seed)
    local actions = { "left", "right", "up", "down", "fire", "fireL", "fireR" }
    local held = {}
    local maxTex, over = 0, false
    for step = 1, 60 * 240 do
      if step % 9 == 0 then
        held = {}
        for _, a in ipairs(actions) do held[a] = rnd() < 0.35 end
      end
      local result = def.Update(s, pad(held, held), ns.STEP)
      if step % 3 == 0 then
        screen:Begin(); def.Draw(s, screen); screen:End()
        local n = 0
        for _, pool in pairs(screen.pools) do n = n + #pool end
        if n > maxTex then maxTex = n end
      end
      if result == "over" then over = true break end
    end
    check(maxTex < 700, def.id .. " seed " .. seed .. " keeps its textures in check (" .. maxTex .. ")")
  end
end
check(next(missing) == nil, "every sprite the games draw is on the sheet: " .. tostring(next(missing)))

---------------------------------------------------------------- the faction fighter

do
  local faction = "Horde"
  UnitFactionGroup = function() return faction end
  ns.db.faction = "auto"
  check(ns.Faction() == "horde" and D.New(1).faction == "horde", "a Horde character flies the Horde fighter")
  faction = "Alliance"
  check(ns.Faction() == "ally", "an Alliance character flies the Alliance fighter")
  SlashCmdList.PIXELARCADE("faction horde")
  check(ns.db.faction == "horde" and ns.Faction() == "horde", "/pixel faction horde overrides it")
  SlashCmdList.PIXELARCADE("faction auto")
  check(ns.Faction() == "ally", "/pixel faction auto follows the character again")
  for _, side in ipairs({ "ally", "horde" }) do
    for i = 0, 15 do check(ns.ATLAS["drift_" .. side .. i], side .. " fighter heading " .. i) end
    check(ns.ATLAS["life_" .. side], side .. " life icon")
  end
end

---------------------------------------------------------------- Flats Rally

local F = ns.games.rally
local RL = F.logic
local function rally(track, race)
  local s = F.New(5)
  s.track, s.race = track or 1, race or "qualify"
  s.phase, s.wait, s.rivals, s.chasing = "race", 0, {}, {}
  return s
end
local function hold(t) return { Held = function(_, a) return t[a] end, Pressed = function(_, a) return t["p_" .. a] end } end
local function drive(s, t, secs, flat)
  for _ = 1, math.floor(secs * 60) do
    if flat then s.player.x = s.player.x % 200 + 2000000 end   -- (keep to open track: see below)
    F.Update(s, hold(t), ns.STEP)
  end
end
do
  local s = F.New(5)
  check(s.phase == "ready" and s.player.v == 0, "a race starts at the line, waiting")
  run(F, s, 2.5)
  check(s.phase == "race", "then GO")
  -- a flat stretch to test speed on: a track with nothing on it
  local flat = { name = "TEST", lap = 100000, laps = 1, pieces = {}, qualify = { times = { 900, 950, 999 } }, main = {} }
  local realFirst = ns.RALLY_TRACKS[1]
  ns.RALLY_TRACKS[1] = flat
  local function onFlat() return rally(1) end
  local t = onFlat()
  drive(t, { gas = true }, 7)
  check(math.abs(t.player.v - 100) < 1, "the gas takes the bike to its top speed")
  check(math.abs(t.player.temp - 45) < 1, "and holds the engine warm, no hotter")
  drive(t, { gas = true, turbo = true }, 1)
  check(t.player.v > 120, "the turbo goes faster")
  check(t.player.temp > 60, "and heats the engine")
  drive(t, {}, 2)
  check(t.player.v == 0, "let go of the gas and the bike brakes")
  -- overheating
  t = onFlat()
  drive(t, { gas = true, turbo = true }, 6)
  check(t.player.hot and t.player.v == 0, "too much turbo overheats the engine and stalls the bike")
  drive(t, { gas = true }, 1)
  check(t.player.v == 0 and t.player.target == 4, "it pulls over to the side and can't go")
  drive(t, { gas = true }, 2.5)
  check(not t.player.hot and t.player.temp <= 46 and t.player.v > 0, "once it cools, off it goes")
  -- cool strip and mud
  flat.pieces = { { 500, "cool", 2 }, { 900, "mud", 64, { 2 } } }
  t = onFlat()
  t.player.temp = 80
  t.player.x, t.player.v = 495, 60
  drive(t, { gas = true }, 0.2)
  check(t.player.temp == 0 or t.player.temp < 5, "a cool strip cools the engine at once")
  t.player.x, t.player.v = 905, 100
  drive(t, { gas = true }, 0.1)
  check(t.player.v <= 40, "mud slows the bike right down")
  t.player.x, t.player.target, t.player.lane = 905, 1, 1
  t.player.v = 100
  drive(t, { gas = true }, 0.1)
  check(t.player.v > 90, "the next lane over is clear of it")
  flat.pieces = {}
  -- lanes
  t = onFlat()
  F.Update(t, hold({ p_up = true }), ns.STEP)
  run(F, t, 0.5)
  check(t.player.lane == 1, "up moves up a lane")
  F.Update(t, hold({ p_up = true }), ns.STEP)
  check(t.player.target == 1, "and not off the track")
  for _ = 1, 3 do F.Update(t, hold({ p_down = true }), ns.STEP) end
  run(F, t, 1)
  check(t.player.lane == 4, "down moves down, to the front lane")
  -- a jump: off the lip, through the air, onto the down slope
  flat.pieces = { { 600, "ramp", "big" } }
  local function jump(steer)
    local j = onFlat()
    j.player.x, j.player.v = 450, 120
    local flew, landedV = false, nil
    for _ = 1, 60 * 3 do
      local wasAir = j.player.air
      local keys = { gas = true }
      if j.player.air then
        if steer == "level" then                 -- bring the nose down to the flat
          keys.right = j.player.tilt > 0.05; keys.left = j.player.tilt < -0.05
        else
          keys.left = steer == "up"; keys.right = steer == "down"
        end
      end
      F.Update(j, hold(keys), ns.STEP)
      if j.player.air then flew = true end
      if wasAir and not j.player.air and not landedV then landedV = j.player.v end
      if j.player.crash then break end
    end
    return j, flew, landedV
  end
  local j, flew, landedV = jump("level")
  check(flew, "a big ramp at speed throws the bike into the air")
  check(not j.player.crash and landedV and landedV > 90, "tilt level with the ground for the landing and it keeps its speed")
  local _, _, sloppy = jump(nil)
  check(sloppy and sloppy < 70, "come down still nose-up and it loses speed")
  j = jump("up")
  check(j.player.crash, "landing nose-high, far off the slope, throws the rider")
  -- thrown: roll, then tap X to run back
  check(j.player.crash.dist >= 20, "the rider rolls on")
  run(F, j, 1)
  check(j.player.crash, "and doesn't get back on by himself")
  for _ = 1, 40 do F.Update(j, hold({ p_gas = true }), ns.STEP); F.Update(j, hold({}), ns.STEP) end
  check(not j.player.crash and j.player.v == 0, "tapping X runs him back to the bike")
  flat.pieces = {}
  -- other riders: running into one from behind throws you; one that hits you from behind falls
  t = onFlat()
  t.player.x, t.player.v = 300, 100
  t.rivals = { { kind = "gnome", x = 330, lane = 2, target = 2, z = 0, vz = 0, air = false, tilt = 0, v = 40, cruise = 40, temp = 0, wheel = 0 } }
  drive(t, { gas = true }, 0.5)
  check(t.player.crash, "run into a gnome from behind and you go down")
  t = onFlat()
  t.player.x, t.player.v = 300, 60
  t.rivals = { { kind = "chaser", x = 270, lane = 2, target = 2, z = 0, vz = 0, air = false, tilt = 0, v = 120, cruise = 0, temp = 0, wheel = 0 } }
  drive(t, { gas = true }, 0.5)
  check(not t.player.crash and t.rivals[1] and t.rivals[1].crash, "a rider who runs into you from behind goes down himself")
  t = onFlat()
  t.chasing = { { at = 200, lane = 3 } }
  t.player.x, t.player.v = 190, 100
  drive(t, { gas = true }, 0.5)
  local chaser
  for _, r in ipairs(t.rivals) do if r.kind == "chaser" then chaser = r end end
  check(chaser and chaser.x < t.player.x, "a chaser comes up from behind")
  ns.RALLY_TRACKS[1] = realFirst
  -- the finish: places against the clock, and on to the next race
  local f = rally(1, "qualify")
  local times = RL.Times(f)
  check(times[1] < times[2] and times[2] < times[3], "1st, 2nd and 3rd times in order")
  check(RL.Place(f, times[1] - 1) == 1 and RL.Place(f, times[3] - 0.01) == 3 and RL.Place(f, times[3] + 1) == 4, "a time places you")
  f.clock = times[2] - 0.5
  f.player.x = RL.Track(f).lap * 2 + 1
  F.Update(f, hold({ gas = true }), ns.STEP)
  check(f.phase == "result" and f.result.place == 2 and f.score > 0, "crossing the line after two laps: 2nd place, and points")
  run(F, f, 4.1)
  check(f.track == 1 and f.race == "main" and f.phase == "ready", "a qualifier won leads to the main race")
  f.phase, f.clock = "race", times[1]
  f.player.x = RL.Track(f).lap * 2 + 1
  F.Update(f, hold({}), ns.STEP)
  run(F, f, 4.1)
  check(f.track == 2 and f.race == "qualify", "the main race leads to the next track")
  f.track, f.race = 5, "main"
  local old = RL.Times(f)[3]
  f.phase, f.clock = "race", 1
  f.player.x = RL.Track(f).lap * 2 + 1
  F.Update(f, hold({}), ns.STEP)
  run(F, f, 4.1)
  check(f.track == 1 and f.round == 2, "after the fifth track, round 2 from the first")
  f.track = 5
  check(RL.Times(f)[3] < old, "and the times to beat are quicker")
  local o = rally(1)
  o.clock = 999
  o.player.x = RL.Track(o).lap * 2 + 1
  F.Update(o, hold({}), ns.STEP)
  local over
  for _ = 1, 60 * 5 do if F.Update(o, hold({}), ns.STEP) == "over" then over = true break end end
  check(o.result.place == 4 and over, "4th place ends the game")
  -- every track's data, and every sprite it draws
  for n, tr in ipairs(ns.RALLY_TRACKS) do
    local cools, last = 0, -1
    for _, pc in ipairs(tr.pieces) do
      if pc[1] < last then check(false, "track " .. n .. " pieces out of order") end
      last = pc[1]
      if pc[2] == "ramp" and not ns.RALLY.ramps[pc[3]] then check(false, "track " .. n .. ": no such ramp " .. pc[3]) end
      if pc[2] == "cool" then cools = cools + 1 end
    end
    check(cools >= 3, "track " .. n .. " has places to cool the engine")
    check(tr.qualify.times and tr.main.times, "track " .. n .. " has measured times")
  end
  for _, who in ipairs({ "you", "gnome", "chaser" }) do
    for i = 0, 5 do for st = 0, 1 do check(ns.ATLAS[("rally_%s%d%d"):format(who, i, st)], who .. " tilt " .. i) end end
    check(ns.ATLAS["rally_" .. who .. "bike"] and ns.ATLAS["rally_" .. who .. "roll3"], who .. " crash sprites")
  end
  for k in pairs(ns.RALLY.ramps) do check(ns.ATLAS["rally_ramp_" .. k], k .. " ramp drawn") end
  -- a whole race with rivals, drawn every step, doesn't trip up
  local d = F.New(8)
  local scr = ns.NewScreen(UIParent)
  for i = 1, 60 * 30 do
    F.Update(d, hold({ gas = true, turbo = i % 120 < 60, p_up = i % 200 == 0, p_down = i % 330 == 0, left = i % 90 < 20 }), ns.STEP)
    if d.player.crash then F.Update(d, hold({ p_gas = true }), ns.STEP) end
    scr:Begin(); F.Draw(d, scr); scr:End()
  end
  check(d.player.x > 1000, "half a minute of racing covers ground")
end

---------------------------------------------------------------- sharing with guild and group

do
  local S = ns.Share
  local sent = {}
  local guild, group, instance = true, true, false
  C_ChatInfo = { SendAddonMessage = function(prefix, text, channel) sent[#sent + 1] = { prefix, text, channel } end,
                 RegisterAddonMessagePrefix = function() end }
  function IsInGuild() return guild end
  function IsInGroup(cat) if cat == 2 then return false end return group end
  function IsInRaid() return false end
  function IsInInstance() return instance end
  ns.db.scores, ns.db.shared = {}, {}
  ns.SubmitScore("drift", 4200, 5)
  ns.SubmitScore("outlaws", 9100, 2)
  sent = {}
  S.lastSend = -999
  local n = S.SendScores()
  check(n == 4 and sent[1][1] == "PixelArcade", "our best scores go to the guild and the group")
  local channels = {}
  for _, m in ipairs(sent) do channels[m[3]] = true end
  check(channels.GUILD and channels.PARTY, "on both channels")
  check(sent[1][2] == "S|drift|4200|5", "one short line per score")
  sent = {}
  check(S.SendScores() == 0, "and not again straight away")
  S.Receive("S|outlaws|12000|3", "GUILD", "Grom-Forever")
  check(ns.Shared("outlaws")[1] and ns.Shared("outlaws")[1].name == "Grom-Forever", "a guildmate's score lands on the shared table")
  S.Receive("S|outlaws|99999|3", "GUILD", "Zudryx-Forever")
  check(#ns.Shared("outlaws") == 1, "our own lines echoed back are ignored")
  S.Receive("S|nogame|10|1", "GUILD", "Grom-Forever")
  S.Receive("hello", "GUILD", "Grom-Forever")
  S.Receive("S|drift|abc|1", "GUILD", "Grom-Forever")
  check(#ns.Shared("drift") == 0, "anything that isn't an arcade score is ignored")
  S.Receive("S|drift|300|1", "PARTY", "Thrall")
  check(ns.Shared("drift")[1] and ns.Shared("drift")[1].name == "Thrall-Forever", "a name without a realm gets ours")
  sent = {}
  S.lastReply = -999
  S.Receive("R", "GUILD", "Grom-Forever")
  check(#sent > 0, "a request gets our scores")
  sent = {}
  S.Receive("R", "GUILD", "Jaina-Forever")
  check(#sent == 0, "but only once a minute, however many ask")
  instance = true
  S.lastSend = -999
  check(S.SendScores() == 0 and S.Request() == 0, "quiet inside instances")
  instance = false
  inCombat = true
  check(S.SendScores(true) == 0, "quiet in combat")
  inCombat = false
  SlashCmdList.PIXELARCADE("share off")
  check(ns.db.share == false and S.SendScores(true) == 0, "/pixel share off stops it")
  SlashCmdList.PIXELARCADE("share on")
  guild, group = false, false
  sent = {}
  check(S.SendScores(true) == 0, "nothing to send to without a guild or group")
  ns.db.scores, ns.db.shared = {}, {}
end

---------------------------------------------------------------- the arcade window

local A = ns.Arcade
SlashCmdList.PIXELARCADE("")
local f = PixelArcadeFrame
check(f and f:IsShown(), "/pixel opens the arcade")
check(f.__keyboard == true and f.__propagate == false, "the open arcade takes the keyboard")
local function key(k) f.__scripts.OnKeyDown(f, k); A.Step(); f.__scripts.OnKeyUp(f, k) end
key("DOWN")
check(A.choice == 2, "down picks the next game")
key("UP")
check(A.choice == 1, "up picks the one before")
key("UP")
check(A.choice == #ns.games + 1, "the menu ends with the high scores")
A.Draw()
key("SPACE")
check(A.state == "scores", "which open the high score tables")
key("RIGHT")
check(A.boardGame == 2, "right goes to the next game's table")
key("DOWN")
check(A.board == 2, "down switches to the guild and group table")
A.Draw()
key("ESCAPE")
check(A.state == "menu" and f:IsShown(), "esc goes back to the menu, not out of the arcade")
A.choice = 1
key("SPACE")
check(A.state == "play" and A.def.id == "drift", "space starts the chosen game")
for _ = 1, 120 do A.Step(); A.Draw() end
check(A.ready <= 0, "the get-ready pause passes")
key("ESCAPE")
check(A.state == "pause" and f.__keyboard == true, "esc pauses, and the pause menu keeps the keyboard")
f.__scripts.OnUpdate(f, 0.5)
check(A.state == "pause", "a paused game stays paused")
A.Draw()
key("ESCAPE")
check(A.state == "play" and A.ready > 0, "esc again plays on, after a moment to get ready")
for _ = 1, 60 do A.Step() end
key("P")
check(A.state == "pause", "P pauses too")
key("DOWN")
check(A.pauseChoice == 2, "down picks MAIN MENU")
key("UP")
key("SPACE")
check(A.state == "play", "RESUME plays on")
for _ = 1, 60 do A.Step() end
key("P")
A.screen.frame.__scripts.OnMouseDown(A.screen.frame, "LeftButton")
check(A.state == "play" and f.__keyboard == true, "a click plays on")
-- combat
fire("PLAYER_REGEN_DISABLED")
inCombat = true
check(A.state == "pause" and f.__keyboard == false, "combat pauses the game and frees the keyboard")
A.screen.frame.__scripts.OnMouseDown(A.screen.frame, "LeftButton")
check(A.state == "pause" and f.__keyboard == false, "no playing on during combat")
A.Draw()
inCombat = false
fire("PLAYER_REGEN_ENABLED")
A.Resume()
check(A.state == "play", "after combat a game plays on")
-- game over saves the score
A.game.score = 1234
A.game.lives = 0
A.game.ship.alive = false
A.game.ship.respawn = 0
A.ready = 0
A.Step()
check(A.state == "over" and A.place == 1 and ns.Best("drift") == 1234, "game over saves the high score")
check(ns.Scores("drift")[1].name == "Zudryx-Forever", "under the player's name")
for _ = 1, 30 do A.Step(); A.Draw() end
key("SPACE")
check(A.state == "over", "game over waits a moment before space continues")
for _ = 1, 60 do A.Step() end
key("RIGHT")
check(A.board == 2, "the game over screen can show the guild and group table")
A.Draw()
key("SPACE")
check(A.state == "menu", "then space goes back to the menu")
-- the pause menu's other choices
A.choice = 1
key("SPACE")
for _ = 1, 120 do A.Step() end
key("P"); key("DOWN"); key("SPACE")
check(A.state == "menu" and A.game == nil, "MAIN MENU leaves the game for the menu")
A.choice = 1
key("SPACE")
for _ = 1, 120 do A.Step() end
key("P"); key("DOWN"); key("DOWN"); key("SPACE")
check(not f:IsShown() and f.__keyboard == false, "CLOSE ARCADE closes the window and frees the keyboard")
SlashCmdList.PIXELARCADE("")
A.Menu()
-- an error in a game stops the game, not the addon
local saved = ns.games.outlaws.Update
ns.games.outlaws.Update = function() error("boom") end
A.choice = 2
key("SPACE")
for _ = 1, 400 do A.Step() end
check(A.state == "menu" and #ns.db.errors == 1, "a game error goes back to the menu and is logged")
ns.games.outlaws.Update = saved
-- closing the window lets go
key("ESCAPE")
check(not f:IsShown() and f.__keyboard == false, "esc in the menu closes the arcade and frees the keyboard")
-- commands
SlashCmdList.PIXELARCADE("scale 3")
check(ns.db.scale == 3 and A.screen.frame.__scale == 3, "/pixel scale changes the screen size")
SlashCmdList.PIXELARCADE("scale 9")
check(ns.db.scale > 4, "/pixel scale goes past x4 on a big enough screen")
check(ns.db.scale * 224 + 28 <= 1080, "a full-size window still fits on screen")
A.ResizeTo(2.3)
check(ns.db.scale == 2.25, "sizes snap to quarter steps")
A.ResizeTo(0.2)
check(ns.db.scale == 1, "never smaller than x1")
-- dragging the corner grip
local grip
for _, fr in ipairs(frames) do
  if rawget(fr, "__parent") == A.frame and fr.__scripts.OnMouseDown and rawget(fr, "__kind") == "Button" and fr.__w == 16 then grip = fr end
end
check(grip, "the window has a resize grip")
if grip then
  A.frame.GetLeft = function() return 100 end
  A.frame.GetTop = function() return 900 end
  A.frame.GetEffectiveScale = function() return 1 end
  SetMockCursor(500, 300)
  grip.__scripts.OnMouseDown(grip)
  SetMockCursor(500 + 256, 300)
  grip.__scripts.OnUpdate(grip, 0.016)
  check(ns.db.scale == 2, "dragging the grip right by one screen-width grows the game one step")
  local p = A.frame.__points[1]
  check(p and p[1] == "TOPLEFT" and p[4] == 100 and p[5] == 900, "the top-left corner stays put while resizing")
  grip.__scripts.OnMouseUp(grip)
  check(grip.__scripts.OnUpdate == nil and ns.db.point and ns.db.point[1] == "TOPLEFT", "letting go stops resizing and saves the spot")
end
SlashCmdList.PIXELARCADE("scale 3")
SlashCmdList.PIXELARCADE("sound off")
check(ns.db.sound == false, "/pixel sound off")
local n = #sounds
ns.Sound("select")
check(#sounds == n, "no sound when it is off")
SlashCmdList.PIXELARCADE("scores")
check(chat[#chat - 2]:find("TANARIS OUTLAWS") and chat[#chat - 1]:find("FLATS RALLY") and chat[#chat]:find("DEATHOLME"), "/pixel scores lists every game")
check(#UISpecialFrames == 1, "esc can close the window when it is not playing")
-- the CRT look
local scr = A.screen
check(scr.crt and scr.crt:IsShown(), "the CRT look is on by default")
check(scr.crt.__level > scr.ink:GetFrameLevel(), "the CRT glass sits above everything drawn")
local c = scr.scan.__coord
check(c[2] == 256 / 8 and c[4] == 224 * 2 / 8, "scanlines tile two texel rows to each NES pixel row")
check(scr.scan.__texture[2] == "REPEAT" and scr.scan.__texture[4] == "NEAREST", "scanlines repeat, crisp")
SlashCmdList.PIXELARCADE("crt off")
check(ns.db.crt == "off" and not scr.crt:IsShown(), "/pixel crt off removes it")
SlashCmdList.PIXELARCADE("crt strong")
check(scr.crt:IsShown() and scr.scan.__alpha > 0.3, "/pixel crt strong darkens the scanlines")
SlashCmdList.PIXELARCADE("crt on")
check(ns.db.crt == "soft" and scr.scan.__alpha < 0.3, "/pixel crt on is the soft look")

-- Deatholme
do
  local def = ns.games.deatholme
  local G = def.logic
  local STEP = ns.STEP
  local function steps(s, n, held, pressed)
    local r
    for _ = 1, n do r = def.Update(s, pad(held or {}, pressed or {}), STEP); if r then return r end end
  end
  local function tap(s, held, pressed) return def.Update(s, pad(held or {}, pressed), STEP) end
  local function calm(s)
    s.foes = {}
    for i in ipairs(s.spawnT) do s.spawnT[i] = 99 end
  end
  local function fresh()
    local s = def.New(7)
    steps(s, 100)
    calm(s)
    return s
  end

  local s = def.New(7)
  check(s.phase == "ready" and s.hp == 16 and s.shards == 5 and s.whip == 1 and s.lives == 3 and s.time == 300,
        "Deatholme starts with full health, five shards, the leather whip, three lives and 300 on the clock")
  steps(s, 100)
  check(s.phase == "play", "the stage title gives way to play")
  -- walking
  s = fresh(); calm(s)
  local p = s.player
  local x0 = p.x
  steps(s, 60, { right = true }); calm(s)
  check(math.abs(p.x - x0 - 60) < 1.5 and p.face == 1, "she walks 60 pixels a second")
  -- the jump: a fixed arc, no steering
  s = fresh(); calm(s); p = s.player
  x0 = p.x
  tap(s, { right = true }, { jump = true })
  check(p.state == "air" and p.vx == 60, "a running jump carries her forward")
  local top, airSteps = p.y, 0
  while p.state == "air" and airSteps < 200 do
    tap(s, { left = true }); calm(s); airSteps = airSteps + 1
    top = math.min(top, p.y)
  end
  check(G.GROUND - top > 26 and G.GROUND - top < 30, "the jump rises about 28 pixels")
  check(airSteps > 38 and airSteps < 46, "and lasts about 0.7 seconds")
  check(p.x > x0 + 38, "holding the other way in the air does not steer")
  -- the whip: a wind-up, then the crack; the chain lengthens at level 3
  s = fresh(); calm(s); p = s.player
  tap(s, {}, { whip = true })
  check(p.attack and not G.WhipBox(s), "the whip winds up before it lands")
  steps(s, 11)
  local wx, wy, ww = G.WhipBox(s)
  check(wx and ww == 24 and wx > p.x, "then cracks forward 24 pixels")
  steps(s, 20)
  check(p.attack == nil and G.WhipBox(s) == nil, "and the swing ends")
  x0 = p.x
  tap(s, { right = true }, { whip = true }); steps(s, 8, { right = true })
  check(p.x == x0, "she plants her feet to swing")
  steps(s, 30)
  s.whip = 3
  tap(s, {}, { whip = true }); steps(s, 11)
  wx, wy, ww = G.WhipBox(s)
  check(ww == 36, "the long chain reaches 36 pixels")
  steps(s, 30)
  -- crouching whip strikes low
  tap(s, { down = true }, { whip = true }); steps(s, 11, { down = true })
  local _, wyLow = G.WhipBox(s)
  check(p.crouch and wyLow > wy, "down + whip cracks it low")
  steps(s, 30)
  -- a ghoul struck by the whip falls; a lamp struck drops what it holds
  s = fresh(); calm(s); p = s.player
  p.x = 130
  s.foes[1] = { kind = "ghoul", x = 152, y = G.GROUND, hp = 1, face = -1, t = 0, rise = 0 }
  local score0 = s.score
  tap(s, {}, { whip = true }); steps(s, 12)
  check(#s.foes == 0 and s.score == score0 + 100, "the whip fells a ghoul for 100 points")
  steps(s, 30); calm(s)
  local lamp = s.lamps[2]                          -- the one holding a fel crystal
  p.x = lamp.x - 20; p.face = 1
  tap(s, {}, { whip = true }); steps(s, 12)
  check(not lamp.lit and #s.items == 1 and s.items[1].kind == "crystal", "whipping a lamp drops what it holds")
  steps(s, 60); calm(s)
  p.x = s.items[1].x; steps(s, 2)
  check(s.whip == 2 and #s.items == 0, "a fel crystal upgrades the whip")
  -- getting hit: thrown back, two seconds untouchable
  s = fresh(); calm(s); p = s.player
  p.x = 120; p.face = 1
  G.Hurt(s, 2, 130)
  check(s.hp == 14 and p.state == "hurt" and p.vx < 0 and p.vy < 0 and p.safe == 2, "a hit throws her back, away from the foe")
  G.Hurt(s, 2, 130)
  check(s.hp == 14, "no second hit while she blinks")
  steps(s, 60); calm(s)
  check(p.state == "ground", "she lands after the knockback")
  -- stairs: up at the foot climbs, and the top lands her on the ledge
  s = fresh(); calm(s); p = s.player
  local sr = G.STAGES[1].stairs[1]
  p.x, s.cam = sr[1] + 3, sr[1] - 100
  tap(s, { up = true })
  check(p.state == "stairs" and p.x == sr[1], "up at a staircase's foot steps onto it")
  tap(s, {}, { jump = true })
  check(p.state == "stairs", "no jumping on stairs")
  steps(s, 90, { up = true }); calm(s)
  check(p.state == "ground" and p.y == sr[4] and p.x == sr[3], "climbing to the top puts her on the ledge")
  -- on the stair a hit doesn't knock her off
  p.x = sr[3]; tap(s, { down = true })
  check(p.state == "stairs", "down at the top steps back onto the stair")
  steps(s, 30, { down = true })
  G.Hurt(s, 2, p.x + 10)
  check(p.state == "stairs" and s.hp == 14, "a hit on the stairs hurts but doesn't throw her off")
  -- walking off a ledge drops straight down
  s = fresh(); calm(s); p = s.player
  local l = G.STAGES[1].ledges[1]
  p.x, p.y, s.cam = l[2] - 2, l[3], l[2] - 120
  steps(s, 10, { right = true })
  check(p.state == "air" and p.vx == 0, "walking off a ledge drops straight down")
  steps(s, 60); calm(s)
  check(p.state == "ground" and p.y == G.GROUND, "and lands on the road")
  -- the pit under the ledge costs a life; dying costs the upgrades
  s = fresh(); calm(s); p = s.player
  s.whip, s.sub, s.shards = 3, "axe", 20
  p.x, s.cam = 850, 760
  steps(s, 60); calm(s)
  check(s.phase == "dying", "falling into a pit is deadly")
  steps(s, 130)
  check(s.lives == 2 and s.phase == "ready" and s.whip == 1 and s.sub == nil and s.shards == 5 and s.hp == 16,
        "a lost life costs the whip upgrades, the thrown weapon and the shards")
  check(s.player.x >= 40 and s.player.x <= 1120, "and starts again at the last checkpoint")
  -- the thrown weapon: up + whip, one shard a throw
  s = fresh(); calm(s); p = s.player
  s.sub, s.shards = "dagger", 2
  tap(s, { up = true }, { whip = true })
  check(#s.shots == 1 and s.shots[1].kind == "dagger" and s.shards == 1 and not p.attack, "up + whip throws the dagger for a shard")
  steps(s, 120)
  s.shards = 0
  tap(s, { up = true }, { whip = true })
  check(#s.shots == 0 and p.attack, "with no shards, up + whip just cracks the whip")
  steps(s, 30)
  s.sub, s.shards = "axe", 3
  tap(s, { up = true }, { whip = true })
  local axe = s.shots[1]
  check(axe and axe.kind == "axe" and axe.vy < 0, "the axe is thrown in a high arc")
  steps(s, 30)
  check(axe.vy > 0, "and comes down")
  -- the timer
  s = fresh(); calm(s)
  s.time = 0.01
  steps(s, 2)
  check(s.phase == "dying", "running out of time costs a life")
  -- the boss's courtyard
  s = fresh(); calm(s); p = s.player
  local st = G.STAGES[1]
  p.x, s.cam, s.reached = st.arena + 100, st.arena - 10, st.arena
  steps(s, 30, { right = true })
  check(s.gate and s.cam == st.arena and s.boss and s.boss.kind == "banshee", "walking into the courtyard shuts the gate and wakes the Wailing Banshee")
  steps(s, 120, { left = true })
  check(p.x >= st.arena + 18, "the gate keeps her in")
  check(s.boss.mode ~= "wake", "the banshee starts her swoops")
  s.bossHp = 1
  s.boss.flash = 0
  s.boss.mode = "hover"
  G.Hurt(s, 0, nil); p.safe = 99
  s.boss.x, s.boss.y = p.x + 20, p.y - 20
  s.boss.hx, s.boss.hy = s.boss.x, s.boss.y
  p.state, p.face = "ground", 1
  tap(s, {}, { whip = true }); steps(s, 12)
  check(s.bossHp == 0 and s.boss.mode == "dead", "the whip finishes her")
  steps(s, 160)
  local orb
  for _, it in ipairs(s.items) do if it.kind == "orb" then orb = it end end
  check(orb and orb.landed, "she leaves a light that falls to the ground")
  p.x = orb.x
  steps(s, 2)
  check(s.phase == "clear", "taking it clears the stage")
  local before = s.score
  s.whip, s.sub, s.shards = 3, "axe", 9
  local n = 0
  while s.stage == 1 and n < 60 * 20 do tap(s); n = n + 1 end
  check(s.score > before, "the time left counts into the score")
  check(s.stage == 2 and s.phase == "ready" and s.time == 300, "then stage 2 begins, with a fresh clock")
  check(s.whip == 3 and s.sub == "axe" and s.shards == 9, "keeping the whip, the thrown weapon and the shards")
  check(s.player.x == G.STAGES[2].checkpoints[1], "at the start of the spire")
  -- stage 2: Windrunner Spire
  local function stage2()
    local s = def.New(9)
    G.NextStage(s)
    steps(s, 100)
    calm(s)
    return s
  end
  s = stage2(); p = s.player
  local st2 = G.STAGES[2]
  check(st2.look == "spire" and st2.boss == "greatgargoyle", "stage 2 is the spire, with the Great Gargoyle at the top")
  -- the gallery: a gap to jump
  check(G.Landing(st2, 778, 120, 130) == nil and G.Landing(st2, 770, 176, 180) == 176, "the gallery is broken over the hall")
  p.x, p.y, s.cam = 758, 128, 650
  tap(s, { right = true }, { jump = true })
  for _ = 1, 60 do tap(s, { right = true }); calm(s); if p.state == "ground" then break end end
  check(p.state == "ground" and p.y == 128 and p.x > 792, "a running jump clears the gap in the gallery")
  -- a ranger looses arrows
  s = stage2(); p = s.player
  p.x, s.cam = 120, 40
  local r1 = { kind = "ranger", x = 220, y = 176, hp = 2, face = -1, t = 0, cool = 0.1 }
  s.foes[1] = r1
  steps(s, 12)
  local arrowShot
  for _, sh in ipairs(s.shots) do if sh.kind == "arrow" then arrowShot = sh end end
  check(arrowShot and arrowShot.vx < 0 and not arrowShot.mine, "a Fallen Ranger looses an arrow at you")
  steps(s, 60)
  check(s.hp == 14, "the arrow hurts")
  check(r1.hp == 2 and not r1.dead, "rangers take two hits with the leather whip")
  -- an acolyte casts a bolt
  s = stage2(); p = s.player
  p.x, s.cam = 100, 0
  local ac = { kind = "acolyte", x = 200, y = 176, hp = 2, face = -1, t = 0, cool = 0, mode = "walk", home = 200 }
  s.foes[1] = ac
  steps(s, 2)
  check(ac.mode == "cast", "an acolyte stops to cast")
  steps(s, 30)
  local boltShot
  for _, sh in ipairs(s.shots) do if sh.kind == "bolt" then boltShot = sh end end
  check(boltShot and boltShot.vx < 0, "and hurls a fel bolt")
  -- shades drift in waves
  s = stage2(); p = s.player
  p.x, s.cam = 300, 190
  s.spawnT[1] = 0
  tap(s)
  local shade
  for _, f in ipairs(s.foes) do if f.kind == "shade" then shade = f end end
  check(shade, "shades drift in along the hall")
  local ys = {}
  for i = 1, 120 do tap(s); s.player.safe = 99; ys[#ys + 1] = shade.y end
  table.sort(ys)
  check(ys[#ys] - ys[1] > 20, "in long waves")
  -- loose blocks shake, then fall
  s = stage2(); p = s.player
  local bl = s.blocks[1]
  p.x, p.y, s.cam = bl.x - 30, 128, bl.x - 120        -- up on the gallery
  tap(s)
  check(bl.mode == "hang", "a loose block hangs until you're close")
  p.x = bl.x - 10
  tap(s)
  check(bl.mode == "shake", "then shakes")
  steps(s, 30)
  check(bl.mode == "fall" or bl.mode == "gone", "and drops")
  steps(s, 60)
  check(bl.mode == "gone" and s.hp == 13, "and hurts if it lands on you")
  -- Sunwell water: a lob that bursts into holy fire
  s = stage2(); p = s.player
  s.sub, s.shards = "water", 3
  p.x, s.cam = 120, 30
  local gh = { kind = "ghoul", x = 152, y = 176, hp = 3, face = -1, t = 0, rise = 0 }
  s.foes[1] = gh
  p.safe = 99
  tap(s, { up = true }, { whip = true })
  check(s.shots[1] and s.shots[1].kind == "water", "up + whip lobs the Sunwell water")
  steps(s, 40)
  local fl
  for _, sh in ipairs(s.shots) do if sh.kind == "flame" then fl = sh end end
  check(fl and fl.y == G.GROUND, "it bursts into holy fire on the floor")
  gh.x = fl.x
  steps(s, 50)
  check(gh.dead or #s.foes == 0, "the fire burns a ghoul again and again")
  steps(s, 60)
  check(#s.shots == 0, "then dies down")
  -- double and triple shot
  s = stage2(); p = s.player
  s.sub, s.shards = "dagger", 9
  p.x, s.cam = 40, 0
  tap(s, { up = true }, { whip = true }); steps(s, 20)
  tap(s, { up = true }, { whip = true })
  check(#s.shots == 1, "one dagger at a time")
  steps(s, 60)
  G.TakeItem(s, "multi2")
  tap(s, { up = true }, { whip = true }); steps(s, 18)
  tap(s, { up = true }, { whip = true })
  check(#s.shots == 2, "double shot lets two fly")
  steps(s, 60)
  G.TakeItem(s, "multi3")
  for _ = 1, 3 do tap(s, { up = true }, { whip = true }); steps(s, 18) end
  check(#s.shots == 3, "triple shot, three")
  G.TakeItem(s, "sub_axe")
  check(s.multi == 1 and s.sub == "axe", "a new weapon loses the shot upgrade")
  -- the hourglass
  s = stage2(); p = s.player
  s.sub, s.shards = "hourglass", 6
  p.x, s.cam = 40, 0
  local bt = { kind = "bat", x = 200, y = 150, baseY = 150, hp = 1, face = -1, t = 0, mode = "wave" }
  s.foes[1] = bt
  tap(s, { up = true }, { whip = true })
  check(s.freeze > 0 and s.shards == 1, "the hourglass stops time for five shards")
  local bx0 = bt.x
  steps(s, 60)
  check(bt.x == bx0, "foes hold still while it runs")
  steps(s, 150)
  check(s.freeze == 0 and bt.x ~= bx0, "then move again")
  s.shards = 4
  tap(s, { up = true }, { whip = true })
  check(s.freeze == 0, "it needs five shards")
  -- invisibility
  s = stage2(); p = s.player
  G.TakeItem(s, "potion")
  G.Hurt(s, 2, p.x + 5)
  check(s.hp == 16 and s.invisible > 0, "the invisibility potion keeps you from harm")
  steps(s, 60 * 7)
  G.Hurt(s, 2, p.x + 5)
  check(s.hp == 14, "for a while")
  -- the Naaru light
  s = stage2(); p = s.player
  s.foes[1] = { kind = "ghoul", x = p.x + 60, y = 176, hp = 1, face = -1, t = 0, rise = 0 }
  s.foes[2] = { kind = "shade", x = p.x + 100, y = 140, baseY = 140, hp = 1, face = -1, t = 0 }
  s.foes[3] = { kind = "ghoul", x = p.x + 900, y = 176, hp = 1, face = -1, t = 0, rise = 0 }
  G.TakeItem(s, "naaru")
  check(s.foes[1].dead and s.foes[2].dead and not s.foes[3].dead and s.flashWhite, "the Naaru light fells every foe on screen")
  -- the Great Gargoyle
  s = stage2(); p = s.player
  p.x, s.cam, s.reached = st2.arena + 100, st2.arena - 10, st2.arena
  steps(s, 30, { right = true })
  check(s.gate and s.boss and s.boss.kind == "greatgargoyle", "the Great Gargoyle wakes at the top of the spire")
  p.safe = 999
  local xs, crawlers = {}, 0
  for _ = 1, 60 * 8 do
    tap(s); p.safe = 999
    xs[#xs + 1] = s.boss.x
    for _, f in ipairs(s.foes) do if f.kind == "crawler" and f.landed then crawlers = crawlers + 1 end end
  end
  table.sort(xs)
  check(xs[#xs] - xs[1] > 150, "it sweeps back and forth across the hall")
  check(crawlers > 0, "dropping stone shards that creep along the floor")
  local cr
  for _, f in ipairs(s.foes) do if f.kind == "crawler" then cr = f end end
  if cr then
    local cx0 = cr.x
    tap(s)
    check((cr.x - cx0) * (p.x - cx0) > 0, "toward you")
  end
  s.bossHp = 1; s.boss.flash = 0
  s.boss.x, s.boss.y = p.x + 22, p.y - 20
  p.face, p.state = 1, "ground"
  s.boss.mode = "hold"                       -- held still for the test
  tap(s, {}, { whip = true }); steps(s, 12)
  check(s.boss.mode == "dead", "and falls to the whip")
  -- (and at the bottom of its waves a standing whip reaches it)
  local lowest = 110 + 36
  local _, by, _, bh = G.FoeBox({ kind = "greatgargoyle", x = 0, y = lowest })
  check(by + bh > G.GROUND - 27, "its lowest swoop comes within reach of a standing whip")
  local left = 0
  for _, f in ipairs(s.foes) do if f.kind == "crawler" then left = left + 1 end end
  check(left == 0, "its shards crumble with it")
  p.x = st2.arena + 30
  steps(s, 160)
  local orb2
  for _, it in ipairs(s.items) do if it.kind == "orb" then orb2 = it end end
  check(orb2, "it leaves a light")
  p.x = orb2.x; steps(s, 2)
  check(s.phase == "clear", "and taking it clears the spire")
  for _ = 1, 60 * 30 do tap(s); if s.stage == 3 then break end end
  check(s.stage == 3 and s.phase == "ready", "clearing the spire leads on to the Dead Scar")

  -- recoil: a struck boss reels back and can't touch you while it does
  s = fresh(); calm(s); p = s.player
  local st1 = G.STAGES[1]
  p.x, s.cam, s.reached = st1.arena + 100, st1.arena - 10, st1.arena
  steps(s, 30, { right = true })
  steps(s, 120)
  local bn = s.boss
  bn.mode, bn.t = "swoop", 0.5
  bn.sx, bn.sy, bn.tx, bn.ty = p.x + 60, 80, p.x + 18, p.y - 14
  bn.x, bn.y = p.x + 22, p.y - 22
  p.state, p.face, p.safe = "ground", 1, 0
  local hp0 = s.hp
  tap(s, {}, { whip = true }); steps(s, 11)
  check((bn.recoil or 0) > 0 and s.bossHp == 15, "a whip hit knocks the Banshee back")
  local bx1 = bn.x
  steps(s, 10)
  check(bn.x > bx1 and s.hp == hp0, "she reels away and can't touch you while she does")
  steps(s, 40)
  check(bn.mode == "hover" and bn.x > p.x + 30, "then picks a spot away from you before swooping again")
  -- the gargoyle wheels away when struck
  s = def.New(4); G.NextStage(s); steps(s, 100); calm(s); p = s.player
  local st2b = G.STAGES[2]
  p.x, s.cam, s.reached = st2b.arena + 100, st2b.arena - 10, st2b.arena
  steps(s, 30, { right = true }); steps(s, 110)
  local gg = s.boss
  gg.mode = "fly"; gg.dir = -1; gg.x, gg.y = p.x + 24, p.y - 20
  p.state, p.face = "ground", 1
  tap(s, {}, { whip = true }); steps(s, 11)
  check((gg.recoil or 0) > 0 and gg.rdir == 1, "a struck Great Gargoyle wheels away from you")

  -- stage 3: the Dead Scar
  local function stage3()
    local s = def.New(11)
    G.NextStage(s); G.NextStage(s)
    steps(s, 100)
    calm(s)
    return s
  end
  s = stage3(); p = s.player
  local st3 = G.STAGES[3]
  check(st3.look == "scar" and st3.boss == "abominations", "stage 3 is the Dead Scar, ending with Knucklerot and Luzran")
  -- plague pools are deadly
  p.x, s.cam = 1136, 1040
  steps(s, 80); calm(s)
  check(s.phase == "dying", "a plague pool is as deadly as a pit")
  -- a skull totem spits fire and takes six hits' worth
  s = stage3(); p = s.player
  p.x, s.cam = 300, 200
  local tt = { kind = "totem", x = 400, y = 176, hp = 6, face = -1, t = 0, cool = 0, high = false }
  s.foes[1] = tt
  tap(s)
  local fb
  for _, sh in ipairs(s.shots) do if sh.kind == "fireball" then fb = sh end end
  check(fb and fb.vx < 0, "a skull totem spits fel fire at you")
  steps(s, 110)
  local fb2
  for _, sh in ipairs(s.shots) do if sh.kind == "fireball" and sh ~= fb then fb2 = sh end end
  check(fb2 and fb2.y ~= fb.y, "high and low by turns")
  s.shots = {}
  p.x, p.safe = 376, 99
  tap(s, {}, { whip = true }); steps(s, 30)
  check(tt.hp == 5 and not tt.dead, "it takes more than one crack of the whip")
  -- a skeleton hurls bones in arcs
  s = stage3(); p = s.player
  p.x, s.cam = 220, 120
  local sk = { kind = "skeleton", x = 300, y = 176, hp = 2, face = -1, t = 0, cool = 0, home = 300 }
  s.foes[1] = sk
  tap(s)
  local bone
  for _, sh in ipairs(s.shots) do if sh.kind == "bone" then bone = sh end end
  check(bone and bone.vx < 0 and bone.vy < 0, "a skeleton hurls a bone up and at you")
  steps(s, 30)
  check(bone.vy > 0, "and it comes down")
  -- a plague horror heaves itself out of a pool when you're near
  s = stage3(); p = s.player
  p.x, s.cam = 470, 400
  for i, sp in ipairs(st3.spawns) do if sp[1] == "horror" and p.x >= sp[2] and p.x <= sp[3] then s.spawnT[i] = 0 end end
  tap(s)
  local hz
  for _, f in ipairs(s.foes) do if f.kind == "horror" then hz = f end end
  check(hz and hz.mode == "leap" and hz.vy < 0, "a plague horror leaps out of the pool")
  for _ = 1, 90 do tap(s); s.player.safe = 99; if hz.mode == "walk" then break end end
  check(hz.mode == "walk" and (hz.y == G.GROUND or hz.y == 128), "lands on the bank or the slab above")
  hz.cool = 0; tap(s)
  local glob
  for _, sh in ipairs(s.shots) do if sh.kind == "glob" then glob = sh end end
  check(glob, "and spits poison")
  -- Knucklerot and Luzran
  s = stage3(); p = s.player
  p.x, s.cam, s.reached = st3.arena + 100, st3.arena - 10, st3.arena
  steps(s, 30, { right = true })
  local bb = s.boss
  check(s.gate and bb and #G.BossBodies(bb) == 2 and bb.bodies[1].kind == "knucklerot" and bb.bodies[2].kind == "luzran",
        "Knucklerot and Luzran wait at the end of the scar")
  p.safe = 999
  local globbed, charged = false, false
  for _ = 1, 60 * 6 do
    tap(s); p.safe = 999
    for _, sh in ipairs(s.shots) do if sh.kind == "glob" then globbed = true end end
    if bb.bodies[2].charge then charged = true end
  end
  check(globbed, "Knucklerot spits poison")
  check(charged, "Luzran charges with his hook")
  -- whip one: it reels; the health bar is shared
  s.shots = {}
  local kn = bb.bodies[1]
  kn.recoil, kn.charge = 0, nil
  bb.bodies[2].x = st3.arena + ns.W - 30
  kn.x = p.x + 24; kn.cool = 9
  p.state, p.face, p.safe = "ground", 1, 0
  bb.flash = 0
  local hpb = s.bossHp
  tap(s, {}, { whip = true }); steps(s, 11)
  check(s.bossHp == hpb - G.WHIP_DMG[s.whip] and (kn.recoil or 0) > 0 and (bb.bodies[2].recoil or 0) == 0,
        "the one you hit reels; both share one health bar")
  local hp1 = s.hp
  kn.x = p.x + 4
  tap(s)
  check(s.hp == hp1, "a reeling abomination can't hurt you")
  -- finishing them
  s.bossHp = 1; bb.flash = 0
  kn.recoil = 0; kn.x = p.x + 24
  steps(s, 30)
  kn.x = p.x + 24; kn.recoil = 0; bb.flash = 0
  tap(s, {}, { whip = true }); steps(s, 11)
  check(bb.mode == "dead", "together they fall")
  p.x = st3.arena + 30
  steps(s, 160)
  local orb3
  for _, it in ipairs(s.items) do if it.kind == "orb" then orb3 = it end end
  check(orb3, "leaving the light")
  p.x = orb3.x; steps(s, 2)
  s.shards = 4
  local r3
  for _ = 1, 60 * 30 do r3 = tap(s); if r3 then break end end
  check(r3 == "over" and s.shards == 0, "after the last stage the shards count too, and the game ends")

  -- items fall to the ground and fade
  s = fresh(); calm(s)
  s.items[1] = { kind = "roast", x = 200, y = 120, vy = 0, t = 0 }
  steps(s, 60)
  check(s.items[1].landed and s.items[1].y == G.GROUND, "a dropped item falls to the road")
  steps(s, 60 * 7)
  check(#s.items == 0, "and fades if left")
  -- foes rise and fly in along their stretches
  s = def.New(3); steps(s, 100)
  steps(s, 60 * 6)
  local kinds = {}
  for _, f in ipairs(s.foes) do kinds[f.kind] = true end
  check(kinds.ghoul, "ghouls rise along the road")
  -- a long random run never errors
  for seed = 1, 3 do
    s = def.New(seed)
    local rnd = ns.Random(seed)
    local held, pressed = {}, {}
    for i = 1, 60 * 90 do
      if i % 10 == 0 then
        held = { left = rnd() < 0.2, right = rnd() < 0.6, up = rnd() < 0.15, down = rnd() < 0.1 }
        pressed = { whip = rnd() < 0.5, jump = rnd() < 0.2 }
      else pressed = {} end
      local res = def.Update(s, pad(held, pressed), STEP)
      if res then break end
    end
  end
  check(true, "ninety seconds of random play runs clean")
  -- every sprite the game draws is on the sheet
  for k in pairs(missing) do missing[k] = nil end
  s = def.New(1); steps(s, 100)
  local scr = ns.NewScreen(UIParent)
  for _, sc in ipairs({ "play", "ready", "clear" }) do
    s.phase = sc
    scr:Begin(); def.Draw(s, scr); scr:End()
  end
  local s2 = def.New(2); G.NextStage(s2); steps(s2, 100)
  s2.foes = {}
  for _, k in ipairs({ "ranger", "acolyte", "shade", "gargoyle", "crawler", "ghoul", "bat", "lynx" }) do
    local f = { kind = k, x = 120, y = 150, baseY = 150, hp = 1, face = 1, t = 0.3, rise = 0, mode = "walk", home = 120, cool = 1, landed = true }
    s2.foes[#s2.foes + 1] = f
  end
  s2.foes[1].loose = 0.2; s2.foes[2].mode = "cast"
  for _, k in ipairs({ "water", "flame", "arrow", "bolt", "dagger", "axe" }) do
    s2.shots[#s2.shots + 1] = { kind = k, x = 100, y = 170, vx = 1, vy = 0, face = 1, t = 0.1, hit = {} }
  end
  for k in pairs(G.ITEM_SPRITE) do s2.items[#s2.items + 1] = { kind = k, x = 60, y = 176, t = 0, landed = true } end
  s2.blocks[1].mode = "shake"
  s2.sub, s2.multi, s2.freeze, s2.invisible, s2.flashWhite = "hourglass", 3, 1, 1, 0.3
  s2.boss = { kind = "greatgargoyle", x = 120, y = 90, t = 0.3, mode = "fly", dir = -1, dropT = 1 }
  scr:Begin(); def.Draw(s2, scr); scr:End()
  s2.sub = "water"; scr:Begin(); def.Draw(s2, scr); scr:End()
  s2.phase = "clear"; scr:Begin(); def.Draw(s2, scr); scr:End()
  s2.phase = "ready"; scr:Begin(); def.Draw(s2, scr); scr:End()
  local s3 = def.New(3); G.NextStage(s3); G.NextStage(s3); steps(s3, 100)
  s3.foes = {}
  for _, k in ipairs({ "skeleton", "horror", "totem" }) do
    s3.foes[#s3.foes + 1] = { kind = k, x = 120, y = 176, hp = 2, face = -1, t = 0.3, mode = "walk", home = 120, cool = 1, throwT = 0.1 }
  end
  s3.foes[#s3.foes + 1] = { kind = "horror", x = 140, y = 160, hp = 2, face = 1, t = 0, mode = "leap", vx = 0, vy = 0 }
  for _, k in ipairs({ "bone", "glob", "fireball" }) do
    s3.shots[#s3.shots + 1] = { kind = k, x = 100, y = 150, vx = 1, vy = 0, face = 1, t = 0.15, hit = {} }
  end
  s3.cam = 470
  s3.boss = { kind = "abominations", t = 0.2, mode = "fight", flash = 0.2,
              bodies = { { kind = "knucklerot", x = 520, y = 176, face = -1, t = 0 }, { kind = "luzran", x = 560, y = 176, face = -1, t = 0, charge = 0.2 } } }
  scr:Begin(); def.Draw(s3, scr); scr:End()
  s.boss = { kind = "banshee", x = 100, y = 90, t = 0.2, mode = "hover", hx = 100, hy = 90 }
  s.shots[1] = { kind = "axe", x = 50, y = 100, vx = 0, vy = 0, t = 0, face = 1, hit = {} }
  s.items[1] = { kind = "orb", x = 60, y = 176, t = 0, landed = true, keep = true }
  s.player.attack = { t = 0.05, hit = {} }
  scr:Begin(); def.Draw(s, scr); scr:End()
  s.player.attack.t = 0.15
  scr:Begin(); def.Draw(s, scr); scr:End()
  s.player.attack.t = 0.2
  scr:Begin(); def.Draw(s, scr); scr:End()
  check(next(missing) == nil, "every Deatholme sprite is on the sheet")
end

-- reopening the window while a game is paused takes the keyboard back
do
  local f = A.frame
  f:Show()
  A.Start("outlaws")
  A.Pause()
  check(A.state == "pause" and f.__keyboard, "pausing keeps the keyboard")
  f:Hide()
  check(not f.__keyboard and f.__propagate == true, "closing the window gives the keyboard back to the game")
  f:Show()
  check(f.__keyboard == true and f.__propagate == false, "opening it again while paused takes the keyboard back")
  f.__scripts.OnKeyDown(f, "DOWN")
  A.Step()
  check(A.pauseChoice == 2, "the arrows move the pause menu after reopening")
  f.__scripts.OnKeyUp(f, "DOWN")
  A.pauseChoice = 1
  f.__scripts.OnKeyDown(f, "ENTER")
  A.Step()
  f.__scripts.OnKeyUp(f, "ENTER")
  check(A.state == "play", "and enter resumes the game")
  -- reopened in combat: no keyboard until combat ends and a click asks for it
  A.Pause(); f:Hide()
  inCombat = true
  f:Show()
  check(not f.__keyboard, "in combat, reopening leaves the keyboard alone")
  inCombat = false
  A.Menu(); f:Hide()
end

-- the minimap button
do
  local L = ns.Launch
  fire("PLAYER_LOGIN")
  local b = L.button
  check(b and b:IsShown(), "the minimap button appears at login")
  local p = b.__points[#b.__points]
  local r = 140 / 2 + 10
  local x, y = p[4], p[5]
  check(math.abs(math.sqrt(x * x + y * y) - r) < 0.01, "it sits on the minimap's rim")
  b.__scripts.OnClick(b, "LeftButton")
  check(A.frame:IsShown(), "clicking it opens the arcade")
  b.__scripts.OnClick(b, "LeftButton")
  check(not A.frame:IsShown(), "clicking again closes it")
  SetMockCursor(1800, 1100)                         -- straight above the minimap
  b.__scripts.OnDragStart(b)
  b.__scripts.OnUpdate(b)
  b.__scripts.OnDragStop(b)
  check(math.abs(ns.db.minimapAngle - 90) < 0.01 and b.__scripts.OnUpdate == nil, "dragging moves it around the rim and saves the spot")
  p = b.__points[#b.__points]
  check(math.abs(p[4]) < 0.01 and math.abs(p[5] - r) < 0.01, "it follows the drag to the top")
  SlashCmdList.PIXELARCADE("minimap off")
  check(not b:IsShown() and ns.db.minimap == false, "/pixel minimap off hides it")
  SlashCmdList.PIXELARCADE("minimap on")
  check(b:IsShown(), "/pixel minimap on brings it back")
end

-- the flight path offer
do
  local L = ns.Launch
  MockTaxi(true)
  fire("PLAYER_CONTROL_LOST")
  local o = L.offer
  check(o and o:IsShown(), "taking a flight path pops up the offer")
  check(not A.frame:IsShown(), "the offer does not open the arcade by itself")
  o:Hide()
  fire("PLAYER_CONTROL_LOST")
  check(not o:IsShown(), "closing it keeps it closed for the rest of that flight")
  MockTaxi(false)
  fire("PLAYER_CONTROL_GAINED")
  check(not L.flying, "landing ends the flight")
  MockTaxi(true)
  fire("PLAYER_CONTROL_LOST")
  check(o:IsShown(), "the next flight offers again")
  o.play.__scripts.OnClick(o.play)
  check(A.frame:IsShown() and not o:IsShown(), "its button opens Pixel Arcade")
  MockTaxi(false); fire("PLAYER_CONTROL_GAINED")
  check(A.frame:IsShown(), "landing does not close a game you are playing")
  A.frame:Hide()
  MockTaxi(true); A.frame:Show()
  fire("PLAYER_CONTROL_LOST")
  check(not o:IsShown(), "no offer when the arcade is already open")
  A.frame:Hide(); MockTaxi(false); fire("PLAYER_CONTROL_GAINED")
  SlashCmdList.PIXELARCADE("flight off")
  MockTaxi(true); fire("PLAYER_CONTROL_LOST")
  check(not o:IsShown(), "/pixel flight off turns the offer off")
  MockTaxi(false); fire("PLAYER_CONTROL_GAINED")
  SlashCmdList.PIXELARCADE("flight on")
  local errs = #ns.db.errors
  UnitOnTaxi = function() error("secret value") end
  fire("PLAYER_CONTROL_LOST")
  check(not o:IsShown() and #ns.db.errors == errs, "an unreadable taxi flag is treated as not flying")
end

print(("ok: %d checks passed"):format(passed))
