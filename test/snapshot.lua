-- Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
-- Plays a game in the mock client and writes what the screen draws, so
-- tools/render_snapshot.py can rebuild the frame as an image.
-- texlua test/snapshot.lua <game|menu|over> <seconds> <seed> <out.txt>
local which, seconds, seed, out, faction = arg[1], tonumber(arg[2]), tonumber(arg[3]), arg[4], arg[5]
_SNAPSHOT = true
dofile("test/mock.lua")
local ns = MOCK_NS
if faction then ns.db.faction = faction end
local screen = ns.NewScreen(UIParent)
local A = ns.Arcade
local function dump()
  local f = io.open(out, "w")
  for _, layer in ipairs(ns.SCREEN_LAYERS) do
    for _, t in ipairs(screen.pools[layer]) do
      if t.__shown and t.__points[1] then
        local p = t.__points[1]
        local c = t.__coord; local col = t.__color or { 1, 1, 1, 1 }
        f:write(("%s %g %g %g %g %g %g %g %g %g %g %g %g\n"):format(layer, p[4], -p[5], t.__w, t.__h,
          c[1], c[2], c[3], c[4], col[1] or 1, col[2] or 1, col[3] or 1, col[4] or 1))
      end
    end
  end
  f:close()
end
local function pad(held) return { Held = function(_, a) return held[a] end, Pressed = function(_, a) return held[a] and math.random() < 0.08 end } end
local function sampleScores()
  ns.db.scores, ns.db.shared = {}, {}
  for i, sc in ipairs({ 48200, 31750, 22400, 9100, 4400 }) do
    ns.SubmitScore("outlaws", sc, 6 - i, i % 2 == 1 and "Zudryx-Forever" or "Brannoc-Forever")
  end
  for _, e in ipairs({ { "Grommash-Forever", 52900, 5 }, { "Jainalyn-Forever", 27300, 3 }, { "Thrallo-Forever", 15800, 2 } }) do
    ns.AddShared("outlaws", e[1], e[2], e[3])
  end
end
if which == "street" then
  -- a stretch of a map, with nobody on it: stage in arg 2, distance in arg 3
  local def = ns.games.outlaws
  local s = def.New(1)
  s.stage = tonumber(arg[2])
  s.quiet = false
  s.buildings, s.props, s.blocks, s.water, s.laps, s.foes = {}, {}, {}, {}, nil, {}
  for d = 0, tonumber(arg[3]), 100 do
    s.dist = d
    def.logic.BuildAhead(s)
    -- barrels stay where the map put them
    for _, f in ipairs(s.foes) do f.wy = f.wy or (s.dist + 224 - f.y) end
  end
  for _, f in ipairs(s.foes) do f.y = 224 - (f.wy - s.dist) end
  s.wanted, s.hidden, s.banner = nil, nil, 0
  s.player.alive, s.player.respawn = false, 99
  screen:Begin(); def.Draw(s, screen); screen:End()
  dump()
  return
end
if which == "rallyresult" then
  local def = ns.games.rally
  local g = def.New(1)
  g.phase, g.clock = "race", 51.2
  g.player.x = def.logic.Track(g).lap * 2 + 1
  def.Update(g, { Held = function() end, Pressed = function() end }, ns.STEP)
  screen:Begin(); def.Draw(g, screen); screen:End()
  dump()
  return
end
if which == "menu" then
  A.screen = screen; A.state = "menu"; A.captured = true; A.t = 0.1
  A.Draw()
elseif which == "scores" or which == "board" then
  sampleScores()
  A.screen = screen; A.state = "scores"; A.boardGame = 2; A.board = which == "board" and 2 or 1; A.t = 0.1
  A.Draw()
elseif which == "pause" or which == "over" or which == "victory" then
  sampleScores()
  A.screen = screen
  A.def = ns.games.outlaws
  A.game = A.def.New(seed)
  A.game.wanted = nil
  for _ = 1, 60 * 6 do A.def.Update(A.game, pad({}), ns.STEP); A.game.player.safe = 1 end
  A.t = 0.1
  if which == "pause" then A.state = "pause"; A.pauseChoice = 1
  elseif which == "over" then
    A.game.score = 22400
    A.state, A.wait, A.board, A.place = "over", 0, 1, 3
  else
    A.state = "play"; A.ready = 0
    A.game.score, A.game.stage, A.game.victory, A.game.cleared = 61250, 5, 3, 3
  end
  A.Draw()
