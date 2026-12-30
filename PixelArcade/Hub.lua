--[[
Pixel Arcade: the arcade itself (window, controls, cabinet menu, game over).
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

While the window is open and you are playing, it takes the keyboard, so the
arrow keys and space steer the game and not your character. It lets go the
moment you close the window or enter combat (and never takes it back in
combat). Esc or P pauses a game; the pause menu goes back to the game, to the
arcade menu, or closes the window. The arcade menu also has the high score
tables: this account's, and the one shared with your guild and group.
]]

local ADDON, ns = ...
local W, H = ns.W, ns.H
local floor = math.floor

---------------------------------------------------------------- input

local KEYS = {
  left = { "LEFT", "A" }, right = { "RIGHT", "D" }, up = { "UP", "W" }, down = { "DOWN", "S" },
  -- Fel Drift's fire; Tanaris Outlaws' B (fire left) and A (fire right), both = straight
  fire = { "SPACE", "X", "K" }, fireL = { "Z", "J" }, fireR = { "X", "K" },
  ok = { "SPACE", "ENTER", "X", "K" }, pause = { "P" },
  -- Flats Rally: X the gas, Z the turbo
  gas = { "X", "K" }, turbo = { "Z", "J" },
  -- Deatholme: Z the whip (B), X the jump (A)
  whip = { "Z", "J" }, jump = { "X", "K" },
}
local Input = { held = {}, pressed = {} }
ns.Input = Input

function Input:Held(action)
  for _, k in ipairs(KEYS[action] or {}) do if self.held[k] then return true end end
  return false
end
function Input:Pressed(action)
  for _, k in ipairs(KEYS[action] or {}) do if self.pressed[k] then return true end end
  return false
end
function Input:Reset() wipe(self.held); wipe(self.pressed) end

---------------------------------------------------------------- the arcade

local A = { state = "menu", choice = 1, t = 0, acc = 0, pauseChoice = 1, board = 1, boardGame = 1 }
local PAUSE_MENU = { "RESUME", "MAIN MENU", "CLOSE ARCADE" }
ns.Arcade = A

local function capture(on)
  local f = A.frame
  if not f then return false end
  if on and InCombatLockdown and InCombatLockdown() then return false end
  f:EnableKeyboard(on)
  pcall(f.SetPropagateKeyboardInput, f, not on)
  A.captured = on
  Input:Reset()
  return true
end
A.Capture = capture

function A.Start(id)
  local def = ns.games[id]
  if not def then return end
  A.def = def
  A.game = def.New(floor((GetTime and GetTime() or 1) * 1000) % 2147483646 + 1)
  A.state = "play"
  A.ready = 1.2
  A.place = nil
  ns.Sound("start")
  capture(true)
end

-- A paused game keeps the keyboard, so the pause menu works from it; combat
-- and closing the window still let go (see the events below).
function A.Pause()
  if A.state == "play" then
    A.state = "pause"
    A.pauseChoice = 1
    Input:Reset()
  end
end

function A.Resume()
  if A.state == "pause" and capture(true) then
    A.state = "play"
    A.ready = math.max(A.ready or 0, 0.5)    -- a moment to get your hands back on the keys
  end
end

