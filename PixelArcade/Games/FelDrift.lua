--[[
Pixel Arcade: Fel Drift.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

A fighter adrift in the Twisting Nether, flying your faction's colors
(Alliance blue and gold, or Horde red and black). Turn, thrust and fire fel
bolts; big fel rocks break into smaller ones, the smallest crumble away.
Space wraps around at the edges. A fel imp on a spinning disc raids now and
then and shoots back. Blink (down) jumps to a random spot when cornered.
]]

local _, ns = ...
local W, H = ns.W, ns.H
local PI2 = math.pi * 2
local sin, cos, sqrt, floor, atan2 = math.sin, math.cos, math.sqrt, math.floor, math.atan2

local TURN = 4.6           -- radians a second
local THRUST = 170         -- pixels a second, per second
local DRAG = 0.55          -- share of speed lost a second
local MAXSPEED = 190
local BOLT_SPEED = 270
local BOLT_LIFE = 0.85
local MAX_BOLTS = 4
local ROCK = {             -- by size: radius, speed range, points, sprite, sound
  [3] = { r = 14, lo = 18, hi = 38, pts = 20, sprite = "drift_rockL", boom = "drift_boomL" },
  [2] = { r = 7, lo = 32, hi = 58, pts = 50, sprite = "drift_rockM", boom = "drift_boomS" },
  [1] = { r = 3.5, lo = 48, hi = 88, pts = 100, sprite = "drift_rockS", boom = "drift_boomS" },
}
local IMP_POINTS = 250
local EXTRA_LIFE = 10000

local G = {}

local SHIP_R = 6            -- the fighter's hit size

local function newShip()
  return { x = W / 2, y = H / 2, vx = 0, vy = 0, a = 0, safe = 2.5, alive = true }
end

local function spawnRock(s, size, x, y)
  local d = ROCK[size]
  local ang = s.rng() * PI2
  local speed = d.lo + s.rng() * (d.hi - d.lo) * (1 + (s.wave - 1) * 0.06)
  s.rocks[#s.rocks + 1] = { x = x, y = y, vx = cos(ang) * speed, vy = sin(ang) * speed,
                            size = size, v = s.rng(0, 2) }
end

local function startWave(s)
  s.wave = s.wave + 1
  s.banner = 2
  s.impTimer = 12 + s.rng() * 8
  local n = math.min(3 + s.wave, 10)
  for _ = 1, n do
    -- rocks start away from the ship
    local x, y
    repeat
      x, y = s.rng() * W, s.rng() * H
    until not ns.Hit(x, y, 0, s.ship.x, s.ship.y, 70)
    spawnRock(s, 3, x, y)
  end
end

function G.New(seed)
  local s = { rng = ns.Random(seed or 1), score = 0, lives = 3, wave = 0, nextLife = EXTRA_LIFE,
              rocks = {}, bolts = {}, ebolts = {}, booms = {}, stars = {}, t = 0, blink = 0,
              faction = ns.Faction() }
  for i = 1, 48 do
    s.stars[i] = { x = s.rng(0, W - 1), y = s.rng(0, H - 1), k = s.rng(0, 9) }
  end
  s.ship = newShip()
  startWave(s)
  return s
end

local function addScore(s, n)
  s.score = s.score + n
  if s.score >= s.nextLife then
    s.nextLife = s.nextLife + EXTRA_LIFE
    s.lives = s.lives + 1
    ns.Sound("extra")
  end
end

