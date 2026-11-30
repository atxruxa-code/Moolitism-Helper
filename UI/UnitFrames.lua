-- Moo UI: unit frames
-- Flat, class-colored frames for you, your target, its target, your focus, your pet, your party
-- and bosses, with cast bars, auras and combo points. They're secure unit buttons: left-click
-- targets, right-click opens the unit menu, and they work in combat.
--
-- Health and power can be secret values in combat: they go straight into the bars, and text
-- uses the client's own secret-aware helpers (or is left out) instead of doing sums.

local _, ns = ...
local M = ns.UI
local IsSecret = M.IsSecret

local UF = M:NewModule("unitframes", {
  label = "Unit frames",
  desc = "Your frame, target, target of target, focus, pet, party and bosses, with cast bars and auras.",
  conflicts = { "ElvUI", "ShadowedUnitFrames", "PitBull4", "SUF", "Grid2", "Cell", "UnhaltedUnitFrames" },
  defaults = { party = true, boss = true, castbars = true, auras = true, healthText = true, classColor = true, comboPoints = true, portraits = true },
})
M.UF = UF
UF.frames = {}

-- a value we can safely use in Lua logic, or nil when the client keeps it secret
local function Plain(v) if v == nil or IsSecret(v) then return nil end return v end
local function Call(fn, ...)
  if not fn then return nil end
  local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
  if ok then return a, b, c, d, e, f, g, h, i, j end
end

function UF.Short(n)
  if type(n) ~= "number" then return "" end
  if n >= 1e9 then return ("%.1fb"):format(n / 1e9) end
  if n >= 1e6 then return ("%.1fm"):format(n / 1e6) end
  if n >= 1e4 then return ("%.0fk"):format(n / 1e3) end
  if n >= 1e3 then return ("%.1fk"):format(n / 1e3) end
  return tostring(math.floor(n + 0.5))
end
local Short = UF.Short

---------------------------------------------------------------------------
-- Colors
---------------------------------------------------------------------------

local REACTION = {
  [1] = { 0.78, 0.25, 0.25 }, [2] = { 0.78, 0.25, 0.25 }, [3] = { 0.75, 0.27, 0 },
  [4] = { 0.85, 0.77, 0.36 }, [5] = { 0.29, 0.67, 0.30 }, [6] = { 0.29, 0.67, 0.30 },
  [7] = { 0.29, 0.67, 0.30 }, [8] = { 0.29, 0.67, 0.30 },
}
local POWER = {
  MANA = { 0.31, 0.45, 0.85 }, RAGE = { 0.78, 0.25, 0.25 }, FOCUS = { 0.71, 0.43, 0.27 },
  ENERGY = { 0.65, 0.63, 0.35 }, RUNIC_POWER = { 0, 0.82, 1 }, HAPPINESS = { 0, 1, 1 },
}

function UF:HealthColor(u)
  local opt = M:Opt("unitframes")
  if Plain(UnitIsTapDenied and Call(UnitIsTapDenied, u)) then return 0.55, 0.55, 0.55 end
  if Plain(Call(UnitIsPlayer, u)) and opt.classColor then
    local _, class = Call(UnitClass, u)
    class = Plain(class)
    if class then return M:ClassColor(class) end
  end
  local reaction = Plain(Call(UnitReaction, u, "player"))
  local c = reaction and REACTION[reaction]
  if c then return c[1], c[2], c[3] end
  return 0.29, 0.67, 0.30
end

function UF:PowerColor(u)
  local _, token = Call(UnitPowerType, u)
  token = Plain(token)
  local c = token and ((PowerBarColor and PowerBarColor[token]) or POWER[token])
  if c then return c.r or c[1], c.g or c[2], c.b or c[3] end
  return 0.31, 0.45, 0.85
end

---------------------------------------------------------------------------
-- Elements
---------------------------------------------------------------------------

