-- Moo UI: nameplates
-- Slim flat plates drawn over the game's own: class/reaction colored health, name, level, a cast
-- bar with interrupt coloring, raid marks, a highlight on your target, and threat colors when
-- you're tanking. Plates the client protects (friendly plates in dungeons) are left alone.

local _, ns = ...
local M = ns.UI
local UF = M.UF
local Plain, Call = UF.Plain, UF.Call

local NP = M:NewModule("nameplates", {
  label = "Nameplates",
  desc = "Flat class-colored plates with cast bars, target highlight and tank threat colors.",
  conflicts = { "Plater", "KuiNameplates", "TidyPlates_ThreatPlates", "ElvUI", "Platynator" },
  defaults = { width = 130, height = 11, threat = true, percent = true },
})

local plates = {} -- unit -> our overlay

local function Overlay(plate)
  if plate.moo then return plate.moo end
  local opt = M:Opt("nameplates")
  local o = CreateFrame("Frame", nil, plate)
  o:SetSize(opt.width, opt.height)
  o:SetPoint("CENTER", plate, "CENTER", 0, 0)
  o:SetFrameLevel((plate:GetFrameLevel() or 0) + 5)
  local hp = M:StatusBar(o)
  hp:SetAllPoints()
  M:Backdrop(hp)
  o.health = hp
  o.name = M:Text(o, 10, "BOTTOM", 0, 0)
  o.name:ClearAllPoints()
  o.name:SetPoint("BOTTOM", o, "TOP", 0, 3)
  o.name:SetWidth(opt.width + 40)
  o.name:SetWordWrap(false)
  o.level = M:Text(o, 9, "LEFT", 0, 0)
  o.level:ClearAllPoints()
  o.level:SetPoint("RIGHT", o, "LEFT", -3, 0)
  o.pct = M:Text(hp, 9, "RIGHT", -2, 0)
  o.raid = o:CreateTexture(nil, "OVERLAY")
  o.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
  o.raid:SetSize(18, 18)
  o.raid:SetPoint("BOTTOM", o.name, "TOP", 0, 2)
  o.raid:Hide()
  -- the cast bar
  o.unit = "none"
  local cb = UF.Cast.New(o, opt.width, 9)
  cb:ClearAllPoints()
  cb:SetPoint("TOP", o, "BOTTOM", 0, -3)
  cb.icon:SetSize(9 + 11, 9 + 11)
  cb.icon:ClearAllPoints()
  cb.icon:SetPoint("TOPRIGHT", o, "TOPLEFT", -3, 0)
  M:Font(cb.text, 9)
  M:Font(cb.time, 9)
  cb:SetScript("OnUpdate", M:Safe("nameplate cast", UF.Cast.Update))
  o.castbar = cb
  plate.moo = o
  return o
end

local function HideBlizzard(plate)
  local uf = M.Child(plate, "UnitFrame")
  if not uf or uf:IsForbidden() then return end
  uf:SetAlpha(0)
  if not uf.mooHooked then
    uf.mooHooked = true
    -- the client sets the alpha again on some updates: keep it hidden while our plate is up
    hooksecurefunc(uf, "SetAlpha", function(self, a)
      if self.mooHiding or M.IsSecret(a) then return end
      if a ~= 0 and plate.moo and plate.moo:IsShown() then
        self.mooHiding = true
        self:SetAlpha(0)
        self.mooHiding = false
      end
    end)
  end
end

local function UpdateHealth(o)
  local u = o.unit
  local cur, max = Call(UnitHealth, u), Call(UnitHealthMax, u)
  if cur == nil or max == nil then return end
  o.health:SetMinMaxValues(0, max)
  o.health:SetValue(cur)
  local r, g, b = UF:HealthColor(u)
  local opt = M:Opt("nameplates")
  if opt.threat and Plain(Call(UnitCanAttack, "player", u)) then
    local status = Plain(Call(UnitThreatSituation, "player", u))
    local role = UnitGroupRolesAssigned and Plain(Call(UnitGroupRolesAssigned, "player"))
    if status then
      if role == "TANK" then
        if status >= 3 then r, g, b = 0.2, 0.75, 0.3 elseif status >= 1 then r, g, b = 0.95, 0.6, 0.1 else r, g, b = 0.9, 0.15, 0.1 end
      elseif status >= 2 then
        r, g, b = 0.9, 0.15, 0.1
      end
    end
  end
  o.health:SetStatusBarColor(r, g, b)
  if opt.percent then
    local c, m = Plain(cur), Plain(max)
    if c and m and m > 0 then
      o.pct:SetText(c < m and (math.floor(c / m * 100 + 0.5) .. "%") or "")
    elseif not (UnitHealthPercent and pcall(function()
      o.pct:SetFormattedText("%d%%", UnitHealthPercent(u, true, CurveConstants and CurveConstants.ScaleTo100))
    end)) then
      o.pct:SetText("")
    end
  else
    o.pct:SetText("")
  end
