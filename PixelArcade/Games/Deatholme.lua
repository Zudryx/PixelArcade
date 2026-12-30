--[[
Pixel Arcade: Deatholme.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

A blood elf hunter with a fel-chain whip fights the Scourge from the
Ghostlands to Deatholme, played like the classic castle-crawling platformers:

- the whip cracks forward only, after a short wind-up; down + whip cracks
  it low. Fel crystals upgrade it twice: a fel chain that hits twice as hard,
  then a longer one.
- the jump is a fixed arc: no steering once you leave the ground. Walking off
  a ledge drops you straight down.
- stairs: stand at a staircase and press up (or down at its top) to climb.
  No jumping on stairs, and a hit there doesn't knock you off.
- a hit throws you back in an arc (into a pit, if you're careless) and you
  blink, untouchable, for two seconds.
- arcane shards, from lamps and fallen foes, power the sub-weapon: up + whip
  throws it. Dying costs you the whip upgrades, the sub-weapon and your shards.
- each stage has a timer; it running out costs a life.

This build has stage 1, the Ghostlands road, ending with the Wailing Banshee.
]]

local _, ns = ...
local G = {}
local W, H = ns.W, ns.H
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

---------------------------------------------------------------- tuning

local HUD = 40
local GROUND = 176            -- the road's surface (feet rest here)
local WALK = 60               -- px/s
local CLIMB = 40              -- px/s along a stair, each axis
local JUMP_V = 160            -- takeoff speed: a 28 px high, 0.7 s arc
local GRAVITY = 457
local FALL_MAX = 300
local BODY_W, BODY_H, CROUCH_H = 12, 30, 21
local WIND1, WIND2, CRACK, ATTACK_END = 0.10, 0.18, 0.30, 0.36   -- whip timing
local THROW_TIME = 0.26
local HURT_VX, HURT_VY = 64, 150
local SAFE_TIME = 2.0         -- untouchable after a hit
local MAX_HP = 16
local START_TIME = 300
local WHIP_LEN = { 24, 24, 36 }
local WHIP_DMG = { 1, 2, 2 }
G.WHIP_LEN, G.WHIP_DMG = WHIP_LEN, WHIP_DMG
G.GROUND, G.HUD = GROUND, HUD

---------------------------------------------------------------- stage 1: the Ghostlands road
-- x runs left to right in pixels; y is screen rows, feet on the surface.

local STAGES = {
  {
    name = "THE GHOSTLANDS ROAD",
    length = 1792,
    pits = { { 820, 960 } },                                    -- gaps in the road
    ledges = { { 700, 1052, 128 } },                            -- x0, x1, surface y
    stairs = { { 652, 176, 700, 128 }, { 1100, 176, 1052, 128 } },  -- bottom x, y, top x, y
    trees = { 96, 300, 560, 1180, 1420 },
    banners = { 40, 200, 360, 440, 600, 1200, 1360 },
    lamps = {                                                   -- x, base y, what it drops
      { 70, 176, "shard" }, { 150, 176, "crystal" }, { 236, 176, "shard" }, { 330, 176, "dagger" },
      { 420, 176, "shard" }, { 510, 176, "crystal" }, { 600, 176, "big" }, { 760, 128, "shard" },
      { 880, 128, "axe" }, { 990, 128, "bag_r" }, { 1150, 176, "shard" }, { 1260, 176, "roast" },
      { 1370, 176, "big" }, { 1480, 176, "shard" }, { 1600, 176, "shard" }, { 1740, 176, "big" },
    },
    ghouls = { { 0, 640 }, { 1110, 1500 } },                    -- stretches where ghouls rise
    bats = { { 700, 1052 }, { 1250, 1500 } },                   -- stretches where bats fly in
    lynxes = { 1220, 1330, 1450 },
    checkpoints = { 40, 1120, 1548 },
    arena = 1536,                                               -- the boss's courtyard begins
    boss = "banshee",
  },
}
G.STAGES = STAGES

function G.Stage(s) return STAGES[s.stage] end

---------------------------------------------------------------- the ground

local function inPit(st, x)
  for _, p in ipairs(st.pits) do if x > p[1] and x < p[2] then return true end end
  return false
end

-- The surface under x that a body falling from y0 to y1 lands on, if any.
local function landing(st, x, y0, y1)
  local best
  for _, l in ipairs(st.ledges) do
    if x >= l[1] and x <= l[2] and y0 <= l[3] and y1 >= l[3] then best = l[3] end
  end
  if not best and not inPit(st, x) and y0 <= GROUND and y1 >= GROUND then best = GROUND end
  return best
end
G.Landing = landing

-- Is there a surface right under the feet at x, y?
local function standing(st, x, y)
  for _, l in ipairs(st.ledges) do
    if x >= l[1] and x <= l[2] and abs(y - l[3]) < 0.5 then return true end
  end
  return abs(y - GROUND) < 0.5 and not inPit(st, x)
end

---------------------------------------------------------------- set-up

local function newPlayer(x)
  return { x = x, y = GROUND, vx = 0, vy = 0, face = 1, state = "ground", crouch = false,
           attack = nil, throw = nil, safe = 0, stair = nil, walkT = 0 }
end

local function respawn(s)
  local st = G.Stage(s)
  local cx = st.checkpoints[1]
  for _, c in ipairs(st.checkpoints) do if c <= s.reached then cx = c end end
  s.player = newPlayer(cx)
  s.hp = MAX_HP
  s.time = START_TIME
  s.whip, s.sub, s.shards = 1, nil, 5
  s.foes, s.items, s.shots, s.fx = {}, {}, {}, {}
  s.lamps = {}
  for i, l in ipairs(st.lamps) do s.lamps[i] = { x = l[1], y = l[2], drop = l[3], lit = true } end
  s.lynxes = {}
  for _, x in ipairs(st.lynxes) do
    if x > cx + 60 then s.lynxes[#s.lynxes + 1] = { kind = "lynx", x = x, y = GROUND, hp = 1, mode = "sit", face = -1 } end
  end
  for _, l in ipairs(s.lynxes) do s.foes[#s.foes + 1] = l end
  s.ghoulT, s.batT = 1.0, 2.5
  s.boss, s.bossHp, s.gate = nil, 16, false
  s.phase = "ready"
  s.wait = 1.5
  s.cam = max(0, min(cx - 80, st.length - W))
  s.forceArena = cx >= st.arena
  if s.forceArena then s.cam = st.arena end
end

function G.New(seed)
  local s = { t = 0, seed = seed or 1, score = 0, lives = 3, stage = 1, reached = 0 }
  s.rng = s.seed
  respawn(s)
  return s
end

local function rand(s)
  -- a small LCG, so a game plays the same from the same seed
  s.rng = (s.rng * 1103515245 + 12345) % 2147483648
  return s.rng / 2147483648
end

---------------------------------------------------------------- boxes

local function playerBox(p)
  local h = (p.crouch and p.state == "ground") and CROUCH_H or BODY_H
  return p.x - BODY_W / 2, p.y - h, BODY_W, h
end
G.PlayerBox = playerBox

local function overlap(ax, ay, aw, ah, bx, by, bw, bh)
  return ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah
end

local FOE_BOX = {                -- half width, height above the feet (or around the middle, for fliers)
  ghoul = { 6, 30 }, lynx = { 10, 12 }, bat = { 6, 8 }, banshee = { 12, 26 },
}
local function foeBox(f)
  local b = FOE_BOX[f.kind]
  if f.kind == "bat" or f.kind == "banshee" then return f.x - b[1], f.y - b[2] / 2, b[1] * 2, b[2] end
  return f.x - b[1], f.y - b[2], b[1] * 2, b[2]
end
G.FoeBox = foeBox

-- where the whip's chain is this step, or nil when it is not cracked out
function G.WhipBox(s)
  local p, a = s.player, s.player.attack
  if not a or a.t < WIND2 or a.t >= CRACK then return nil end
  local len = WHIP_LEN[s.whip]
  local hand = p.y - (a.low and 15 or 24)
  if p.state == "air" then hand = p.y - 19 end
  local x0 = p.face > 0 and p.x + 9 or p.x - 9 - len
  return x0, hand - 3, len, 7
end

---------------------------------------------------------------- the player

local function hurt(s, dmg, fromX)
  local p = s.player
  if p.safe > 0 or p.state == "dead" or s.phase ~= "play" then return end
  s.hp = max(0, s.hp - dmg)
  p.safe = SAFE_TIME
  p.attack, p.throw = nil, nil
  ns.Sound("out_hit")
  if s.hp <= 0 then return end
  if p.stair then return end                  -- on stairs you flinch but hold on
  p.state = "hurt"
  p.crouch = false
  local away = (fromX and fromX > p.x) and -1 or 1
  if not fromX then away = -p.face end
  p.face = -away
  p.vx, p.vy = away * HURT_VX, -HURT_VY
end
G.Hurt = hurt

local function die(s)
  local p = s.player
  if p.state == "dead" then return end
  p.state = "dead"
  p.attack, p.throw, p.stair = nil, nil, nil
  p.deadT = 0
  s.phase = "dying"
  s.wait = 2.0
  ns.Sound("die")
end

local function startAttack(s, low)
  local p = s.player
  p.attack = { t = 0, low = low, hit = {} }
  ns.Sound("drift_shoot")
end

local function throwSub(s)
  local p = s.player
  if not s.sub or s.shards < 1 then return false end
  for _, sh in ipairs(s.shots) do if sh.mine then return false end end   -- one in the air at a time
  s.shards = s.shards - 1
  local hand = p.y - ((p.crouch and p.state == "ground") and 14 or 24)
  if s.sub == "dagger" then
    s.shots[#s.shots + 1] = { kind = "dagger", mine = true, x = p.x + p.face * 8, y = hand, vx = p.face * 210, vy = 0, face = p.face, hit = {} }
  else
    s.shots[#s.shots + 1] = { kind = "axe", mine = true, x = p.x + p.face * 6, y = hand, vx = p.face * 95, vy = -270, face = p.face, t = 0, hit = {} }
  end
  p.throw = THROW_TIME
  ns.Sound("out_shoot")
  return true
end

-- the stair the player can step onto from here, going up or down
local function stairAt(st, p, dir)
  for i, sr in ipairs(st.stairs) do
    local bx, by, tx, ty = sr[1], sr[2], sr[3], sr[4]
    if dir < 0 and abs(p.x - bx) <= 6 and abs(p.y - by) < 0.5 then return i, bx, by end
    if dir > 0 and abs(p.x - tx) <= 6 and abs(p.y - ty) < 0.5 then return i, tx, ty end
  end
end

local function updatePlayer(s, input, dt)
  local p, st = s.player, G.Stage(s)
  p.safe = max(0, p.safe - dt)
  if p.state == "dead" then p.deadT = p.deadT + dt; return end
  local left, right = input:Held("left"), input:Held("right")
  local up, down = input:Held("up"), input:Held("down")
  local whipPressed, jumpPressed = input:Pressed("whip"), input:Pressed("jump")

  -- the whip and the sub-weapon run on their own clocks
  if p.attack then
    p.attack.t = p.attack.t + dt
    if p.attack.t >= ATTACK_END then p.attack = nil end
  end
  if p.throw then
    p.throw = p.throw - dt
    if p.throw <= 0 then p.throw = nil end
  end
  local busy = p.attack or p.throw
  if whipPressed and not busy and p.state ~= "hurt" then
    if up and throwSub(s) then
      busy = true
    else
      startAttack(s, p.state == "ground" and down and not p.stair)
      busy = true
    end
  end

  if p.state == "stairs" then
    local sr = st.stairs[p.stair]
    local bx, by, tx, ty = sr[1], sr[2], sr[3], sr[4]
    local dirx = tx > bx and 1 or -1          -- which way "up the stair" runs
    local go = 0
    if not busy then
      if up or (right and dirx > 0) or (left and dirx < 0) then go = 1 end
      if down or (left and dirx > 0) or (right and dirx < 0) then go = -1 end
    end
    if go ~= 0 then
      p.face = go * dirx
      local step = CLIMB * dt
      local along = (p.x - bx) * dirx + step * go
      local len = abs(tx - bx)
      along = max(0, min(len, along))
      p.x = bx + along * dirx
      p.y = by - along
      p.walkT = p.walkT + dt
      if along >= len and go > 0 then p.state, p.stair = "ground", nil; p.y = ty
      elseif along <= 0 and go < 0 then p.state, p.stair = "ground", nil; p.y = by end
    end
    return
  end

  if p.state == "ground" then
    p.crouch = down and not p.throw and not (p.attack and not p.attack.low)
    if p.attack and p.attack.low then p.crouch = true end
    -- step onto a staircase
    if not busy then
      local want = up and -1 or (down and 1 or nil)
      if want then
        local i, sx, sy = stairAt(st, p, want)
        if i then
          p.state, p.stair, p.x, p.y, p.crouch = "stairs", i, sx, sy, false
          return
        end
      end
    end
    if not busy and not p.crouch then
      local dx = (right and 1 or 0) - (left and 1 or 0)
      if dx ~= 0 then p.face = dx; p.walkT = p.walkT + dt else p.walkT = 0 end
      p.x = p.x + dx * WALK * dt
      if jumpPressed then
        p.state = "air"
        p.vx, p.vy = dx * WALK, -JUMP_V
        p.jumped = true
        return
      end
    elseif p.crouch and not busy then
      if right then p.face = 1 elseif left then p.face = -1 end
    end
    if not standing(st, p.x, p.y) then
      -- walked off an edge: drop straight down
      p.state, p.vx, p.vy, p.jumped = "air", 0, 0, false
    end
  end

  if p.state == "air" or p.state == "hurt" then
    local y0 = p.y
    p.vy = min(FALL_MAX, p.vy + GRAVITY * dt)
    p.x = p.x + p.vx * dt
    p.y = p.y + p.vy * dt
    if p.vy > 0 then
      local land = landing(st, p.x, y0, p.y)
      if land then
        p.y, p.vy, p.vx = land, 0, 0
        p.state = "ground"
        p.crouch = false
      end
    end
  end

  -- the edges of the world, and the boss's gate
  local lo, hi = s.cam + 6, s.cam + W - 6
  p.x = max(lo, min(hi, p.x))
  if p.y > H + 16 then die(s) end
end

---------------------------------------------------------------- foes

local function spawnGhoul(s)
  local p = s.player
  local side = rand(s) < 0.5 and -1 or 1
  local x = side < 0 and s.cam - 8 or s.cam + W + 8
  if inPit(G.Stage(s), x) then return end
  s.foes[#s.foes + 1] = { kind = "ghoul", x = x, y = GROUND, hp = 1, face = side < 0 and 1 or -1, t = 0, rise = 0.4 }
end

local function spawnBat(s)
  local p = s.player
  local side = p.face > 0 and 1 or -1           -- they come at you from ahead
  local x = side > 0 and s.cam + W + 8 or s.cam - 8
  local y = p.y - 40 - rand(s) * 20
  s.foes[#s.foes + 1] = { kind = "bat", x = x, y = y, baseY = p.y - 18, hp = 1, face = -side, t = 0, mode = "dive" }
end

local function count(s, kind)
  local n = 0
  for _, f in ipairs(s.foes) do if f.kind == kind then n = n + 1 end end
  return n
end

local function inStretch(list, x)
  for _, z in ipairs(list) do if x >= z[1] and x <= z[2] then return true end end
  return false
end

local function updateFoes(s, dt)
  local st, p = G.Stage(s), s.player
  -- ghouls claw up out of the road along some stretches
  s.ghoulT = s.ghoulT - dt
  if s.ghoulT <= 0 then
    s.ghoulT = 1.4 + rand(s) * 0.8
    if inStretch(st.ghouls, p.x) and count(s, "ghoul") < 3 then spawnGhoul(s) end
  end
  s.batT = s.batT - dt
  if s.batT <= 0 then
    s.batT = 2.6 + rand(s) * 1.2
    if inStretch(st.bats, p.x) and count(s, "bat") < 2 then spawnBat(s) end
  end

  for _, f in ipairs(s.foes) do
    f.t = (f.t or 0) + dt
    if f.kind == "ghoul" then
      if f.rise > 0 then f.rise = f.rise - dt else f.x = f.x + f.face * 38 * dt end
      if inPit(st, f.x) then f.dead = true end
      if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
    elseif f.kind == "bat" then
      -- swoop down to your height, then sweep across in waves
      if f.mode == "dive" then
        f.x = f.x + f.face * 60 * dt
        f.y = f.y + (f.baseY - f.y) * min(1, dt * 2.5)
        if abs(f.y - f.baseY) < 2 then f.mode = "wave"; f.t = 0 end
      else
        f.x = f.x + f.face * 72 * dt
        f.y = f.baseY + math.sin(f.t * 4) * 10
      end
      if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
    elseif f.kind == "lynx" then
      if f.mode == "sit" then
        f.face = p.x < f.x and -1 or 1
        if abs(p.x - f.x) < 84 and f.x > s.cam and f.x < s.cam + W then
          f.mode, f.vx, f.vy = "leap", f.face * 115, -150
        end
      elseif f.mode == "leap" then
        local y0 = f.y
        f.vy = f.vy + GRAVITY * dt
        f.x, f.y = f.x + f.vx * dt, f.y + f.vy * dt
        if f.vy > 0 then
          local land = landing(st, f.x, y0, f.y)
          if land then f.y = land; f.mode = "run" end
        end
        if f.y > H + 20 then f.dead = true end
      else
        f.x = f.x + f.face * 120 * dt
        if not standing(st, f.x, f.y) then f.mode, f.vx, f.vy = "leap", f.face * 120, 0 end
        if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
      end
    end
  end
end

---------------------------------------------------------------- the Wailing Banshee
-- Like the great bat of the old castle games: she hangs in the air, then
-- swoops at where you stand, then drifts up to a new spot and does it again.

local function updateBoss(s, dt)
  local b, p, st = s.boss, s.player, G.Stage(s)
  b.t = b.t + dt
  b.flash = max(0, (b.flash or 0) - dt)
  if b.mode == "wake" then
    b.y = b.y + (90 - b.y) * min(1, dt * 1.5)
    if b.t > 1.6 then b.mode, b.t = "hover", 0 end
  elseif b.mode == "hover" then
    b.x = b.x + (b.hx - b.x) * min(1, dt * 1.8)
    b.y = b.y + (b.hy - b.y) * min(1, dt * 1.8) + math.sin(b.t * 5) * 0.4
    if b.t > 1.3 then
      b.mode, b.t = "swoop", 0
      b.sx, b.sy = b.x, b.y
      b.tx, b.ty = p.x, p.y - 14
    end
  elseif b.mode == "swoop" then
    local k = min(1, b.t / 0.8)
    b.x = b.sx + (b.tx - b.sx) * k
    b.y = b.sy + (b.ty - b.sy) * math.sin(k * math.pi / 2)
    if k >= 1 then
      b.mode, b.t = "hover", 0
      b.hx = st.arena + 40 + rand(s) * (W - 80)
      b.hy = HUD + 40 + rand(s) * 40
    end
  elseif b.mode == "dead" then
    if b.t > 1.2 and not b.dropped then
      b.dropped = true
      s.items[#s.items + 1] = { kind = "orb", x = st.arena + W / 2, y = HUD + 40, vy = 0, t = 0, keep = true }
    end
  end
end

---------------------------------------------------------------- items and shots

local function drop(s, kind, x, y)
  if kind == "crystal" and s.whip >= 3 then kind = "big" end
  if kind == "dagger" or kind == "axe" then kind = "sub_" .. kind end
  s.items[#s.items + 1] = { kind = kind, x = x, y = y, vy = -60, t = 0 }
end

local function puff(s, x, y)
  s.fx[#s.fx + 1] = { x = x, y = y, t = 0 }
end

local function killFoe(s, f)
  f.dead = true
  puff(s, f.x, f.kind == "bat" and f.y or f.y - 12)
  s.score = s.score + ({ ghoul = 100, bat = 200, lynx = 200 })[f.kind]
  ns.Sound("out_bomb")
  -- now and then a fallen foe leaves a shard
  if rand(s) < 0.25 then drop(s, "shard", f.x, f.kind == "bat" and f.y or f.y - 10) end
end

local function hitBoss(s, dmg)
  local b = s.boss
  if not b or b.mode == "dead" or b.mode == "wake" or (b.flash or 0) > 0 then return end
  s.bossHp = max(0, s.bossHp - dmg)
  b.flash = 0.35
  ns.Sound("out_hit")
  if s.bossHp <= 0 then
    b.mode, b.t = "dead", 0
    s.score = s.score + 3000
    for k = 0, 5 do puff(s, b.x + (k % 3 - 1) * 12, b.y + (floor(k / 3) - 0.5) * 16) end
    ns.Sound("out_bomb")
  end
end

local function updateItems(s, dt)
  local st, p = G.Stage(s), s.player
  local px, py, pw, ph = playerBox(p)
  for _, it in ipairs(s.items) do
    it.t = it.t + dt
    if not it.landed then
      local y0 = it.y
      it.vy = min(160, it.vy + 360 * dt)
      it.y = it.y + it.vy * dt
      if it.vy > 0 then
        local land = landing(st, it.x, y0, it.y)
        if land then it.y, it.landed = land, true end
      end
      if it.y > H + 10 then it.gone = true end
    end
    if not it.keep and it.t > 7 then it.gone = true end
    if p.state ~= "dead" and overlap(px, py, pw, ph, it.x - 5, it.y - 10, 10, 10) then
      it.gone = true
      local k = it.kind
      if k == "shard" then s.shards = min(99, s.shards + 1)
      elseif k == "big" then s.shards = min(99, s.shards + 5)
      elseif k == "crystal" then s.whip = min(3, s.whip + 1); s.flashT = 0.6
      elseif k == "roast" then s.hp = min(MAX_HP, s.hp + 6)
      elseif k == "sub_dagger" then s.sub = "dagger"
      elseif k == "sub_axe" then s.sub = "axe"
      elseif k == "bag_r" then s.score = s.score + 100
      elseif k == "bag_U" then s.score = s.score + 400
      elseif k == "bag_w" then s.score = s.score + 700
      elseif k == "orb" then
        s.hp = MAX_HP
        s.phase, s.wait = "clear", 0
        s.clearT = 0
      end
      ns.Sound(k == "orb" and "extra" or "powerup")
    end
  end
  for _, sh in ipairs(s.shots) do
    sh.x = sh.x + sh.vx * dt
    if sh.kind == "axe" then
      sh.vy = sh.vy + 620 * dt
      sh.y = sh.y + sh.vy * dt
      sh.t = sh.t + dt
    end
    if sh.x < s.cam - 20 or sh.x > s.cam + W + 20 or sh.y > H + 10 then sh.gone = true end
  end
end

---------------------------------------------------------------- hits

local function collide(s)
  local p = s.player
  local wx, wy, ww, wh = G.WhipBox(s)
  local a = p.attack
  local function struck(f, x, y, w, h)
    return overlap(x, y, w, h, foeBox(f))
  end
  -- the whip: lamps, foes, the boss
  if wx then
    for _, l in ipairs(s.lamps) do
      if l.lit and overlap(wx, wy, ww, wh, l.x - 4, l.y - 24, 9, 12) then
        l.lit = false
        puff(s, l.x, l.y - 18)
        drop(s, l.drop, l.x, l.y - 18)
        ns.Sound("select")
      end
    end
    for _, f in ipairs(s.foes) do
      if not f.dead and not a.hit[f] and struck(f, wx, wy, ww, wh) then
        a.hit[f] = true
        f.hp = f.hp - WHIP_DMG[s.whip]
        if f.hp <= 0 then killFoe(s, f) end
      end
    end
    if s.boss and not a.hit.boss and struck(s.boss, wx, wy, ww, wh) then
      a.hit.boss = true
      hitBoss(s, WHIP_DMG[s.whip])
    end
  end
  -- thrown weapons: daggers stop at the first foe, axes cut through
  for _, sh in ipairs(s.shots) do
    if not sh.gone then
      local sx, sy, sw, shh = sh.x - 5, sh.y - 3, 10, 6
      if sh.kind == "axe" then sx, sy, sw, shh = sh.x - 6, sh.y - 6, 12, 12 end
      for _, f in ipairs(s.foes) do
        if not f.dead and not sh.hit[f] and struck(f, sx, sy, sw, shh) then
          sh.hit[f] = true
          f.hp = f.hp - (sh.kind == "axe" and 2 or 1)
          if f.hp <= 0 then killFoe(s, f) end
          if sh.kind == "dagger" then sh.gone = true end
        end
      end
      if s.boss and not sh.hit.boss and struck(s.boss, sx, sy, sw, shh) then
        sh.hit.boss = true
        hitBoss(s, sh.kind == "axe" and 2 or 1)
        if sh.kind == "dagger" then sh.gone = true end
      end
    end
  end
  -- foes touching you
  if p.state == "dead" then return end
  local px, py, pw, ph = playerBox(p)
  for _, f in ipairs(s.foes) do
    if not f.dead and (f.kind ~= "ghoul" or f.rise <= 0) and overlap(px, py, pw, ph, foeBox(f)) then
      hurt(s, f.kind == "lynx" and 3 or 2, f.x)
      if f.kind == "bat" then f.dead = true; puff(s, f.x, f.y) end   -- a bat spends itself on you
    end
  end
  local b = s.boss
  if b and b.mode ~= "dead" and b.mode ~= "wake" and overlap(px, py, pw, ph, foeBox(b)) then hurt(s, 3, b.x) end
end

local function sweep(list)
  for i = #list, 1, -1 do if list[i].dead or list[i].gone then table.remove(list, i) end end
end

---------------------------------------------------------------- the step

function G.Update(s, input, dt)
  s.t = s.t + dt
  local st, p = G.Stage(s), s.player
  for _, e in ipairs(s.fx) do e.t = e.t + dt; if e.t > 0.4 then e.gone = true end end
  sweep(s.fx)
  if s.flashT then s.flashT = s.flashT - dt; if s.flashT <= 0 then s.flashT = nil end end

  if s.phase == "ready" then
    s.wait = s.wait - dt
    if s.wait <= 0 then s.phase = "play" end
    return
  end
  if s.phase == "dying" then
    p.deadT = (p.deadT or 0) + dt
    s.wait = s.wait - dt
    if s.wait <= 0 then
      s.lives = s.lives - 1
      if s.lives < 0 then return "over" end
      respawn(s)
    end
    return
  end
  if s.phase == "clear" then
    -- the time left and the shards in hand count down into the score
    s.clearT = s.clearT + dt
    if s.time >= 1 then
      local n = min(s.time, 4)
      s.time = s.time - n
      s.score = s.score + floor(n) * 10
    elseif s.shards > 0 and floor(s.clearT * 20) % 2 == 0 then
      s.shards = s.shards - 1
      s.score = s.score + 100
    elseif s.time < 1 and s.shards == 0 then
      s.wait = s.wait + dt
      if s.wait > 3.5 then return "over" end
    end
    return
  end

  s.time = s.time - dt
  if s.time <= 0 then s.time = 0; die(s); return end

  updatePlayer(s, input, dt)
  if s.phase == "dying" then return end
  s.reached = max(s.reached, p.x)

  -- the camera follows, then holds still in the boss's courtyard
  if s.gate then
    s.cam = st.arena
  else
    s.cam = max(0, min(st.length - W, p.x - 112))
    if s.cam >= st.arena - 0.5 or s.forceArena then
      s.cam = st.arena
      s.gate = true
      s.boss = { kind = "banshee", x = st.arena + W / 2, y = HUD - 20, t = 0, mode = "wake",
                 hx = st.arena + W / 2, hy = HUD + 50 }
      for _, f in ipairs(s.foes) do f.gone = true end
      ns.Sound("start")
    end
  end
  if s.gate then p.x = max(st.arena + 18, p.x) end

  updateFoes(s, dt)
  if s.boss then updateBoss(s, dt) end
  updateItems(s, dt)
  collide(s)
  if s.hp <= 0 then die(s) end
  sweep(s.foes); sweep(s.items); sweep(s.shots)
end

---------------------------------------------------------------- drawing

local function heroSprite(s)
  local p = s.player
  if p.state == "dead" then return "dm_hero_dead" end
  if p.state == "hurt" then return "dm_hero_hurt" end
  local a = p.attack
  local stance = (p.state == "air") and "j" or ((p.crouch and p.state == "ground") and "c" or "a")
  if a then
    local k = a.t < WIND1 and 0 or (a.t < WIND2 and 1 or 2)
    return "dm_hero_" .. stance .. k
  end
  if p.throw then return (stance == "c") and "dm_hero_cthrow" or "dm_hero_throw" end
  if p.state == "air" then return p.jumped and "dm_hero_jump" or "dm_hero_stand" end
  if p.state == "stairs" then return (floor(p.walkT * 6) % 2 == 0) and "dm_hero_s0" or "dm_hero_s1" end
  if p.crouch then return "dm_hero_crouch" end
  if p.walkT > 0 then return (floor(p.walkT * 7) % 2 == 0) and "dm_hero_walk0" or "dm_hero_walk1" end
  return "dm_hero_stand"
end
G.HeroSprite = heroSprite

-- a sprite whose canvas is centered on x, feet (bottom) at y, mirrored when facing left
local function drawAt(screen, name, x, y, face, layer, r, g, b, a)
  local sp = ns.ATLAS[name]
  if not sp then return end
  local left = floor(x - sp[3] / 2 + 0.5)
  if face < 0 then
    local t = screen:SpriteFlip(name, left, y - sp[4], layer)
    if t and r then t:SetVertexColor(r, g, b, a or 1) end
    return t
  end
  return screen:Sprite(name, left, y - sp[4], layer, r, g, b, a)
end

local function drawStage(s, screen)
  local st, cam = G.Stage(s), s.cam
  -- far sky and city, slowly; the dead forest a little faster; then the courtyard wall
  local o = floor(cam * 0.2) % 256
  for x = -o, W, 256 do screen:Sprite("dm_sky", x, HUD, "BACKGROUND") end
  o = floor(cam * 0.5) % 128
  for x = -o, W, 128 do screen:Sprite("dm_forest", x, 120, "BACKGROUND") end
  o = floor(cam) % 80
  for x = -o, W, 80 do screen:Sprite("dm_wall", x, GROUND - 44, "BORDER") end
  for _, bx in ipairs(st.banners) do
    local x = bx - cam
    if x > -16 and x < W then screen:Sprite("dm_banner", x, GROUND - 37, "BORDER") end
  end
  -- the road, with its pits
  o = floor(cam) % 64
  for x = -o, W, 64 do screen:Sprite("dm_ground", x, GROUND, "BORDER") end
  for _, pt in ipairs(st.pits) do
    local x0, x1 = pt[1] - cam, pt[2] - cam
    if x1 > 0 and x0 < W then
      screen:Rect(x0, GROUND - 1, x1 - x0, H - GROUND + 1, 0, 0, 0, 1, "BORDER")
      screen:Sprite("dm_pitedge", x0 - 6, GROUND, "BORDER")
      screen:SpriteFlip("dm_pitedge", x1, GROUND, "BORDER")
    end
  end
  for _, tx in ipairs(st.trees) do
    local x = tx - cam
    if x > -30 and x < W + 30 then screen:Sprite("dm_tree", x - 15, GROUND - 86, "BORDER") end
  end
  -- ledges and stairs
  for _, l in ipairs(st.ledges) do
    for x = l[1], l[2] - 1, 32 do
      local sx = x - cam
      if sx > -32 and sx < W then screen:Sprite("dm_ledge", sx, l[3], "BORDER") end
    end
  end
  for _, sr in ipairs(st.stairs) do
    local bx, by, tx, ty = sr[1], sr[2], sr[3], sr[4]
    local dirx = tx > bx and 1 or -1
    local n = floor(abs(tx - bx) / 8)
    for i = 0, n - 1 do
      local x = (dirx > 0 and bx + i * 8 or bx - (i + 1) * 8) - cam
      local y = by - (i + 1) * 8
      if x > -8 and x < W then
        screen:Sprite("dm_step", x, y, "BORDER")
        for yy = y + 8, by - 8, 8 do screen:Sprite("dm_stepfill", x, yy, "BORDER") end
      end
    end
  end
  -- the gate behind you in the boss's courtyard
  if s.gate then screen:Sprite("dm_gate", st.arena - cam, GROUND - 48, "BORDER") end
end

local function drawHud(s, screen)
  screen:Rect(0, 0, W, HUD, 0, 0, 0, 1)
  screen:Text("SCORE-" .. ns.Pad(s.score, 6), 4, 3, 1, 1, 1)
  screen:Text("TIME " .. ns.Pad(math.ceil(s.time), 4), 100, 3, 1, 1, 1)
  screen:Text("STAGE " .. ns.Pad(s.stage, 2), 174, 3, 1, 1, 1)
  screen:Text("PLAYER", 4, 14, 1, 1, 1)
  screen:Text("ENEMY", 4, 25, 1, 1, 1)
  for i = 0, 15 do
    local x = 44 + i * 5
    if s.hp > i then screen:Rect(x, 14, 4, 7, 0.78, 0.19, 0) else screen:Rect(x, 14, 4, 7, 0.3, 0.3, 0.3) end
    if s.bossHp > i then screen:Rect(x, 25, 4, 7, 1, 0.6, 0.2) else screen:Rect(x, 25, 4, 7, 0.3, 0.3, 0.3) end
  end
  -- the sub-weapon frame
  screen:Rect(130, 12, 30, 22, 0.78, 0.19, 0)
  screen:Rect(132, 14, 26, 18, 0, 0, 0)
  if s.sub == "dagger" then screen:SpriteC("dm_dagger", 145, 23, "OVERLAY2")
  elseif s.sub == "axe" then screen:SpriteC("dm_axe0", 145, 23, "OVERLAY2") end
  screen:SpriteC("dm_shard", 172, 17, "OVERLAY2")
  screen:Text("-" .. ns.Pad(s.shards, 2), 178, 14, 0.97, 0.47, 0.97)
  screen:Text("P-" .. ns.Pad(max(0, s.lives), 2), 172, 25, 1, 1, 1)
  local wl = { "WHIP I", "WHIP II", "WHIP III" }
  screen:Text(wl[s.whip], 252, 25, 0.35, 0.85, 0.33, "right")
end

function G.Draw(s, screen)
  local cam, p = s.cam, s.player
  drawStage(s, screen)
  -- lamps
  for _, l in ipairs(s.lamps) do
    if l.lit then
      local x = l.x - cam
      if x > -10 and x < W + 10 then
        screen:Sprite((floor(s.t * 6 + l.x) % 2 == 0) and "dm_lamp0" or "dm_lamp1", x - 4, l.y - 25, "ARTWORK")
      end
    end
  end
  -- items
  for _, it in ipairs(s.items) do
    local blink = not it.keep and it.t > 5 and floor(it.t * 10) % 2 == 0
    if not blink then
      local name = ({ shard = "dm_shard", big = "dm_shard_big", crystal = "dm_crystal", roast = "dm_roast",
                      sub_dagger = "dm_dagger", sub_axe = "dm_axe0", bag_r = "dm_bag_r", bag_U = "dm_bag_U",
                      bag_w = "dm_bag_w", orb = "dm_puff0" })[it.kind]
      if it.kind == "orb" then
        screen:SpriteC("dm_puff" .. (floor(it.t * 8) % 2), it.x - cam, it.y - 8, "ARTWORK")
        screen:SpriteC("dm_crystal", it.x - cam, it.y - 8, "ARTWORK", 1, 1, 0.6)
      else
        drawAt(screen, name, it.x - cam, it.y, 1, "ARTWORK")
      end
    end
  end
  -- foes
  for _, f in ipairs(s.foes) do
    local x = f.x - cam
    if f.kind == "ghoul" then
      local nm = (floor(f.t * 4) % 2 == 0) and "dm_ghoul0" or "dm_ghoul1"
      if f.rise > 0 then
        -- clawing up out of the road: only the top shows
        local sp = ns.ATLAS[nm]
        local shown = floor(sp[4] * (1 - f.rise / 0.4))
        local t = drawAt(screen, nm, x, f.y + (sp[4] - shown), f.face, "ARTWORK")
        if t then
          local aw, ah = ns.ATLAS_W, ns.ATLAS_H
          local u0, u1 = sp[1] / aw, (sp[1] + sp[3]) / aw
          if f.face < 0 then u0, u1 = u1, u0 end
          t:SetTexCoord(u0, u1, sp[2] / ah, (sp[2] + shown) / ah)
          t:SetSize(sp[3], math.max(1, shown))
        end
      else
        drawAt(screen, nm, x, f.y, f.face, "ARTWORK")
      end
    elseif f.kind == "bat" then
      drawAt(screen, (floor(f.t * 8) % 2 == 0) and "dm_bat0" or "dm_bat1", x, f.y + 5, f.face, "ARTWORK")
    elseif f.kind == "lynx" then
      drawAt(screen, f.mode == "sit" and "dm_lynx_sit" or "dm_lynx_leap", x, f.y, f.face, "ARTWORK")
    end
  end
  if s.boss then
    local b = s.boss
    if b.mode ~= "dead" or floor(b.t * 12) % 2 == 0 and b.t < 1.2 then
      local flash = (b.flash or 0) > 0 and floor(b.t * 20) % 2 == 0
      drawAt(screen, (floor(b.t * 3) % 2 == 0) and "dm_banshee0" or "dm_banshee1", b.x - cam, b.y + 17, 1, "ARTWORK",
             flash and 1 or nil, flash and 0.4 or nil, flash and 0.4 or nil)
    end
  end
  -- shots
  for _, sh in ipairs(s.shots) do
    if sh.kind == "dagger" then drawAt(screen, "dm_dagger", sh.x - cam, sh.y + 2, sh.face, "ARTWORK")
    else screen:SpriteC("dm_axe" .. (floor(sh.t * 12) % 4), sh.x - cam, sh.y, "ARTWORK") end
  end
  -- the hunter, blinking while untouchable
  if not (p.safe > 0 and p.state ~= "hurt" and floor(s.t * 15) % 2 == 0) or p.state == "dead" then
    local x = p.x - cam
    local name = heroSprite(s)
    local fr, fg, fb
    if s.flashT and floor(s.t * 20) % 2 == 0 then fr, fg, fb = 0.6, 1, 0.5 end
    drawAt(screen, name, x, p.y, p.face, "ARTWORK", fr, fg, fb)
    local a = p.attack
    if a and p.state ~= "dead" then
      local k = a.t < WIND1 and 0 or (a.t < WIND2 and 1 or 2)
      local drop = (a.low and p.state == "ground") and 9 or (p.state == "air" and 5 or 0)
      local hy = p.y - 34 + drop
      if k == 0 then
        local sp = ns.ATLAS.dm_whip_back
        local hx = x - p.face * 7
        if p.face > 0 then screen:Sprite("dm_whip_back", hx - sp[3], hy + 2, "ARTWORK")
        else screen:SpriteFlip("dm_whip_back", hx, hy + 2, "ARTWORK") end
      elseif k == 1 then
        local hx = x + p.face * 4
        screen:Sprite("dm_whip_up", hx - 3, hy - 9, "ARTWORK")
      elseif a.t < CRACK then
        local nm = "dm_whip" .. s.whip
        local sp = ns.ATLAS[nm]
        local hy2 = hy + 7
        if p.face > 0 then screen:Sprite(nm, x + 9, hy2, "ARTWORK")
        else screen:SpriteFlip(nm, x - 9 - sp[3], hy2, "ARTWORK") end
      end
    end
  end
  -- puffs
  for _, e in ipairs(s.fx) do
    screen:SpriteC("dm_puff" .. min(3, floor(e.t / 0.1)), e.x - cam, e.y, "ARTWORK")
  end
  drawHud(s, screen)
  local st = G.Stage(s)
  if s.phase == "ready" then
    screen:Rect(W / 2 - 90, 92, 180, 34, 0, 0, 0, 0.85)
    screen:Text("STAGE " .. ns.Pad(s.stage, 2), W / 2, 98, 0.97, 0.85, 0.47, "center")
    screen:Text(st.name, W / 2, 112, 1, 1, 1, "center")
  elseif s.phase == "clear" then
    screen:Rect(W / 2 - 100, 86, 200, 46, 0, 0, 0, 0.85)
    screen:Text("STAGE CLEAR", W / 2, 92, 0.97, 0.85, 0.47, "center", 2)
    screen:Text("MORE STAGES COMING SOON", W / 2, 116, 0.6, 0.9, 1, "center")
  end
end

ns.RegisterGame({
  id = "deatholme",
  name = "DEATHOLME",
  icon = "dm_icon",
  New = G.New, Update = G.Update, Draw = G.Draw,
  about = { "A BLOOD ELF HUNTER AND A FEL WHIP", "AGAINST THE SCOURGE OF THE GHOSTLANDS" },
  controls = { "Z WHIP  X JUMP  DOWN+Z LOW WHIP", "UP+Z THROW  UP DOWN ON STAIRS", "SHARDS POWER THE THROWN WEAPON" },
  logic = G,
})
