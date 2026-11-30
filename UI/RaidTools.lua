-- Moo UI: raid tools
-- Timer bars (pull, break, custom), a fight clock during boss encounters, kill times, and a
-- marker bar for group leaders: target marks, world marks, ready check and a pull button.
--   /mpull [seconds]    pull timer for the group (the game's own countdown when you lead)
--   /mbreak [minutes]   break timer for the group
--   /mtimer <seconds> <label>   a timer bar just for you

local _, ns = ...
local M = ns.UI

local RT = M:NewModule("raidtools", {
  label = "Raid tools",
  desc = "Pull and break timers shared with your group, timer bars, a boss fight clock and a marker bar for leaders.",
  conflicts = {},
  defaults = { markers = true, fightClock = true, sound = true },
})

---------------------------------------------------------------------------
-- Timer bars
---------------------------------------------------------------------------

local anchor
local bars = {}

local function Arrange()
  table.sort(bars, function(a, b) return a.endsAt < b.endsAt end)
  for i, bar in ipairs(bars) do
    bar:ClearAllPoints()
    bar:SetPoint("TOP", anchor, "TOP", 0, -(i - 1) * 24)
  end
end

local function FreeBar()
  for _, b in ipairs(RT.pool or {}) do if not b.inUse then return b end end
  local b = M:StatusBar(anchor, 0.85, 0.7, 0.44)
  b:SetSize(220, 20)
  M:Backdrop(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(20, 20)
  b.icon:SetPoint("RIGHT", b, "LEFT", -3, 0)
  M:CropIcon(b.icon)
  b.label = M:Text(b, 11, "LEFT", 4, 0)
  b.time = M:Text(b, 11, "RIGHT", -4, 0)
  b:SetScript("OnUpdate", M:Safe("timer bar", function(self)
    local left = self.endsAt - GetTime()
    if left <= 0 then RT:StopBar(self.key, true) return end
    self:SetValue(left)
    self.time:SetText(left >= 60 and ("%d:%02d"):format(left / 60, left % 60) or ("%.1f"):format(left))
    if left <= 5 and self.countdown and math.ceil(left) ~= self.lastCount then
      self.lastCount = math.ceil(left)
      if RT.opt.sound and PlaySound and SOUNDKIT and SOUNDKIT.UI_COUNTDOWN_TIMER then pcall(PlaySound, SOUNDKIT.UI_COUNTDOWN_TIMER) end
    end
  end))
  RT.pool = RT.pool or {}
  table.insert(RT.pool, b)
  return b
end

-- key: one bar per key (starting it again restarts it)
function RT:StartBar(key, label, seconds, color, icon, countdown)
  if type(seconds) ~= "number" or seconds <= 0 then self:StopBar(key) return end
  self:StopBar(key)
  local b = FreeBar()
  b.inUse, b.key, b.endsAt, b.countdown, b.lastCount = true, key, GetTime() + seconds, countdown, nil
  b:SetMinMaxValues(0, seconds)
  b:SetValue(seconds)
  b.label:SetText(label)
  local c = color or M:Colors().accent
  b:SetStatusBarColor(c[1], c[2], c[3])
  b.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_PocketWatch_01")
  b:Show()
  bars[#bars + 1] = b
  Arrange()
  return b
end

function RT:StopBar(key, finished)
  for i, b in ipairs(bars) do
    if b.key == key then
      table.remove(bars, i)
      b.inUse = false
      b:Hide()
      if finished and b.onDone then pcall(b.onDone) end
      b.onDone = nil
      Arrange()
      return true
    end
  end
  return false
end

function RT:HasBar(key) for _, b in ipairs(bars) do if b.key == key then return true end end return false end

---------------------------------------------------------------------------
-- Pull and break timers, shared with the group
---------------------------------------------------------------------------

local function Leads() return UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") end

function RT:Pull(seconds, from)
  seconds = math.floor(tonumber(seconds) or 10)
  if seconds < 0 or seconds > 60 then
    if not from then ns:Print("Moo UI: a pull timer is 1 to 60 seconds (0 cancels).") end
    return
  end
  if seconds == 0 then
    self:StopBar("pull")
    if not from then ns:Print("Pull timer cancelled.") end
  else
    local b = self:StartBar("pull", "Pull" .. (from and (" (" .. from .. ")") or ""), seconds, { 0.85, 0.25, 0.2 },
      "Interface\\Icons\\Ability_Warrior_Charge", true)
    if b then b.onDone = function() if RT.opt.sound and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING) end end end
  end
  if from then return end
  -- share it: the game's own countdown when you lead, and our timer for other Moo copies
  if IsInGroup() then
    if Leads() and C_PartyInfo and C_PartyInfo.DoCountdown and seconds > 0 then pcall(C_PartyInfo.DoCountdown, seconds) end
    ns:SendPeerMessage(("TIMER~pull~%d"):format(seconds), ns:GroupChannel())
  end
end

function RT:Break(minutes, from)
  minutes = tonumber(minutes) or 5
  if minutes < 0 or minutes > 60 then
    if not from then ns:Print("Moo UI: a break is up to 60 minutes (0 cancels).") end
    return
  end
  local seconds = math.floor(minutes * 60)
  if seconds == 0 then self:StopBar("break") else
    local b = self:StartBar("break", "Break" .. (from and (" (" .. from .. ")") or ""), seconds, { 0.3, 0.65, 0.9 },
      "Interface\\Icons\\INV_Drink_05")
    if b then b.onDone = function() ns:Print("|cffffd100Break's over. Moo back to work.|r") end end
  end
  if not from and IsInGroup() then ns:SendPeerMessage(("TIMER~break~%d"):format(seconds), ns:GroupChannel()) end
end

-- from Peers.lua: only the group's leader or assistants can start timers for everyone
function M:OnPeerTimer(name, what, seconds)
  if not RT.active then return end
  local unit
  for i = 1, GetNumGroupMembers() do
    local u = IsInRaid() and ("raid" .. i) or ("party" .. i)
    if UnitName(u) == name then unit = u break end
  end
  if not unit or not (UnitIsGroupLeader(unit) or UnitIsGroupAssistant(unit) or not IsInRaid()) then return end
  if what == "pull" then RT:Pull(seconds, name) else RT:Break(seconds / 60, name) end
end

---------------------------------------------------------------------------
-- The fight clock and kill times
---------------------------------------------------------------------------

local fight
local function FightClock()
  local f = CreateFrame("Frame", "MooUIFightClock", UIParent)
  f:SetSize(150, 22)
  M:Backdrop(f)
  f.text = M:Text(f, 12, "CENTER", 0, 0)
  f:Hide()
  M:Mover(f, "fightclock", "Fight clock", { "TOP", UIParent, "TOP", 0, -120 })
  f:SetScript("OnUpdate", M:Safe("fight clock", function(self)
    local t = GetTime() - self.started
    self.text:SetText(("%s  %d:%02d"):format(self.name or "Fight", t / 60, t % 60))
  end))
  return f
end

local function EncounterStart(_, name)
  RT:StopBar("pull")
  if not fight then return end
  fight.name, fight.started = type(name) == "string" and not M.IsSecret(name) and name or "Boss", GetTime()
  fight:Show()
end

local function EncounterEnd(_, name, _, _, success)
  if not fight or not fight:IsShown() then return end
  local t = GetTime() - fight.started
  fight:Hide()
  local boss = fight.name
  if success == 1 then
    ns:Print(("|cff40ff40%s down in %d:%02d.|r Victory moo!"):format(boss, t / 60, t % 60))
    local best = M:Opt("raidtools")
    best.kills = type(best.kills) == "table" and best.kills or {}
    local prev = best.kills[boss]
    if not prev or t < prev then
      best.kills[boss] = t
      if prev then ns:Print(("New best on %s (was %d:%02d)."):format(boss, prev / 60, prev % 60)) end
    end
  else
    ns:Print(("%s wipe after %d:%02d. The herd regroups."):format(boss, t / 60, t % 60))
  end
end

---------------------------------------------------------------------------
-- The marker bar (leaders and assistants)
---------------------------------------------------------------------------

local function MarkerBar()
  local bar = CreateFrame("Frame", "MooUIMarkers", UIParent, "SecureHandlerStateTemplate")
  bar:SetSize(8 * 24 + 3 * 46 + 4, 26)
  M:Backdrop(bar)
  M:Mover(bar, "markers", "Marker bar", { "TOP", UIParent, "TOP", 0, -30 })
  -- in a group only (the game decides marking rights)
  RegisterStateDriver(bar, "visibility", "[group] show; hide")
  for i = 1, 8 do
    -- left-click marks your target; right-click places the world marker (a secure macro)
    local b = CreateFrame("Button", "MooUIMarker" .. i, bar, "SecureActionButtonTemplate")
    b:SetSize(22, 22)
    b:SetPoint("LEFT", 2 + (i - 1) * 24, 0)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "/tm " .. i)
    b:SetAttribute("type2", "macro")
    b:SetAttribute("macrotext2", "/wm " .. i)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    if SetRaidTargetIconTexture then SetRaidTargetIconTexture(icon, i) end
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText("Left-click: mark your target\nRight-click: place a world marker", 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local function Action(i, label, macro1, macro2, tip)
    local b = CreateFrame("Button", "MooUIMarkerAction" .. i, bar, "SecureActionButtonTemplate")
    b:SetSize(44, 22)
    b:SetPoint("LEFT", 2 + 8 * 24 + (i - 1) * 46, 0)
    b:RegisterForClicks("AnyUp", "AnyDown")
    M:Backdrop(b)
    b.text = M:Text(b, 10, "CENTER", 0, 0)
    b.text:SetText(label)
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", macro1)
    if macro2 then b:SetAttribute("type2", "macro") b:SetAttribute("macrotext2", macro2) end
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText(tip, 1, 1, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  Action(1, "Clear", "/tm 0", "/cwm all", "Left-click: clear your target's mark\nRight-click: clear world markers")
  Action(2, "Ready", "/readycheck", nil, "Ready check")
  Action(3, "Pull", "/mpull 10", "/mpull 0", "Left-click: 10 second pull timer\nRight-click: cancel it")
  return bar
end

function RT:Enable()
  self.opt = M:Opt("raidtools")
  anchor = CreateFrame("Frame", "MooUITimers", UIParent)
  anchor:SetSize(220, 20)
  M:Mover(anchor, "timers", "Timer bars", { "TOP", UIParent, "TOP", 140, -180 })
  if self.opt.fightClock then fight = FightClock() end
  if self.opt.markers then MarkerBar() end
  ns:On("ENCOUNTER_START", function(...) EncounterStart(...) end)
  ns:On("ENCOUNTER_END", function(...) EncounterEnd(...) end)
  -- the game's own countdown from another leader shows as our bar too
  ns:On("START_PLAYER_COUNTDOWN", function(_, total)
    if type(total) == "number" and not M.IsSecret(total) and total > 0 and not RT:HasBar("pull") then
      RT:StartBar("pull", "Pull", total, { 0.85, 0.25, 0.2 }, "Interface\\Icons\\Ability_Warrior_Charge", true)
    end
  end)
  ns:On("CANCEL_PLAYER_COUNTDOWN", function() RT:StopBar("pull") end)
  SLASH_MOOPULL1, SLASH_MOOPULL2 = "/mpull", "/moopull"
  SlashCmdList.MOOPULL = function(msg) RT:Pull(tonumber(msg) or 10) end
  SLASH_MOOBREAK1 = "/mbreak"
  SlashCmdList.MOOBREAK = function(msg) RT:Break(tonumber(msg) or 5) end
  SLASH_MOOTIMER1 = "/mtimer"
  SlashCmdList.MOOTIMER = function(msg)
    local seconds, label = (msg or ""):match("^(%d+)%s*(.*)$")
    seconds = tonumber(seconds)
    if not seconds then ns:Print("Usage: /mtimer <seconds> <label>") return end
    RT:StartBar("custom:" .. (label ~= "" and label or "Timer"), label ~= "" and label or "Timer", math.min(seconds, 7200))
  end
end