local function UpdateHealth(f)
  local u = f.unit
  local cur, max = Call(UnitHealth, u), Call(UnitHealthMax, u)
  if cur == nil or max == nil then return end
  -- bars accept secret values; never compare or add them
  f.health:SetMinMaxValues(0, max)
  f.health:SetValue(cur)
  f.health:SetStatusBarColor(UF:HealthColor(u))
  local text = f.healthText
  if not text then return end
  local opt = M:Opt("unitframes")
  if not opt.healthText then text:SetText("") return end
  if Plain(Call(UnitIsGhost, u)) then text:SetText("Ghost") return end
  if Plain(Call(UnitIsDead, u)) then text:SetText("Dead") return end
  if Plain(Call(UnitIsConnected, u)) == false then text:SetText("Offline") return end
  local c, m = Plain(cur), Plain(max)
  if c and m then
    if m <= 0 then text:SetText("") return end
    local pct = math.floor(c / m * 100 + 0.5)
    if f.compact then text:SetText(c < m and (pct .. "%") or "")
    else text:SetText(c < m and ("%s | %d%%"):format(Short(c), pct) or Short(c)) end
    return
  end
  -- secret: let the client format it, or show nothing
  local ok = UnitHealthPercent and pcall(function()
    local pct = UnitHealthPercent(u, true, CurveConstants and CurveConstants.ScaleTo100)
    text:SetFormattedText("%d%%", pct)
  end)
  if not ok and not pcall(function() text:SetText(AbbreviateLargeNumbers(cur)) end) then text:SetText("") end
end

local function UpdatePower(f)
  if not f.power then return end
  local u = f.unit
  local cur, max = Call(UnitPower, u), Call(UnitPowerMax, u)
  if cur == nil or max == nil then return end
  f.power:SetMinMaxValues(0, max)
  f.power:SetValue(cur)
  f.power:SetStatusBarColor(UF:PowerColor(u))
  local m = Plain(max)
  if f.powerHides and m then f.power:SetShown(m > 0) end
end

local function UpdateName(f)
  if not f.nameText then return end
  local u = f.unit
  local name = Call(UnitName, u)
  if name == nil then f.nameText:SetText("") return end
  pcall(f.nameText.SetText, f.nameText, name)
  if Plain(Call(UnitIsPlayer, u)) then
    local _, class = Call(UnitClass, u)
    if Plain(class) then f.nameText:SetTextColor(M:ClassColor(class)) end
  else
    f.nameText:SetTextColor(1, 1, 1)
  end
  if f.levelText then
    local level = Plain(Call(UnitLevel, u))
    if level and level > 0 then
      f.levelText:SetText(level)
      local c = GetCreatureDifficultyColor and Call(GetCreatureDifficultyColor, level)
      if c then f.levelText:SetTextColor(c.r, c.g, c.b) else f.levelText:SetTextColor(1, 0.82, 0) end
    elseif level then
      f.levelText:SetText("??")
      f.levelText:SetTextColor(1, 0.2, 0.2)
    else
      f.levelText:SetText("")
    end
    local class = Plain(Call(UnitClassification, u))
    if class == "elite" or class == "worldboss" or class == "rareelite" then
      f.levelText:SetText((f.levelText:GetText() or "") .. "+")
    end
  end
end

-- a 3D portrait washed over the health bar
local function UpdatePortrait(f, force)
  local m = f.portrait
  if not m then return end
  local guid = Plain(Call(UnitGUID, f.unit))
  if not force and guid and guid == m.guid then return end
  m.guid = guid
  if Plain(Call(UnitIsVisible, f.unit)) == false then m:ClearModel() return end
  pcall(m.SetUnit, m, f.unit)
  if m.SetPortraitZoom then m:SetPortraitZoom(1) end
end

local function UpdateThreat(f)
  local status = Plain(Call(UnitThreatSituation, f.unit))
  if status and status >= 2 then
    M:SetBorderColor(f, 0.9, 0.15, 0.1, 1)
  elseif Plain(Call(UnitIsUnit, f.unit, "target")) and f.unit ~= "target" and f.unit ~= "player" then
    local c = M:Colors().accent
    M:SetBorderColor(f, c[1], c[2], c[3], 1)
  else
    local c = M:Colors().border
    M:SetBorderColor(f, c[1], c[2], c[3], c[4])
  end
end

local function UpdateIcons(f)
  if f.raidIcon then
    local index = Plain(Call(GetRaidTargetIndex, f.unit))
    if index and SetRaidTargetIconTexture then
      SetRaidTargetIconTexture(f.raidIcon, index)
      f.raidIcon:Show()
    else
      f.raidIcon:Hide()
    end
  end
  if f.leaderIcon then f.leaderIcon:SetShown(Plain(Call(UnitIsGroupLeader, f.unit)) == true) end
  if f.combatIcon then f.combatIcon:SetShown(Plain(Call(UnitAffectingCombat, "player")) == true) end
  if f.restIcon then f.restIcon:SetShown(IsResting and IsResting() and not Plain(Call(UnitAffectingCombat, "player")) or false) end