end

local function UpdateName(o)
  local u = o.unit
  local name = Call(UnitName, u)
  if name ~= nil then pcall(o.name.SetText, o.name, name) end
  local level = Plain(Call(UnitLevel, u))
  if level and level > 0 then
    o.level:SetText(level)
    local c = GetCreatureDifficultyColor and Call(GetCreatureDifficultyColor, level)
    if c then o.level:SetTextColor(c.r, c.g, c.b) end
  elseif level then
    o.level:SetText("??")
    o.level:SetTextColor(1, 0.2, 0.2)
  else
    o.level:SetText("")
  end
  local index = Plain(Call(GetRaidTargetIndex, u))
  if index and SetRaidTargetIconTexture then SetRaidTargetIconTexture(o.raid, index) o.raid:Show() else o.raid:Hide() end
end

local function UpdateTarget(o)
  local isTarget = Plain(Call(UnitIsUnit, o.unit, "target"))
  if isTarget then
    local c = M:Colors().accent
    M:SetBorderColor(o.health, c[1], c[2], c[3], 1)
    o:SetScale(1.12)
    o:SetFrameLevel((o:GetParent():GetFrameLevel() or 0) + 20)
  else
    local c = M:Colors().border
    M:SetBorderColor(o.health, c[1], c[2], c[3], c[4])
    o:SetScale(1)
    o:SetFrameLevel((o:GetParent():GetFrameLevel() or 0) + 5)
  end
end

local function Added(unit)
  local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit(unit)
  if not plate or plate:IsForbidden() then return end
  local o = Overlay(plate)
  o.unit = unit
  o.castbar.unit = unit
  plates[unit] = o
  HideBlizzard(plate)
  o:Show()
  UpdateHealth(o)
  UpdateName(o)
  UpdateTarget(o)
  UF.Cast.Refresh(o.castbar)
end

local function Removed(unit)
  local o = plates[unit]
  if not o then return end
  plates[unit] = nil
  o:Hide()
  o.castbar:Hide()
  o.unit = "none"
  o.castbar.unit = "none"
  local uf = M.Child(o:GetParent(), "UnitFrame")
  if uf and not uf:IsForbidden() then uf.mooHiding = true uf:SetAlpha(1) uf.mooHiding = false end
end

local HEALTH = { UNIT_HEALTH = true, UNIT_MAXHEALTH = true, UNIT_THREAT_LIST_UPDATE = true, UNIT_THREAT_SITUATION_UPDATE = true, UNIT_FACTION = true, UNIT_FLAGS = true }
local NAME = { UNIT_NAME_UPDATE = true, UNIT_LEVEL = true }

function NP:Enable()
  local ev = CreateFrame("Frame")
  local events = { "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED", "RAID_TARGET_UPDATE" }
  for e in pairs(HEALTH) do events[#events + 1] = e end
  for e in pairs(NAME) do events[#events + 1] = e end
  for e in pairs(UF.Cast.EVENTS) do events[#events + 1] = e end
  for _, e in ipairs(events) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", M:Safe("nameplates", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then Added(unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then Removed(unit)
    elseif event == "PLAYER_TARGET_CHANGED" then for _, o in pairs(plates) do UpdateTarget(o) end
    elseif event == "RAID_TARGET_UPDATE" then for _, o in pairs(plates) do UpdateName(o) end
    else
      local o = plates[unit]
      if not o then return end
      if HEALTH[event] then UpdateHealth(o)
      elseif NAME[event] then UpdateName(o)
      else UF.Cast.Event(o.castbar, event) end
    end
  end))
  -- plates already on screen (after a /reload)
  if C_NamePlate and C_NamePlate.GetNamePlates then
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
      local unit = plate.namePlateUnitToken or (M.Child(plate, "UnitFrame") and plate.UnitFrame.unit)
      if unit then Added(unit) end
    end
  end
end
