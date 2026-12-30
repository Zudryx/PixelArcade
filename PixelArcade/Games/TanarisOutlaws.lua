--[[
Pixel Arcade: Tanaris Outlaws.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

A dwarven rifleman marches north up the main street of a desert town while
it scrolls by. He shoots the way the old two-button Western shooters did:
both guns at once, as twin shots with a gap between them. B (Z) fires up
and to the left, A (X) up and to the right, both together straight ahead.
Shots only carry so far. Bandits walk in from the north and out of the
alleys between buildings, riflemen lean out of windows, and goblins throw
bombs that land where he stood. Barrels break open for boots (walk faster),
a rifle (shots carry further), bullets (shots fly faster), ale (an extra
life) and now and then a horse: faster than any boots, it takes three hits
for him, and catching one sweeps every bullet off the street.

There are five places to clean up, each with its own boss: the town, the
canyon, the docks, the town by night and the goblin fort. After the fifth
comes a victory screen, then the outlaws come back tougher and it all starts
again for a higher score.

Every place is a fixed map (Games/OutlawsMaps.lua): the same street, the
same hidden poster and the same waves of outlaws every run, so it can be
learned like the old arcade shooters. As in those, the street is mostly open:
buildings or rocks stand in clusters at one side or the other, and fences,
rock spires, tents and water channels (crossed on bridges) block the way.
Shots fly over them. If the scrolling street pushes the rifleman against the
bottom of the screen, he is shoved sideways to the nearest open ground.

Each stage opens on the boss's wanted poster. One copy is hidden on the
street; shoot the right patch of ground and it turns up. Only a rifleman
holding the poster gets to face the boss: without it the town goes on and
on, and the hunt starts over.
]]

local _, ns = ...
local W, H = ns.W, ns.H
local floor, sin, cos, atan2 = math.floor, math.sin, math.cos, math.atan2

local SCROLL = 20          -- pixels a second the town moves
local STAGE_LENGTH = 3000  -- distance before the chief, unless the map says otherwise
local SPEED = 70           -- the rifleman's walking speed
local SHOT_SPEED = 170     -- before any bullets pick-ups
local SHOT_RANGE = 96      -- how far shots carry before any rifles
local COOLDOWN = 0.22
local MAX_SHOTS = 10
local HORSE_SPEED = 125   -- riding beats any boots
local HORSE_HITS = 3       -- shots a horse takes before it falls
local POSTER_HITS = 3      -- shots that turn up the hidden poster
local WANTED_TIME = 3.5    -- the poster at the start of a stage
local GRACE = 3            -- steps to wait for the second fire key, so A+B fires straight
local EXTRA_LIFE = 20000
local TOP = 18             -- the score bar
local ROAD_L, ROAD_R = 64, W - 64   -- the street between the buildings
local TWIN = 6             -- half the gap between the twin shots: enemies can slip through it
-- up-left (B), straight (A+B), up-right (A); the diagonals are 45 degrees
local DIAG = math.sqrt(0.5)
local DIRS = { left = { -DIAG, -DIAG }, straight = { 0, -1 }, right = { DIAG, -DIAG } }
local TOWN_TYPES = { "store0", "store1", "saloon0", "saloon1", "adobe0", "adobe1", "bank0", "bank1" }
local TOWN_PROPS = { "out_hitch", "out_trough", "out_crates", "out_barrels", "out_wheel", "out_signpost" }
local BLD_W = 80           -- building art width, porch stairs and shadow included
local SNIPER_X = 36        -- where a rifleman leans out of a window, if the scenery doesn't say
local G = {}

-- The five places, in order, each with its scenery and its boss. After the
-- fifth the list starts over, tougher each time round. (types: the side
-- scenery, from ns.BUILDINGS; props: things at the street's edge; ground:
-- the two street tiles; boss.attack: how he fights, see updateChief.)
local LEVELS = {
  { name = "TANARIS TOWN", types = TOWN_TYPES, props = TOWN_PROPS, ground = { "out_dirt0", "out_dirt1" },
    boss = { name = "GORRUK", weapon = "BLUNDERBUSS", sprite = "out_chief", attack = "spread" } },
  { name = "THOUSAND NEEDLES", types = { "cliff0", "cliff1", "cliff2", "cliff3" },
    props = { "out_boulder", "out_cactus", "out_skull", "out_boulder" }, ground = { "out_sand0", "out_sand1" },
    boss = { name = "TUSKS MCGRAW", weapon = "TWIN AXES", sprite = "out_boarboss", attack = "axes" } },
  { name = "STEAMWHEEDLE DOCKS", types = { "shack0", "shack1", "warehouse0", "warehouse1", "water0", "water1", "water0" },
    props = { "out_bollard", "out_rope", "out_crates", "out_barrels" }, ground = { "out_plank0", "out_plank1" },
    boss = { name = "BIG KARZ", weapon = "CANNON", sprite = "out_pirateboss", attack = "cannon" } },
  { name = "GADGETZAN BY NIGHT", types = { "nstore0", "nstore1", "nsaloon0", "nsaloon1", "nadobe0", "nadobe1", "nbank0", "nbank1" },
    props = { "out_lamp", "out_hitch", "out_lamp", "out_trough", "out_signpost" }, ground = { "out_night0", "out_night1" },
    boss = { name = "OLD MAGGOT", weapon = "TWIN PISTOLS", sprite = "out_undeadboss", attack = "twin" } },
  { name = "GOBLIN FORT", types = { "fort0", "fort1", "fort2", "fort3" },
    props = { "out_keg", "out_spikes", "out_crates", "out_keg" }, ground = { "out_mud0", "out_mud1" },
    boss = { name = "GRIMJAW", weapon = "GATLING GUN", sprite = "out_shredderboss", attack = "gatling" } },
}
G.LEVELS = LEVELS