end

---------------------------------------------------------------------------
-- Auras
---------------------------------------------------------------------------

local function AuraButton(f, i)
  local b = f.auras[i]
  if b then return b end
  local size = f.auraSize
  b = CreateFrame("Frame", nil, f.auraHolder)
  b:SetSize(size, size)
  M:Backdrop(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  M:CropIcon(b.icon)
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetAllPoints()
  b.cd:SetReverse(true)
  if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(false) end
  b.count = M:Text(b, 10, "BOTTOMRIGHT", 1, 0)
  b:EnableMouse(true)
  b:SetScript("OnEnter", function(self)
    if not self.auraID then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    if GameTooltip.SetUnitAuraByAuraInstanceID then
      pcall(GameTooltip.SetUnitAuraByAuraInstanceID, GameTooltip, f.unit, self.auraID, self.filter)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local perRow = f.auraPerRow
  local row, col = math.floor((i - 1) / perRow), (i - 1) % perRow
  b:SetPoint(f.auraGrow == "DOWN" and "TOPLEFT" or "BOTTOMLEFT", f.auraHolder,
    f.auraGrow == "DOWN" and "TOPLEFT" or "BOTTOMLEFT", col * (size + 3), (f.auraGrow == "DOWN" and -1 or 1) * row * (size + 3))
  f.auras[i] = b
  return b
end

local function SetAuraTimer(b, unit, aura)
  local dur, exp = Plain(aura.duration), Plain(aura.expirationTime)
  if dur and exp then
    if dur > 0 then b.cd:SetCooldown(exp - dur, dur) b.cd:Show() else b.cd:Hide() end
    return
  end
  -- secret timers: the client can draw them from a duration object
  local ok = C_UnitAuras and C_UnitAuras.GetAuraDuration and b.cd.SetCooldownFromDurationObject and pcall(function()
    b.cd:SetCooldownFromDurationObject(C_UnitAuras.GetAuraDuration(unit, aura.auraInstanceID))
  end)
  if ok then b.cd:Show() else b.cd:Hide() end
end

local function SetAuraCount(b, unit, aura)
  local n = Plain(aura.applications)
  if n then b.count:SetText(n > 1 and n or "") return end
  if not (C_UnitAuras and C_UnitAuras.GetAuraApplicationDisplayCount and pcall(function()
    b.count:SetText(C_UnitAuras.GetAuraApplicationDisplayCount(unit, aura.auraInstanceID, 2, 99))
  end)) then b.count:SetText("") end
end

local DEBUFF_COLORS = { Magic = { 0.2, 0.6, 1 }, Curse = { 0.6, 0, 1 }, Disease = { 0.6, 0.4, 0 }, Poison = { 0, 0.6, 0 } }

local function UpdateAuras(f)
  if not f.auras then return end
  local u = f.unit
  local shown = 0
  local GetAura = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
  if GetAura and M:Opt("unitframes").auras then
    local filter = f.auraFilter
    if type(filter) == "function" then filter = filter(u) end
    for i = 1, 40 do
      local aura = Call(GetAura, u, i, filter)
      if not aura then break end
      shown = shown + 1
      if shown > f.auraMax then break end
      local b = AuraButton(f, shown)
      b.auraID, b.filter = aura.auraInstanceID, filter
      pcall(b.icon.SetTexture, b.icon, aura.icon)
      SetAuraTimer(b, u, aura)
      SetAuraCount(b, u, aura)
      local dispel = Plain(aura.dispelName)
      local c = filter:find("HARMFUL") and (DEBUFF_COLORS[dispel or ""] or { 0.8, 0.1, 0.1 }) or M:Colors().border
      M:SetBorderColor(b, c[1], c[2], c[3], 1)
      b:Show()
    end
  end
  for i = math.min(shown, f.auraMax) + 1, #f.auras do f.auras[i]:Hide() f.auras[i].auraID = nil end
end

---------------------------------------------------------------------------
-- Cast bars
---------------------------------------------------------------------------

local function CastBar(f, width, height)
  local cb = M:StatusBar(f, 0.85, 0.7, 0.44)
  cb:SetSize(width, height)
  M:Backdrop(cb)
  cb.icon = cb:CreateTexture(nil, "ARTWORK")
  cb.icon:SetSize(height, height)
  cb.icon:SetPoint("RIGHT", cb, "LEFT", -3, 0)
  M:CropIcon(cb.icon)
  cb.text = M:Text(cb, 11, "LEFT", 4, 0)
  cb.text:SetPoint("RIGHT", -40, 0)
  cb.text:SetJustifyH("LEFT")
  cb.time = M:Text(cb, 11, "RIGHT", -4, 0)
  cb.spark = cb:CreateTexture(nil, "OVERLAY")
  cb.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
  cb.spark:SetBlendMode("ADD")
  cb.spark:SetSize(14, height * 2.2)
  cb:Hide()
  cb.unit = f.unit
  f.castbar = cb
  return cb
end

local function CastColor(cb, notInterruptible, failed)
  if failed then cb:SetStatusBarColor(0.8, 0.15, 0.1) return end
  local plain = Plain(notInterruptible)
  if plain then cb:SetStatusBarColor(0.6, 0.6, 0.6)
  elseif cb.channel then cb:SetStatusBarColor(0.35, 0.75, 0.4)
  else local c = M:Colors().accent cb:SetStatusBarColor(c[1], c[2], c[3]) end
end

local function StartCast(cb, channel)
  local u = cb.unit
  local name, text, texture, startMS, endMS, _, _, notInterruptible
  if channel then
    name, text, texture, startMS, endMS, _, notInterruptible = Call(UnitChannelInfo, u)
  else
    name, text, texture, startMS, endMS, _, _, notInterruptible = Call(UnitCastingInfo, u)
  end
  if name == nil then return false end
  cb.channel = channel
  cb.failedAt = nil
  pcall(cb.text.SetText, cb.text, name)
  pcall(cb.icon.SetTexture, cb.icon, texture)
  CastColor(cb, notInterruptible)
  local s, e = Plain(startMS), Plain(endMS)
  if s and e and e > s then
    cb.startTime, cb.endTime, cb.timed = s / 1000, e / 1000, true
    cb:SetMinMaxValues(0, cb.endTime - cb.startTime)
  else
    -- secret times: hand the client a duration object if it has one; otherwise just show the name
    cb.timed = false
    local getDuration = channel and UnitChannelDuration or UnitCastingDuration
    local ok = getDuration and cb.SetTimerDuration and pcall(function() cb:SetTimerDuration(getDuration(u)) end)
    if not ok then cb:SetMinMaxValues(0, 1) cb:SetValue(1) end
    cb.time:SetText("")
  end
  cb:SetAlpha(1)
  cb:Show()
  return true
end

local function RefreshCast(cb)
  if not StartCast(cb, false) and not StartCast(cb, true) then cb:Hide() end
end

local function CastOnUpdate(cb)
  local now = GetTime()
  if cb.failedAt then
    local a = 1 - (now - cb.failedAt) / 0.6
    if a <= 0 then cb:Hide() cb.failedAt = nil else cb:SetAlpha(a) end
    return
  end
  if not cb.timed then cb.spark:Hide() return end
  local total = cb.endTime - cb.startTime
  local done = math.min(total, math.max(0, now - cb.startTime))
  local v = cb.channel and (total - done) or done
  cb:SetValue(v)
  cb.time:SetText(("%.1f"):format(math.max(0, cb.endTime - now)))
  local w = cb:GetWidth()
  if type(w) == "number" and total > 0 then
    cb.spark:ClearAllPoints()
    cb.spark:SetPoint("CENTER", cb, "LEFT", w * (v / total), 0)
    cb.spark:Show()
  end
  if now >= cb.endTime + 0.3 then cb:Hide() end
end

local CAST_EVENTS = {
  UNIT_SPELLCAST_START = "start", UNIT_SPELLCAST_CHANNEL_START = "channel", UNIT_SPELLCAST_DELAYED = "start",
  UNIT_SPELLCAST_CHANNEL_UPDATE = "channel", UNIT_SPELLCAST_STOP = "stop", UNIT_SPELLCAST_CHANNEL_STOP = "stop",
  UNIT_SPELLCAST_FAILED = "fail", UNIT_SPELLCAST_INTERRUPTED = "fail",
  UNIT_SPELLCAST_INTERRUPTIBLE = "color", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "color",
}

local function CastEvent(cb, event)
  local kind = CAST_EVENTS[event]
  if kind == "start" then StartCast(cb, false)
  elseif kind == "channel" then StartCast(cb, true)
  elseif kind == "stop" then
    if not cb.failedAt then cb:Hide() end
  elseif kind == "fail" then
    if cb:IsShown() then
      cb.failedAt = GetTime()
      cb.timed = false
      cb:SetMinMaxValues(0, 1)
      cb:SetValue(1)
      CastColor(cb, nil, true)
      cb.text:SetText(event == "UNIT_SPELLCAST_INTERRUPTED" and "Interrupted" or "Failed")
    end
  elseif kind == "color" then
    CastColor(cb, event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE")
  end
end

function UF:AttachCastbar(f, width, height, key, label, default)
  if not M:Opt("unitframes").castbars then return end
  local cb = CastBar(f, width, height)
  cb:SetParent(UIParent)
  cb:SetScript("OnUpdate", M:Safe("castbar " .. f.unit, CastOnUpdate))
  local ev = CreateFrame("Frame")
  for event in pairs(CAST_EVENTS) do pcall(ev.RegisterUnitEvent, ev, event, f.unit) end
  ev:SetScript("OnEvent", M:Safe("castbar " .. f.unit, function(_, event) CastEvent(cb, event) end))
  M:Mover(cb, key, label, default)
  return cb
end

---------------------------------------------------------------------------
-- Building a frame
---------------------------------------------------------------------------

local UNIT_EVENTS = {
  UNIT_HEALTH = "health", UNIT_MAXHEALTH = "health", UNIT_CONNECTION = "health", UNIT_FACTION = "all",
  UNIT_POWER_UPDATE = "power", UNIT_MAXPOWER = "power", UNIT_DISPLAYPOWER = "power", UNIT_POWER_FREQUENT = "power",
  UNIT_NAME_UPDATE = "name", UNIT_LEVEL = "name", UNIT_CLASSIFICATION_CHANGED = "name",
  UNIT_AURA = "auras", UNIT_THREAT_SITUATION_UPDATE = "threat", UNIT_FLAGS = "health",
}

function UF:UpdateAll(f)
  if not f:IsVisible() and f.unit ~= "player" then return end
  if not Plain(Call(UnitExists, f.unit)) then return end
  UpdateHealth(f)
  UpdatePower(f)
  UpdateName(f)
  UpdateThreat(f)
  UpdateIcons(f)
  UpdateAuras(f)
  UpdatePortrait(f)
  if f.castbar then RefreshCast(f.castbar) end
  if f.comboPoints then UF:UpdateCombo() end
end

local function OnUnitEvent(f, event)
  local what = UNIT_EVENTS[event]
  if what == "health" then UpdateHealth(f)
  elseif what == "power" then UpdatePower(f)
  elseif what == "name" then UpdateName(f)
  elseif what == "auras" then UpdateAuras(f)
  elseif what == "threat" then UpdateThreat(f)
  else UF:UpdateAll(f) end
end

-- opts: width, height, powerHeight (0 = none), name/level/healthText, auras = { filter, max, size, perRow, grow }
function UF:Create(unit, key, label, opts, default)
  local name = "MooUI" .. key:gsub("^%l", string.upper)
  local f = CreateFrame("Button", name, opts.parent or UIParent, "SecureUnitButtonTemplate")
  f.unit = unit
  f:SetSize(opts.width, opts.height)
  f:SetAttribute("unit", unit)
  f:SetAttribute("*type1", "target")
  f:SetAttribute("*type2", "togglemenu")
  f:RegisterForClicks("AnyUp")
  M:Backdrop(f)
  local ph = opts.powerHeight or 0
  local hp = M:StatusBar(f)
  hp:SetPoint("TOPLEFT", 1, -1)
  hp:SetPoint("TOPRIGHT", -1, -1)
  hp:SetHeight(opts.height - 2 - (ph > 0 and ph + 1 or 0))
  f.health = hp
  if ph > 0 then
    local pw = M:StatusBar(f)
    pw:SetPoint("BOTTOMLEFT", 1, 1)
    pw:SetPoint("BOTTOMRIGHT", -1, 1)
    pw:SetHeight(ph)
    f.power = pw
    f.powerHides = opts.powerHides
  end
  if opts.portrait and M:Opt("unitframes").portraits then
    local m = CreateFrame("PlayerModel", nil, hp)
    m:SetAllPoints(hp)
    m:SetAlpha(0.35)
    f.portrait = m
    local pev = CreateFrame("Frame", nil, f)
    pcall(pev.RegisterUnitEvent, pev, "UNIT_MODEL_CHANGED", unit)
    pcall(pev.RegisterUnitEvent, pev, "UNIT_PORTRAIT_UPDATE", unit)
    pev:SetScript("OnEvent", M:Safe("portrait " .. unit, function() UpdatePortrait(f, true) end))
  end
  local overlay = CreateFrame("Frame", nil, f)
  overlay:SetAllPoints(hp)
  overlay:SetFrameLevel(hp:GetFrameLevel() + 2)
  local fontSize = opts.fontSize or 12
  f.nameText = M:Text(overlay, fontSize, "LEFT", 4, 0)
  f.nameText:SetJustifyH("LEFT")
  f.nameText:SetWordWrap(false)
  if opts.healthText ~= false then
    f.healthText = M:Text(overlay, fontSize, "RIGHT", -4, 0)
    f.nameText:SetPoint("RIGHT", f.healthText, "LEFT", -4, 0)
  else
    f.nameText:SetPoint("RIGHT", -4, 0)
  end
  f.compact = opts.compact
  if opts.level then
    f.levelText = M:Text(overlay, fontSize - 1, "BOTTOMLEFT", 2, -2 - (ph > 0 and ph or 0))
    f.levelText:ClearAllPoints()
    f.levelText:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 1, -2)
  end
  f.raidIcon = overlay:CreateTexture(nil, "OVERLAY")
  f.raidIcon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
  f.raidIcon:SetSize(18, 18)
  f.raidIcon:SetPoint("CENTER", f, "TOP", 0, 2)
  f.raidIcon:Hide()
  if opts.leader then
    f.leaderIcon = overlay:CreateTexture(nil, "OVERLAY")
    f.leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    f.leaderIcon:SetSize(14, 14)
    f.leaderIcon:SetPoint("CENTER", f, "TOPLEFT", 6, 0)
    f.leaderIcon:Hide()
  end
  if opts.auras then
    local a = opts.auras
    f.auras, f.auraFilter, f.auraMax = {}, a.filter, a.max or 8
    f.auraSize, f.auraPerRow, f.auraGrow = a.size or 22, a.perRow or 8, a.grow or "UP"
    f.auraHolder = CreateFrame("Frame", nil, f)
    f.auraHolder:SetSize(opts.width, f.auraSize)
    if f.auraGrow == "DOWN" then f.auraHolder:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -(opts.auraGap or 4))
    else f.auraHolder:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, opts.auraGap or 4) end
  end
  -- events for this unit
  local ev = CreateFrame("Frame", nil, f)
  -- (pcall: an event this client doesn't have mustn't take the whole frame down)
  for event in pairs(UNIT_EVENTS) do pcall(ev.RegisterUnitEvent, ev, event, unit) end
  ev:SetScript("OnEvent", M:Safe("unit frame " .. unit, function(_, event) OnUnitEvent(f, event) end))
  f:SetScript("OnShow", M:Safe("unit frame " .. unit, function() UF:UpdateAll(f) end))
  f:SetScript("OnEnter", function(self)
    if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(GameTooltip, self) else GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT") end
    pcall(GameTooltip.SetUnit, GameTooltip, unit)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if unit ~= "player" and not opts.noWatch then RegisterUnitWatch(f) end
  self.frames[key] = f
  if not opts.parent then M:Mover(f, "uf_" .. key, label, default) end
  return f
end

---------------------------------------------------------------------------
-- Combo points (rogues and cat druids), above your frame
---------------------------------------------------------------------------

function UF:CreateCombo(player)
  local _, class = UnitClass("player")
  if class ~= "ROGUE" and class ~= "DRUID" then return end
  local holder = CreateFrame("Frame", "MooUIComboPoints", UIParent)
  local w = player:GetWidth()
  holder:SetSize(w, 8)
  holder.pips = {}
  for i = 1, 5 do
    local p = CreateFrame("Frame", nil, holder)
    p:SetSize((w - 4 * 3) / 5, 8)
    p:SetPoint("LEFT", (i - 1) * ((w - 4 * 3) / 5 + 3), 0)
    M:Backdrop(p)
    p.fill = p:CreateTexture(nil, "ARTWORK")
    p.fill:SetAllPoints()
    p.fill:SetTexture(M.WHITE)
    p.fill:SetVertexColor(0.95, 0.35 + i * 0.1, 0.2)
    holder.pips[i] = p
  end
  self.combo = holder
  player.comboPoints = holder
  M:Mover(holder, "uf_combo", "Combo points", { "BOTTOMLEFT", player, "TOPLEFT", 0, 6 })
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterUnitEvent, ev, "UNIT_POWER_UPDATE", "player")
  pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
  pcall(ev.RegisterUnitEvent, ev, "UNIT_DISPLAYPOWER", "player")
  ev:SetScript("OnEvent", M:Safe("combo points", function() UF:UpdateCombo() end))
  self:UpdateCombo()
