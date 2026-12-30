--[[
Pixel Arcade: the screen every game draws on.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

A 256x224 frame, scaled up so each NES pixel is a crisp block. Games draw
again every step: Begin(), then Sprite / Rect / Text calls, then End(), which
hides whatever was not drawn this time. Textures are reused from pools, one
pool per layer: BACKGROUND (ground), BORDER (buildings and scenery),
ARTWORK (everything that moves), OVERLAY (score and messages), and two
above that, OVERLAY2 and OVERLAY4, for things stacked on a message (the
portrait on a wanted poster). Below ARTWORK sit eight more, one pair per
lane for Flats Rally (see LAYERS).
]]

local _, ns = ...

local Screen = {}
Screen.__index = Screen
local SHEET = ns.PATH .. "Art\\Sheet"
local floor = math.floor
-- Flats Rally draws its four lanes back to front, each lane's ramps under its
-- riders: RAMP1, RIDER1, RAMP2, RIDER2 ... share the ARTWORK layer by sublevel.
local LAYERS = { "BACKGROUND", "BORDER", "RAMP1", "RIDER1", "RAMP2", "RIDER2", "RAMP3", "RIDER3", "RAMP4", "RIDER4",
                 "ARTWORK", "OVERLAY", "OVERLAY2", "OVERLAY4" }
-- the client's draw layer and sublevel for each
local DRAW = { OVERLAY2 = { "OVERLAY", 2 }, OVERLAY4 = { "OVERLAY", 4 },
               RAMP1 = { "ARTWORK", -8 }, RIDER1 = { "ARTWORK", -7 }, RAMP2 = { "ARTWORK", -6 }, RIDER2 = { "ARTWORK", -5 },
               RAMP3 = { "ARTWORK", -4 }, RIDER3 = { "ARTWORK", -3 }, RAMP4 = { "ARTWORK", -2 }, RIDER4 = { "ARTWORK", -1 } }
ns.SCREEN_LAYERS = LAYERS

function ns.NewScreen(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(ns.W, ns.H)
  f:SetClipsChildren(true)
  local black = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  black:SetAllPoints(f)
  black:SetColorTexture(0, 0, 0, 1)
  -- the drawing goes on a child, so the frame's clipping trims what crosses its edges
  local ink = CreateFrame("Frame", nil, f)
  ink:SetAllPoints(f)
  local s = setmetatable({ frame = f, ink = ink, pools = {}, used = {} }, Screen)
  for _, layer in ipairs(LAYERS) do s.pools[layer], s.used[layer] = {}, 0 end
  return s
end

-- The CRT look: scanlines and a vignette with round corners, on a frame above
-- everything the games draw. strength: "off", "soft" or "strong".
local CRT = {
  soft = { scan = 0.22, vignette = 0.75 },
  strong = { scan = 0.42, vignette = 1.0 },
}
function Screen:SetCRT(strength)
  local look = CRT[strength]
  if not look then
    if self.crt then self.crt:Hide() end
    return
  end
  if not self.crt then
    local glass = CreateFrame("Frame", nil, self.frame)
    glass:SetAllPoints(self.frame)
    glass:SetFrameLevel(self.ink:GetFrameLevel() + 2)
    local scan = glass:CreateTexture(nil, "OVERLAY", nil, 6)
    scan:SetAllPoints(glass)
    scan:SetTexture(ns.PATH .. "Art\\Scanlines", "REPEAT", "REPEAT", "NEAREST")
    -- the texture is 8 texel rows, two per NES pixel row: one bright, one dark
    scan:SetTexCoord(0, ns.W / 8, 0, ns.H * 2 / 8)
    scan:SetHorizTile(true)
    scan:SetVertTile(true)
    local vig = glass:CreateTexture(nil, "OVERLAY", nil, 7)
    vig:SetAllPoints(glass)
    vig:SetTexture(ns.PATH .. "Art\\Vignette")
    self.crt, self.scan, self.vig = glass, scan, vig
  end
  self.scan:SetAlpha(look.scan)
  self.vig:SetAlpha(look.vignette)
  self.crt:Show()
end

function Screen:Begin()
  for _, layer in ipairs(LAYERS) do self.used[layer] = 0 end
end

function Screen:End()
  for _, layer in ipairs(LAYERS) do
    local pool = self.pools[layer]
    for i = self.used[layer] + 1, #pool do
      if pool[i]:IsShown() then pool[i]:Hide() end
    end
  end
end

function Screen:tex(layer)
  local n = self.used[layer] + 1
  self.used[layer] = n
  local pool = self.pools[layer]
  local t = pool[n]
  if not t then
    local d = DRAW[layer]
    t = d and self.ink:CreateTexture(nil, d[1], nil, d[2]) or self.ink:CreateTexture(nil, layer)
    -- nearest filtering keeps the pixels square when scaled up
    t:SetTexture(SHEET, nil, nil, "NEAREST")
    pool[n] = t
  end
  t:Show()
  return t
end

-- Draws a sprite with its top left corner at x, y (screen pixels, y down).
function Screen:Sprite(name, x, y, layer, r, g, b, a)
  local s = ns.ATLAS[name]
  if not s then return end
  local t = self:tex(layer or "ARTWORK")
  local aw, ah = ns.ATLAS_W, ns.ATLAS_H
  t:SetTexCoord(s[1] / aw, (s[1] + s[3]) / aw, s[2] / ah, (s[2] + s[4]) / ah)
  t:SetSize(s[3], s[4])
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", self.ink, "TOPLEFT", floor(x + 0.5), -floor(y + 0.5))
  t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
  return t
end

-- Draws a sprite mirrored left to right (the far side of a street).
function Screen:SpriteFlip(name, x, y, layer)
  local t = self:Sprite(name, x, y, layer)
  if t then
    local s, aw, ah = ns.ATLAS[name], ns.ATLAS_W, ns.ATLAS_H
    t:SetTexCoord((s[1] + s[3]) / aw, s[1] / aw, s[2] / ah, (s[2] + s[4]) / ah)
  end
  return t
end

-- Draws a sprite centered on x, y.
function Screen:SpriteC(name, x, y, layer, r, g, b, a)
  local s = ns.ATLAS[name]
  if not s then return end
  return self:Sprite(name, x - s[3] / 2, y - s[4] / 2, layer, r, g, b, a)
end

function Screen:Rect(x, y, w, h, r, g, b, a, layer)
  local t = self:Sprite("pixel", x, y, layer or "OVERLAY", r, g, b, a)
  if t then t:SetSize(math.max(1, floor(w + 0.5)), math.max(1, floor(h + 0.5))) end
  return t
end

-- Pixel-font text, 6 pixels per letter (times k, for big titles).
-- align: "left" (default), "center", "right".
function Screen:Text(str, x, y, r, g, b, align, k)
  str = tostring(str):upper()
  k = k or 1
  local width = (#str * 6 - 1) * k
  if align == "center" then x = x - floor(width / 2)
  elseif align == "right" then x = x - width end
  for i = 1, #str do
    local ch = str:sub(i, i)
    if ch == "X" and str:sub(i - 1, i - 1) == " " and str:sub(i + 1, i + 1):match("%d") then ch = "x" end
    if ch ~= " " then
      local t = self:Sprite(("font_%02x"):format(ch:byte()), x + (i - 1) * 6 * k, y, "OVERLAY", r, g, b)
      if t and k ~= 1 then t:SetSize(5 * k, 7 * k) end
    end
  end
  return width
end

-- A number padded with zeros, like an arcade score counter.
function ns.Pad(n, digits)
  return ("%0" .. (digits or 6) .. "d"):format(math.floor(n))
end
