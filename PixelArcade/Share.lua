--[[
Pixel Arcade: sharing high scores with guild and party.
Copyright (C) 2026 Zudryx. GPL-3.0-or-later; see Core.lua.

Copies of the arcade in your guild or group trade their best scores in the
background with the game's own addon messages, so everyone sees a shared
table. Nothing leaves the game, and only what the arcade itself sends is
read: one short line per score, with the sender's own name. The arcade stays
quiet in combat and in instances, sends at most a few lines at a time, and
/pixel share off stops it altogether.

A message is "S|<game>|<score>|<stage>" (a score) or "R" (asking the others
to send theirs).
]]

local _, ns = ...
local PREFIX = "PixelArcade"
local SEND_GAP = 20        -- seconds between our own sends
local REPLY_GAP = 60       -- answer someone's request at most this often
local SENT = 3             -- best scores sent per game

local S = { lastSend = -999, lastReply = -999 }
ns.Share = S

local function now() return GetTime and GetTime() or 0 end

-- where to send: the guild, and the group we are in
function S.Channels()
  local out = {}
  if IsInGuild and IsInGuild() then out[#out + 1] = "GUILD" end
  if IsInGroup and IsInGroup() then
    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE or 2) and not IsInGroup(LE_PARTY_CATEGORY_HOME or 1) then
      out[#out + 1] = "INSTANCE_CHAT"
    elseif IsInRaid and IsInRaid() then
      out[#out + 1] = "RAID"
    else
      out[#out + 1] = "PARTY"
    end
  end
  return out
end

-- quiet in combat and inside instances, where addon messages are limited
function S.Quiet()
  if not ns.db or not ns.db.share then return true end
  if InCombatLockdown and InCombatLockdown() then return true end
  if IsInInstance then
    local inside = IsInInstance()
    if inside then return true end
  end
  return not (C_ChatInfo and C_ChatInfo.SendAddonMessage)
end

local function send(text, channel)
  return pcall(C_ChatInfo.SendAddonMessage, PREFIX, text, channel)
end

-- Sends this account's best few scores for every game.
function S.SendScores(force)
  if S.Quiet() then return 0 end
  if not force and now() - S.lastSend < SEND_GAP then return 0 end
  S.lastSend = now()
  local n = 0
  for _, channel in ipairs(S.Channels()) do
    for _, def in ipairs(ns.games) do
      for i, e in ipairs(ns.Scores(def.id)) do
        if i > SENT then break end
        -- only scores set by this character carry its name
        if (e.name or ns.PlayerName()) == ns.PlayerName() then
          if send(("S|%s|%d|%d"):format(def.id, e.score, e.extra or 0), channel) then n = n + 1 end
        end
      end
    end
  end
  return n
end

function S.Request()
  if S.Quiet() then return 0 end
  local n = 0
  for _, channel in ipairs(S.Channels()) do
    if send("R", channel) then n = n + 1 end
  end
  return n
end

-- A line from another copy of the arcade.
function S.Receive(text, channel, sender)
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  if not sender:find("-", 1, true) and GetNormalizedRealmName then
    sender = sender .. "-" .. (GetNormalizedRealmName() or "")
  end
  if sender == ns.PlayerName() then return end          -- our own, echoed back
  if text == "R" then
    if now() - S.lastReply >= REPLY_GAP then
      S.lastReply = now()
      S.SendScores(true)
    end
    return
  end
  local id, score, stage = text:match("^S|(%w+)|(%d+)|(%d+)$")
  if id and ns.games[id] then
    return ns.AddShared(id, sender, tonumber(score), tonumber(stage))
  end
end

-- a new score on this account goes out on the next chance
ns.OnNewScore = function() S.SendScores() end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
  if event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(PREFIX) end
    -- ask once the login rush is over
    if C_Timer then C_Timer.After(15, function() S.Request(); S.SendScores(true) end) end
  elseif event == "CHAT_MSG_ADDON" and prefix == PREFIX then
    S.Receive(text, channel, sender)
  elseif event == "GROUP_ROSTER_UPDATE" then
    S.SendScores()
  end
end)