end

function UF:UpdateCombo()
  local holder = self.combo
  if not holder then return end
  local n = 0
  local cp = Enum and Enum.PowerType and Enum.PowerType.ComboPoints
  if cp then n = Plain(Call(UnitPower, "player", cp)) or 0 end
  if n == 0 and GetComboPoints then n = Plain(Call(GetComboPoints, "player", "target")) or 0 end
  for i, p in ipairs(holder.pips) do p.fill:SetShown(i <= n) end
  local _, class = UnitClass("player")
  local show = n > 0 or class == "ROGUE"
  if class == "DRUID" then
    local _, token = Call(UnitPowerType, "player")
    show = Plain(token) == "ENERGY"
  end
  holder:SetAlpha(show and (n > 0 and 1 or 0.4) or 0)
end

---------------------------------------------------------------------------
-- The set
---------------------------------------------------------------------------

local function TargetFilter(u)
  if Plain(Call(UnitCanAttack, "player", u)) then return "HARMFUL|PLAYER" end
  return "HELPFUL"
end

function UF:HideBlizzard()
  for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "TargetFrameToT", "PlayerCastingBarFrame", "PetCastingBarFrame" }) do
    if _G[name] then M:Kill(_G[name]) end
  end
  local opt = M:Opt("unitframes")
  if opt.party then
    if PartyFrame then M:Kill(PartyFrame) end
    for i = 1, 4 do if _G["PartyMemberFrame" .. i] then M:Kill(_G["PartyMemberFrame" .. i]) end end
  end
  if opt.boss then
    if BossTargetFrameContainer then M:Kill(BossTargetFrameContainer) end
    for i = 1, 5 do if _G["Boss" .. i .. "TargetFrame"] then M:Kill(_G["Boss" .. i .. "TargetFrame"]) end end
  end
