-- Moo UI: raid frames
-- A compact grid for raids: one column per group, class-colored health, names, dead and offline
-- marks, a colored border when someone has a debuff you can remove, and faded frames for people
-- out of range. Built on the game's secure group header, so clicking targets in combat.

local _, ns = ...
local M = ns.UI
local UF = M.UF
local Plain, Call = UF.Plain, UF.Call

local RF = M:NewModule("raidframes", {
  label = "Raid frames",
  desc = "A compact class-colored raid grid with debuff highlights and range fading.",
  conflicts = { "Grid2", "Cell", "VuhDo", "HealBot", "ElvUI", "Plexus" },
  defaults = { width = 82, height = 38, hideBlizzard = true },
})

local buttons = {} -- every styled button
local byUnit = {}

local DISPEL = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }

local function Unit(b) local u = b:GetAttribute("unit") if type(u) == "string" then return u end end

local function Update(b)
  local u = Unit(b)
  if not u or not Plain(Call(UnitExists, u)) then return end
  local cur, max = Call(UnitHealth, u), Call(UnitHealthMax, u)
  if cur ~= nil and max ~= nil then
    b.health:SetMinMaxValues(0, max)
    b.health:SetValue(cur)
  end
  b.health:SetStatusBarColor(UF:HealthColor(u))
  local name = Call(UnitName, u)
  if name ~= nil then
    if M.IsSecret(name) then pcall(b.name.SetText, b.name, name) else b.name:SetText(name:sub(1, 10)) end
  end
  local status = ""
  if Plain(Call(UnitIsConnected, u)) == false then status = "Offline"
  elseif Plain(Call(UnitIsGhost, u)) then status = "Ghost"
  elseif Plain(Call(UnitIsDead, u)) then status = "Dead" end
  b.status:SetText(status)
  -- a debuff you can remove
  local color
  local GetAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if GetAura then
    local aura = Call(GetAura, u, 1, "HARMFUL|RAID")
    local kind = aura and Plain(aura.dispelName)
    color = kind and DISPEL[kind]
  end
  if color then M:SetBorderColor(b, color[1], color[2], color[3], 1)
  elseif Plain(Call(UnitIsUnit, u, "target")) then local c = M:Colors().accent M:SetBorderColor(b, c[1], c[2], c[3], 1)
  else local c = M:Colors().border M:SetBorderColor(b, c[1], c[2], c[3], c[4]) end
end

local function Range(b)
  local u = Unit(b)
  if not u then return end
  local inRange, checked = Call(UnitInRange, u)
  if M.IsSecret(inRange) then
    if b.SetAlphaFromBoolean then pcall(b.SetAlphaFromBoolean, b, inRange, 1, 0.45) end
    return
  end
  if checked == false or inRange == nil then b:SetAlpha(1) else b:SetAlpha(inRange and 1 or 0.45) end
end

local function Style(b)
  if b.mooStyled then return end
  b.mooStyled = true
  local opt = M:Opt("raidframes")
  if not InCombatLockdown() then
    b:SetSize(opt.width, opt.height)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("*type1", "target")
    b:SetAttribute("*type2", "togglemenu")
  end
  M:Backdrop(b)
  b.health = M:StatusBar(b)
  b.health:SetPoint("TOPLEFT", 1, -1)
  b.health:SetPoint("BOTTOMRIGHT", -1, 1)
  b.name = M:Text(b.health, 11, "CENTER", 0, 5)
  b.status = M:Text(b.health, 10, "CENTER", 0, -8)
  b.status:SetTextColor(1, 0.35, 0.35)
  b:HookScript("OnAttributeChanged", function(self, key)
    if key == "unit" then RF:Index() Update(self) end
  end)
  b:HookScript("OnShow", function(self) Update(self) end)
  buttons[#buttons + 1] = b
end

function RF:Index()
  wipe(byUnit)
  for _, b in ipairs(buttons) do
    local u = Unit(b)
    if u then byUnit[u] = b end
  end
end

function RF:Collect()
  local header = self.header
  if not header then return end
  for _, child in ipairs({ header:GetChildren() }) do Style(child) end
  self:Index()
end

function RF:Enable()
  local opt = M:Opt("raidframes")
  local header = CreateFrame("Frame", "MooUIRaid", UIParent, "SecureGroupHeaderTemplate")
  header:SetAttribute("template", "SecureUnitButtonTemplate")
  header:SetAttribute("showRaid", true)
  header:SetAttribute("showParty", false)
  header:SetAttribute("showPlayer", true)
  header:SetAttribute("showSolo", false)
  header:SetAttribute("groupBy", "GROUP")
  header:SetAttribute("groupingOrder", "1,2,3,4,5,6,7,8")
  header:SetAttribute("maxColumns", 8)
  header:SetAttribute("unitsPerColumn", 5)
  header:SetAttribute("columnSpacing", 4)
  header:SetAttribute("columnAnchorPoint", "LEFT")
  header:SetAttribute("point", "TOP")
  header:SetAttribute("yOffset", -4)
  header:SetAttribute("initialConfigFunction", ([[
    self:SetWidth(%d)
    self:SetHeight(%d)
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "togglemenu")
  ]]):format(opt.width, opt.height))
  header:SetSize(8 * (opt.width + 4), 5 * (opt.height + 4))
  RegisterStateDriver(header, "visibility", "[group:raid] show; hide")
  self.header = header
  M:Mover(header, "raid", "Raid frames", { "TOPLEFT", UIParent, "TOPLEFT", 24, -240 })
  if opt.hideBlizzard then
    local container = M.Child(_G, "CompactRaidFrameContainer")
    if container then M:Kill(container) end
  end
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_AURA", "UNIT_NAME_UPDATE",
    "GROUP_ROSTER_UPDATE", "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", M:Safe("raid frames", function(_, event, unit)
    if event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_TARGET_CHANGED" then
      RF:Collect()
      for _, b in ipairs(buttons) do Update(b) end
      return
    end
    local b = unit and byUnit[unit]
    if b then Update(b) end
  end))
  local acc = 0
  ev:SetScript("OnUpdate", M:Safe("raid range", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.4 then return end
    acc = 0
    if not header:IsVisible() then return end
    RF:Collect()
    for _, b in ipairs(buttons) do if b:IsVisible() then Range(b) end end
  end))
end
