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
- arcane shards, from lamps and fallen foes, power the thrown weapon: up +
  whip throws it. The dagger flies straight, the axe arcs, Sunwell water bursts
  into holy fire on the floor, the hourglass stops every foe for a moment.
  Double and triple shot let two or three fly at once.
- dying costs you the whip upgrades, the thrown weapon, the shot upgrade and
  your shards. Each stage has a timer; it running out costs a life.

This build has stage 1, the Ghostlands road (the Wailing Banshee), and stage 2,
Windrunner Village and the Spire (the Great Gargoyle).
]]

local _, ns = ...
local G = {}
local W, H = ns.W, ns.H
local floor, abs, max, min = math.floor, math.abs, math.max, math.min

---------------------------------------------------------------- tuning

local HUD = 40
local GROUND = 176            -- the floor's surface (feet rest here)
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
local INVISIBLE_TIME = 6.0    -- the invisibility potion
local FREEZE_TIME = 3.0       -- the hourglass
local HOURGLASS_COST = 5
local MAX_HP = 16
local START_TIME = 300
local WHIP_LEN = { 24, 24, 36 }
local WHIP_DMG = { 1, 2, 2 }
G.WHIP_LEN, G.WHIP_DMG = WHIP_LEN, WHIP_DMG
G.GROUND, G.HUD = GROUND, HUD
G.HOURGLASS_COST, G.FREEZE_TIME, G.INVISIBLE_TIME = HOURGLASS_COST, FREEZE_TIME, INVISIBLE_TIME

---------------------------------------------------------------- the stages
-- x runs left to right in pixels; y is screen rows, feet on the surface.
-- Each stage brings its own tiles, foes placed where they wait, stretches
-- where foes keep coming, and its boss.

local STAGES = {
  {
    name = "THE GHOSTLANDS ROAD",
    length = 1792,
    look = "road",
    pits = { { 820, 960 } },                                    -- gaps in the floor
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
    placed = { { "lynx", 1220 }, { "lynx", 1330 }, { "lynx", 1450 } },
    spawns = {                                                  -- kind, from x, to x, every (s), most at once
      { "ghoul", 0, 640, 1.4, 3 }, { "ghoul", 1110, 1500, 1.4, 3 },
      { "bat", 700, 1052, 2.6, 2 }, { "bat", 1250, 1500, 2.6, 2 },
    },
    blocks = {},
    checkpoints = { 40, 1120, 1548 },
    arena = 1536,                                               -- the boss's courtyard begins
    boss = "banshee",
  },
  {
    name = "WINDRUNNER SPIRE",
    length = 2304,
    look = "spire",
    pits = { { 560, 660 }, { 1460, 1494 } },
    ledges = { { 448, 760, 128 }, { 792, 900, 128 }, { 1250, 1400, 128 } },   -- the gallery, broken at 760-792
    stairs = { { 400, 176, 448, 128 }, { 948, 176, 900, 128 }, { 1202, 176, 1250, 128 } },
    banners = { 120, 330, 1010, 1170, 1560, 1750, 1950 },
    webs = { 0, 610, 1300, 2000 },
    lamps = {
      { 90, 150, "shard" }, { 200, 150, "sub_water" }, { 300, 150, "shard" }, { 480, 102, "multi2" },
      { 590, 102, "shard" }, { 700, 102, "big" }, { 850, 102, "potion" }, { 1000, 150, "shard" },
      { 1110, 150, "crystal" }, { 1300, 102, "hourglass" }, { 1380, 102, "shard" }, { 1560, 150, "roast" },
      { 1660, 150, "big" }, { 1770, 150, "naaru" }, { 1880, 150, "multi3" }, { 1990, 150, "crystal" },
      { 2120, 150, "shard" }, { 2240, 150, "big" },
    },
    placed = {
      { "acolyte", 260 }, { "acolyte", 380 }, { "ranger", 700, 128 }, { "acolyte", 1100 },
      { "ranger", 1360, 128 }, { "acolyte", 1800 }, { "ranger", 1920 },
    },
    spawns = {
      { "shade", 150, 700, 3.2, 2 }, { "gargoyle", 1000, 1440, 2.8, 2 }, { "shade", 1550, 2000, 2.8, 2 },
    },
    blocks = { 620, 860, 1600, 1700 },                          -- loose blocks overhead
    checkpoints = { 40, 960, 1520, 2060 },
    arena = 2048,
    boss = "greatgargoyle",
  },
  {
    name = "THE DEAD SCAR",
    length = 2560,
    look = "scar",
    pits = { { 520, 600 }, { 1120, 1152 }, { 1520, 1660 } },        -- plague pools
    ledges = { { 500, 620, 128 }, { 1480, 1700, 128 } },              -- broken slabs over the wide pools
    stairs = { { 452, 176, 500, 128 }, { 668, 176, 620, 128 }, { 1432, 176, 1480, 128 }, { 1748, 176, 1700, 128 } },
    banners = { 180, 820, 1300, 1980, 2240 },
    lamps = {
      { 90, 176, "shard" }, { 220, 176, "crystal" }, { 360, 176, "shard" }, { 560, 128, "big" },
      { 720, 176, "shard" }, { 860, 176, "sub_axe" }, { 1000, 176, "shard" }, { 1200, 176, "multi2" },
      { 1340, 176, "roast" }, { 1560, 128, "shard" }, { 1640, 128, "potion" }, { 1820, 176, "big" },
      { 1960, 176, "crystal" }, { 2080, 176, "naaru" }, { 2200, 176, "shard" }, { 2400, 176, "big" },
      { 2500, 176, "roast" },
    },
    placed = {
      { "skeleton", 300 }, { "totem", 420 }, { "skeleton", 760 }, { "skeleton", 900 }, { "totem", 1060 },
      { "skeleton", 1300 }, { "totem", 1400 }, { "skeleton", 1900 }, { "skeleton", 2100 }, { "totem", 2220 },
    },
    spawns = {
      { "ghoul", 0, 480, 1.2, 4 }, { "horror", 440, 700, 3.0, 1 }, { "bat", 700, 1100, 2.4, 2 },
      { "horror", 1080, 1200, 3.0, 1 }, { "ghoul", 1160, 1420, 1.2, 4 }, { "horror", 1440, 1740, 3.0, 2 },
      { "ghoul", 1760, 2280, 1.1, 4 }, { "bat", 1900, 2280, 2.6, 2 },
    },
    blocks = {},
    checkpoints = { 40, 1160, 1760, 2316 },
    arena = 2304,
    boss = "abominations",
  },
}
G.STAGES = STAGES

