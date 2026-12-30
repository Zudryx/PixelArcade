-- Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
-- Races a bot round each Flats Rally track (no rivals) and writes how long it
-- took to tools/track_times.txt, for tools/make_tracks.py to set the
-- qualifying times from. Run from the repository root:
--   texlua tools/time_tracks.lua && python3 tools/make_tracks.py
_SNAPSHOT = true
dofile("test/mock.lua")
local ns = MOCK_NS
local G = ns.games.rally.logic
local atan, abs = math.atan, math.abs

-- the bot: a steady rider who knows the track
local function bot(s)
  local p = s.player
  local held, pressed = {}, {}
  held.gas = true
  if p.crash then
    s.tap = not s.tap                      -- thrown: mash the gas to run back
    pressed.gas = s.tap
  end
  local tr = G.Track(s)
  -- where the next cool strip and mud are, lane by lane
  local u = p.x % tr.lap
  local coolAhead, mudAhead = nil, {}
  for _, pc in ipairs(tr.pieces) do
    local d = pc[1] - u
    if d > 0 and d < 260 and pc[2] == "cool" and not coolAhead then coolAhead = pc end
    if d > -10 and d < 70 and pc[2] == "mud" then for _, l in ipairs(pc[4]) do mudAhead[l] = true end end
  end
  held.turbo = p.temp < 72 or (coolAhead and coolAhead[3] == p.target and p.temp < 92)
  if not p.air and not p.hot then
    local want = p.target
    if coolAhead and p.temp > 35 then want = coolAhead[3] end
    if mudAhead[want] then
      for l = 1, 4 do if not mudAhead[l] then want = l break end end
    end
    if want < p.target then pressed.up = true elseif want > p.target then pressed.down = true end
  end
  if p.air then
    -- where will it come down? follow the arc until it meets the ground
    local x, z, vz = p.x, p.z, p.vz
    for _ = 1, 200 do
      x = x + p.v / 60; vz = vz - 300 / 60; z = z + vz / 60
      if z <= G.Height(s, x) then break end
    end
    local want = atan(G.Slope(s, x))
    if want > p.tilt + 0.04 then held.left = true elseif want < p.tilt - 0.04 then held.right = true end
  end
  return { Held = function(_, a) return held[a] end, Pressed = function(_, a) return pressed[a] end }
end

local out = {}
for n = 1, #ns.RALLY_TRACKS do
  for _, race in ipairs({ "qualify", "main" }) do
    local s = G.New(1)
    s.track, s.race = n, race
    s.phase, s.wait = "race", 0
    s.rivals, s.chasing = {}, {}
    local crashes = 0
    for _ = 1, 60 * 400 do
      local was = s.player.crash
      G.Update(s, bot(s), ns.STEP)
      if s.player.crash and not was then crashes = crashes + 1 end
      s.rivals, s.chasing = {}, {}
      if s.phase == "result" then break end
    end
    out[#out + 1] = ("%d %s %.2f"):format(n, race, s.clock)
    print(("track %d %-8s %6.2f s, %d crashes"):format(n, race, s.clock, crashes))
  end
end
local f = io.open("tools/track_times.txt", "w")
f:write(table.concat(out, "\n") .. "\n")
f:close()