-- which of the five places this stage is in, and how many times round
function G.Level(s) return LEVELS[(s.stage - 1) % #LEVELS + 1] end

-- each place's outlaws wear its own colours: the sprite name's suffix
-- (nothing in the town, _2 to _5 in the other places)
function G.Colors(s)
  local n = (s.stage - 1) % #LEVELS + 1
  return n == 1 and "" or ("_" .. n)
end
function G.Round(s) return floor((s.stage - 1) / #LEVELS) + 1 end


-- the ground is worked out from its position, so it costs nothing to keep
-- (a sine hash: strongly non-linear, so neighbouring patches look unrelated)
local function hash(a, b, seed)
  local v = sin(a * 12.9898 + b * 78.233 + seed * 0.1731) * 43758.5453
  return v - floor(v)
end

function G.Ground(s, col, row)
  local g = G.Level(s).ground
  return hash(col, row, s.stage * 7919) < 0.5 and g[1] or g[2]
end

---------------------------------------------------------------- the town

-- screen y of a world height (bigger world y is further north, higher up)
local function screenY(s, worldY) return H - (worldY - s.dist) end
G.ScreenY = screenY

-- Outlaws stay out of the water too: the channel under a spot on screen, if
-- the spot is in it and not on a bridge (nil if the ground there is dry).
local function wetAt(s, x, y)
  for _, wt in ipairs(s.water) do
    local y0 = screenY(s, wt.y + wt.h)
    if y >= y0 - 2 and y <= y0 + wt.h + 2 then
      for _, bx in ipairs(wt.bridges or {}) do
        if math.abs(x - bx) <= 14 then return nil end
      end
      return wt
    end
  end
end
G.WetAt = wetAt

-- this stage's fixed map (Games/OutlawsMaps.lua)
function G.Map(s) return ns.OUTLAW_MAPS[(s.stage - 1) % #ns.OUTLAW_MAPS + 1] end
local function mapLength(s) return G.Map(s).length or STAGE_LENGTH end

local ITEM_SPRITE = { boots = "out_boots", rifle = "out_rifle", bullets = "out_bullets", ale = "out_mug", horse = "out_horse" }

-- Puts the map's things into the world as the street comes into view. Every
-- list in the map is in order along the street; if the street goes on past
-- its end (no poster), the map starts over above it.
local function buildAhead(s)
  local map = G.Map(s)
  local len = mapLength(s)
  s.laps = s.laps or { { at = 0, i = {} } }
  local ahead = s.dist + H + 140
  local last = s.laps[#s.laps]
  if ahead > last.at + len then s.laps[#s.laps + 1] = { at = last.at + len, i = {} } end
  for _, lap in ipairs(s.laps) do
    local function each(list, key, fn)
      list = list or {}
      local i = lap.i[key] or 1
      while list[i] and lap.at + list[i].y < ahead do
        fn(list[i], lap.at + list[i].y)
        i = i + 1
      end
      lap.i[key] = i
    end
    each(map.scenery, "scenery", function(e, wy)
      local info = ns.BUILDINGS[e.kind]
      s.buildings[#s.buildings + 1] = { side = e.side, kind = e.kind, y0 = wy, h = info.h, windows = info.windows }
    end)
    each(map.decor, "decor", function(e, wy)
      s.props[#s.props + 1] = { kind = e.kind, x = e.x, y = wy }
    end)
    each(map.blocks, "blocks", function(e, wy)
      local size = ns.ATLAS[e.kind]
      s.blocks[#s.blocks + 1] = { kind = e.kind, x = e.x, y = wy, w = size[3], h = size[4], flip = e.flip }
    end)
    each(map.water, "water", function(e, wy)
      s.water[#s.water + 1] = { y = wy, h = e.h, bridges = e.bridges }
    end)
    each(map.barrels, "barrels", function(e, wy)
      if not s.quiet then        -- (quiet: the tests' empty street)
        s.foes[#s.foes + 1] = { kind = "barrel", x = e.x, y = screenY(s, wy), hp = 3, flash = 0, item = e.item }
      end
    end)
  end
  -- forget what has scrolled away
  local gone = s.dist - 60
  for _, list in ipairs({ s.buildings, s.props, s.blocks, s.water }) do
    for i = #list, 1, -1 do
      local e = list[i]
      if (e.y0 or e.y) + (e.h or 0) < gone then table.remove(list, i) end
    end
  end
  while #s.laps > 1 and s.laps[1].at + len < gone do table.remove(s.laps, 1) end
end
G.BuildAhead = buildAhead


local function newPlayer()
  return { x = W / 2, y = H - 30, alive = true, safe = 2.5, walk = 0, cool = 0 }
end

-- the boss on this stage's poster, and his price
function G.Boss(s)
  local b = G.Level(s).boss
  return b.name, 5000 * s.stage, b.weapon, b.sprite
end

-- One poster is hidden somewhere along each run of the street, at a patch
-- of ground. A new one is hidden every time the street starts over.
local function hidePoster(s, from)
  local spot = G.Map(s).poster
  s.hidden = { y = from + spot.y, x = spot.x, hits = 0 }
  s.lapStart, s.wave = from, 1                -- the waves start over with the street
end
G.HidePoster = hidePoster

local function startStage(s)
  s.lapEnd = mapLength(s)
  s.hasPoster = false
  hidePoster(s, 0)
  s.wanted = WANTED_TIME
end

function G.New(seed)
  local s = { rng = ns.Random(seed or 1), score = 0, lives = 3, stage = 1, nextLife = EXTRA_LIFE,
              dist = 0, t = 0, shots = {}, eshots = {}, bombs = {}, foes = {}, items = {}, booms = {},
              buildings = {}, props = {}, blocks = {}, water = {}, snipers = {}, tumble = nil,
              tumbleSpawn = 8,
              speedUps = 0, rifles = 0, bullets = 0,
              banner = 2.5, lapStart = 0, wave = 1 }
  s.player = newPlayer()
  buildAhead(s)
  startStage(s)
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

local function blast(s, x, y)
  s.booms[#s.booms + 1] = { x = x, y = y, t = 0 }
end

local function killPlayer(s)
  local p = s.player
  if not p.alive or p.safe > 0 then return end
  p.alive = false
  p.respawn = 2.2
  blast(s, p.x, p.y)
  ns.Sound("die")
  s.lives = s.lives - 1
  -- a lost life costs one of each pick-up
  s.speedUps = math.max(0, s.speedUps - 1)
  s.rifles = math.max(0, s.rifles - 1)
  s.bullets = math.max(0, s.bullets - 1)
end

-- the horse takes the hit if he is riding; otherwise it costs a life
local function hurtPlayer(s)
  local p = s.player
  if not p.alive or p.safe > 0 then return end
  if p.horse then
    p.horse = p.horse - 1
    ns.Sound("out_hit")
    if p.horse <= 0 then
      p.horse = nil
      blast(s, p.x, p.y + 6)
      p.safe = 2.0            -- a moment to get clear after the horse falls
    else
      p.safe = 0.5
    end
    return
  end
  killPlayer(s)
end
G.HurtPlayer = hurtPlayer

local function aimedShot(s, x, y, speed, spread)
  local p = s.player
  local ang = atan2(p.y - y, p.x - x) + (spread or 0)
  s.eshots[#s.eshots + 1] = { x = x, y = y, vx = cos(ang) * speed, vy = sin(ang) * speed }
end

---------------------------------------------------------------- spawning

local function newBandit(s, x, y, vx)
  return { kind = "bandit", x = x, y = y, hp = 1, stopAt = s.rng(46, 120), wait = 0,
           vx = vx or (s.rng() - 0.5) * 20, shot = false, t = s.rng() }
end

local function spawnBandits(s, n, x0)
  n = n or s.rng(1, math.min(3, 1 + floor(s.dist / 800) + s.stage - 1))
  x0 = x0 or s.rng(ROAD_L + 20, ROAD_R - 20)
  for i = 1, n do
    local x = ns.Clamp(x0 + (i - 1) * 22 - (n - 1) * 11, ROAD_L + 12, ROAD_R - 12)
    local f = newBandit(s, x, -12 - i * 8)
    if i == 2 then f.look = "brute" end      -- the gang's muscle walks in the middle
    s.foes[#s.foes + 1] = f
  end
end

-- a bandit runs in from the edge of the screen, on whichever side has open
-- ground there (the sides take turns)
local function spawnFromAlley(s)
  for _, y in ipairs({ TOP + 50, TOP + 80, TOP + 110 }) do
    if not wetAt(s, W / 2, y + 10) then              -- never into the water
      s.sideTurn = not s.sideTurn
      for _, fromLeft in ipairs({ s.sideTurn, not s.sideTurn }) do
        local open = true
        for _, b in ipairs(s.buildings) do
          local top = screenY(s, b.y0 + b.h)
          if b.side == (fromLeft and "left" or "right") and y >= top - 8 and y <= top + b.h + 8 then open = false end
        end
        if open then
          local f = newBandit(s, fromLeft and -8 or W + 8, y, fromLeft and 44 or -44)
          f.stopAt = y + s.rng(10, 40)
          f.alley, f.look = true, "brute"
          s.foes[#s.foes + 1] = f
          return true
        end
      end
    end
  end
end
G.SpawnFromAlley = spawnFromAlley

local function spawnGoblin(s, x)
  s.foes[#s.foes + 1] = { kind = "goblin", x = x or s.rng(ROAD_L + 16, ROAD_R - 16), y = -12, hp = 1,
                          stopAt = s.rng(36, 90), wait = 0, thrown = false, t = 0 }
end

local function spawnBarrel(s, side, item)
  local x = side == "left" and ROAD_L + 12 or ROAD_R - 12
  s.foes[#s.foes + 1] = { kind = "barrel", x = x, y = -10, hp = 3, flash = 0, item = item }
end

-- a rifleman leans out of a window that is on screen
local function spawnSniper(s, pick)
  local choices = {}
  for _, b in ipairs(s.buildings) do
    for _, wy in ipairs(b.windows) do
      local y = screenY(s, b.y0 + b.h) + wy
      if y > TOP + 24 and y < H - 90 then choices[#choices + 1] = { b = b, wy = wy } end
    end
  end
  if #choices == 0 then return end
  local c = choices[((pick or 1) - 1) % #choices + 1]
  for _, sn in ipairs(s.snipers) do
    if sn.b == c.b and sn.wy == c.wy then return end
  end
  local lean = ns.BUILDINGS[c.b.kind].lean or SNIPER_X
  local sn = { b = c.b, wy = c.wy, t = 0, shot = false, x = c.b.side == "left" and lean or W - 1 - lean }
  sn.y = screenY(s, c.b.y0 + c.b.h) + c.wy
  s.snipers[#s.snipers + 1] = sn
  return sn
end
G.SpawnSniper = spawnSniper

local function spawnChief(s)
  local hp = 40 + (s.stage - 1) * 12
  local b = G.Level(s).boss
  s.chief = { x = W / 2, y = -24, hp = hp, max = hp, dir = 1, fire = 2, summon = 5, flash = 0,
              attack = b.attack, sprite = b.sprite, t = 0, sweep = 0 }
  s.banner = 2
  s.bannerText = "THE CHIEF"
end

local ITEMS = { { "out_boots", 0.30 }, { "out_rifle", 0.58 }, { "out_bullets", 0.84 }, { "out_horse", 0.90 }, { "out_mug", 1.0 } }
local function dropItem(s, x, y, item)
  if item then
    -- a map barrel holds what the map says ("empty" holds nothing)
    if ITEM_SPRITE[item] then s.items[#s.items + 1] = { kind = ITEM_SPRITE[item], x = x, y = y, life = 9 } end
    return
  end
  local r = s.rng()
  for _, it in ipairs(ITEMS) do
    if r <= it[2] then
      s.items[#s.items + 1] = { kind = it[1], x = x, y = y, life = 9 }
      return
    end
  end
end

---------------------------------------------------------------- the rifleman

-- one volley: both guns fire together, twin shots side by side
local function fireVolley(s, p, d)
  local speed = SHOT_SPEED + s.bullets * 30
  local range = SHOT_RANGE + s.rifles * 30
  for _, off in ipairs({ -TWIN, TWIN }) do
    -- off: sideways from the line of fire
    s.shots[#s.shots + 1] = { x = p.x + (-d[2]) * off, y = p.y - 12 + d[1] * off,
                              vx = d[1] * speed, vy = d[2] * speed, left = range }
  end
end

---------------------------------------------------------------- solid ground

-- The rectangles that block walking, on screen: buildings and rocks at the
-- sides, things standing in the street, and water except where bridged.
function G.Solids(s)
  local out = {}
  for _, b in ipairs(s.buildings) do
    local y = screenY(s, b.y0 + b.h)
    local deep = ns.ATLAS["out_bld_" .. b.kind][3] - 10   -- up to the porch's edge
    if b.side == "left" then out[#out + 1] = { 0, y, deep, y + b.h }
    else out[#out + 1] = { W - deep, y, W, y + b.h } end
  end
  for _, k in ipairs(s.blocks) do
    local y = screenY(s, k.y)
    out[#out + 1] = { k.x - k.w / 2 + 2, y - k.h / 2 + 2, k.x + k.w / 2 - 2, y + k.h / 2 - 1 }
  end
  for _, wt in ipairs(s.water) do
    local y0 = screenY(s, wt.y + wt.h)
    local x = 0
    local spans = {}
    for _, bx in ipairs(wt.bridges or {}) do spans[#spans + 1] = bx end
    table.sort(spans)
    for _, bx in ipairs(spans) do
      if bx - 20 > x then out[#out + 1] = { x, y0, bx - 20, y0 + wt.h } end
      x = bx + 20
    end
    if x < W then out[#out + 1] = { x, y0, W, y0 + wt.h } end
  end
  return out
end

-- the rifleman's feet, which is what bumps into things
local function feet(x, y) return x - 5, y + 4, x + 5, y + 11 end
local function blocked(solids, x, y)
  local x0, y0, x1, y1 = feet(x, y)
  for _, r in ipairs(solids) do
    if x1 > r[1] and x0 < r[3] and y1 > r[2] and y0 < r[4] then return true end
  end
  return false
end
G.Blocked = blocked

-- the street scrolled into him: push him down, and if the bottom edge
-- stops that, shove him sideways to the nearest open ground
local function shove(s)
  local p = s.player
  if not p.alive then return end
  local solids = G.Solids(s)
  if not blocked(solids, p.x, p.y) then return end
  for _ = 1, 4 do
    if p.y + 1 > H - 18 then break end
    p.y = p.y + 1
    if not blocked(solids, p.x, p.y) then return end
  end
  for d = 4, W, 4 do
    for _, x in ipairs({ p.x - d, p.x + d }) do
      if x >= 10 and x <= W - 10 and not blocked(solids, x, p.y) then p.x = x return end
    end
  end
end
G.Shove = shove

local function updatePlayer(s, input, dt)
  local p = s.player
  if not p.alive then
    p.respawn = p.respawn - dt
    if p.respawn <= 0 and s.lives > 0 then s.player = newPlayer() end
    return
  end
  local dx = (input:Held("right") and 1 or 0) - (input:Held("left") and 1 or 0)
  local dy = (input:Held("down") and 1 or 0) - (input:Held("up") and 1 or 0)
  if dx ~= 0 and dy ~= 0 then dx, dy = dx * 0.7071, dy * 0.7071 end
  local speed = SPEED + s.speedUps * 22
  if p.horse then speed = math.max(speed, HORSE_SPEED) end
  -- across, then up or down, each only onto open ground
  local solids = G.Solids(s)
  local nx = ns.Clamp(p.x + dx * speed * dt, 10, W - 10)
  if not blocked(solids, nx, p.y) then p.x = nx end
  local ny = ns.Clamp(p.y + dy * speed * dt, TOP + 40, H - 18)
  if not blocked(solids, p.x, ny) then p.y = ny end
  if dx ~= 0 or dy ~= 0 then p.walk = p.walk + dt end
  if p.safe > 0 then p.safe = p.safe - dt end
  p.cool = p.cool - dt
  -- B (fireL) shoots up-left, A (fireR) up-right, both straight ahead; hold to
  -- keep firing. A key pressed alone waits a few steps for the other one, so
  -- pressing both together never lets a stray diagonal out first.
  local b, a = input:Held("fireL"), input:Held("fireR")
  -- the rifleman turns to face where he shoots, and holds the pose a moment
  if a or b then
    p.aim, p.aimT = (a and b) and "U" or (b and "L") or "R", 0.3
  elseif p.aimT then
    p.aimT = p.aimT - dt
    if p.aimT <= 0 then p.aim, p.aimT = "U", nil end
  end
  if not (a or b) then
    p.held = 0
    return
  end
  p.held = (p.held or 0) + 1
  if not (a and b) and p.held <= GRACE then return end
  if p.cool > 0 or #s.shots >= MAX_SHOTS then return end
  fireVolley(s, p, (a and b) and DIRS.straight or (b and DIRS.left) or DIRS.right)
  p.cool = COOLDOWN
  ns.Sound("out_shoot")
end

---------------------------------------------------------------- the outlaws


-- An outlaw walking up or down the screen: he goes on over dry ground; where
-- water lies ahead he heads for its nearest bridge, crosses there, and waits
-- at the bank meanwhile. Returns false while he is held up.
local function walk(s, f, dy, dt)
  local feet = dy > 0 and 10 or -2
  local wt = wetAt(s, f.x, f.y + dy + feet)
  if not wt then f.y = f.y + dy return true end
  local best
  for _, bx in ipairs(wt.bridges or {}) do
    if not best or math.abs(bx - f.x) < math.abs(best - f.x) then best = bx end
  end
  f.vx = 0
  if best then f.x = f.x + ns.Clamp(best - f.x, -40 * dt, 40 * dt) end
  return false
end
G.Walk = walk

local function updateFoes(s, dt, march)
  local p = s.player
  for i = #s.foes, 1, -1 do
    local f = s.foes[i]
    f.t = (f.t or 0) + dt
    if f.kind == "barrel" then
      if march then f.y = f.y + SCROLL * dt end
      if f.flash > 0 then f.flash = f.flash - dt end
    elseif f.kind == "bandit" then
      if f.alley and (f.x < ROAD_L + 14 or f.x > ROAD_R - 14) then
        f.x = f.x + f.vx * dt                 -- still running in from the side
      elseif f.y < f.stopAt or f.shot or wetAt(s, f.x, f.y + 10) then
        if f.alley then f.vx = 0; f.alley = nil end
        walk(s, f, (f.shot and 46 or 34) * dt, dt)
        f.x = ns.Clamp(f.x + f.vx * dt, ROAD_L + 10, ROAD_R - 10)
      else
        if march then f.y = f.y + SCROLL * dt end    -- standing still on the ground as it scrolls
        -- stop, draw, shoot, walk on
        f.wait = f.wait + dt
        f.aiming = f.wait > 0.35
        if f.wait > 0.7 and p.alive then
          aimedShot(s, f.x + 8, f.y + 2, 85 + s.stage * 8, (s.rng() - 0.5) * 0.2)
          f.shot = true
          f.aiming = false
        end
      end
    elseif f.kind == "goblin" then
      if f.y < f.stopAt or f.thrown or wetAt(s, f.x, f.y + 10) then
        walk(s, f, (f.thrown and -30 or 40) * dt, dt)
      else
        if march then f.y = f.y + SCROLL * dt end
        f.wait = f.wait + dt
        if f.wait > 0.6 then
          -- the bomb lands where the rifleman stood when it was thrown
          s.bombs[#s.bombs + 1] = { x0 = f.x + 8, y0 = f.y, x1 = p.x, y1 = p.y, t = 0, dur = 1.1 }
          f.thrown = true
        end
      end
    end
    if f.y > H + 20 or (f.kind == "goblin" and f.thrown and f.y < -20) then table.remove(s.foes, i) end
  end
end

local function updateSnipers(s, dt)
  for i = #s.snipers, 1, -1 do
    local sn = s.snipers[i]
    sn.t = sn.t + dt
    sn.y = screenY(s, sn.b.y0 + sn.b.h) + sn.wy
    if sn.t > 1.3 and not sn.shot and s.player.alive then
      aimedShot(s, sn.x, sn.y + 4, 95 + s.stage * 6, 0)
      sn.shot = true
    end
    if sn.t > 3.2 or sn.y > H + 10 then table.remove(s.snipers, i) end
  end
end

-- Each boss fights his own way.
function G.BossAttack(s, c)
  local speed = 95 + s.stage * 6
  local gun = c.y + 18
  if c.attack == "axes" then
    -- two axes thrown wide, which turn and come back
    c.fire = math.max(1.2, 2.0 - s.stage * 0.08)
    for _, k in ipairs({ -0.5, 0.5 }) do
      aimedShot(s, c.x, gun, speed * 0.9, k)
      local b = s.eshots[#s.eshots]
      b.turn, b.axe = 1.0, true
    end
  elseif c.attack == "cannon" then
    -- a slow cannonball that bursts
    c.fire = math.max(1.4, 2.4 - s.stage * 0.08)
    aimedShot(s, c.x, gun, speed * 0.55, 0)
    local b = s.eshots[#s.eshots]
    b.burst, b.big = 1.1, true
  elseif c.attack == "twin" then
    -- both pistols at once, quick
    c.fire = math.max(0.35, 0.6 - s.stage * 0.02)
    aimedShot(s, c.x - 8, gun, speed * 1.15, 0)
    aimedShot(s, c.x + 8, gun, speed * 1.15, 0)
  elseif c.attack == "gatling" then
    -- a stream of bullets sweeping back and forth across the street
    c.fire = 0.09
    c.sweep = c.sweep + 0.22 * (c.sweepDir or 1)
    if c.sweep > 1.1 then c.sweepDir = -1 elseif c.sweep < -1.1 then c.sweepDir = 1 end
    local a = math.pi / 2 + c.sweep
    s.eshots[#s.eshots + 1] = { x = c.x, y = gun, vx = cos(a) * speed, vy = sin(a) * speed }
    if c.t % 4 > 2.6 then c.fire = 0.6 end      -- it has to spin down now and then
  else
    -- the blunderbuss: a spread of three
    c.fire = math.max(0.7, 1.3 - s.stage * 0.08)
    for k = -1, 1 do aimedShot(s, c.x, gun, speed, k * 0.32) end
  end
end

local function updateChief(s, dt)
  local c = s.chief
  if not c then return end
  if c.flash > 0 then c.flash = c.flash - dt end
  if c.y < TOP + 34 then
    c.y = c.y + 24 * dt
    return
  end
  c.t = c.t + dt
  local pace = 34 + s.stage * 4
  if c.attack == "twin" then
    -- darts from side to side, stopping to fire both pistols
    pace = (c.t % 2.4 < 0.9) and pace * 2.6 or 0
  end
  c.x = c.x + c.dir * pace * dt
  if c.x < ROAD_L + 24 then c.dir = 1 elseif c.x > ROAD_R - 24 then c.dir = -1 end
  c.fire = c.fire - dt
  if c.fire <= 0 and s.player.alive then
    G.BossAttack(s, c)
  end
  c.summon = c.summon - dt
  if c.summon <= 0 then
    c.summon = 6
    spawnBandits(s)
  end
end

local function updateShots(s, dt)
  for _, list in ipairs({ s.shots, s.eshots }) do
    for i = #list, 1, -1 do
      local b = list[i]
      if b.turn then
        -- a thrown axe flies out, slows, and comes back the way it went
        b.t = (b.t or 0) + dt
        if b.t >= b.turn and not b.back then b.vx, b.vy, b.back = -b.vx, -b.vy, true end
      end
      if b.burst then
        -- a cannonball flies a moment, then bursts into shot all round
        b.t = (b.t or 0) + dt
        if b.t >= b.burst then
          table.remove(list, i)
          blast(s, b.x, b.y)
          ns.Sound("out_bomb")
          for k = 0, 7 do
            local a = k * math.pi / 4 + math.pi / 8
            list[#list + 1] = { x = b.x, y = b.y, vx = cos(a) * 70, vy = sin(a) * 70 }
          end
          b = nil
        end
      end
      if b then b.x, b.y = b.x + b.vx * dt, b.y + b.vy * dt end
      if b and b.left then b.left = b.left - math.sqrt(b.vx * b.vx + b.vy * b.vy) * dt end
      if b and ((b.left and b.left <= 0) or b.x < -4 or b.x > W + 4 or b.y < TOP - 4 or b.y > H + 4) then
        table.remove(list, i)
      end
    end
  end
  for i = #s.bombs, 1, -1 do
    local b = s.bombs[i]
    b.t = b.t + dt
    if b.t >= b.dur then
      table.remove(s.bombs, i)
      blast(s, b.x1, b.y1)
      ns.Sound("out_bomb")
      if s.player.alive and ns.Hit(s.player.x, s.player.y, s.player.horse and 9 or 6, b.x1, b.y1, 16) then hurtPlayer(s) end
    end
  end
end

local POINTS = { bandit = 100, goblin = 150, barrel = 50 }

local function collide(s)
  local p = s.player
  for si = #s.shots, 1, -1 do
    local b = s.shots[si]
    local hit = false
    for fi = #s.foes, 1, -1 do
      local f = s.foes[fi]
      if ns.Hit(b.x, b.y, 2, f.x, f.y, 7) then
        hit = true
        f.hp = f.hp - 1
        if f.kind == "barrel" then f.flash = 0.08 end
        if f.hp <= 0 then
          table.remove(s.foes, fi)
          addScore(s, POINTS[f.kind])
          blast(s, f.x, f.y)
          ns.Sound("out_hit")
          if f.kind == "barrel" then dropItem(s, f.x, f.y, f.item) end
        end
        break
      end
    end
    if not hit then
      for ni = #s.snipers, 1, -1 do
        local sn = s.snipers[ni]
        -- the whole open window is the target, not just his head
        if sn.t > 0.3 and math.abs(b.x - sn.x) <= 9 and math.abs(b.y - sn.y) <= 9 then
          hit = true
          table.remove(s.snipers, ni)
          addScore(s, 200)
          blast(s, sn.x, sn.y)
          ns.Sound("out_hit")
          break
        end
      end
    end
    local hd = s.hidden
    if not hit and hd then
      local hy = screenY(s, hd.y)
      if math.abs(b.x - hd.x) <= 8 and math.abs(b.y - hy) <= 8 then
        hit = true
        hd.hits = hd.hits + 1
        if hd.hits >= POSTER_HITS then
          s.items[#s.items + 1] = { kind = "out_wanted", x = hd.x, y = hy, life = math.huge }
          s.hidden = nil
          ns.Sound("extra")
        end
      end
    end
    if not hit and s.chief and s.chief.y >= TOP + 34 and ns.Hit(b.x, b.y, 2, s.chief.x, s.chief.y, 14) then
      hit = true
      local c = s.chief
      c.hp = c.hp - 1
      c.flash = 0.06
      if c.hp <= 0 then
        addScore(s, 5000 * s.stage)
        for k = 1, 5 do blast(s, c.x + (k - 3) * 8, c.y + (k % 2) * 10) end
        ns.Sound("drift_boomL")
        s.chief = nil
        s.cleared = 3
        s.banner = 3
        s.bannerText = "STAGE " .. s.stage .. " CLEAR"
        if s.stage % #LEVELS == 0 then
          -- all five places cleaned up: the victory screen, then round again
          s.cleared, s.banner, s.victory = 8, 0, 8
        end
      end
    end
    if hit then table.remove(s.shots, si) end
  end
  for i = #s.items, 1, -1 do
    local it = s.items[i]
    if p.alive and ns.Hit(p.x, p.y, 9, it.x, it.y, 7) then
      table.remove(s.items, i)
      if it.kind == "out_horse" then
        -- catching a horse sweeps every bullet off the street
        p.horse = HORSE_HITS
        s.eshots = {}
      elseif it.kind == "out_wanted" then
        s.hasPoster = true
        addScore(s, 1000)
      elseif it.kind == "out_boots" then s.speedUps = math.min(2, s.speedUps + 1)
      elseif it.kind == "out_rifle" then s.rifles = math.min(4, s.rifles + 1)
      elseif it.kind == "out_bullets" then s.bullets = math.min(4, s.bullets + 1)
      else s.lives = s.lives + 1 end
      addScore(s, 200)
      ns.Sound("powerup")
    end
  end
  if not p.alive or p.safe > 0 then return end
  local r = p.horse and 8 or 5          -- on horseback he is a bigger target
  for i = #s.eshots, 1, -1 do
    local b = s.eshots[i]
    if ns.Hit(p.x, p.y, r, b.x, b.y, 1.5) then
      table.remove(s.eshots, i)
      hurtPlayer(s)
      return
    end
  end
  for fi, f in ipairs(s.foes) do
    if ns.Hit(p.x, p.y, r, f.x, f.y, 6) then
      if f.kind ~= "barrel" then hurtPlayer(s) return end
      if p.horse then                   -- riding into a barrel smashes it, and hurts the horse
        table.remove(s.foes, fi)
        blast(s, f.x, f.y)
        dropItem(s, f.x, f.y, f.item)
        hurtPlayer(s)
        return
      end
    end
  end
  if s.chief and ns.Hit(p.x, p.y, r, s.chief.x, s.chief.y, 14) then hurtPlayer(s) end
end

-- Only the shooting part of a step, holding fire keys (for the tests).
function G.Fire(s, key, key2)
  updatePlayer(s, { Held = function(_, a) return a == key or a == key2 end }, ns.STEP)
  updateShots(s, ns.STEP)
  collide(s)
end

-- One step. Returns "over" when the last life is gone.
function G.Update(s, input, dt)
  s.t = s.t + dt
  -- the wanted poster holds the stage until it has been read (fire skips it)
  if s.wanted then
    s.wanted = s.wanted - dt
    local skip = WANTED_TIME - s.wanted > 0.6 and (input:Held("fireL") or input:Held("fireR"))
    if s.wanted <= 0 or skip then s.wanted = nil end
    return
  end
  if s.banner > 0 then s.banner = s.banner - dt end
  if s.cleared then
    s.cleared = s.cleared - dt
    if s.victory then s.victory = s.cleared end
    if s.cleared <= 0 then
      -- on to the next stage: a new town, tougher outlaws
      s.cleared = nil
      s.victory = nil
      s.stage = s.stage + 1
      s.dist = 0
      s.foes, s.eshots, s.bombs, s.snipers = {}, {}, {}, {}
      s.buildings, s.props, s.blocks, s.water, s.laps = {}, {}, {}, {}, nil
      buildAhead(s)
      s.banner = 2.5
      s.bannerText = nil
      startStage(s)
    end
  end
  -- the end of the street: the boss if he holds the poster, if not the town goes on
  if not s.chief and not s.cleared and s.dist >= s.lapEnd then
    if s.hasPoster then
      spawnChief(s)
    else
      local from = s.lapEnd
      s.lapEnd = s.lapEnd + mapLength(s)
      hidePoster(s, from)
      s.banner = 2.5
      s.bannerText = "NO WANTED POSTER"
    end
  end
  local march = not s.chief and not s.cleared and s.dist < s.lapEnd
  if march then
    s.dist = s.dist + SCROLL * dt
    buildAhead(s)
    -- the map's waves, by distance along this run of the street
    local waves = G.Map(s).waves
    while not s.quiet and s.wave <= #waves and waves[s.wave][1] <= s.dist - s.lapStart do
      local w = waves[s.wave]
      s.wave = s.wave + 1
      if w[2] == "bandits" then spawnBandits(s, w[3], w[4])
      elseif w[2] == "alley" then spawnFromAlley(s)
      elseif w[2] == "sniper" then spawnSniper(s, w[3])
      elseif w[2] == "goblin" then spawnGoblin(s, w[3])
      elseif w[2] == "barrel" then spawnBarrel(s, w[3], w[4]) end
    end
    -- a tumbleweed rolls across the street now and then (scenery)
    s.tumbleSpawn = s.tumbleSpawn - dt
    if s.tumbleSpawn <= 0 and not s.tumble then
      local fromLeft = s.rng() < 0.5
      s.tumble = { x = fromLeft and ROAD_L - 6 or ROAD_R + 6, y = s.rng(TOP + 30, H - 60),
                   vx = (fromLeft and 1 or -1) * (40 + s.rng() * 20), t = 0 }
      s.tumbleSpawn = 10 + s.rng() * 8
    end
  end
  for i = #s.items, 1, -1 do
    local it = s.items[i]
    if march then it.y = it.y + SCROLL * dt end
    it.life = it.life - dt
    if it.life <= 0 or it.y > H + 8 then table.remove(s.items, i) end
  end
  if s.tumble then
    local tw = s.tumble
    tw.t = tw.t + dt
    tw.x = tw.x + tw.vx * dt
    if march then tw.y = tw.y + SCROLL * dt end
    tw.hop = math.abs(sin(tw.t * 6)) * 3
    if tw.x < ROAD_L - 12 or tw.x > ROAD_R + 12 then s.tumble = nil end
  end
  if march then shove(s) end
  updatePlayer(s, input, dt)
  updateFoes(s, dt, march)
  updateSnipers(s, dt)
  updateChief(s, dt)
  updateShots(s, dt)
  collide(s)
  for i = #s.booms, 1, -1 do
    local b = s.booms[i]
    b.t = b.t + dt
    if b.t >= 0.4 then table.remove(s.booms, i) end
  end
  if s.lives <= 0 and not s.player.alive and s.player.respawn <= 0 then return "over" end
end

---------------------------------------------------------------- drawing

function G.Draw(s, screen)
  if s.wanted then G.DrawPoster(s, screen) return end
  -- the dirt street, in 16 px patches from the distance marched
  local first = floor(s.dist / 16)
  for row = first, first + floor(H / 16) + 1 do
    local y = H - (row * 16 - s.dist) - 16
    for col = 0, 15 do screen:Sprite(G.Ground(s, col, row), col * 16, y, "BACKGROUND") end
  end
  -- the buildings on both sides (the far side's are mirrored), seen at an
  -- angle: each roof rises above its footprint, so the ones further up the
  -- street are drawn first and the nearer ones over them
  table.sort(s.buildings, function(a, b) return a.y0 > b.y0 end)
  for _, b in ipairs(s.buildings) do
    local top = ns.BUILDINGS[b.kind].top or 0
    local y = screenY(s, b.y0 + b.h) - top
    if y < H and y + b.h + top > 0 then
      if b.side == "left" then screen:Sprite("out_bld_" .. b.kind, 0, y, "BORDER")
      else screen:SpriteFlip("out_bld_" .. b.kind, W - ns.ATLAS["out_bld_" .. b.kind][3], y, "BORDER") end
    end
  end
  -- water channels across the street, with their pier edges and bridges
  local wf = floor(s.t * 2) % 2
  for _, wt in ipairs(s.water) do
    local y0 = screenY(s, wt.y + wt.h)
    for yy = y0, y0 + wt.h - 16, 16 do
      for col = 0, 15 do screen:Sprite("out_water" .. wf, col * 16, yy, "BACKGROUND") end
    end
    for col = 0, 15 do
      screen:Sprite("out_pierface", col * 16, y0, "BORDER")        -- the far side's face
      screen:Sprite("out_pieredge", col * 16, y0 + wt.h - 2, "BORDER")
    end
    for _, bx in ipairs(wt.bridges or {}) do
      for yy = y0, y0 + wt.h, 4 do
        screen:Sprite("out_bridge", bx - 20, yy, "BORDER")
        screen:Sprite("out_bridgerail", bx - 22, yy, "BORDER")       -- its rails
        screen:Sprite("out_bridgerail", bx + 19, yy, "BORDER")
      end
      screen:Rect(bx + 22, y0 + 10, 3, wt.h - 10, 0, 0, 0, 0.6, "BORDER")   -- its shadow on the water
    end
  end
  -- things standing in the street: decoration, then what blocks the way
  for _, list in ipairs({ s.props, s.blocks }) do
    for _, pr in ipairs(list) do
      local y = screenY(s, pr.y)
      if y > -70 and y < H + 70 then
        if pr.flip then
          local size = ns.ATLAS[pr.kind]
          screen:SpriteFlip(pr.kind, pr.x - size[3] / 2, y - size[4] / 2, "BORDER")
        else
          screen:SpriteC(pr.kind, pr.x, y, "BORDER")
        end
      end
    end
  end
  if s.tumble then
    local tw = s.tumble
    screen:SpriteC(floor(tw.t * 8) % 2 == 0 and "out_tumble0" or "out_tumble1", tw.x, tw.y - tw.hop, "BORDER")
  end
  for _, sn in ipairs(s.snipers) do screen:SpriteC("out_sniper" .. G.Colors(s), sn.x, sn.y, "BORDER") end
  for _, it in ipairs(s.items) do
    if it.life > 2 or floor(s.t * 8) % 2 == 0 then screen:SpriteC(it.kind, it.x, it.y) end
  end
  for _, f in ipairs(s.foes) do
    if f.kind == "barrel" then
      screen:SpriteC("out_barrel", f.x, f.y, nil, 1, f.flash > 0 and 0.4 or 1, f.flash > 0 and 0.4 or 1)
    elseif f.kind == "bandit" and f.aiming then
      screen:SpriteC("out_" .. (f.look or "bandit") .. "aim" .. G.Colors(s), f.x, f.y)
    elseif f.kind == "bandit" then
      screen:SpriteC("out_" .. (f.look or "bandit") .. floor(f.t * 6) % 2 .. G.Colors(s), f.x, f.y)
    else
      screen:SpriteC("out_goblin" .. floor(f.t * 6) % 2, f.x, f.y)
    end
  end
  for _, b in ipairs(s.bombs) do
    -- an arc: up, over and down onto the spot
    local k = b.t / b.dur
    local x = b.x0 + (b.x1 - b.x0) * k
    local y = b.y0 + (b.y1 - b.y0) * k - sin(k * math.pi) * 40
    screen:SpriteC("pixel", b.x1, b.y1, nil, 0.3, 0.1, 0.05, 0.5)
    screen:SpriteC("out_bomb", x, y)
  end
  if s.chief then
    local c = s.chief
    screen:SpriteC(c.sprite .. (c.flash > 0 and "hit" or ""), c.x, c.y)
  end
  local p = s.player
  if p.alive and not (p.safe > 0 and floor(s.t * 10) % 2 == 0) then
    if p.horse then
      screen:SpriteC("out_ride" .. (p.aim or "U") .. floor(s.t * 8) % 2, p.x, p.y + 3)
    else
      screen:SpriteC("out_hero" .. (p.aim or "U") .. floor(p.walk * 6) % 2, p.x, p.y)
    end
  end
  -- the hidden poster's patch of ground gives a faint glint now and then
  if s.hidden and s.t % 2 < 0.12 then
    screen:SpriteC("pixel", s.hidden.x, screenY(s, s.hidden.y), nil, 1, 0.95, 0.75, 0.9)
  end
  for _, b in ipairs(s.shots) do screen:SpriteC("out_shot", b.x, b.y) end
  for _, b in ipairs(s.eshots) do
    screen:SpriteC(b.axe and ("out_axe" .. floor(s.t * 12) % 2) or b.big and "out_cannonball" or "out_eshot", b.x, b.y)
  end
  for _, b in ipairs(s.booms) do screen:SpriteC("blast" .. math.min(3, floor(b.t / 0.1)), b.x, b.y) end
  -- the score bar
  screen:Rect(0, 0, W, TOP - 4, 0, 0, 0, 0.75)
  screen:Text(ns.Pad(s.score), 6, 4, 1, 1, 1)
  screen:Text("HI " .. ns.Pad(math.max(s.score, ns.Best("outlaws"))), W / 2, 4, 0.99, 0.63, 0.27, "center")
  for i = 1, math.min(s.lives, 6) do screen:Sprite("life_out", W - 8 - i * 11, 3, "OVERLAY") end
  -- pick-ups held, along the bottom: boots, rifles, bullets
  local x = 6
  for _, held in ipairs({ { "out_boots", s.speedUps }, { "out_rifle", s.rifles }, { "out_bullets", s.bullets } }) do
    if held[2] > 0 then
      screen:Sprite(held[1], x, H - 14, "OVERLAY")
      screen:Text(held[2], x + ns.ATLAS[held[1]][3] + 2, H - 11, 1, 1, 1)
      x = x + ns.ATLAS[held[1]][3] + 14
    end
  end
  if p.horse then
    screen:Sprite("out_horse", x, H - 16, "OVERLAY")
    screen:Text(p.horse, x + ns.ATLAS.out_horse[3] + 2, H - 11, 1, 1, 1)
    x = x + ns.ATLAS.out_horse[3] + 14
  end
  if s.hasPoster then screen:Sprite("out_wanted", x, H - 17, "OVERLAY") end
  if s.chief and s.chief.y >= TOP + 34 then
    local c = s.chief
    screen:Rect(W / 2 - 50, H - 8, 100, 4, 0.2, 0.05, 0.05, 1)
    screen:Rect(W / 2 - 50, H - 8, 100 * c.hp / c.max, 4, 0.85, 0.16, 0, 1)
  end
  if s.victory then G.DrawVictory(s, screen) return end
  if s.banner > 0 then
    screen:Text(s.bannerText or ("STAGE " .. s.stage), W / 2, H / 2 - 20, 0.99, 0.85, 0.47, "center")
    if s.stage == 1 and not s.bannerText then
      -- a reminder of the diagonal fire keys, for the window riflemen
      screen:Text("Z LEFT  X RIGHT", W / 2, H / 2 - 4, 1, 1, 1, "center")
      screen:Text("Z+X STRAIGHT", W / 2, H / 2 + 6, 1, 1, 1, "center")
    end
  end
end

-- the wanted poster at the start of a stage: the boss, his weapon, his price
function G.DrawPoster(s, screen)
  local name, reward, weapon, sprite = G.Boss(s)
  -- one layer per sheet stacked on the last, so the client draws them in order
  local px, py, pw, ph = W / 2 - 62, 32, 124, 170
  screen:Rect(px - 2, py - 2, pw + 4, ph + 4, 0.35, 0.16, 0, 1, "BORDER")    -- worn edge
  screen:Rect(px, py, pw, ph, 0.97, 0.85, 0.47, 1, "ARTWORK")                 -- the paper
  screen:Text("WANTED", W / 2, py + 8, 0.46, 0.06, 0, "center", 2)
  screen:Text("DEAD OR ALIVE", W / 2, py + 28, 0.35, 0.16, 0, "center")
  screen:Rect(W / 2 - 26, py + 40, 52, 52, 0.35, 0.16, 0, 1, "OVERLAY")
  screen:Rect(W / 2 - 25, py + 41, 50, 50, 0.99, 0.6, 0.2, 1, "OVERLAY2")
  screen:SpriteC(sprite, W / 2, py + 66, "OVERLAY4")
  screen:Text(name, W / 2, py + 102, 0.1, 0.05, 0, "center")
  screen:Text("WEAPON  " .. weapon, W / 2, py + 116, 0.35, 0.16, 0, "center")
  screen:Text("REWARD", W / 2, py + 130, 0.46, 0.06, 0, "center")
  screen:Text("$" .. reward, W / 2, py + 142, 0.1, 0.05, 0, "center", 2)
  screen:Text("STAGE " .. s.stage .. "  " .. G.Level(s).name, W / 2, py + ph + 6, 1, 1, 1, "center")
  if s.stage == 1 then
    screen:Text("FIND HIS POSTER ON THE STREET", W / 2, py - 11, 1, 1, 1, "center")
  end
end

-- after the fifth boss
function G.DrawVictory(s, screen)
  screen:Rect(0, 0, W, H, 0, 0, 0, 0.85)
  screen:Text("TANARIS IS SAFE", W / 2, 46, 0.99, 0.85, 0.47, "center", 2)
  screen:Text("ALL FIVE OUTLAWS BROUGHT IN", W / 2, 76, 1, 1, 1, "center")
  screen:SpriteC("out_heroU" .. floor(s.t * 3) % 2, W / 2, 112, "OVERLAY2")
  screen:Text("SCORE " .. ns.Pad(s.score), W / 2, 140, 1, 1, 1, "center")
  if s.victory < 4 then
    screen:Text("BUT THE OUTLAWS ARE BACK...", W / 2, 166, 1, 0.3, 0.2, "center")
    screen:Text("ROUND " .. (G.Round(s) + 1) .. "  TOUGHER", W / 2, 178, 1, 0.3, 0.2, "center")
  end
end

ns.RegisterGame({
  id = "outlaws",
  name = "TANARIS OUTLAWS",
  icon = "out_heroU0",
  New = G.New, Update = G.Update, Draw = G.Draw,
  about = { "BRING IN FIVE OUTLAWS", "ACROSS TANARIS" },
  controls = { "ARROWS  WALK", "Z  FIRE LEFT    X  FIRE RIGHT", "Z+X  FIRE STRAIGHT", "FIND THE POSTER TO MEET THE BOSS" },
  logic = G,
})