end

function UF:Enable()
  local opt = M:Opt("unitframes")
  self:HideBlizzard()
  local player = self:Create("player", "player", "Player", { width = 270, height = 54, powerHeight = 10, level = true, leader = true, portrait = true, fontSize = 13 },
    { "CENTER", UIParent, "CENTER", -300, -150 })
  -- combat and resting marks on the player
  local overlay = player.health
  player.combatIcon = overlay:CreateTexture(nil, "OVERLAY")
  player.combatIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
  player.combatIcon:SetTexCoord(0.5, 1, 0, 0.49)
  player.combatIcon:SetSize(18, 18)
  player.combatIcon:SetPoint("CENTER", player, "BOTTOMRIGHT", -4, 4)
  player.restIcon = overlay:CreateTexture(nil, "OVERLAY")
  player.restIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
  player.restIcon:SetTexCoord(0, 0.5, 0, 0.42)
  player.restIcon:SetSize(18, 18)
  player.restIcon:SetPoint("CENTER", player, "TOPRIGHT", -4, 0)
  self:AttachCastbar(player, 270, 20, "cb_player", "Player cast bar", { "TOP", player, "BOTTOM", 0, -22 })

  local target = self:Create("target", "target", "Target", { width = 270, height = 54, powerHeight = 10, level = true, leader = true, portrait = true, fontSize = 13,
    auras = { filter = TargetFilter, max = 16, size = 24, perRow = 8, grow = "UP" } },
    { "CENTER", UIParent, "CENTER", 300, -150 })
  self:AttachCastbar(target, 270, 20, "cb_target", "Target cast bar", { "TOP", target, "BOTTOM", 0, -22 })

  self:Create("targettarget", "targettarget", "Target of target", { width = 120, height = 24, powerHeight = 0, healthText = false, fontSize = 11 },
    { "TOPLEFT", target, "BOTTOMRIGHT", 6, 0 })
  local focus = self:Create("focus", "focus", "Focus", { width = 190, height = 38, powerHeight = 6, level = true, portrait = true,
    auras = { filter = "HARMFUL|PLAYER", max = 8, size = 20, perRow = 8, grow = "UP" } },
    { "CENTER", UIParent, "CENTER", -520, 40 })
  self:AttachCastbar(focus, 190, 14, "cb_focus", "Focus cast bar", { "TOP", focus, "BOTTOM", 0, -6 })
  self:Create("pet", "pet", "Pet", { width = 120, height = 24, powerHeight = 4, healthText = false, fontSize = 11, powerHides = true },
    { "TOPLEFT", player, "BOTTOMLEFT", 0, -46 })

  -- party: hidden while you're in a raid (the raid frames take over)
  if opt.party then
    local holder = CreateFrame("Frame", "MooUIParty", UIParent, "SecureHandlerStateTemplate")
    holder:SetSize(180, 4 * 40 + 3 * 18)
    RegisterStateDriver(holder, "visibility", "[group:raid] hide; show")
    M:Mover(holder, "uf_party", "Party", { "TOPLEFT", UIParent, "TOPLEFT", 24, -260 })
    for i = 1, 4 do
      local f = self:Create("party" .. i, "party" .. i, "Party " .. i, { parent = holder, width = 180, height = 40, powerHeight = 6, portrait = true,
        leader = true, compact = true, auras = { filter = "HARMFUL", max = 4, size = 16, perRow = 4, grow = "UP" }, auraGap = -16 })
      f:SetPoint("TOPLEFT", 0, -(i - 1) * 58)
      if f.auraHolder then f.auraHolder:ClearAllPoints() f.auraHolder:SetPoint("LEFT", f, "RIGHT", 4, 0) end
    end
  end
  if opt.boss then
    local holder = CreateFrame("Frame", "MooUIBoss", UIParent)
    holder:SetSize(190, 5 * 36 + 4 * 30)
    M:Mover(holder, "uf_boss", "Bosses", { "RIGHT", UIParent, "RIGHT", -220, 60 })
    for i = 1, 5 do
      local f = self:Create("boss" .. i, "boss" .. i, "Boss " .. i, { parent = holder, width = 190, height = 36, powerHeight = 6, compact = true,
        auras = { filter = "HARMFUL|PLAYER", max = 6, size = 18, perRow = 6, grow = "DOWN" }, auraGap = 2 })
      f:SetPoint("TOPLEFT", 0, -(i - 1) * 66)
      self:AttachCastbar(f, 170, 12, "cb_boss" .. i, "Boss " .. i .. " cast bar", { "TOPRIGHT", f, "BOTTOMRIGHT", 0, -26 })
    end
  end
  if opt.comboPoints then self:CreateCombo(player) end
  -- shaman totems lived on the game's player frame: give them their own spot under ours
  local totems = M.Child(_G, "TotemFrame")
  if totems then
    totems:SetParent(UIParent)
    totems:SetFrameStrata("MEDIUM")
    local entry = M:Mover(totems, "uf_totems", "Totems", { "TOPLEFT", player, "BOTTOMLEFT", 0, -76 })
    hooksecurefunc(totems, "SetPoint", function(self)
      if self.mooPlacing then return end
      M:AfterCombat("totems", function()
        self.mooPlacing = true
        local pos = M.db.pos[entry.key]
        self:ClearAllPoints()
        if pos then self:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3])
        else self:SetPoint("TOPLEFT", player, "BOTTOMLEFT", 0, -76) end
        self.mooPlacing = false
      end)
    end)
  end

  -- refreshes the client doesn't send as unit events
  local ev = CreateFrame("Frame")
  for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "GROUP_ROSTER_UPDATE", "UNIT_PET", "RAID_TARGET_UPDATE",
    "PARTY_LEADER_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING", "PLAYER_ENTERING_WORLD",
    "INSTANCE_ENCOUNTER_ENGAGE_UNIT", "UNIT_TARGET" }) do pcall(ev.RegisterEvent, ev, event) end
  ev:SetScript("OnEvent", M:Safe("unit frames", function(_, event, unit)
    if event == "UNIT_TARGET" and unit ~= "target" then return end
    for _, f in pairs(UF.frames) do UF:UpdateAll(f) end
  end))
  -- target of target has no events of its own
  local tot, acc = self.frames.targettarget, 0
  ev:SetScript("OnUpdate", M:Safe("target of target", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.25 then return end
    acc = 0
    if tot:IsVisible() then UF:UpdateAll(tot) end
  end))
  for _, f in pairs(self.frames) do self:UpdateAll(f) end
end

-- shared with the nameplates
UF.Cast = { New = CastBar, Event = CastEvent, Update = CastOnUpdate, Refresh = RefreshCast, EVENTS = CAST_EVENTS }
UF.Plain, UF.Call = Plain, Call