-- how each look is drawn
local LOOKS = {
  road = { sky = { "dm_sky", 256, HUD, 0.2 }, mid = { "dm_forest", 128, 120, 0.5 },
           wall = "dm_wall", wallW = 80, wallY = GROUND - 44, ground = "dm_ground", groundW = 64,
           ledge = "dm_ledge", ledgeDy = 0, step = "dm_step", stepfill = "dm_stepfill", pitedge = "dm_pitedge",
           lamp = "dm_lamp", lampW = 9, lampH = 25, banner = "dm_banner", bannerY = GROUND - 37 },
  spire = { wall = "dm_spire_wall", wallW = 96, wallY = HUD, ground = "dm_spire_floor", groundW = 32,
            ledge = "dm_gallery", ledgeDy = -12, step = "dm_spire_step", stepfill = "dm_spire_stepfill",
            pitedge = "dm_spire_pitedge", lamp = "dm_sconce", lampW = 9, lampH = 13, banner = "dm_spire_banner",
            bannerY = HUD + 12 },
  scar = { sky = { "dm_scar_sky", 256, HUD, 0.25 }, mid = { "dm_scar_plain", 128, 140, 0.6 },
           ground = "dm_scar_ground", groundW = 64, ledge = "dm_scar_slab", ledgeDy = 0,
           step = "dm_scar_step", stepfill = "dm_scar_stepfill", lamp = "dm_brazier", lampW = 11, lampH = 26,
           banner = "dm_scar_banner", bannerY = GROUND - 62, pool = true },
}
G.LOOKS = LOOKS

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

local FOE_HP = { ghoul = 1, bat = 1, lynx = 1, shade = 1, gargoyle = 2, acolyte = 2, ranger = 2, crawler = 1,
                 skeleton = 2, horror = 2, totem = 6 }

local function newPlayer(x)
  return { x = x, y = GROUND, vx = 0, vy = 0, face = 1, state = "ground", crouch = false,
           attack = nil, throw = nil, safe = 0, stair = nil, walkT = 0 }
end

