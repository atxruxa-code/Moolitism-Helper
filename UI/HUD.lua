-- Moo UI: the HUD
-- A heads-up display around your character, for keeping your eyes on the fight: tall health and
-- power bars either side of you, your target's health and cast above, combo points underneath.
-- It fades away when you're out of combat at full health, and comes back the moment it matters.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end
local function Call(fn, ...)
  if not fn then return nil end
  local ok, a, b, c, d, e = pcall(fn, ...)
  if ok then return a, b, c, d, e end
end

local H = M:NewModule("hud", {
  label = "Moo HUD",
  desc = "Health and power bars either side of your character, your target above, fading out when you're safe.",
  conflicts = {},
  defaults = { height = 190, width = 14, gap = 150, idleAlpha = 0, text = true },
})

local hud

local function VBar(parent, r, g, b)
  local opt = M:Opt("hud")
  local bar = M:StatusBar(parent, r, g, b)
  bar:SetOrientation("VERTICAL")
  bar:SetSize(opt.width, opt.height)
  M:Backdrop(bar)
  bar.text = M:Text(bar, 12, "TOP", 0, 0)
  bar.text:ClearAllPoints()
  bar.text:SetPoint("BOTTOM", bar, "TOP", 0, 4)
  return bar
end

local function Fill(bar, unit, getCur, getMax, withText)
  local cur, max = Call(getCur, unit), Call(getMax, unit)
  if cur == nil or max == nil then return end
  bar:SetMinMaxValues(0, max)
  bar:SetValue(cur)
  if not withText then bar.text:SetText("") return end
  local c, m = Plain(cur), Plain(max)
  if c and m and m > 0 then bar.text:SetText(math.floor(c / m * 100 + 0.5) .. "%")
  elseif not (UnitHealthPercent and getCur == UnitHealth and pcall(function()
    bar.text:SetFormattedText("%d%%", UnitHealthPercent(unit, true, CurveConstants and CurveConstants.ScaleTo100))
  end)) then bar.text:SetText("") end
end

-- should the HUD be showing right now?
local function Wanted()
  if InCombatLockdown() then return true end
  if Plain(Call(UnitExists, "target")) and Plain(Call(UnitCanAttack, "player", "target")) then return true end
  local cur, max = Plain(Call(UnitHealth, "player")), Plain(Call(UnitHealthMax, "player"))
  if cur and max and max > 0 and cur < max then return true end
  return false
end

function H:Update()
  if not hud then return end
  local opt = M:Opt("hud")
  Fill(hud.health, "player", UnitHealth, UnitHealthMax, opt.text)
  local r, g, b = M.UF:HealthColor("player")
  hud.health:SetStatusBarColor(r, g, b)
  Fill(hud.power, "player", UnitPower, UnitPowerMax, opt.text)
  hud.power:SetStatusBarColor(M.UF:PowerColor("player"))
  local hasTarget = Plain(Call(UnitExists, "target"))
  hud.target:SetShown(hasTarget and true or false)
  if hasTarget then
    local cur, max = Call(UnitHealth, "target"), Call(UnitHealthMax, "target")
    if cur ~= nil and max ~= nil then hud.target:SetMinMaxValues(0, max) hud.target:SetValue(cur) end
    hud.target:SetStatusBarColor(M.UF:HealthColor("target"))
    local name = Call(UnitName, "target")
    if name ~= nil then pcall(hud.target.name.SetText, hud.target.name, name) end
  end
  hud.want = Wanted()
end

function H:Enable()
  local opt = M:Opt("hud")
  hud = CreateFrame("Frame", "MooUIHUD", UIParent)
  hud:SetSize(opt.gap * 2 + opt.width * 2, opt.height + 60)
  hud:SetFrameStrata("LOW")
  M:Mover(hud, "hud", "Moo HUD", { "CENTER", UIParent, "CENTER", 0, -20 })
  hud.health = VBar(hud, 0.3, 0.8, 0.3)
  hud.health:SetPoint("LEFT", hud, "LEFT", 0, -10)
  hud.power = VBar(hud, 0.31, 0.45, 0.85)
  hud.power:SetPoint("RIGHT", hud, "RIGHT", 0, -10)
  hud.target = M:StatusBar(hud, 0.8, 0.2, 0.2)
  hud.target:SetSize(opt.gap * 1.2, 8)
  hud.target:SetPoint("TOP", hud, "TOP", 0, 0)
  M:Backdrop(hud.target)
  hud.target.name = M:Text(hud.target, 12, "BOTTOM", 0, 0)
  hud.target.name:ClearAllPoints()
  hud.target.name:SetPoint("BOTTOM", hud.target, "TOP", 0, 3)
  hud:SetAlpha(0)
  hud.alpha = 0
  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do pcall(ev.RegisterEvent, ev, e) end
  for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do
    pcall(ev.RegisterUnitEvent, ev, e, "player", "target")
  end
  ev:SetScript("OnEvent", M:Safe("hud", function() H:Update() end))
  -- smooth fade in and out
  hud:SetScript("OnUpdate", M:Safe("hud fade", function(self, elapsed)
    local goal = self.want and 1 or opt.idleAlpha
    if self.alpha ~= goal then
      local step = elapsed * 4
      self.alpha = self.alpha < goal and math.min(goal, self.alpha + step) or math.max(goal, self.alpha - step)
      self:SetAlpha(self.alpha)
    end
  end))
  self:Update()
end
