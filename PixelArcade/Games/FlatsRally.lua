--[[
Pixel Arcade: Flats Rally.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

Goblin motocross at the Shimmering Flats, raced the way the old side-view
motocross games were. X is the gas (let go and you brake), Z the turbo: it
is faster, but it heats the engine, and an engine that overheats stalls at
the side of the track until it cools. The cyan chevrons on the track cool it
at once. Up and down change lanes; in the air, left lifts the front and right
drops it, and a landing that matches the slope keeps your speed while a bad
one throws you. Thrown, you roll; mash X to run back to the bike.

Gnome riders share the track. Run into one from behind and you go down;
one that runs into you from behind goes down himself (the purple ones chase
you to try it).

Every track is raced twice: a qualifier, then the main race, each two laps.
Finish third or better against the clock to go on; fourth ends the game.
After the fifth track's main race the tracks come round again, faster.
]]

local _, ns = ...
local W, H = ns.W, ns.H
local floor, abs, atan = math.floor, math.abs, math.atan

local R = ns.RALLY
local TOP, BOT, LANE, SLANT = R.top, R.bottom, R.lane, R.slant
local SCREEN_X = 72        -- where the player's bike sits on screen
local GAS_MAX, TURBO_MAX = 100, 134
local ACCEL, TURBO_ACCEL, BRAKE = 70, 100, 120
local MUD_MAX = 40         -- top speed in mud
local GRAVITY = 300
local LANE_SPEED = 3.2     -- lanes a second
local TILT_RATE = 2.6      -- radians a second, in the air
local TILT_MIN, TILT_MAX = -0.6, 0.9
local CLEAN, ROUGH = 0.36, 0.72   -- landing: how far off the slope still lands well, or at all
local HOT_TIME = 3.0       -- seconds stalled after overheating
local TILTS = { -0.6, -0.3, 0, 0.3, 0.6, 0.9 }

local G = {}

---------------------------------------------------------------- the track

-- the top row of a lane (1 back .. 4 front); a lane number may be between two
local function laneTop(l) return TOP + 4 + (l - 1) * LANE end
G.LaneTop = laneTop
-- each lane further back is drawn further right: how far, for a lane's slice
local function laneBase(l) return (BOT - laneTop(l) - (LANE - 1)) * SLANT end
-- where a bike's wheels touch the ground in a lane, and how far right it sits
local function groundRow(l) return laneTop(l) + 21 end
local function riderShift(l) return laneBase(l) + (LANE - 1 - 21) * SLANT end