elseif which == "dm" then
  -- a staged Deatholme scene: dm <scene> 0 0 <out>
  local def, G = ns.games.deatholme, ns.games.deatholme.logic
  local s = def.New(1)
  s.phase = "play"
  local scene = arg[2]
  local p = s.player
  local function hold(t, held) for _ = 1, math.floor(t * 60) do def.Update(s, pad(held or {}), ns.STEP) end end
  if scene == "start" then
    hold(0.2)
    p.x = 120; s.cam = 0
    s.foes[#s.foes + 1] = { kind = "ghoul", x = 176, y = 176, hp = 1, face = -1, t = 0.3, rise = 0 }
    s.foes[#s.foes + 1] = { kind = "bat", x = 210, y = 112, baseY = 112, hp = 1, face = -1, t = 0, mode = "wave" }
    s.sub, s.shards, s.whip = "axe", 12, 2
    p.attack = { t = 0.2, low = false, hit = {} }
  elseif scene == "stairs" then
    p.x, p.y = 676, 152; p.state, p.stair, p.face = "stairs", 1, 1; p.walkT = 0.1
    s.cam = 560
    s.sub, s.whip = "dagger", 3
    s.shots[1] = { kind = "dagger", mine = true, x = 720, y = 128, vx = 0, vy = 0, face = 1, hit = {} }
  elseif scene == "ledge" then
    p.x, p.y = 900, 128; p.face = -1
    s.cam = 800
    s.foes[#s.foes + 1] = { kind = "bat", x = 850, y = 96, baseY = 96, hp = 1, face = 1, t = 0.1, mode = "wave" }
    p.attack = { t = 0.2, low = false, hit = {} }; s.whip = 3
  elseif scene == "lynx" then
    p.x = 1240; s.cam = 1150
    s.foes = {}
    s.foes[1] = { kind = "lynx", x = 1300, y = 176, hp = 1, mode = "sit", face = -1 }
    s.foes[2] = { kind = "lynx", x = 1350, y = 150, vx = 0, vy = 0, hp = 1, mode = "leap", face = -1 }
    s.foes[3] = { kind = "ghoul", x = 1200, y = 176, hp = 1, face = 1, t = 0, rise = 0.2 }
    p.crouch = true; p.attack = { t = 0.22, low = true, hit = {} }; p.face = 1
    s.items[1] = { kind = "roast", x = 1270, y = 176, vy = 0, t = 0, landed = true }
    s.items[2] = { kind = "big", x = 1220, y = 176, vy = 0, t = 0, landed = true }
  elseif scene == "boss" then
    p.x = 1620; s.cam = 1536; s.gate = true
    s.boss = { kind = "banshee", x = 1700, y = 96, t = 0.5, mode = "hover", hx = 1700, hy = 96 }
    s.bossHp = 10; s.hp = 9
    p.state, p.vx, p.vy, p.jumped, p.y = "air", 60, -40, true, 160
    p.attack = { t = 0.2, low = false, hit = {} }; s.whip = 3
  elseif scene == "ready" then
    s.phase = "ready"
  elseif scene == "scar" or scene == "pool" or scene == "abom" then
    G.NextStage(s); G.NextStage(s); s.phase = "play"; p = s.player
    s.foes = {}
    for i in ipairs(s.spawnT) do s.spawnT[i] = 99 end
    if scene == "scar" then
      p.x = 330; s.cam = 250
      s.foes[1] = { kind = "skeleton", x = 300, y = 176, hp = 2, face = 1, t = 0, home = 300, cool = 1, throwT = 0.2 }
      s.foes[2] = { kind = "totem", x = 420, y = 176, hp = 6, face = -1, t = 0, cool = 1 }
      s.foes[3] = { kind = "ghoul", x = 280, y = 176, hp = 1, face = 1, t = 0.2, rise = 0 }
      s.shots[1] = { kind = "bone", x = 316, y = 128, vx = 60, vy = -20, face = 1, t = 0.1, hit = {} }
      s.shots[2] = { kind = "fireball", x = 395, y = 160, vx = -80, vy = 0, face = -1, t = 0, hit = {} }
      p.face = 1; p.attack = { t = 0.2, low = false, hit = {} }; s.whip = 3; s.sub = "axe"
    elseif scene == "pool" then
      p.x, p.y = 560, 128; s.cam = 450; p.face = -1
      s.foes[1] = { kind = "horror", x = 540, y = 150, hp = 2, face = -1, t = 0, mode = "leap", vx = 0, vy = 0 }
      s.foes[2] = { kind = "horror", x = 470, y = 176, hp = 2, face = 1, t = 0, mode = "walk", cool = 1 }
      s.shots[1] = { kind = "glob", x = 495, y = 150, vx = 40, vy = 0, face = 1, t = 0, hit = {} }
    elseif scene == "abom" then
      p.x = 2380; s.cam = 2304; s.gate = true
      s.boss = { kind = "abominations", t = 2, mode = "fight",
                 bodies = { { kind = "knucklerot", x = 2440, y = 176, face = -1, t = 0.1, cool = 1 },
                            { kind = "luzran", x = 2510, y = 176, face = -1, t = 0.4, cool = 1, charge = 0.3 } } }
      s.bossHp = 9
      s.shots[1] = { kind = "glob", x = 2415, y = 140, vx = -60, vy = 0, face = -1, t = 0, hit = {} }
      p.attack = { t = 0.2, low = true, hit = {} }; p.crouch = true; s.whip = 3
    end
  elseif scene == "spire" or scene == "gallery" or scene == "gboss" or scene == "fire" then
    G.NextStage(s); s.phase = "play"; p = s.player
    s.foes = {}
    for i in ipairs(s.spawnT) do s.spawnT[i] = 99 end
    if scene == "spire" then
      p.x = 150; s.cam = 60
      s.foes[1] = { kind = "acolyte", x = 260, y = 176, hp = 2, face = -1, t = 0, mode = "cast", castT = 0.2, home = 260, cool = 1 }
      s.foes[2] = { kind = "shade", x = 210, y = 120, baseY = 120, hp = 1, face = -1, t = 0.4 }
      s.shots[1] = { kind = "bolt", x = 230, y = 154, vx = -90, vy = 0, face = -1, hit = {} }
      p.attack = { t = 0.2, low = false, hit = {} }; s.whip = 2; s.sub = "water"; s.multi = 2; s.shards = 14
    elseif scene == "gallery" then
      p.x, p.y = 640, 128; s.cam = 560; p.face = 1
      s.foes[1] = { kind = "ranger", x = 720, y = 128, hp = 2, face = -1, t = 0, cool = 1, loose = 0.2 }
      s.shots[1] = { kind = "arrow", x = 690, y = 108, vx = -130, vy = 0, face = -1, hit = {} }
      s.blocks[1].mode = "shake"
      s.sub = "hourglass"; s.shards = 9
    elseif scene == "gboss" then
      p.x = 2110; s.cam = 2048; s.gate = true
      s.boss = { kind = "greatgargoyle", x = 2200, y = 100, t = 0.2, mode = "fly", dir = -1, dropT = 1 }
      s.bossHp = 11
      s.foes[1] = { kind = "crawler", x = 2160, y = 176, hp = 1, face = -1, t = 0, landed = true }
      s.foes[2] = { kind = "crawler", x = 2240, y = 150, vy = 40, hp = 1, face = -1, t = 0, landed = false }
      p.state, p.vx, p.vy, p.jumped, p.y = "air", 0, -40, true, 156
      p.attack = { t = 0.2, low = false, hit = {} }; s.whip = 3; s.sub = "axe"
      s.shots[1] = { kind = "axe", mine = true, x = 2150, y = 110, vx = 95, vy = -50, face = 1, t = 0.2, hit = {} }
    elseif scene == "fire" then
      p.x = 1060; s.cam = 980
      s.foes[1] = { kind = "gargoyle", x = 1150, y = 120, baseY = 120, hp = 2, face = -1, t = 0.1, mode = "wave" }
      s.foes[2] = { kind = "ghoul", x = 1110, y = 176, hp = 2, face = -1, t = 0, rise = 0, held = 0.1 }
      s.shots[1] = { kind = "flame", mine = true, x = 1110, y = 176, vx = 0, vy = 0, face = 1, t = 0.2, hit = {} }
      s.items[1] = { kind = "naaru", x = 1200, y = 176, t = 0, landed = true }
      s.items[2] = { kind = "potion", x = 1020, y = 176, t = 0, landed = true }
      s.sub = "water"; s.multi = 3; s.invisible = 2
    end
  end
  screen:Begin(); def.Draw(s, screen); screen:End()
else
  local def = ns.games[which]
  local s = def.New(seed)
  if arg[8] and def.logic and def.logic.BuildAhead then
    -- start on another stage: a fresh street in that place
    s.stage = tonumber(arg[8])
    s.buildings, s.props, s.blocks, s.water, s.laps = {}, {}, {}, {}, nil
    def.logic.BuildAhead(s)
    def.logic.HidePoster(s, 0)
  end
  local rnd = ns.Random(seed)
  local held = {}
  for step = 1, math.floor(seconds * 60) do
    if step % 12 == 0 then held = { left = rnd() < 0.3, right = rnd() < 0.3, up = rnd() < 0.5, fire = rnd() < 0.6,
                                    fireL = rnd() < 0.5, fireR = rnd() < 0.5, gas = rnd() < 0.95, turbo = rnd() < 0.5 } end
    if s.player then
      s.player.safe = 1
      if arg[6] and arg[6] ~= "-" then s.speedUps, s.rifles, s.bullets = 1, 2, 1 end
      if arg[7] == "horse" then s.player.horse = 3 end
    end
    if s.ship and s.ship.alive then s.ship.safe = 0.5 end
    def.Update(s, pad(held), ns.STEP)
  end
  if s.ship then s.ship.safe = 0 end
  if s.player then s.player.safe = 0 end
  screen:Begin(); def.Draw(s, screen); screen:End()
end
dump()
