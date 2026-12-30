-- Copyright (C) 2026 Zudryx. GPL-3.0-or-later.
-- Quick ways into the arcade: a button on the minimap's edge, and a small
-- offer that pops up while you ride a flight path. Both only open the window
-- when you click them.
local ADDON, ns = ...
local L = {}
ns.Launch = L

---------------------------------------------------------------- the minimap button

local RADIUS_PAD = 10

-- place the button on the minimap's rim at the saved angle (degrees, 0 = right)
function L.PlaceButton()
  local b, map = L.button, Minimap
  if not (b and map) then return end
  local a = math.rad(ns.db.minimapAngle or 215)
  local r = (map:GetWidth() or 140) / 2 + RADIUS_PAD
  b:ClearAllPoints()
  b:SetPoint("CENTER", map, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function angleFromCursor()
  local map = Minimap
  local mx, my = map:GetCenter()
  local x, y = GetCursorPosition()
  local k = map:GetEffectiveScale()
  return math.deg(math.atan2(y / k - my, x / k - mx)) % 360
end
L.AngleFromCursor = angleFromCursor

function L.BuildButton()
  if L.button or not Minimap then return L.button end
  local b = CreateFrame("Button", "PixelArcadeMinimapButton", Minimap)
  L.button = b
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel(8)
  b:RegisterForClicks("AnyUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture(136477)                                   -- the round minimap highlight
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetTexture(136467)                                           -- the round dark backing
  bg:SetPoint("CENTER")
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(18, 18)
  icon:SetTexture(ns.PATH .. "Art\\Icon")
  icon:SetPoint("CENTER")
  b.icon = icon
  local ring = b:CreateTexture(nil, "OVERLAY")
  ring:SetSize(50, 50)
  ring:SetTexture(136430)                                         -- the gold tracking ring
  ring:SetPoint("TOPLEFT")
  b:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      ns.Say("drag the minimap button to move it. /pixel minimap off hides it.")
    else
      ns.Arcade.Toggle()
    end
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      ns.db.minimapAngle = angleFromCursor()
      L.PlaceButton()
    end)
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Pixel Arcade")
    GameTooltip:AddLine("Click to play. Drag to move.", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  L.PlaceButton()
  return b
end

function L.ShowButton()
  local b = L.BuildButton()
  if not b then return end
  if ns.db.minimap then b:Show() else b:Hide() end
end

---------------------------------------------------------------- the flight path offer

local function onTaxi()
  if not UnitOnTaxi then return false end
  local ok, v = pcall(UnitOnTaxi, "player")
  return ok and v == true
end
L.OnTaxi = onTaxi

function L.BuildOffer()
  if L.offer then return L.offer end
  local f = CreateFrame("Frame", "PixelArcadeFlightOffer", UIParent)
  L.offer = f
  f:SetSize(196, 54)
  f:SetPoint("TOP", UIParent, "TOP", 0, -140)
  f:SetFrameStrata("MEDIUM")
  f:EnableMouse(true)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(f)
  bg:SetColorTexture(0.06, 0.05, 0.09, 0.94)
  for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                          { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = f:CreateTexture(nil, "BORDER")
    t:SetColorTexture(0.45, 0.4, 0.6, 1)
    t:SetPoint(edge[1]); t:SetPoint(edge[2])
    if edge[3] then t:SetHeight(1) else t:SetWidth(1) end
  end
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetSize(36, 36)
  icon:SetPoint("LEFT", 9, 0)
  icon:SetTexture(ns.PATH .. "Art\\Icon")
  f.icon = icon
  local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
  text:SetText("A long flight?")
  local play = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  play:SetSize(116, 20)
  play:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 7, 0)
  play:SetText("Play Pixel Arcade")
  play:SetScript("OnClick", function()
    f:Hide()
    local w = ns.Arcade.Build()
    if not w:IsShown() then w:Show() end
  end)
  f.play = play
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetSize(18, 18)
  close:SetPoint("TOPRIGHT", 1, 1)
  close:SetScript("OnClick", function() f:Hide() end)
  f:Hide()
  return f
end

-- Offer once per flight, and only when the arcade is not already open.
function L.CheckFlight()
  if not ns.db then return end
  local flying = onTaxi()
  if flying and not L.flying then
    L.flying = true
    local arcade = ns.Arcade.frame
    if ns.db.flightOffer and not (arcade and arcade:IsShown()) then L.BuildOffer():Show() end
  elseif not flying and L.flying then
    L.flying = nil
    if L.offer then L.offer:Hide() end
  end
end

local function later(seconds, fn)
  if C_Timer then C_Timer.After(seconds, fn) else fn() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_CONTROL_LOST")
ev:RegisterEvent("PLAYER_CONTROL_GAINED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, event)
  if not ns.db then return end
  if event == "PLAYER_LOGIN" then
    L.ShowButton()
  end
  -- the taxi flag can trail the control event by a moment, so look again shortly after
  ns.Guard("flight", L.CheckFlight)
  later(1, function() ns.Guard("flight", L.CheckFlight) end)
end)