local function boom(s, x, y)
  s.booms[#s.booms + 1] = { x = x, y = y, t = 0 }
end

local function breakRock(s, i)
  local r = table.remove(s.rocks, i)
  local d = ROCK[r.size]
  addScore(s, d.pts)
  boom(s, r.x, r.y)
  ns.Sound(d.boom)
  if r.size > 1 then
    spawnRock(s, r.size - 1, r.x, r.y)
    spawnRock(s, r.size - 1, r.x, r.y)
  end
end

local function killShip(s)
  local p = s.ship
  p.alive = false
  p.respawn = 2.2
  boom(s, p.x, p.y)
  ns.Sound("die")
  s.lives = s.lives - 1
end

local function move(o, dt)
  o.x = ns.Wrap(o.x + o.vx * dt, W)
  o.y = ns.Wrap(o.y + o.vy * dt, H)
end

-- distance on a screen that wraps around
local function wrapHit(ax, ay, ar, bx, by, br)
  local dx = math.abs(ax - bx); if dx > W / 2 then dx = W - dx end
  local dy = math.abs(ay - by); if dy > H / 2 then dy = H - dy end
  local r = ar + br
  return dx * dx + dy * dy <= r * r
end
G.WrapHit = wrapHit

local function updateShip(s, input, dt)
  local p = s.ship
  if not p.alive then
    p.respawn = p.respawn - dt
    if p.respawn <= 0 and s.lives > 0 then
      -- come back only once the middle is clear
      local clear = true
      for _, r in ipairs(s.rocks) do
        if wrapHit(r.x, r.y, ROCK[r.size].r, W / 2, H / 2, 36) then clear = false break end
      end
      if clear then s.ship = newShip() end
    end
    return
  end
  if input:Held("left") then p.a = p.a - TURN * dt end
  if input:Held("right") then p.a = p.a + TURN * dt end
  p.a = ns.Wrap(p.a, PI2)
  p.thrust = input:Held("up")
  if p.thrust then
    p.vx = p.vx + sin(p.a) * THRUST * dt
    p.vy = p.vy - cos(p.a) * THRUST * dt
    s.thrustSound = (s.thrustSound or 0) - dt
    if s.thrustSound <= 0 then ns.Sound("drift_thrust"); s.thrustSound = 0.12 end
  end
  local speed = sqrt(p.vx * p.vx + p.vy * p.vy)
  if speed > MAXSPEED then p.vx, p.vy = p.vx / speed * MAXSPEED, p.vy / speed * MAXSPEED end
  local keep = 1 - DRAG * dt
  p.vx, p.vy = p.vx * keep, p.vy * keep
  move(p, dt)
  if p.safe > 0 then p.safe = p.safe - dt end
  if input:Pressed("fire") and #s.bolts < MAX_BOLTS then
    s.bolts[#s.bolts + 1] = { x = p.x + sin(p.a) * 9, y = p.y - cos(p.a) * 9,
                              vx = sin(p.a) * BOLT_SPEED + p.vx, vy = -cos(p.a) * BOLT_SPEED + p.vy, life = BOLT_LIFE }
    ns.Sound("drift_shoot")
  end
  s.blink = math.max(0, s.blink - dt)
  if input:Pressed("down") and s.blink == 0 then
    -- blink: a jump to a random spot, then a short wait before the next one
    p.x, p.y, p.vx, p.vy = s.rng() * W, s.rng() * H, 0, 0
    s.blink = 1.5
    ns.Sound("select")
  end
end

local function updateImp(s, dt)
  local imp = s.imp
  if not imp then
    s.impTimer = s.impTimer - dt
    if s.impTimer <= 0 and #s.rocks > 0 then
      local fromLeft = s.rng() < 0.5
      s.imp = { x = fromLeft and -8 or W + 8, y = 20 + s.rng() * (H - 40), dir = fromLeft and 1 or -1,
                t = 0, shoot = 1.2, base = 0 }
      s.imp.base = s.imp.y
      ns.Sound("drift_imp")
    end
    return
  end
  imp.t = imp.t + dt
  imp.x = imp.x + imp.dir * (45 + s.wave * 3) * dt
  imp.y = ns.Wrap(imp.base + sin(imp.t * 2.2) * 28, H)
  imp.shoot = imp.shoot - dt
  local p = s.ship
  if imp.shoot <= 0 and p.alive then
    imp.shoot = math.max(0.7, 1.6 - s.wave * 0.08)
    -- aimed, a little off, like an imp would
    local ang = atan2(p.y - imp.y, p.x - imp.x) + (s.rng() - 0.5) * 0.5
    s.ebolts[#s.ebolts + 1] = { x = imp.x, y = imp.y, vx = cos(ang) * 120, vy = sin(ang) * 120, life = 1.6 }
  end
  if imp.x < -16 or imp.x > W + 16 then
    s.imp = nil
    s.impTimer = 10 + s.rng() * 10
  end
end

local function updateShots(list, dt)
  for i = #list, 1, -1 do
    local b = list[i]
    move(b, dt)
    b.life = b.life - dt
    if b.life <= 0 then table.remove(list, i) end
  end
end

local function collide(s)
  local p = s.ship
  -- bolts against rocks and the imp
  for bi = #s.bolts, 1, -1 do
    local b = s.bolts[bi]
    local gone = false
    for ri = #s.rocks, 1, -1 do
      local r = s.rocks[ri]
      if wrapHit(b.x, b.y, 1.5, r.x, r.y, ROCK[r.size].r) then
        breakRock(s, ri)
        gone = true
        break
      end
    end
    if not gone and s.imp and wrapHit(b.x, b.y, 1.5, s.imp.x, s.imp.y, 6) then
      addScore(s, IMP_POINTS)
      boom(s, s.imp.x, s.imp.y)
      ns.Sound("drift_boomL")
      s.imp = nil
      s.impTimer = 12 + s.rng() * 10
      gone = true
    end
    if gone then table.remove(s.bolts, bi) end
  end
  if not p.alive or p.safe > 0 then return end
  for ri = #s.rocks, 1, -1 do
    local r = s.rocks[ri]
    if wrapHit(p.x, p.y, SHIP_R, r.x, r.y, ROCK[r.size].r) then
      breakRock(s, ri)
      killShip(s)
      return
    end
  end
  for i = #s.ebolts, 1, -1 do
    local b = s.ebolts[i]
    if wrapHit(p.x, p.y, SHIP_R, b.x, b.y, 1.5) then
      table.remove(s.ebolts, i)
      killShip(s)
      return
    end
  end
  if s.imp and wrapHit(p.x, p.y, SHIP_R, s.imp.x, s.imp.y, 6) then
    boom(s, s.imp.x, s.imp.y)
    s.imp = nil
    s.impTimer = 12
    killShip(s)
  end
end

-- One step. Returns "over" when the last fighter is lost.
function G.Update(s, input, dt)
  s.t = s.t + dt
  if s.banner > 0 then s.banner = s.banner - dt end
  updateShip(s, input, dt)
  for _, r in ipairs(s.rocks) do move(r, dt) end
  updateShots(s.bolts, dt)
  updateShots(s.ebolts, dt)
  updateImp(s, dt)
  collide(s)
  for i = #s.booms, 1, -1 do
    local b = s.booms[i]
    b.t = b.t + dt
    if b.t >= 0.4 then table.remove(s.booms, i) end
  end
  if #s.rocks == 0 and not s.imp then
    s.clear = (s.clear or 1.5) - dt
    if s.clear <= 0 then s.clear = nil; startWave(s) end
  end
  if s.lives <= 0 and not s.ship.alive and s.ship.respawn <= 0 then return "over" end
end

-- draws a sprite, again on the far side when it crosses an edge
local function wrapped(screen, name, x, y, half, layer, r, g, b, a)
  screen:SpriteC(name, x, y, layer, r, g, b, a)
  local ox = (x < half and W) or (x > W - half and -W) or 0
  local oy = (y < half and H) or (y > H - half and -H) or 0
  if ox ~= 0 then screen:SpriteC(name, x + ox, y, layer, r, g, b, a) end
  if oy ~= 0 then screen:SpriteC(name, x, y + oy, layer, r, g, b, a) end
  if ox ~= 0 and oy ~= 0 then screen:SpriteC(name, x + ox, y + oy, layer, r, g, b, a) end
end

function G.Draw(s, screen)
  for _, st in ipairs(s.stars) do
    local twinkle = (floor(s.t * 3) + st.k) % 10
    local name = st.k == 0 and "star2" or (twinkle == 0 and "star1" or "star0")
    if twinkle ~= 5 then screen:SpriteC(name, st.x, st.y, "BACKGROUND", 0.7, 0.6, 1) end
  end
  for _, r in ipairs(s.rocks) do
    local d = ROCK[r.size]
    wrapped(screen, d.sprite .. r.v, r.x, r.y, d.r + 2)
  end
  for _, b in ipairs(s.bolts) do screen:SpriteC("drift_bolt", b.x, b.y) end
  for _, b in ipairs(s.ebolts) do screen:SpriteC("drift_impbolt", b.x, b.y) end
  if s.imp then
    screen:SpriteC(floor(s.t * 8) % 2 == 0 and "drift_imp0" or "drift_imp1", s.imp.x, s.imp.y)
  end
  local p = s.ship
  if p.alive and not (p.safe > 0 and floor(s.t * 10) % 2 == 0) then
    local frame = floor(p.a / PI2 * 16 + 0.5) % 16
    if p.thrust then
      local fx, fy = p.x - sin(p.a) * 9, p.y + cos(p.a) * 9
      screen:SpriteC(floor(s.t * 20) % 2 == 0 and "drift_flame0" or "drift_flame1", fx, fy)
    end
    wrapped(screen, "drift_" .. s.faction .. frame, p.x, p.y, 11)
  end
  for _, b in ipairs(s.booms) do
    screen:SpriteC("boom" .. math.min(3, floor(b.t / 0.1)), b.x, b.y)
  end
  -- the score bar
  screen:Text(ns.Pad(s.score), 6, 4, 1, 1, 1)
  screen:Text("HI " .. ns.Pad(math.max(s.score, ns.Best("drift"))), W / 2, 4, 0.72, 0.97, 0.1, "center")
  for i = 1, math.min(s.lives, 6) do screen:Sprite("life_" .. s.faction, W - 6 - i * 11, 3, "OVERLAY") end
  if s.banner > 0 then screen:Text("WAVE " .. s.wave, W / 2, H / 2 - 30, 0.35, 0.85, 0.33, "center") end
end

ns.RegisterGame({
  id = "drift",
  name = "FEL DRIFT",
  icon = function() return "drift_" .. ns.Faction() .. "2" end,
  New = G.New, Update = G.Update, Draw = G.Draw,
  about = { "BREAK THE FEL ROCKS", "OF THE TWISTING NETHER" },
  controls = { "LEFT RIGHT  TURN", "UP  THRUST", "SPACE  FIRE", "DOWN  BLINK" },
  logic = G,
})