function G.Track(s) return ns.RALLY_TRACKS[(s.track - 1) % #ns.RALLY_TRACKS + 1] end

local function rampHeight(kind, u)
  local p = R.ramps[kind]
  local up, flat, down, h = p[1], p[2], p[3], p[4]
  if u < 0 then return 0 end
  if u < up then return h * u / up end
  if u < up + flat then return h end
  if u < up + flat + down then return h * (1 - (u - up - flat) / down) end
  return 0
end

-- the ground's height at a distance along the race (the lap repeats)
function G.Height(s, x)
  local tr = G.Track(s)
  local u = x % tr.lap
  local best = 0
  for _, p in ipairs(tr.pieces) do
    if p[2] == "ramp" then
      local d = u - p[1]
      if d >= 0 and d < 120 then
        local hh = rampHeight(p[3], d)
        if hh > best then best = hh end
      end
    end
  end
  return best
end

local function slope(s, x) return (G.Height(s, x + 1) - G.Height(s, x - 1)) / 2 end
G.Slope = slope

-- what lies under a bike: "mud", "cool" or nil
local function surface(s, x, lane)
  local tr = G.Track(s)
  local u = x % tr.lap
  local ln = floor(lane + 0.5)
  for _, p in ipairs(tr.pieces) do
    if p[2] == "mud" and u >= p[1] and u < p[1] + p[3] then
      for _, l in ipairs(p[4]) do if l == ln then return "mud" end end
    elseif p[2] == "cool" and p[3] == ln and u >= p[1] and u < p[1] + 14 then
      return "cool"
    end
  end
end
G.Surface = surface

---------------------------------------------------------------- the riders

local function newRider(kind, x, lane, speed)
  return { kind = kind, x = x, lane = lane, target = lane, z = 0, vz = 0, air = false, tilt = 0,
           v = 0, cruise = speed or 0, temp = 0, wheel = 0 }
end

local function crash(s, r)
  if r.crash then return end
  r.crash = { t = 0, bike = r.x, from = r.x, dist = ns.Clamp(r.v * 0.5, 20, 90) }
  r.v, r.air, r.vz, r.z = 0, false, 0, G.Height(s, r.x)
  if r == s.player then ns.Sound("die") end
end
G.Crash = crash

-- One step of a bike's movement: gas, turbo, steer (-1 nose down .. 1 nose up).
local function ride(s, r, gas, turbo, steer, dt)
  -- speed
  local top = turbo and TURBO_MAX or GAS_MAX
  if r.hot then gas, turbo = false, false end
  if turbo then
    if r.v < top then r.v = math.min(top, r.v + TURBO_ACCEL * dt) end
  elseif gas then
    if r.v < top then r.v = math.min(top, r.v + ACCEL * dt) else r.v = math.max(top, r.v - BRAKE * 0.3 * dt) end
  elseif not r.air then
    r.v = math.max(0, r.v - BRAKE * dt)
  end
  local under = not r.air and surface(s, r.x, r.lane)
  if under == "mud" then r.v = math.min(r.v, MUD_MAX) end
  -- lanes
  if r.lane ~= r.target then
    local d = r.target - r.lane
    local step = LANE_SPEED * dt
    r.lane = abs(d) <= step and r.target or r.lane + (d > 0 and step or -step)
  end
  -- along the ground, or through the air
  r.x = r.x + r.v * dt
  r.wheel = r.wheel + r.v * dt
  local g = G.Height(s, r.x)
  if r.air then
    r.vz = r.vz - GRAVITY * dt
    r.z = r.z + r.vz * dt
    r.tilt = ns.Clamp(r.tilt + steer * TILT_RATE * dt, TILT_MIN, TILT_MAX)
    if r.z <= g then
      -- landing: the bike's angle against the ground's
      local ground = atan(slope(s, r.x))
      local off = abs(r.tilt - ground)
      r.air, r.z, r.vz = false, g, 0
      local onBump = g > 0 and g <= 6
      if off > ROUGH and not onBump then
        crash(s, r)
        return
      elseif off > CLEAN then                -- (a low bump only rattles you)
        r.v = r.v * 0.5
        r.wobble = 0.4
      end
      r.tilt = ground
    end
  else
    local fall = r.z + r.vz * dt - 0.5 * GRAVITY * dt * dt
    if g < fall - 0.5 and r.v > 30 then
      r.air, r.z = true, fall          -- off the lip: airborne, carrying its climb
      r.vz = r.vz - GRAVITY * dt
    else
      r.z = g
      local sl = slope(s, r.x)
      r.vz = r.v * sl
      r.tilt = atan(sl) + (steer > 0 and 0.35 or 0)      -- left on the ground: a wheelie
      r.v = math.max(0, r.v - sl * 25 * dt)               -- a little slower uphill
    end
  end
  if r.wobble then r.wobble = r.wobble - dt; if r.wobble <= 0 then r.wobble = nil end end
end
G.Ride = ride

-- the engine: turbo heats it, gas holds it warm, letting go cools it
local function engine(s, r, gas, turbo, dt)
  if r.hot then
    r.hot = r.hot - dt
    r.target = 4                                         -- pulled over to the side
    if r.hot <= 0 then r.hot, r.temp = nil, 40 end
    return
  end
  if turbo then r.temp = r.temp + 22 * dt
  elseif gas then
    if r.temp < 45 then r.temp = math.min(45, r.temp + 8 * dt) else r.temp = math.max(45, r.temp - 8 * dt) end
  else r.temp = math.max(0, r.temp - 12 * dt) end
  if not r.air and surface(s, r.x, r.lane) == "cool" and r.temp > 0 then
    r.temp = 0
    if r == s.player then ns.Sound("select") end
  end
  if r.temp >= 100 then
    r.temp, r.hot, r.v = 100, HOT_TIME, 0
    if r == s.player then ns.Sound("over") end
  end
end
G.Engine = engine

-- thrown: roll along, then (the player) mash the gas to run back to the bike
local function thrown(s, r, mash, dt)
  local c = r.crash
  c.t = c.t + dt
  if c.t < 0.8 then
    c.rider = c.from + c.dist * (c.t / 0.8)
    return
  end
  c.rider = c.rider or c.from + c.dist
  if r == s.player then
    if mash then c.rider = c.rider - 7 end
  else
    c.rider = c.rider - 40 * dt                          -- a gnome jogs back by himself
  end
  if c.rider <= c.bike then
    r.crash = nil
    r.x, r.v, r.tilt = c.bike, 0, 0
    r.temp = math.max(0, r.temp - 20)
  end
end

---------------------------------------------------------------- a race

local function raceName(s) return s.race == "qualify" and "QUALIFIER" or "MAIN RACE" end

-- the times to beat for 1st, 2nd and 3rd, quicker each time round
function G.Times(s)
  local tr = G.Track(s)
  local t = tr[s.race].times or { tr.lap * tr.laps / 80, tr.lap * tr.laps / 76, tr.lap * tr.laps / 72 }
  local k = 0.96 ^ (s.round - 1)
  return { t[1] * k, t[2] * k, t[3] * k }
end

local function startRace(s)
  local tr = G.Track(s)
  s.player = newRider("you", 0, 2)
  s.rivals, s.chasing = {}, {}
  for _, e in ipairs(tr[s.race]) do
    if e[3] == "gnome" then
      local g = newRider("gnome", e[1], e[2], e[4] + (s.round - 1) * 6)
      s.rivals[#s.rivals + 1] = g
    else
      s.chasing[#s.chasing + 1] = { at = e[1], lane = e[2] }
    end
  end
  s.clock, s.phase, s.wait, s.result = 0, "ready", 2.4, nil
  s.lapShown = 1
end

function G.New(seed)
  local s = { rng = ns.Random(seed or 1), score = 0, track = 1, race = "qualify", round = 1, t = 0 }
  startRace(s)
  return s
end

local function place(s, time)
  local t = G.Times(s)
  for i = 1, 3 do if time <= t[i] then return i end end
  return 4
end
G.Place = place

local function finish(s)
  local p = place(s, s.clock)
  local t3 = G.Times(s)[3]
  s.result = { place = p, time = s.clock }
  if p <= 3 then
    local gain = (4 - p) * 1000 + floor(math.max(0, t3 - s.clock) * 100)
    s.score = s.score + gain
    s.result.gain = gain
    ns.Sound("extra")
  else
    ns.Sound("over")
  end
  s.phase, s.wait = "result", 4
end

local function nextRace(s)
  if s.race == "qualify" then
    s.race = "main"
  else
    s.race = "qualify"
    s.track = s.track + 1
    if s.track > #ns.RALLY_TRACKS then s.track, s.round = 1, s.round + 1 end
  end
  startRace(s)
end

-- rivals: gnomes hold their line at their own pace; a chaser rides you down
local function updateRivals(s, dt)
  local p = s.player
  for _, ch in ipairs(s.chasing) do
    if not ch.done and p.x >= ch.at then
      ch.done = true
      local c = newRider("chaser", p.x - 150, p.lane, 0)
      c.target = floor(p.lane + 0.5)
      c.v = math.max(60, p.v)
      s.rivals[#s.rivals + 1] = c
    end
  end
  for i = #s.rivals, 1, -1 do
    local r = s.rivals[i]
    if r.crash then
      thrown(s, r, false, dt)
    else
      local gas, turbo = true, false
      if r.kind == "chaser" then
        r.target = floor(p.lane + 0.5)
        turbo = r.x < p.x + 10                 -- catches up behind you, then rams
        r.temp = 0                             -- (a chaser's engine never tires)
      else
        gas = r.v < r.cruise
      end
      ride(s, r, gas, turbo, 0, dt)
      if r.air then r.tilt = atan(slope(s, r.x + r.v * 0.15)) end   -- gnomes land well
    end
    if r.x < p.x - 320 or r.x > p.x + 900 then table.remove(s.rivals, i) end
  end
end

-- bike against bike in the same lane: whoever runs into the other's back goes down
local function collide(s)
  local p = s.player
  if p.crash then return end
  for _, r in ipairs(s.rivals) do
    if not r.crash and abs(r.lane - p.lane) < 0.6 and abs(r.z - p.z) < 10 and abs(r.x - p.x) < 20 then
      if r.x > p.x then crash(s, p) return
      else crash(s, r) ns.Sound("out_hit") end
    end
  end
end

function G.Update(s, input, dt)
  s.t = s.t + dt
  local p = s.player
  if s.phase == "ready" then
    s.wait = s.wait - dt
    if s.wait <= 0 then s.phase = "race"; ns.Sound("start") end
    return
  end
  if s.phase == "result" then
    s.wait = s.wait - dt
    if s.wait <= 0 then
      if s.result.place > 3 then return "over" end
      nextRace(s)
    end
    return
  end
  s.clock = s.clock + dt
  local gas, turbo = input:Held("gas"), input:Held("turbo")
  local steer = (input:Held("left") and 1 or 0) - (input:Held("right") and 1 or 0)
  if p.crash then
    thrown(s, p, input:Pressed("gas"), dt)
  else
    if not p.air and not p.hot then
      if input:Pressed("up") then p.target = math.max(1, p.target - 1) end
      if input:Pressed("down") then p.target = math.min(4, p.target + 1) end
    end
    engine(s, p, gas, turbo, dt)
    ride(s, p, gas or turbo, turbo, steer, dt)
  end
  updateRivals(s, dt)
  collide(s)
  local tr = G.Track(s)
  local lap = floor(p.x / tr.lap) + 1
  if lap > s.lapShown and lap <= tr.laps then s.lapShown = lap; ns.Sound("select") end
  if p.x >= tr.lap * tr.laps then finish(s) end
end

---------------------------------------------------------------- drawing

local function clock(t)
  local m = floor(t / 60)
  local sec = t - m * 60
  return ("%d:%05.2f"):format(m, sec)
end
G.Clock = clock

local function tiltIndex(t)
  local best, bi = 99, 3
  for i, v in ipairs(TILTS) do if abs(v - t) < best then best, bi = abs(v - t), i end end
  return bi - 1
end

-- a rider at its place on screen, in its lane's layer
local function drawRider(s, screen, r, camX)
  local ln = r.lane
  local layer = "RIDER" .. ns.Clamp(floor(ln + 0.5), 1, 4)
  local gy = groundRow(ln)
  local function sx(x) return x - camX + riderShift(ln) end
  if r.crash then
    local c = r.crash
    screen:Sprite("rally_" .. r.kind .. "bike", sx(c.bike) - 18, gy - 26, layer)
    local roll = c.t < 0.8 and floor(c.t * 10) % 4 or 0
    local rx = c.rider or c.from
    screen:Sprite("rally_" .. r.kind .. "roll" .. roll, sx(rx) - 11, gy - 20, layer)
    return
  end
  if r.air then                                          -- its shadow on the ground
    local g = G.Height(s, r.x)
    screen:Rect(sx(r.x) - 10, gy - g - 1, 20, 2, 0, 0, 0, 0.5, layer)
  end
  local frame = floor(r.wheel / 10) % 2
  local wob = r.wobble and (floor(s.t * 20) % 2 == 0 and 1 or -1) or 0
  screen:Sprite(("rally_%s%d%d"):format(r.kind, tiltIndex(r.tilt), frame), sx(r.x) - 18 + wob, gy - r.z - 29, layer)
end

function G.Draw(s, screen)
  local p = s.player
  local camX = (p.crash and p.crash.rider or p.x) - SCREEN_X
  local tr = G.Track(s)
  -- the far cliffs, slow; the grandstand and the barrier, at track speed
  local o = floor(camX * 0.25) % 64
  for x = -o, W, 64 do screen:Sprite("rally_sky", x, 0, "BACKGROUND") end
  o = floor(camX) % 64
  for x = -o, W, 64 do screen:Sprite("rally_stands", x, 24, "BACKGROUND") end
  -- the clay, the lane lines, the bales along the near side
  o = floor(camX) % 16
  for y = TOP, BOT - 1, 16 do
    for x = -o, W, 16 do screen:Sprite("rally_clay", x, y, "BACKGROUND") end
  end
  screen:Rect(0, TOP, W, 1, 0, 0, 0, 1, "BORDER")
  screen:Rect(0, BOT - 1, W, 1, 0, 0, 0, 1, "BORDER")
  o = floor(camX) % 8
  for l = 2, 4 do
    for x = -o, W, 8 do screen:Rect(x, laneTop(l) - 1, 4, 1, 0.97, 0.85, 0.47, 1, "BORDER") end
  end
  screen:Rect(0, BOT, W, 8, 0.99, 0.99, 0.99, 1, "BACKGROUND")
  o = floor(camX) % 22
  for x = 4 - o, W, 22 do screen:Sprite("rally_bale", x, BOT + 1, "BORDER") end
  -- the start and finish line
  for k = 0, tr.laps do
    local fx = k * tr.lap - camX
    if fx > -40 and fx < W + 40 then
      for l = 1, 4 do
        for y = 0, LANE - 1, 3 do
          screen:Rect(fx + laneBase(l) + (LANE - 1 - y) * SLANT, laneTop(l) + y, 3, 3,
                      (floor(y / 3) % 2 == 0) and 1 or 0, (floor(y / 3) % 2 == 0) and 1 or 0, (floor(y / 3) % 2 == 0) and 1 or 0, 1, "BORDER")
        end
      end
    end
  end
  -- what is on this stretch of track
  local first = floor((camX - 140) / tr.lap)
  for lapN = first, first + 1 do
    for _, pc in ipairs(tr.pieces) do
      local wx = lapN * tr.lap + pc[1]
      local x = wx - camX
      if x > -140 and x < W + 20 then
        if pc[2] == "ramp" then
          local h = R.ramps[pc[3]][4]
          for l = 1, 4 do screen:Sprite("rally_ramp_" .. pc[3], x + laneBase(l), laneTop(l) - h, "RAMP" .. l) end
        elseif pc[2] == "mud" then
          for _, l in ipairs(pc[4]) do
            for k = 0, pc[3] - 1, 32 do screen:Sprite("rally_mud", x + k + laneBase(l), laneTop(l), "BORDER") end
          end
        else
          local l = pc[3]
          screen:Sprite("rally_cool", x + laneBase(l) + 6, laneTop(l) + 11, "BORDER")
        end
      end
    end
  end
  -- the riders
  for _, r in ipairs(s.rivals) do drawRider(s, screen, r, camX) end
  drawRider(s, screen, p, camX)
  -- the bar along the bottom
  screen:Rect(0, 190, W, H - 190, 0, 0, 0, 1)
  local t = G.Times(s)
  screen:Text("3RD " .. clock(t[3]), 6, 196, 0.97, 0.85, 0.47)
  screen:Text("TIME " .. clock(s.clock), 6, 208, 1, 1, 1)
  screen:Text("LAP " .. math.min(s.lapShown, tr.laps) .. "/" .. tr.laps, W - 6, 196, 1, 1, 1, "right")
  screen:Text(ns.Pad(s.score), W - 6, 208, 1, 1, 1, "right")
  screen:Text("TEMP", W / 2, 196, 1, 1, 1, "center")
  local hot = p.temp >= 80 and floor(s.t * 8) % 2 == 0
  for i = 0, 19 do
    local x = W / 2 - 40 + i * 4
    local r, g, b = 0.35, 0.85, 0.33
    if i >= 13 then r, g, b = 0.97, 0.85, 0.47 end
    if i >= 17 then r, g, b = 0.78, 0.19, 0 end
    if p.temp >= (i + 1) * 5 then
      screen:Rect(x, 206, 3, 8, r, g, b, (hot and i >= 16) and 0.4 or 1)
    else
      screen:Rect(x, 213, 3, 1, r, g, b, 0.6)
    end
  end
  screen:Text("TRACK " .. ((s.track - 1) % #ns.RALLY_TRACKS + 1) .. "  " .. raceName(s), W / 2, 4, 0.1, 0.1, 0.1, "center")
  if p.hot then screen:Text("OVERHEATED", W / 2, TOP + 6, 1, 0.3, 0.2, "center") end
  if p.crash and p.crash.t > 0.8 and floor(s.t * 4) % 2 == 0 then
    screen:Text("TAP X TO GET BACK ON", W / 2, TOP + 6, 1, 1, 1, "center")
  end
  if s.phase == "ready" then
    screen:Rect(W / 2 - 70, 92, 140, 34, 0, 0, 0, 0.8)
    screen:Text(tr.name, W / 2, 98, 0.97, 0.85, 0.47, "center")
    screen:Text(s.wait > 0.8 and raceName(s) or "GO!", W / 2, 112, 1, 1, 1, "center")
  elseif s.phase == "result" then
    local r = s.result
    screen:Rect(W / 2 - 80, 84, 160, 50, 0, 0, 0, 0.85)
    local names = { "1ST PLACE", "2ND PLACE", "3RD PLACE", "4TH PLACE" }
    screen:Text(names[r.place], W / 2, 90, r.place <= 3 and 0.97 or 1, r.place <= 3 and 0.85 or 0.3, r.place <= 3 and 0.47 or 0.2, "center", 2)
    screen:Text("TIME " .. clock(r.time), W / 2, 110, 1, 1, 1, "center")
    screen:Text(r.place <= 3 and (s.race == "qualify" and "ON TO THE MAIN RACE" or "ON TO THE NEXT TRACK") or "OUT OF THE RACE",
                W / 2, 122, 0.6, 0.9, 1, "center")
  end
end

ns.RegisterGame({
  id = "rally",
  name = "FLATS RALLY",
  icon = "rally_icon",
  New = G.New, Update = G.Update, Draw = G.Draw,
  about = { "GOBLIN MOTOCROSS AT", "THE SHIMMERING FLATS" },
  controls = { "X GAS  Z TURBO  UP DOWN LANES", "LEFT RIGHT  TILT IN THE AIR", "MIND THE ENGINE TEMPERATURE" },
  logic = G,
})