local function placeFoe(s, kind, x, y)
  local f = { kind = kind, x = x, y = y or GROUND, hp = FOE_HP[kind], face = -1, t = 0 }
  if kind == "lynx" then f.mode = "sit" end
  if kind == "ranger" then f.cool = 1.0 + (x % 7) * 0.1 end
  if kind == "acolyte" then f.cool = 1.6; f.mode = "walk"; f.home = x end
  if kind == "skeleton" then f.cool = 1.2 + (x % 5) * 0.2; f.home = x end
  if kind == "totem" then f.cool = 1.0; f.high = false end
  s.foes[#s.foes + 1] = f
  return f
end

-- start (or start again) at the last checkpoint reached in this stage
local function respawn(s, keep)
  local st = G.Stage(s)
  local cx = st.checkpoints[1]
  for _, c in ipairs(st.checkpoints) do if c <= s.reached then cx = c end end
  s.player = newPlayer(cx)
  s.hp = MAX_HP
  s.time = START_TIME
  if not keep then
    s.whip, s.sub, s.shards, s.multi = 1, nil, 5, 1
  end
  s.foes, s.items, s.shots, s.fx = {}, {}, {}, {}
  s.lamps = {}
  for i, l in ipairs(st.lamps) do s.lamps[i] = { x = l[1], y = l[2], drop = l[3], lit = true } end
  for _, pf in ipairs(st.placed) do
    if pf[2] > cx + 60 then placeFoe(s, pf[1], pf[2], pf[3]) end
  end
  s.spawnT = {}
  for i in ipairs(st.spawns) do s.spawnT[i] = 1.0 + i * 0.4 end
  s.blocks = {}
  for i, bx in ipairs(st.blocks) do s.blocks[i] = { x = bx, y = HUD + 8, mode = "hang", t = 0 } end
  s.boss, s.bossHp, s.gate = nil, 16, false
  s.freeze, s.invisible, s.flashWhite = 0, 0, nil
  s.phase = "ready"
  s.wait = 1.5
  s.cam = max(0, min(cx - 80, st.length - W))
  s.forceArena = cx >= st.arena
  if s.forceArena then s.cam = st.arena end
end
G.Respawn = respawn

function G.New(seed)
  local s = { t = 0, seed = seed or 1, score = 0, lives = 3, stage = 1, reached = 0 }
  s.rng = s.seed
  respawn(s)
  return s
end

-- on to the next stage, keeping the whip, the thrown weapon and the shards
local function nextStage(s)
  s.stage = s.stage + 1
  s.reached = 0
  respawn(s, true)
end
G.NextStage = nextStage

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
  ranger = { 6, 30 }, acolyte = { 6, 30 }, crawler = { 4, 6 },
  shade = { 6, 18 }, gargoyle = { 9, 12 }, greatgargoyle = { 16, 30 },
  skeleton = { 6, 30 }, horror = { 8, 20 }, totem = { 6, 38 }, knucklerot = { 12, 40 }, luzran = { 12, 40 },
}
local FLIERS = { bat = true, banshee = true, shade = true, gargoyle = true, greatgargoyle = true }
local BOSS_BODIES = { abominations = { "knucklerot", "luzran" } }
local function foeBox(f)
  local b = FOE_BOX[f.kind]
  if FLIERS[f.kind] then return f.x - b[1], f.y - b[2] / 2, b[1] * 2, b[2] end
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
  if p.safe > 0 or (s.invisible or 0) > 0 or p.state == "dead" or s.phase ~= "play" then return end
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
  if not s.sub then return false end
  if s.sub == "hourglass" then
    if s.shards < HOURGLASS_COST or s.freeze > 0 then return false end
    s.shards = s.shards - HOURGLASS_COST
    s.freeze = FREEZE_TIME
    p.throw = THROW_TIME
    ns.Sound("powerup")
    return true
  end
  if s.shards < 1 then return false end
  local mine = 0
  for _, sh in ipairs(s.shots) do if sh.mine then mine = mine + 1 end end
  if mine >= (s.multi or 1) then return false end          -- one in the air at a time, more with a shot upgrade
  s.shards = s.shards - 1
  local hand = p.y - ((p.crouch and p.state == "ground") and 14 or 24)
  local shot
  if s.sub == "dagger" then
    shot = { kind = "dagger", x = p.x + p.face * 8, y = hand, vx = p.face * 210, vy = 0 }
  elseif s.sub == "axe" then
    shot = { kind = "axe", x = p.x + p.face * 6, y = hand, vx = p.face * 95, vy = -270, t = 0 }
  else -- Sunwell water: a short lob that bursts into holy fire where it lands
    shot = { kind = "water", x = p.x + p.face * 6, y = hand, vx = p.face * 80, vy = -120, t = 0 }
  end
  shot.mine, shot.face, shot.hit = true, p.face, {}
  s.shots[#s.shots + 1] = shot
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

local function count(s, kind)
  local n = 0
  for _, f in ipairs(s.foes) do if f.kind == kind then n = n + 1 end end
  return n
end

local function spawn(s, kind)
  local p, st = s.player, G.Stage(s)
  if kind == "ghoul" then
    -- clawing up out of the floor at either edge of the screen
    local side = rand(s) < 0.5 and -1 or 1
    local x = side < 0 and s.cam - 8 or s.cam + W + 8
    if inPit(st, x) then return end
    local f = placeFoe(s, "ghoul", x)
    f.face, f.rise = side < 0 and 1 or -1, 0.4
  elseif kind == "bat" or kind == "gargoyle" then
    -- swooping in from ahead of you
    local side = p.face > 0 and 1 or -1
    local f = placeFoe(s, kind, side > 0 and s.cam + W + 8 or s.cam - 8, p.y - 40 - rand(s) * 20)
    f.baseY, f.face, f.mode = p.y - 18, -side, "dive"
  elseif kind == "horror" then
    -- a plague horror heaves itself out of a pool on screen, toward you
    for _, pt in ipairs(st.pits) do
      local cx = (pt[1] + pt[2]) / 2
      if cx > s.cam + 16 and cx < s.cam + W - 16 then
        local f = placeFoe(s, "horror", cx, GROUND + 18)
        f.face = p.x < cx and -1 or 1
        f.mode, f.vx, f.vy = "leap", f.face * ((pt[2] - pt[1]) / 2 + 14) / 0.95, -300
        ns.Sound("out_bomb")
        return
      end
    end
  elseif kind == "shade" then
    -- drifting through the walls in long waves, at the height you were
    local side = rand(s) < 0.6 and (p.face > 0 and 1 or -1) or (p.face > 0 and -1 or 1)
    local f = placeFoe(s, "shade", side > 0 and s.cam + W + 10 or s.cam - 10, p.y - 18)
    f.baseY, f.face = p.y - 18, -side
  end
end

local SHOT_SPEED = { arrow = 130, bolt = 90, fireball = 80 }
local function shoot(s, kind, x, y, dir, vx, vy)
  s.shots[#s.shots + 1] = { kind = kind, x = x, y = y, vx = vx or dir * (SHOT_SPEED[kind] or 90), vy = vy or 0,
                            face = dir, hit = {}, t = 0 }
end
-- a lob that lands near x: thrown bones and poison globs
local function lob(s, kind, x, y, tx, up)
  local dir = tx < x and -1 or 1
  local vx = dir * max(40, min(110, abs(tx - x) * 0.9))
  shoot(s, kind, x, y, dir, vx, -(up or 230))
end

local function updateFoes(s, dt)
  local st, p = G.Stage(s), s.player
  for i, sp in ipairs(st.spawns) do
    s.spawnT[i] = s.spawnT[i] - dt
    if s.spawnT[i] <= 0 then
      s.spawnT[i] = sp[4] + rand(s) * 0.8
      if p.x >= sp[2] and p.x <= sp[3] and count(s, sp[1]) < sp[5] then spawn(s, sp[1]) end
    end
  end
  local onScreen = function(f) return f.x > s.cam - 4 and f.x < s.cam + W + 4 end
  for _, f in ipairs(s.foes) do
    f.t = (f.t or 0) + dt
    local k = f.kind
    if (f.held or 0) > 0 then
      f.held = f.held - dt                       -- caught in holy fire: held where it stands
    elseif k == "ghoul" then
      if f.rise > 0 then f.rise = f.rise - dt else f.x = f.x + f.face * 38 * dt end
      if inPit(st, f.x) then f.dead = true end
      if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
    elseif k == "bat" or k == "gargoyle" then
      -- swoop down to your height, then sweep across in waves (gargoyles slower, heavier)
      local sp = k == "bat" and 1 or 0.8
      if f.mode == "dive" then
        f.x = f.x + f.face * 60 * sp * dt
        f.y = f.y + (f.baseY - f.y) * min(1, dt * 2.5)
        if abs(f.y - f.baseY) < 2 then f.mode = "wave"; f.t = 0 end
      else
        f.x = f.x + f.face * 72 * sp * dt
        f.y = f.baseY + math.sin(f.t * 4 * sp) * 10
      end
      if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
    elseif k == "shade" then
      f.x = f.x + f.face * 54 * dt
      f.y = f.baseY + math.sin(f.t * 3) * 22
      if f.x < s.cam - 40 or f.x > s.cam + W + 40 then f.gone = true end
    elseif k == "lynx" then
      if f.mode == "sit" then
        f.face = p.x < f.x and -1 or 1
        if abs(p.x - f.x) < 84 and onScreen(f) then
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
    elseif k == "ranger" then
      -- stands its ground and looses an arrow every couple of seconds
      f.face = p.x < f.x and -1 or 1
      f.cool = f.cool - dt
      if f.loose then f.loose = f.loose - dt; if f.loose <= 0 then f.loose = nil end end
      if f.cool <= 0 and onScreen(f) then
        f.cool, f.loose = 2.2, 0.35
        shoot(s, "arrow", f.x + f.face * 10, f.y - 20, f.face)
      end
    elseif k == "acolyte" then
      -- paces near home, then stops to hurl a fel bolt at you
      f.face = p.x < f.x and -1 or 1
      f.cool = f.cool - dt
      if f.mode == "walk" then
        local dir = (f.t % 4 < 2) and 1 or -1
        local nx = f.x + dir * 18 * dt
        if abs(nx - f.home) < 24 and standing(st, nx, f.y) then f.x = nx end
        if f.cool <= 0 and onScreen(f) then f.mode, f.castT = "cast", 0.45 end
      else
        f.castT = f.castT - dt
        if f.castT <= 0 then
          shoot(s, "bolt", f.x + f.face * 8, f.y - 22, f.face)
          f.mode, f.cool = "walk", 2.5
        end
      end
    elseif k == "skeleton" then
      -- shuffles about its spot and hurls bones at you in high arcs
      f.face = p.x < f.x and -1 or 1
      f.cool = f.cool - dt
      if f.throwT then f.throwT = f.throwT - dt; if f.throwT <= 0 then f.throwT = nil end end
      local dir = (f.t % 3 < 1.5) and 1 or -1
      local nx = f.x + dir * 16 * dt
      if abs(nx - f.home) < 20 and standing(st, nx, f.y) then f.x = nx end
      if f.cool <= 0 and onScreen(f) then
        f.cool, f.throwT = 2.2, 0.3
        lob(s, "bone", f.x + f.face * 6, f.y - 28, p.x, 240)
      end
    elseif k == "horror" then
      if f.mode == "leap" then
        local y0 = f.y
        f.vy = f.vy + GRAVITY * dt
        f.x, f.y = f.x + f.vx * dt, f.y + f.vy * dt
        if f.vy > 0 then
          local land = landing(st, f.x, y0, f.y)
          if land then f.y, f.mode, f.cool = land, "walk", 1.2 end
        end
        if f.y > H + 20 then f.gone = true end
      else
        -- creeps toward you, spitting poison
        f.face = p.x < f.x and -1 or 1
        f.x = f.x + f.face * 20 * dt
        if not standing(st, f.x, f.y) then f.mode, f.vx, f.vy = "leap", 0, 0 end    -- back into the sludge
        f.cool = f.cool - dt
        if f.cool <= 0 then
          f.cool = 2.6
          lob(s, "glob", f.x + f.face * 6, f.y - 16, p.x, 160)
        end
      end
    elseif k == "totem" then
      -- a stack of skulls: spits fel fire, high and low by turns
      f.face = p.x < f.x and -1 or 1
      f.cool = f.cool - dt
      if f.cool <= 0 and onScreen(f) then
        f.cool = 1.8
        f.high = not f.high
        shoot(s, "fireball", f.x + f.face * 8, f.y - (f.high and 30 or 12), f.face)
      end
    elseif k == "crawler" then
      -- a stone shard dropped by the Great Gargoyle: falls, then creeps at you
      if not f.landed then
        local y0 = f.y
        f.vy = (f.vy or 0) + GRAVITY * dt
        f.y = f.y + f.vy * dt
        local land = landing(st, f.x, y0, f.y)
        if land then f.y, f.landed = land, true end
        if f.y > H + 10 then f.dead = true end
      else
        f.face = p.x < f.x and -1 or 1
        f.x = f.x + f.face * 42 * dt
      end
    end
  end
end

---------------------------------------------------------------- bosses
-- A boss is one body or, for Knucklerot and Luzran, two sharing one health
-- bar. A whip or a weapon striking a body knocks it back: it reels away
-- for a moment, and can't hurt you while it does.

local RECOIL_TIME = 0.6

local function bodies(b)
  return b.bodies or { b }
end
G.BossBodies = bodies

local function wakeBoss(s)
  local st = G.Stage(s)
  local b = { kind = st.boss, x = st.arena + W / 2, y = HUD - 20, t = 0, mode = "wake",
              hx = st.arena + W / 2, hy = HUD + 50, dir = 1, dropT = 2.0 }
  if BOSS_BODIES[st.boss] then
    b.bodies = {}
    for i, k in ipairs(BOSS_BODIES[st.boss]) do
      b.bodies[i] = { kind = k, x = st.arena + W - 70 + (i - 1) * 36, y = GROUND, face = -1, t = 0,
                      cool = 1.5 + i * 0.8, boss = b }
    end
  end
  s.boss = b
end

-- The Wailing Banshee: like the great bat of the old castle games, she hangs
-- in the air, swoops at where you stand, then drifts to a new spot.
local function updateBanshee(s, b, dt)
  local p, st = s.player, G.Stage(s)
  if (b.recoil or 0) > 0 then
    -- struck: she reels up and away, then picks a new spot on the far side
    b.recoil = b.recoil - dt
    b.x = max(st.arena + 20, min(st.arena + W - 20, b.x + b.rdir * 100 * dt))
    b.y = max(HUD + 24, b.y - 80 * dt)
    if b.recoil <= 0 then
      b.mode, b.t = "hover", 0
      b.hx = b.rdir > 0 and st.arena + W - 40 - rand(s) * 50 or st.arena + 40 + rand(s) * 50
      b.hy = HUD + 36 + rand(s) * 30
    end
    return
  end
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
  end
end

-- The Great Gargoyle: like the gorgon of the old castle games, it sweeps back
-- and forth across the hall in waves, dropping stone shards that creep at you.
local function updateGargoyle(s, b, dt)
  local st = G.Stage(s)
  if b.mode == "wake" then
    b.y = b.y + (110 - b.y) * min(1, dt * 1.5)
    if b.t > 1.6 then b.mode, b.t = "fly", 0 end
  elseif b.mode == "fly" then
    local speed = 46
    if (b.recoil or 0) > 0 then
      -- struck: it wheels away from you, faster
      b.recoil = b.recoil - dt
      b.dir, speed = b.rdir, 110
    end
    b.x = b.x + b.dir * speed * dt
    if b.x > st.arena + W - 34 then b.dir = -1 elseif b.x < st.arena + 34 then b.dir = 1 end
    b.y = 110 + math.sin(b.t * 2.4) * 36      -- its waves dip low enough to whip standing
    b.dropT = b.dropT - dt
    if b.dropT <= 0 then
      b.dropT = 1.9
      if count(s, "crawler") < 4 then
        local f = placeFoe(s, "crawler", b.x, b.y + 16)
        f.vy, f.landed = 0, false
      end
    end
  end
end

-- Knucklerot and Luzran: two abominations, like the twin mummies of the old
-- castle games. They lumber at you and keep their distance by turns;
-- Knucklerot spits poison, Luzran charges with his hook to knock you away.
local function updateAbominations(s, b, dt)
  local p, st = s.player, G.Stage(s)
  if b.mode == "wake" then
    if b.t > 1.2 then b.mode, b.t = "fight", 0 end
    return
  end
  for _, a in ipairs(b.bodies) do
    a.t = a.t + dt
    local dist = p.x - a.x
    if (a.recoil or 0) > 0 then
      a.recoil = a.recoil - dt
      a.x = a.x + a.rdir * 70 * dt
      a.charge = nil
    elseif a.charge then
      a.charge = a.charge - dt
      a.x = a.x + a.face * 115 * dt
      if a.charge <= 0 then a.charge = nil end
    else
      a.face = dist < 0 and -1 or 1
      if abs(dist) > 64 then a.x = a.x + a.face * 22 * dt
      elseif abs(dist) < 40 then a.x = a.x - a.face * 18 * dt end
      a.cool = a.cool - dt
      if a.cool <= 0 then
        if a.kind == "knucklerot" then
          a.cool = 2.2
          lob(s, "glob", a.x + a.face * 14, a.y - 30, p.x, 200)
        else
          a.cool = 3.0
          a.charge = 0.6
          ns.Sound("out_shoot")
        end
      end
    end
    a.x = max(st.arena + 24, min(st.arena + W - 24, a.x))
  end
end

local function updateBoss(s, dt)
  local b = s.boss
  b.t = b.t + dt
  b.flash = max(0, (b.flash or 0) - dt)
  if b.mode == "dead" then
    if b.t > 1.2 and not b.dropped then
      b.dropped = true
      local st = G.Stage(s)
      s.items[#s.items + 1] = { kind = "orb", x = st.arena + W / 2, y = HUD + 40, vy = 0, t = 0, keep = true }
    end
    return
  end
  if s.freeze > 0 and b.mode ~= "wake" then return end
  if b.kind == "banshee" then updateBanshee(s, b, dt)
  elseif b.kind == "greatgargoyle" then updateGargoyle(s, b, dt)
  else updateAbominations(s, b, dt) end
end

---------------------------------------------------------------- loose blocks
-- A block hangs on a chain overhead; step near and it shakes, then drops.

local function updateBlocks(s, dt)
  local p, st = s.player, G.Stage(s)
  for _, b in ipairs(s.blocks) do
    b.t = b.t + dt
    if b.mode == "hang" then
      if abs(p.x - b.x) < 22 and p.state ~= "dead" then b.mode, b.t = "shake", 0; ns.Sound("select") end
    elseif b.mode == "shake" then
      if b.t > 0.4 then b.mode, b.vy = "fall", 0 end
    elseif b.mode == "fall" then
      local y0 = b.y
      b.vy = b.vy + GRAVITY * 1.2 * dt
      b.y = b.y + b.vy * dt
      local px, py, pw, ph = playerBox(p)
      if overlap(px, py, pw, ph, b.x - 6, b.y, 12, 10) then
        G.Hurt(s, 3, b.x)
      end
      local land = landing(st, b.x, y0 + 10, b.y + 10)
      if land or b.y > H then
        b.mode = "gone"
        s.fx[#s.fx + 1] = { x = b.x, y = (land or H) - 6, t = 0 }
        ns.Sound("out_bomb")
      end
    end
  end
end

---------------------------------------------------------------- items and shots

local SUBS = { dagger = true, axe = true, water = true, hourglass = true }
local function drop(s, kind, x, y)
  if kind == "crystal" and s.whip >= 3 then kind = "big" end
  if SUBS[kind] then kind = "sub_" .. kind end
  s.items[#s.items + 1] = { kind = kind, x = x, y = y, vy = -60, t = 0 }
end

local function puff(s, x, y)
  s.fx[#s.fx + 1] = { x = x, y = y, t = 0 }
end

local FOE_SCORE = { ghoul = 100, bat = 200, lynx = 200, shade = 300, gargoyle = 300, acolyte = 300, ranger = 400, crawler = 100,
                    skeleton = 300, horror = 300, totem = 600 }
local function killFoe(s, f)
  f.dead = true
  puff(s, f.x, FLIERS[f.kind] and f.y or f.y - 10)
  s.score = s.score + (FOE_SCORE[f.kind] or 100)
  ns.Sound("out_bomb")
  -- now and then a fallen foe leaves a shard
  if f.kind ~= "crawler" and rand(s) < 0.25 then drop(s, "shard", f.x, FLIERS[f.kind] and f.y or f.y - 10) end
end

local function hitBoss(s, dmg, body)
  local b = s.boss
  if not b or b.mode == "dead" or b.mode == "wake" or (b.flash or 0) > 0 then return end
  body = body or b
  s.bossHp = max(0, s.bossHp - dmg)
  b.flash = 0.35
  -- knocked back, away from you
  body.recoil = RECOIL_TIME
  body.rdir = body.x < s.player.x and -1 or 1
  ns.Sound("out_hit")
  if s.bossHp <= 0 then
    b.mode, b.t = "dead", 0
    s.score = s.score + 3000
    for _, bd in ipairs(bodies(b)) do
      local cy = FLIERS[bd.kind] and bd.y or bd.y - 20
      for k = 0, 5 do puff(s, bd.x + (k % 3 - 1) * 12, cy + (floor(k / 3) - 0.5) * 16) end
    end
    for _, f in ipairs(s.foes) do if f.kind == "crawler" then f.dead = true end end
    ns.Sound("out_bomb")
  end
end

local function takeItem(s, k)
  if k == "shard" then s.shards = min(99, s.shards + 1)
  elseif k == "big" then s.shards = min(99, s.shards + 5)
  elseif k == "crystal" then s.whip = min(3, s.whip + 1); s.flashT = 0.6
  elseif k == "roast" then s.hp = min(MAX_HP, s.hp + 6)
  elseif k:sub(1, 4) == "sub_" then
    local new = k:sub(5)
    if new ~= s.sub then s.multi = 1 end          -- a new weapon loses the shot upgrade
    s.sub = new
  elseif k == "multi2" then s.multi = max(s.multi, 2)
  elseif k == "multi3" then s.multi = 3
  elseif k == "potion" then s.invisible = INVISIBLE_TIME
  elseif k == "naaru" then
    -- the Naaru's light: every foe on screen falls
    for _, f in ipairs(s.foes) do
      if not f.dead and f.x > s.cam - 8 and f.x < s.cam + W + 8 then killFoe(s, f) end
    end
    s.flashWhite = 0.5
  elseif k == "bag_r" then s.score = s.score + 100
  elseif k == "bag_U" then s.score = s.score + 400
  elseif k == "bag_w" then s.score = s.score + 700
  elseif k == "orb" then
    s.hp = MAX_HP
    s.phase, s.wait, s.clearT = "clear", 0, 0
  end
  ns.Sound(k == "orb" and "extra" or "powerup")
end
G.TakeItem = takeItem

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
      takeItem(s, it.kind)
    end
  end
  for _, sh in ipairs(s.shots) do
    if sh.kind == "flame" then
      sh.t = sh.t + dt
      if sh.t > 1.6 then sh.gone = true end
    else
      local frozen = not sh.mine and s.freeze > 0
      if not frozen then
        local y0 = sh.y
        sh.x = sh.x + sh.vx * dt
        if sh.kind == "axe" or sh.kind == "water" or sh.kind == "bone" or sh.kind == "glob" then
          sh.vy = sh.vy + (sh.kind == "axe" and 620 or 520) * dt
          sh.y = sh.y + sh.vy * dt
        end
        sh.t = (sh.t or 0) + dt
        if sh.kind == "glob" and sh.vy > 0 and landing(st, sh.x, y0, sh.y) then sh.gone = true end
        if sh.kind == "water" and sh.vy > 0 then
          local land = landing(st, sh.x, y0, sh.y)
          if land then
            -- the flask breaks: holy fire spreads on the floor
            sh.kind, sh.y, sh.t, sh.vx, sh.vy, sh.hit = "flame", land, 0, 0, 0, {}
            ns.Sound("out_bomb")
          end
        end
      end
    end
    if sh.x < s.cam - 20 or sh.x > s.cam + W + 20 or sh.y > H + 10 then sh.gone = true end
  end
end

---------------------------------------------------------------- hits

local function shotBox(sh)
  if sh.kind == "axe" then return sh.x - 6, sh.y - 6, 12, 12 end
  if sh.kind == "flame" then return sh.x - 8, sh.y - 12, 16, 12 end
  if sh.kind == "water" then return sh.x - 3, sh.y - 4, 7, 8 end
  if sh.kind == "fireball" then return sh.x - 3, sh.y - 3, 7, 6 end
  if sh.kind == "glob" or sh.kind == "bone" then return sh.x - 3, sh.y - 2, 6, 5 end
  return sh.x - 5, sh.y - 3, 10, 6
end
local SHOT_DMG = { dagger = 1, axe = 2, flame = 1, water = 1 }

local function collide(s)
  local p = s.player
  local wx, wy, ww, wh = G.WhipBox(s)
  local a = p.attack
  local function struck(f, x, y, w, h) return overlap(x, y, w, h, foeBox(f)) end
  local LH = LOOKS[G.Stage(s).look].lampH
  -- the whip: lamps, foes, the boss
  if wx then
    for _, l in ipairs(s.lamps) do
      if l.lit and overlap(wx, wy, ww, wh, l.x - 5, l.y - LH, 10, 12) then
        l.lit = false
        puff(s, l.x, l.y - LH + 6)
        drop(s, l.drop, l.x, l.y - LH + 6)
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
    if s.boss and not a.hit.boss then
      for _, bd in ipairs(bodies(s.boss)) do
        if not a.hit.boss and struck(bd, wx, wy, ww, wh) then
          a.hit.boss = true
          hitBoss(s, WHIP_DMG[s.whip], bd)
        end
      end
    end
  end
  -- your thrown weapons: daggers stop at the first foe, axes cut through,
  -- holy fire burns whatever stands in it, again and again
  for _, sh in ipairs(s.shots) do
    if sh.mine and not sh.gone then
      local sx, sy, sw, shh = shotBox(sh)
      local again = sh.kind == "flame" and 0.3 or nil
      for _, f in ipairs(s.foes) do
        local last = sh.hit[f]
        local ready = not last or (again and sh.t - last >= again)
        if sh.kind == "flame" and not f.dead and struck(f, sx, sy, sw, shh) then f.held = 0.12 end
        if not f.dead and ready and struck(f, sx, sy, sw, shh) then
          sh.hit[f] = sh.t or 0
          f.hp = f.hp - SHOT_DMG[sh.kind]
          if f.hp <= 0 then killFoe(s, f) end
          if sh.kind == "dagger" then sh.gone = true end
        end
      end
      if s.boss then
        for _, bd in ipairs(bodies(s.boss)) do
          local last = sh.hit.boss
          if not sh.gone and (not last or (again and sh.t - last >= again)) and struck(bd, sx, sy, sw, shh) then
            sh.hit.boss = sh.t or 0
            hitBoss(s, SHOT_DMG[sh.kind], bd)
            if sh.kind == "dagger" then sh.gone = true end
          end
        end
      end
    end
  end
  -- foes, their arrows and bolts touching you
  if p.state == "dead" then return end
  local px, py, pw, ph = playerBox(p)
  for _, f in ipairs(s.foes) do
    if not f.dead and (f.kind ~= "ghoul" or f.rise <= 0) and overlap(px, py, pw, ph, foeBox(f)) then
      G.Hurt(s, f.kind == "lynx" and 3 or 2, f.x)
      if f.kind == "bat" then f.dead = true; puff(s, f.x, f.y) end   -- a bat spends itself on you
    end
  end
  for _, sh in ipairs(s.shots) do
    if not sh.mine and not sh.gone and overlap(px, py, pw, ph, shotBox(sh)) then
      G.Hurt(s, 2, sh.x - sh.vx)
      sh.gone = true
    end
  end
  local b = s.boss
  if b and b.mode ~= "dead" and b.mode ~= "wake" then
    for _, bd in ipairs(bodies(b)) do
      if (bd.recoil or 0) <= 0 and overlap(px, py, pw, ph, foeBox(bd)) then
        G.Hurt(s, bd.charge and 4 or 3, bd.x)
      end
    end
  end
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
  if s.flashWhite then s.flashWhite = s.flashWhite - dt; if s.flashWhite <= 0 then s.flashWhite = nil end end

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
    elseif s.shards > 0 and not STAGES[s.stage + 1] and floor(s.clearT * 20) % 2 == 0 then
      -- after the last stage the shards count too
      s.shards = s.shards - 1
      s.score = s.score + 100
    else
      s.wait = s.wait + dt
      if s.wait > 3.0 then
        if STAGES[s.stage + 1] then nextStage(s) else return "over" end
      end
    end
    return
  end

  s.time = s.time - dt
  if s.time <= 0 then s.time = 0; die(s); return end
  s.freeze = max(0, s.freeze - dt)
  s.invisible = max(0, s.invisible - dt)

  updatePlayer(s, input, dt)
  if s.phase == "dying" then return end
  s.reached = max(s.reached, p.x)

  -- the camera follows, then holds still in the boss's room
  if s.gate then
    s.cam = st.arena
  else
    s.cam = max(0, min(st.length - W, p.x - 112))
    if s.cam >= st.arena - 0.5 or s.forceArena then
      s.cam = st.arena
      s.gate = true
      for _, f in ipairs(s.foes) do f.gone = true end
      wakeBoss(s)
      ns.Sound("start")
    end
  end
  if s.gate then p.x = max(st.arena + 18, p.x) end

  if s.freeze <= 0 then updateFoes(s, dt) end
  if s.boss then updateBoss(s, dt) end
  updateBlocks(s, dt)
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
  local L = LOOKS[st.look]
  -- far layers scroll slower than the near ones, for depth
  for _, layer in ipairs({ L.sky, L.mid }) do
    local o = floor(cam * layer[4]) % layer[2]
    for x = -o, W, layer[2] do screen:Sprite(layer[1], x, layer[3], "BACKGROUND") end
  end
  local o
  if L.wall then
    o = floor(cam) % L.wallW
    for x = -o, W, L.wallW do screen:Sprite(L.wall, x, L.wallY, "BACKGROUND") end
  end
  for _, bx in ipairs(st.banners or {}) do
    local x = bx - cam
    if x > -16 and x < W then screen:Sprite(L.banner, x, L.bannerY, "BORDER") end
  end
  for _, wx in ipairs(st.webs or {}) do
    local x = wx - cam
    if x > -18 and x < W then screen:Sprite("dm_cobweb", x, HUD, "BORDER") end
  end
  -- the floor, with its pits
  o = floor(cam) % L.groundW
  for x = -o, W, L.groundW do screen:Sprite(L.ground, x, GROUND, "BORDER") end
  for _, pt in ipairs(st.pits) do
    local x0, x1 = pt[1] - cam, pt[2] - cam
    if x1 > 0 and x0 < W then
      if L.pool then
        -- a plague pool: green sludge, bubbling at the top
        screen:Rect(x0, GROUND + 2, x1 - x0, H - GROUND - 2, 0, 0.42, 0, 1, "BORDER")
        screen:Rect(x0, GROUND - 1, x1 - x0, 3, 0, 0, 0, 1, "BORDER")
        local fr = floor(s.t * 3) % 2
        for x = x0, x1 - 1, 16 do screen:Sprite("dm_sludge" .. fr, x, GROUND + 2, "BORDER") end
        screen:Rect(x0 - 1, GROUND, 1, H - GROUND, 0, 0, 0, 1, "BORDER")
        screen:Rect(x1, GROUND, 1, H - GROUND, 0, 0, 0, 1, "BORDER")
      else
        screen:Rect(x0, GROUND - 1, x1 - x0, H - GROUND + 1, 0, 0, 0, 1, "BORDER")
        screen:Sprite(L.pitedge, x0 - 6, GROUND, "BORDER")
        screen:SpriteFlip(L.pitedge, x1, GROUND, "BORDER")
      end
    end
  end
  for _, tx in ipairs(st.trees or {}) do
    local x = tx - cam
    if x > -30 and x < W + 30 then screen:Sprite("dm_tree", x - 15, GROUND - 86, "BORDER") end
  end
  -- ledges and galleries
  for _, l in ipairs(st.ledges) do
    for x = l[1], l[2] - 1, 32 do
      local sx = x - cam
      local wdt = min(32, l[2] - x)
      if sx > -32 and sx < W then
        local t = screen:Sprite(L.ledge, sx, l[3] + L.ledgeDy, "BORDER")
        if t and wdt < 32 then
          -- the last piece of a ledge that isn't a whole tile long
          local sp = ns.ATLAS[L.ledge]
          t:SetTexCoord(sp[1] / ns.ATLAS_W, (sp[1] + wdt) / ns.ATLAS_W, sp[2] / ns.ATLAS_H, (sp[2] + sp[4]) / ns.ATLAS_H)
          t:SetSize(wdt, sp[4])
        end
      end
    end
    if st.look == "spire" then
      screen:SpriteFlip("dm_gallery_end", l[1] - 6 - cam, l[3] + L.ledgeDy, "BORDER")
      screen:Sprite("dm_gallery_end", l[2] - cam, l[3] + L.ledgeDy, "BORDER")
    end
  end
  for _, sr in ipairs(st.stairs) do
    local bx, by, tx = sr[1], sr[2], sr[3]
    local dirx = tx > bx and 1 or -1
    local n = floor(abs(tx - bx) / 8)
    for i = 0, n - 1 do
      local x = (dirx > 0 and bx + i * 8 or bx - (i + 1) * 8) - cam
      local y = by - (i + 1) * 8
      if x > -8 and x < W then
        screen:Sprite(L.step, x, y, "BORDER")
        for yy = y + 8, by - 8, 8 do screen:Sprite(L.stepfill, x, yy, "BORDER") end
      end
    end
  end
  -- the gate behind you in the boss's room
  if s.gate then screen:Sprite("dm_gate", st.arena - cam, GROUND - 48, "BORDER") end
end

local SUB_ICON = { dagger = "dm_dagger", axe = "dm_axe0", water = "dm_sunwell", hourglass = "dm_hourglass" }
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
  -- the thrown weapon's frame, and the shot upgrade beside it
  screen:Rect(130, 12, 30, 22, 0.78, 0.19, 0)
  screen:Rect(132, 14, 26, 18, 0, 0, 0)
  if s.sub then screen:SpriteC(SUB_ICON[s.sub], 145, 23, "OVERLAY2") end
  if s.multi and s.multi > 1 then screen:SpriteC("dm_multi" .. s.multi, 236, 17, "OVERLAY2") end
  screen:SpriteC("dm_shard", 172, 17, "OVERLAY2")
  screen:Text("-" .. ns.Pad(s.shards, 2), 178, 14, 0.97, 0.47, 0.97)
  screen:Text("P-" .. ns.Pad(max(0, s.lives), 2), 172, 25, 1, 1, 1)
  local wl = { "WHIP I", "WHIP II", "WHIP III" }
  screen:Text(wl[s.whip], 252, 25, 0.35, 0.85, 0.33, "right")
end

local ITEM_SPRITE = {
  shard = "dm_shard", big = "dm_shard_big", crystal = "dm_crystal", roast = "dm_roast",
  sub_dagger = "dm_dagger", sub_axe = "dm_axe0", sub_water = "dm_sunwell", sub_hourglass = "dm_hourglass",
  multi2 = "dm_multi2", multi3 = "dm_multi3", potion = "dm_potion", naaru = "dm_naaru",
  bag_r = "dm_bag_r", bag_U = "dm_bag_U", bag_w = "dm_bag_w",
}
G.ITEM_SPRITE = ITEM_SPRITE

local function foeSprite(s, f)
  local k = f.kind
  if k == "ghoul" then return (floor(f.t * 4) % 2 == 0) and "dm_ghoul0" or "dm_ghoul1" end
  if k == "bat" then return (floor(f.t * 8) % 2 == 0) and "dm_bat0" or "dm_bat1" end
  if k == "gargoyle" then return (floor(f.t * 4) % 2 == 0) and "dm_gargoyle0" or "dm_gargoyle1" end
  if k == "lynx" then return f.mode == "sit" and "dm_lynx_sit" or "dm_lynx_leap" end
  if k == "shade" then return "dm_shade" end
  if k == "ranger" then return f.loose and "dm_ranger1" or "dm_ranger0" end
  if k == "acolyte" then return f.mode == "cast" and "dm_acolyte1" or "dm_acolyte0" end
  if k == "crawler" then return (floor(f.t * 6) % 2 == 0) and "dm_crawler0" or "dm_crawler1" end
  if k == "skeleton" then return f.throwT and "dm_skeleton1" or "dm_skeleton0" end
  if k == "horror" then return f.mode == "leap" and "dm_horror1" or "dm_horror0" end
  if k == "totem" then return "dm_totem" end
end
G.FoeSprite = foeSprite

-- how far below a flier's middle its sprite's bottom edge sits
local FLIER_DROP = { bat = 5, gargoyle = 11, shade = 13 }

function G.Draw(s, screen)
  local cam, p = s.cam, s.player
  local st = G.Stage(s)
  local L = LOOKS[st.look]
  drawStage(s, screen)
  -- loose blocks on their chains
  for _, b in ipairs(s.blocks) do
    if b.mode ~= "gone" then
      local x = b.x - cam
      if x > -12 and x < W + 12 then
        local shake = b.mode == "shake" and ((floor(s.t * 30) % 2) * 2 - 1) or 0
        if b.mode ~= "fall" then
          for y = HUD, b.y - 8, 8 do screen:Sprite("dm_chain", x - 1, y, "ARTWORK") end
        end
        screen:Sprite(b.mode == "hang" and "dm_block" or "dm_block_cracked", x - 6 + shake, b.y, "ARTWORK")
      end
    end
  end
  -- lamps
  for _, l in ipairs(s.lamps) do
    if l.lit then
      local x = l.x - cam
      if x > -10 and x < W + 10 then
        screen:Sprite((floor(s.t * 6 + l.x) % 2 == 0) and (L.lamp .. "0") or (L.lamp .. "1"), x - 4, l.y - L.lampH, "ARTWORK")
      end
    end
  end
  -- items
  for _, it in ipairs(s.items) do
    local blink = not it.keep and it.t > 5 and floor(it.t * 10) % 2 == 0
    if not blink then
      if it.kind == "orb" then
        screen:SpriteC("dm_puff" .. (floor(it.t * 8) % 2), it.x - cam, it.y - 8, "ARTWORK")
        screen:SpriteC("dm_crystal", it.x - cam, it.y - 8, "ARTWORK", 1, 1, 0.6)
      else
        drawAt(screen, ITEM_SPRITE[it.kind], it.x - cam, it.y, 1, "ARTWORK")
      end
    end
  end
  -- foes (grey and still while the hourglass runs)
  local fr, fg, fb
  if s.freeze > 0 then fr, fg, fb = 0.55, 0.6, 0.8 end
  for _, f in ipairs(s.foes) do
    local x = f.x - cam
    local nm = foeSprite(s, f)
    if f.kind == "ghoul" and f.rise > 0 then
      -- clawing up out of the floor: only the top shows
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
    elseif FLIERS[f.kind] then
      drawAt(screen, nm, x, f.y + FLIER_DROP[f.kind], f.face, "ARTWORK", fr, fg, fb)
    else
      drawAt(screen, nm, x, f.y, f.face, "ARTWORK", fr, fg, fb)
    end
  end
  if s.boss then
    local b = s.boss
    if b.mode ~= "dead" or floor(b.t * 12) % 2 == 0 and b.t < 1.2 then
      local flash = (b.flash or 0) > 0 and floor(b.t * 20) % 2 == 0
      local r, g, bl = fr, fg, fb
      if flash then r, g, bl = 1, 0.4, 0.4 end
      if b.kind == "banshee" then
        drawAt(screen, (floor(b.t * 3) % 2 == 0) and "dm_banshee0" or "dm_banshee1", b.x - cam, b.y + 17, 1, "ARTWORK", r, g, bl)
      elseif b.bodies then
        for _, bd in ipairs(b.bodies) do
          local step = (bd.charge and floor(bd.t * 8) or floor(bd.t * 3)) % 2
          drawAt(screen, "dm_" .. bd.kind .. step, bd.x - cam, bd.y, bd.face, "ARTWORK", r, g, bl)
        end
      else
        local nm = (floor(b.t * 2.6) % 2 == 0) and "dm_greatgargoyle0" or "dm_greatgargoyle1"
        drawAt(screen, nm, b.x - cam, b.y + 21, b.dir or 1, "ARTWORK", r, g, bl)
      end
    end
  end
  -- shots
  for _, sh in ipairs(s.shots) do
    local x = sh.x - cam
    if sh.kind == "dagger" then drawAt(screen, "dm_dagger", x, sh.y + 2, sh.face, "ARTWORK")
    elseif sh.kind == "axe" then screen:SpriteC("dm_axe" .. (floor(sh.t * 12) % 4), x, sh.y, "ARTWORK")
    elseif sh.kind == "water" then screen:SpriteC("dm_sunwell", x, sh.y, "ARTWORK")
    elseif sh.kind == "flame" then drawAt(screen, (floor(sh.t * 10) % 2 == 0) and "dm_flame0" or "dm_flame1", x, sh.y, 1, "ARTWORK")
    elseif sh.kind == "arrow" then drawAt(screen, "dm_arrow", x, sh.y + 2, sh.face, "ARTWORK")
    elseif sh.kind == "bolt" then screen:SpriteC("dm_bolt", x, sh.y, "ARTWORK")
    elseif sh.kind == "fireball" then screen:SpriteC("dm_fireball", x, sh.y, "ARTWORK")
    elseif sh.kind == "glob" then screen:SpriteC("dm_glob", x, sh.y, "ARTWORK")
    elseif sh.kind == "bone" then
      -- a bone tumbles: flipped back and forth as it flies
      local sp = ns.ATLAS.dm_bone
      if floor((sh.t or 0) * 10) % 2 == 0 then screen:Sprite("dm_bone", x - 3, sh.y - 1, "ARTWORK")
      else screen:SpriteFlip("dm_bone", x - 3, sh.y - 1, "ARTWORK") end
    end
  end
  -- the hunter: blinking while untouchable, see-through while invisible
  local blinking = p.safe > 0 and p.state ~= "hurt" and floor(s.t * 15) % 2 == 0
  if not blinking or p.state == "dead" then
    local x = p.x - cam
    local name = heroSprite(s)
    local hr, hg, hb, ha
    if s.flashT and floor(s.t * 20) % 2 == 0 then hr, hg, hb = 0.6, 1, 0.5 end
    if s.invisible > 0 then hr, hg, hb, ha = 0.7, 0.8, 1, 0.4 end
    drawAt(screen, name, x, p.y, p.face, "ARTWORK", hr, hg, hb, ha)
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
        screen:Sprite("dm_whip_up", x + p.face * 4 - 3, hy - 9, "ARTWORK")
      elseif a.t < CRACK then
        local nm = "dm_whip" .. s.whip
        local sp = ns.ATLAS[nm]
        if p.face > 0 then screen:Sprite(nm, x + 9, hy + 7, "ARTWORK")
        else screen:SpriteFlip(nm, x - 9 - sp[3], hy + 7, "ARTWORK") end
      end
    end
  end
  -- puffs
  for _, e in ipairs(s.fx) do
    screen:SpriteC("dm_puff" .. min(3, floor(e.t / 0.1)), e.x - cam, e.y, "ARTWORK")
  end
  if s.flashWhite then screen:Rect(0, HUD, W, H - HUD, 1, 1, 1, min(0.8, s.flashWhite * 1.6), "OVERLAY") end
  drawHud(s, screen)
  if s.phase == "ready" then
    screen:Rect(W / 2 - 90, 92, 180, 34, 0, 0, 0, 0.85)
    screen:Text("STAGE " .. ns.Pad(s.stage, 2), W / 2, 98, 0.97, 0.85, 0.47, "center")
    screen:Text(st.name, W / 2, 112, 1, 1, 1, "center")
  elseif s.phase == "clear" then
    screen:Rect(W / 2 - 100, 86, 200, 46, 0, 0, 0, 0.85)
    screen:Text("STAGE CLEAR", W / 2, 92, 0.97, 0.85, 0.47, "center", 2)
    if not STAGES[s.stage + 1] then
      screen:Text("MORE STAGES COMING SOON", W / 2, 116, 0.6, 0.9, 1, "center")
    else
      screen:Text("ON TO " .. STAGES[s.stage + 1].name, W / 2, 116, 0.6, 0.9, 1, "center")
    end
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
