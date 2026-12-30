--[[
Pixel Arcade: an arcade of original NES-style games for WoW Forever.
Copyright (C) 2026 Zudryx

This program is free software: you can redistribute it and/or modify it under
the terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later
version. It is distributed WITHOUT ANY WARRANTY; see the GNU General Public
License (LICENSE) for details.
]]

local ADDON, ns = ...
ns.NAME = "Pixel Arcade"
ns.VERSION = "0.13.0-test"
ns.W, ns.H = 256, 224                         -- the screen, in NES pixels
ns.STEP = 1 / 60                              -- games run at a fixed 60 steps a second
ns.PATH = "Interface\\AddOns\\" .. ADDON .. "\\"

ns.games = {}
function ns.RegisterGame(def)
  ns.games[#ns.games + 1] = def
  def.index = #ns.games
  ns.games[def.id] = def
end

local DEFAULTS = { scale = 2, sound = true, faction = "auto", crt = "soft", scores = {}, shared = {}, share = true, errors = {},
  minimap = true, minimapAngle = 215, flightOffer = true }

function ns.LoadSettings()
  PixelArcadeDB = PixelArcadeDB or {}
  local db = PixelArcadeDB
  for k, v in pairs(DEFAULTS) do
    if db[k] == nil then db[k] = type(v) == "table" and {} or v end
  end
  ns.db = db
  return db
end

function ns.Say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff88d854Pixel Arcade|r: " .. msg)
end

function ns.Sound(name)
  if ns.db and ns.db.sound and PlaySoundFile then
    PlaySoundFile(ns.PATH .. "Sounds\\" .. name .. ".ogg", "SFX")
  end
end

-- An error inside a game stops that game, not the addon; /pixel errors lists them.
function ns.Guard(what, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    local list = ns.db and ns.db.errors
    if list and #list < 20 then list[#list + 1] = ns.VERSION .. " " .. what .. ": " .. tostring(err) end
  end
  return ok, err
end

-- Which side's fighter flies in Fel Drift: "ally" or "horde". On "auto" it
-- follows the character's faction.
function ns.Faction()
  local pick = ns.db and ns.db.faction or "auto"
  if pick == "horde" then return "horde" end
  if pick == "alliance" then return "ally" end
  local group = UnitFactionGroup and UnitFactionGroup("player")
  return group == "Horde" and "horde" or "ally"
end

---------------------------------------------------------------- numbers

-- A small seeded random generator (each game gets its own), so a run can be
-- replayed exactly: rng() gives 0..1, rng(a, b) a whole number from a to b.
function ns.Random(seed)
  local s = (seed or 1) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return function(a, b)
    s = (s * 16807) % 2147483647
    local f = (s - 1) / 2147483646
    if a then return a + math.floor(f * (b - a + 1)) end
    return f
  end
end

function ns.Clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

function ns.Wrap(v, size)
  v = v % size
  return v < 0 and v + size or v
end

function ns.Hit(ax, ay, ar, bx, by, br)
  local dx, dy, r = ax - bx, ay - by, ar + br
  return dx * dx + dy * dy <= r * r
end

---------------------------------------------------------------- high scores

ns.TOP = 10   -- places on each high score table

-- The name a score is filed under: the character who played it, as it is
-- spelled in the pixel font (letters only; the realm is kept for sharing).
function ns.PlayerName()
  local name, realm = UnitName and UnitName("player")
  if not name then return "PLAYER" end
  realm = realm and realm ~= "" and realm or (GetNormalizedRealmName and GetNormalizedRealmName()) or nil
  return realm and (name .. "-" .. realm) or name
end

-- How a name is drawn: no realm, capitals, only what the pixel font has.
function ns.ShowName(full)
  local name = (full or "?"):match("^[^%-]+") or "?"
  name = name:upper():gsub("[^A-Z0-9]", "")
  if name == "" then name = "?" end
  return name:sub(1, 12)
end

-- This account's table for a game: every character who plays here.
function ns.Scores(id)
  local all = ns.db.scores
  all[id] = all[id] or {}
  return all[id]
end

-- What other players' copies of the arcade have sent (guild and party).
function ns.Shared(id)
  local all = ns.db.shared
  all[id] = all[id] or {}
  return all[id]
end

function ns.Best(id)
  local list = ns.Scores(id)
  return list[1] and list[1].score or 0
end

local function insert(list, entry)
  local place = #list + 1
  for i, e in ipairs(list) do
    if entry.score > e.score then place = i break end
  end
  if place > ns.TOP then return nil end
  table.insert(list, place, entry)
  while #list > ns.TOP do table.remove(list) end
  return place
end

-- Returns the new score's place on this account's table, or nil when it misses.
function ns.SubmitScore(id, score, extra, name)
  if score <= 0 then return nil end
  local place = insert(ns.Scores(id), { score = score, extra = extra, at = time and time() or 0, name = name or ns.PlayerName() })
  if place and ns.OnNewScore then ns.OnNewScore(id) end
  return place
end

-- A score another player's arcade sent. Each player keeps only their best
-- on the shared table, so one player can't fill it. Returns true if kept.
function ns.AddShared(id, name, score, extra)
  if type(score) ~= "number" or score <= 0 or score > 99999999 or not name then return false end
  local list = ns.Shared(id)
  for i, e in ipairs(list) do
    if e.name == name then
      if score <= e.score then return false end
      table.remove(list, i)
      break
    end
  end
  return insert(list, { score = score, extra = extra, name = name, at = time and time() or 0 }) ~= nil
end

-- The guild and party table: shared scores plus this account's own best per
-- character, each player once, best first.
function ns.Board(id)
  local best, out = {}, {}
  local function add(e)
    if not best[e.name] or e.score > best[e.name].score then best[e.name] = e end
  end
  for _, e in ipairs(ns.Shared(id)) do add(e) end
  for _, e in ipairs(ns.Scores(id)) do add({ name = e.name or ns.PlayerName(), score = e.score, extra = e.extra, mine = true }) end
  for _, e in pairs(best) do out[#out + 1] = e end
  table.sort(out, function(a, b) return a.score > b.score end)
  while #out > ns.TOP do table.remove(out) end
  return out
end