function A.Scores()
  A.state = "scores"
  A.boardGame = math.min(A.boardGame, #ns.games)
end

function A.Menu()
  A.state = "menu"
  A.game, A.def = nil, nil
  if A.frame and A.frame:IsShown() then capture(true) end
end

local function gameOver()
  A.state = "over"
  A.wait = 1.2
  A.place = ns.SubmitScore(A.def.id, A.game.score, A.game.wave or A.game.stage or A.game.track)
  A.board, A.boardGame = 1, A.def.index or 1
  ns.Sound("over")
end

local function fail(err)
  ns.Say("the game stopped on an error; /pixel errors shows it.")
  A.Menu()
end

---------------------------------------------------------------- one step

-- the menu lists the games, then HIGH SCORES
local function stepMenu()
  local n = #ns.games + 1
  if Input:Pressed("up") then A.choice = A.choice > 1 and A.choice - 1 or n; ns.Sound("select") end
  if Input:Pressed("down") then A.choice = A.choice < n and A.choice + 1 or 1; ns.Sound("select") end
  if Input:Pressed("ok") then
    if A.choice > #ns.games then A.Scores() else A.Start(ns.games[A.choice].id) end
  end
end

local function stepPause()
  if Input:Pressed("up") then A.pauseChoice = A.pauseChoice > 1 and A.pauseChoice - 1 or #PAUSE_MENU; ns.Sound("select") end
  if Input:Pressed("down") then A.pauseChoice = A.pauseChoice < #PAUSE_MENU and A.pauseChoice + 1 or 1; ns.Sound("select") end
  if Input:Pressed("pause") then A.Resume() return end
  if Input:Pressed("ok") then
    if A.pauseChoice == 1 then A.Resume()
    elseif A.pauseChoice == 2 then A.Menu()
    elseif A.frame then A.frame:Hide() end
  end
end

-- the high score tables: left/right picks the game, up/down the table
local function stepScores()
  if Input:Pressed("left") then A.boardGame = A.boardGame > 1 and A.boardGame - 1 or #ns.games; ns.Sound("select") end
  if Input:Pressed("right") then A.boardGame = A.boardGame < #ns.games and A.boardGame + 1 or 1; ns.Sound("select") end
  if Input:Pressed("up") or Input:Pressed("down") then A.board = 3 - A.board; ns.Sound("select") end
  if Input:Pressed("ok") then A.Menu() end
end

function A.Step()
  A.t = A.t + ns.STEP
  if A.state == "menu" then
    stepMenu()
  elseif A.state == "scores" then
    stepScores()
  elseif A.state == "pause" then
    stepPause()
  elseif A.state == "play" then
    if Input:Pressed("pause") then A.Pause() wipe(Input.pressed) return end
    if A.ready > 0 then
      A.ready = A.ready - ns.STEP
    else
      local ok, result = ns.Guard(A.def.id .. " update", A.def.Update, A.game, Input, ns.STEP)
      if not ok then fail(result) return end
      if result == "over" then gameOver() end
    end
  elseif A.state == "over" then
    A.wait = A.wait - ns.STEP
    if A.wait <= 0 then
      if Input:Pressed("left") or Input:Pressed("right") then A.board = 3 - A.board end
      if Input:Pressed("ok") then A.Menu() end
    end
  end
  wipe(Input.pressed)
end

---------------------------------------------------------------- drawing

local function drawStars(screen)
  for i = 1, 40 do
    local x = (i * 97 + floor(A.t * (8 + i % 5 * 6))) % W
    local y = (i * 61) % H
    screen:Sprite(i % 7 == 0 and "star1" or "star0", x, y, "BACKGROUND", 0.6, 0.55, 0.9)
  end
end

local ROW = 18     -- menu row spacing: room for four cabinets, high scores and the notes
local function drawMenu(screen)
  drawStars(screen)
  screen:Text("PIXEL ARCADE", W / 2, 14, 0.72, 0.97, 0.1, "center", 2)
  screen:Text("ORIGINAL NES-STYLE GAMES", W / 2, 34, 0.99, 0.63, 0.27, "center")
  for i, def in ipairs(ns.games) do
    local y = 52 + (i - 1) * ROW
    local on = i == A.choice
    if on then
      screen:Rect(20, y - 2, W - 40, 16, 0.15, 0.12, 0.25, 1, "BACKGROUND")
      if floor(A.t * 3) % 2 == 0 then screen:Text(">", 26, y + 3, 1, 1, 1) end
    end
    screen:SpriteC(type(def.icon) == "function" and def.icon() or def.icon, 46, y + 6)
    screen:Text(def.name, 66, y + 3, on and 1 or 0.6, on and 1 or 0.6, on and 1 or 0.6)
    screen:Text(ns.Pad(ns.Best(def.id)), W - 28, y + 3, 0.99, 0.85, 0.47, "right")
  end
  do -- HIGH SCORES, under the games
    local i = #ns.games + 1
    local y = 52 + (i - 1) * ROW
    local on = i == A.choice
    if on then
      screen:Rect(20, y - 4, W - 40, 15, 0.15, 0.12, 0.25, 1, "BACKGROUND")
      if floor(A.t * 3) % 2 == 0 then screen:Text(">", 26, y, 1, 1, 1) end
    end
    screen:Text("HIGH SCORES", 66, y, on and 0.99 or 0.6, on and 0.85 or 0.6, on and 0.47 or 0.6)
  end
  local def = ns.games[A.choice]
  if not def then
    local y = 54 + (#ns.games + 1) * ROW
    screen:Text("THIS ACCOUNT AND YOUR", W / 2, y, 0.7, 0.7, 0.8, "center")
    screen:Text("GUILD AND GROUP", W / 2, y + 10, 0.7, 0.7, 0.8, "center")
  end
  if def then
    local y = 54 + (#ns.games + 1) * ROW
    for i, line in ipairs(def.about or {}) do screen:Text(line, W / 2, y + (i - 1) * 9, 0.7, 0.7, 0.8, "center") end
    y = y + 21
    for i, line in ipairs(def.controls or {}) do screen:Text(line, W / 2, y + (i - 1) * 9, 0.45, 0.8, 0.95, "center") end
  end
  if A.captured then
    screen:Text("UP DOWN CHOOSE   SPACE PLAY", W / 2, H - 22, 1, 1, 1, "center")
    screen:Text("ESC CLOSE", W / 2, H - 12, 0.6, 0.6, 0.6, "center")
  else
    screen:Text("CLICK HERE TO PLAY", W / 2, H - 16, 1, 1, 1, "center")
  end
end

local function box(screen, y, h)
  screen:Rect(30, y, W - 60, h, 0, 0, 0, 0.85)
  screen:Rect(30, y, W - 60, 1, 0.5, 0.5, 0.6, 1)
  screen:Rect(30, y + h - 1, W - 60, 1, 0.5, 0.5, 0.6, 1)
end

-- One high score table: place, name, score, and the stage or wave reached.
-- hot marks a row to flash (the score just set).
local function drawTable(screen, list, y, hot, label)
  screen:Text(label, W / 2, y, 0.45, 0.8, 0.95, "center")
  y = y + 13
  if #list == 0 then
    screen:Text("NO SCORES YET", W / 2, y + 30, 0.5, 0.5, 0.5, "center")
    return
  end
  for i, e in ipairs(list) do
    local on = i == hot
    if not on or floor(A.t * 4) % 2 == 0 then
      local r, g, b = 0.75, 0.75, 0.8
      if on then r, g, b = 0.99, 0.85, 0.47 elseif e.mine then r, g, b = 0.72, 0.97, 0.4 end
      screen:Text(("%2d"):format(i), 40, y, r, g, b, "right")
      screen:Text(ns.ShowName(e.name or ns.PlayerName()), 52, y, r, g, b)
      screen:Text(ns.Pad(e.score), 196, y, r, g, b, "right")
      if e.extra and e.extra > 0 then screen:Text(e.extra, 220, y, 0.5, 0.5, 0.6, "right") end
    end
    y = y + 11
  end
end

local BOARDS = { "THIS ACCOUNT", "GUILD AND GROUP" }
local function boardList(id, which)
  return which == 1 and ns.Scores(id) or ns.Board(id)
end

local function drawScores(screen)
  drawStars(screen)
  local def = ns.games[A.boardGame]
  screen:Text("HIGH SCORES", W / 2, 10, 0.72, 0.97, 0.1, "center", 2)
  screen:Text("< " .. def.name .. " >", W / 2, 32, 1, 1, 1, "center")
  drawTable(screen, boardList(def.id, A.board), 46, nil, BOARDS[A.board])
  screen:Text("LEFT RIGHT GAME   UP DOWN TABLE", W / 2, H - 22, 1, 1, 1, "center")
  screen:Text("SPACE BACK", W / 2, H - 12, 0.6, 0.6, 0.6, "center")
end

local function drawOver(screen)
  screen:Rect(0, 0, W, H, 0, 0, 0, 0.8)
  screen:Text("GAME OVER", W / 2, 8, 1, 0.3, 0.2, "center", 2)
  screen:Text("SCORE " .. ns.Pad(A.game.score), W / 2, 28, 1, 1, 1, "center")
  if A.place and floor(A.t * 4) % 2 == 0 then screen:Text("NEW HIGH SCORE!", W / 2, 39, 0.99, 0.85, 0.47, "center") end
  local hot = A.board == 1 and A.place or nil
  drawTable(screen, boardList(A.def.id, A.board), 52, hot, BOARDS[A.board])
  if A.wait <= 0 then
    screen:Text("LEFT RIGHT TABLE   SPACE CONTINUE", W / 2, H - 12, 0.6, 0.9, 1, "center")
  end
end

function A.Draw()
  local screen = A.screen
  if not screen then return end
  screen:Begin()
  if A.state == "menu" then
    drawMenu(screen)
  elseif A.state == "scores" then
    drawScores(screen)
  elseif A.game then
    local ok = ns.Guard(A.def.id .. " draw", A.def.Draw, A.game, screen)
    if not ok then screen:End(); fail() return end
    if A.state == "play" and A.ready > 0 then
      screen:Text("GET READY", W / 2, H / 2 + 10, 1, 1, 1, "center")
    elseif A.state == "pause" then
      box(screen, 64, 92)
      screen:Text("PAUSED", W / 2, 72, 1, 1, 1, "center", 2)
      for i, item in ipairs(PAUSE_MENU) do
        local on = i == A.pauseChoice
        local y = 96 + (i - 1) * 13
        if on and floor(A.t * 3) % 2 == 0 then screen:Text(">", W / 2 - 50, y, 1, 1, 1) end
        screen:Text(item, W / 2, y, on and 1 or 0.55, on and 1 or 0.55, on and 1 or 0.6, "center")
      end
      screen:Text("P OR ESC  BACK TO THE GAME", W / 2, 140, 0.45, 0.8, 0.95, "center")
    elseif A.state == "over" then
      drawOver(screen)
    end
  end
  if A.combat then
    box(screen, H / 2 - 14, 22)
    screen:Text("IN COMBAT", W / 2, H / 2 - 7, 1, 0.3, 0.2, "center")
  end
  screen:End()
end

---------------------------------------------------------------- the window

local PAD = 6

function A.ApplyScale()
  local f, sc = A.frame, ns.db.scale
  if not f then return end
  local sf = A.screen.frame
  sf:SetScale(sc)
  -- offsets on a scaled frame count in its own (scaled) pixels
  sf:ClearAllPoints()
  sf:SetPoint("TOPLEFT", f, "TOPLEFT", PAD / sc, -(PAD + 16) / sc)
  f:SetSize(W * sc + PAD * 2, H * sc + PAD * 2 + 16)
end

-- Any size from x1 up to what fits on screen, in quarter steps (whole steps
-- give the crispest pixels). Keeps the window's top-left corner in place.
function A.ResizeTo(sc)
  local maxW = (UIParent:GetWidth() - PAD * 2) / W
  local maxH = (UIParent:GetHeight() - PAD * 2 - 16) / H
  local top = math.max(1, math.min(maxW, maxH))
  ns.db.scale = ns.Clamp(floor(sc * 4 + 0.5) / 4, 1, top)
  A.ApplyScale()
end

function A.Build()
  if A.frame then return A.frame end
  local f = CreateFrame("Frame", "PixelArcadeFrame", UIParent)
  A.frame = f
  f:SetFrameStrata("HIGH")
  f:SetToplevel(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint(1)
    ns.db.point = { p, rp, x, y }
  end)
  local pt = ns.db.point
  if pt then f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else f:SetPoint("CENTER") end
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(f)
  bg:SetColorTexture(0.06, 0.05, 0.09, 0.97)
  for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(0.45, 0.4, 0.6, 1)
    t:SetPoint(edge[1]); t:SetPoint(edge[2]); t:SetHeight(1)
  end
  for _, edge in ipairs({ { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(0.45, 0.4, 0.6, 1)
    t:SetPoint(edge[1]); t:SetPoint(edge[2]); t:SetWidth(1)
  end
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("TOPLEFT", PAD + 2, -5)
  title:SetText("Pixel Arcade")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetSize(20, 20)
  close:SetPoint("TOPRIGHT", 0, 1)
  close:SetScript("OnClick", function() f:Hide() end)

  -- drag the corner grip to resize; the game keeps its shape
  local grip = CreateFrame("Button", nil, f)
  grip:SetSize(16, 16)
  grip:SetPoint("BOTTOMRIGHT", -1, 1)
  grip:SetFrameLevel(f:GetFrameLevel() + 10)
  grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
  grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
  grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
  local function cursor()
    local x, y = GetCursorPosition()
    local k = f:GetEffectiveScale()
    return x / k, y / k
  end
  grip:SetScript("OnMouseDown", function(self)
    -- pin the top-left corner so the window grows down and to the right
    local left, top = f:GetLeft(), f:GetTop()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    local x0, y0 = cursor()
    local sc0 = ns.db.scale
    self:SetScript("OnUpdate", function()
      local x, y = cursor()
      local grow = math.max((x - x0) / W, (y0 - y) / H)
      A.ResizeTo(sc0 + grow)
    end)
  end)
  grip:SetScript("OnMouseUp", function(self)
    self:SetScript("OnUpdate", nil)
    local p, _, rp, x, y = f:GetPoint(1)
    ns.db.point = { p, rp, x, y }
  end)

  A.screen = ns.NewScreen(f)
  A.screen:SetCRT(ns.db.crt)
  A.screen.frame:EnableMouse(true)
  A.screen.frame:SetScript("OnMouseDown", function(_, button)
    if A.state == "pause" then
      if button == "RightButton" then A.Menu() else A.Resume() end
    elseif not A.captured then
      capture(true)
    end
  end)
  A.ApplyScale()

  f:SetScript("OnKeyDown", function(_, key)
    if key == "ESCAPE" then
      if A.state == "play" then A.Pause()
      elseif A.state == "pause" then A.Resume()
      elseif A.state == "over" or A.state == "scores" then A.Menu()
      else f:Hide() end
      return
    end
    if key == "M" then
      ns.db.sound = not ns.db.sound
      return
    end
    Input.held[key] = true
    Input.pressed[key] = true
  end)
  f:SetScript("OnKeyUp", function(_, key) Input.held[key] = nil end)
  f:SetScript("OnUpdate", function(_, elapsed)
    A.acc = A.acc + math.min(elapsed, 0.25)
    while A.acc >= ns.STEP do
      A.acc = A.acc - ns.STEP
      A.Step()
    end
    A.Draw()
  end)
  -- opening the window takes the keyboard back on every screen (a paused game
  -- too, so the arrows work its pause menu); in combat a click on it does
  f:SetScript("OnShow", function() if A.state ~= "play" then capture(true) end end)
  f:SetScript("OnHide", function()
    A.Pause()
    capture(false)
  end)
  -- Esc closes the window when it is not holding the keyboard
  if UISpecialFrames then table.insert(UISpecialFrames, "PixelArcadeFrame") end
  f:Hide()
  return f
end

function A.Toggle()
  local f = A.Build()
  if f:IsShown() then f:Hide() else f:Show() end
end
PixelArcade_Toggle = function() A.Toggle() end   -- the AddOns menu button

---------------------------------------------------------------- events and commands

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, arg)
  if event == "ADDON_LOADED" and arg == ADDON then
    ns.LoadSettings()
  elseif event == "PLAYER_REGEN_DISABLED" then
    -- combat: let go of the keyboard at once (this event comes just before the lock)
    A.combat = true
    A.Pause()
    capture(false)
  elseif event == "PLAYER_REGEN_ENABLED" then
    A.combat = nil
  end
end)

SLASH_PIXELARCADE1, SLASH_PIXELARCADE2 = "/pixel", "/pixelarcade"
SlashCmdList.PIXELARCADE = function(msg)
  local cmd, rest = (msg or ""):lower():match("^(%S*)%s*(.-)$")
  if cmd == "" then
    A.Toggle()
  elseif cmd == "scale" and tonumber(rest) then
    A.ResizeTo(tonumber(rest))
    ns.Say("screen size x" .. ns.db.scale .. ".")
  elseif cmd == "sound" then
    ns.db.sound = rest ~= "off"
    ns.Say("sound " .. (ns.db.sound and "on" or "off") .. ".")
  elseif cmd == "faction" and (rest == "auto" or rest == "horde" or rest == "alliance") then
    ns.db.faction = rest
    ns.Say("Fel Drift flies " .. (ns.Faction() == "horde" and "the Horde" or "the Alliance") .. " fighter"
      .. (rest == "auto" and " (your faction)." or "."))
  elseif cmd == "crt" and (rest == "on" or rest == "off" or rest == "soft" or rest == "strong") then
    ns.db.crt = rest == "on" and "soft" or rest
    if A.screen then A.screen:SetCRT(ns.db.crt) end
    ns.Say("CRT look " .. (ns.db.crt == "off" and "off." or ns.db.crt .. "."))
  elseif cmd == "scores" then
    for _, def in ipairs(ns.games) do
      local list = {}
      for i, e in ipairs(ns.Scores(def.id)) do list[i] = ns.ShowName(e.name) .. " " .. e.score end
      ns.Say(def.name .. ": " .. (#list > 0 and table.concat(list, ", ") or "no scores yet"))
    end
  elseif cmd == "share" and (rest == "on" or rest == "off") then
    ns.db.share = rest == "on"
    ns.Say("sharing high scores with your guild and group " .. (ns.db.share and "on." or "off."))
    if ns.db.share and ns.Share then ns.Share.Request(); ns.Share.SendScores(true) end
  elseif cmd == "minimap" and (rest == "on" or rest == "off") then
    ns.db.minimap = rest == "on"
    if ns.Launch then ns.Launch.ShowButton() end
    ns.Say("minimap button " .. (ns.db.minimap and "shown." or "hidden."))
  elseif cmd == "flight" and (rest == "on" or rest == "off") then
    ns.db.flightOffer = rest == "on"
    ns.Say("flight path offer " .. (ns.db.flightOffer and "on." or "off."))
  elseif cmd == "errors" then
    if #ns.db.errors == 0 then ns.Say("no errors.") end
    for _, e in ipairs(ns.db.errors) do ns.Say(e) end
    if rest == "clear" then wipe(ns.db.errors) end
  elseif cmd == "reset" then
    ns.db.point = nil
    if A.frame then A.frame:ClearAllPoints(); A.frame:SetPoint("CENTER") end
  else
    ns.Say("/pixel opens the arcade. /pixel scale 1-4 (or drag the corner), /pixel sound on|off, /pixel faction auto|horde|alliance, /pixel crt on|off|soft|strong, /pixel scores, /pixel share on|off, /pixel minimap on|off, /pixel flight on|off, /pixel errors, /pixel reset. P or Esc pauses, M mutes while playing.")
  end
end
