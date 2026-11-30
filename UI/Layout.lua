-- Moo UI: the layout
-- This is what makes it a different interface rather than a reskin:
--   * Action bars: the game's own buttons (so they keep working in combat, with paging, procs and
--     keybinds) lifted out of Blizzard's bars into Moo UI's: three rows of 12 centered above the
--     info bar, two vertical bars on the right edge, and pet and stance bars. The Blizzard bar art,
--     bag bar and XP bar are gone.
--   * Experience and reputation as thin bars above the action bars.
--   * The micro menu as a slim strip in the top left that fades in when you point at it.

local _, ns = ...
local M = ns.UI

local L = M:NewModule("layout", {
  label = "Action bar layout",
  desc = "Moo UI's own bar layout: three centered rows, two side bars, pet and stance bars, XP and reputation bars, and a slim micro menu. Blizzard's bar art, bag bar and XP bar are removed.",
  conflicts = { "Bartender4", "Dominos", "ElvUI", "NeuronActionBars" },
  defaults = { size = 34, gap = 3, sideBars = true, xp = true, micro = true, hideBags = true },
})

-- bar key, button prefix, count, layout
local BARS = {
  { key = "bar1", prefix = "ActionButton", n = 12, label = "Action bar 1" },
  { key = "bar2", prefix = "MultiBarBottomLeftButton", n = 12, label = "Action bar 2" },
  { key = "bar3", prefix = "MultiBarBottomRightButton", n = 12, label = "Action bar 3" },
  { key = "bar4", prefix = "MultiBarRightButton", n = 12, label = "Action bar 4 (side)", vertical = true, side = true },
  { key = "bar5", prefix = "MultiBarLeftButton", n = 12, label = "Action bar 5 (side)", vertical = true, side = true },
  { key = "pet", prefix = "PetActionButton", n = 10, label = "Pet bar", small = true },
  { key = "stance", prefix = "StanceButton", n = 10, label = "Stance bar", small = true },
}
L.BARS = BARS

local BLIZZARD_BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight",
  "MultiBarLeft", "PetActionBar", "StanceBar", "StatusTrackingBarManager", "MainStatusTrackingBarContainer",
  "SecondaryStatusTrackingBarContainer", "MainMenuBarArtFrame", "MainMenuExpBar", "ReputationWatchBar" }

-- overlays that should cover the whole (resized) button
local OVERLAYS = { "Flash", "NewActionTexture", "SpellHighlightTexture", "CheckedTexture", "HighlightTexture",
  "PushedTexture", "AutoCastOverlay", "AutoCastable", "Shine", "AutoCastShine", "LevelLinkLockIcon" }

local holders = {}
local placing = false

local function Size(def)
  local opt = M:Opt("layout")
  return def.small and math.floor(opt.size * 0.8) or opt.size, opt.gap
end

local function Holder(def)
  if holders[def.key] then return holders[def.key] end
  local template = def.key == "pet" and "SecureHandlerStateTemplate" or nil
  local h = CreateFrame("Frame", "MooUIBar_" .. def.key, UIParent, template)
  local size, gap = Size(def)
  local long = def.n * size + (def.n - 1) * gap
  if def.vertical then h:SetSize(size, long) else h:SetSize(long, size) end
  holders[def.key] = h
  return h
end

local function FitOverlays(button)
  for _, key in ipairs(OVERLAYS) do
    local t = M.Child(button, key)
    if t and t.ClearAllPoints and t.SetAllPoints then t:ClearAllPoints() t:SetAllPoints(button) end
  end
end

-- put every button in its bar (out of combat only: these buttons are protected)
function L:Place()
  if InCombatLockdown() then M:AfterCombat("place bars", function() L:Place() end) return end
  placing = true
  for _, def in ipairs(BARS) do
    local h = Holder(def)
    local size, gap = Size(def)
    for i = 1, def.n do
      local b = M.Child(_G, def.prefix .. i)
      if b then
        if b:GetParent() ~= h then b:SetParent(h) end
        b:ClearAllPoints()
        b:SetSize(size, size)
        if b.SetScale then b:SetScale(1) end
        if def.vertical then b:SetPoint("TOP", h, "TOP", 0, -(i - 1) * (size + gap))
        else b:SetPoint("LEFT", h, "LEFT", (i - 1) * (size + gap), 0) end
        FitOverlays(b)
        if not b.mooLayoutHook then
          b.mooLayoutHook = true
          -- Edit Mode lays out its own bars now and then; put ours back afterwards
          hooksecurefunc(b, "SetPoint", function()
            if placing then return end
            M:After(0, "bar layout", function() L:Place() end)
          end)
        end
      end
    end
  end
  placing = false
end

---------------------------------------------------------------------------
-- Experience and reputation
---------------------------------------------------------------------------

local function XPBars(anchor)
  local opt = M:Opt("layout")
  local width = anchor:GetWidth()
  local xp = M:StatusBar(UIParent, 0.58, 0.3, 0.85)
  xp:SetSize(width, 8)
  M:Backdrop(xp)
  xp.rested = M:StatusBar(xp, 0.25, 0.45, 0.9)
  xp.rested:SetAllPoints()
  xp.rested:SetFrameLevel(xp:GetFrameLevel())
  xp.rested.bg:Hide()
  xp.rested:SetAlpha(0.5)
  xp.text = M:Text(xp, 10, "CENTER", 0, 0)
  xp.text:SetAlpha(0)
  xp:EnableMouse(true)
  xp:SetScript("OnEnter", function(self) self.text:SetAlpha(1) end)
  xp:SetScript("OnLeave", function(self) self.text:SetAlpha(0) end)
  M:Mover(xp, "xpbar", "Experience bar", { "BOTTOM", anchor, "TOP", 0, 5 })
  local rep = M:StatusBar(UIParent, 0.2, 0.7, 0.3)
  rep:SetSize(width, 6)
  M:Backdrop(rep)
  rep.text = M:Text(rep, 10, "CENTER", 0, 0)
  rep.text:SetAlpha(0)
  rep:EnableMouse(true)
  rep:SetScript("OnEnter", function(self) self.text:SetAlpha(1) end)
  rep:SetScript("OnLeave", function(self) self.text:SetAlpha(0) end)
  M:Mover(rep, "repbar", "Reputation bar", { "BOTTOM", xp, "TOP", 0, 3 })
  local function Update()
    local level, maxLevel = UnitLevel("player") or 1, GetMaxPlayerLevel and GetMaxPlayerLevel() or 60
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 0
    if level >= maxLevel or max <= 0 then
      xp:Hide()
    else
      xp:Show()
      xp:SetMinMaxValues(0, max)
      xp:SetValue(cur)
      local rested = GetXPExhaustion and GetXPExhaustion() or 0
      xp.rested:SetMinMaxValues(0, max)
      xp.rested:SetValue(math.min(max, cur + (rested or 0)))
      xp.text:SetText(("%d / %d  (%.1f%%)%s"):format(cur, max, cur / max * 100, (rested or 0) > 0 and ("  rested " .. rested) or ""))
    end
    local name, standing, low, high, value
    if C_Reputation and C_Reputation.GetWatchedFactionData then
      local d = C_Reputation.GetWatchedFactionData()
      if d then name, standing, low, high, value = d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding end
    elseif GetWatchedFactionInfo then
      name, standing, low, high, value = GetWatchedFactionInfo()
    end
    if name and type(low) == "number" and type(high) == "number" and type(value) == "number" and high > low then
      rep:Show()
      rep:SetMinMaxValues(0, high - low)
      rep:SetValue(value - low)
      local c = FACTION_BAR_COLORS and FACTION_BAR_COLORS[standing or 4]
      if c then rep:SetStatusBarColor(c.r, c.g, c.b) end
      rep.text:SetText(("%s  %d / %d"):format(name, value - low, high - low))
    else
      rep:Hide()
    end
  end
  for _, e in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "UPDATE_FACTION", "PLAYER_ENTERING_WORLD" }) do
    ns:On(e, Update)
  end
  Update()
end

---------------------------------------------------------------------------
-- The micro menu: a slim strip in the top left, faded until you point at it
---------------------------------------------------------------------------

local function Micro()
  local menu = M.Child(_G, "MicroMenuContainer") or M.Child(_G, "MicroMenu")
  if not menu then return end
  local holder = CreateFrame("Frame", "MooUIMicro", UIParent)
  holder:SetSize(300, 30)
  M:Mover(holder, "micro", "Micro menu", { "TOPLEFT", UIParent, "TOPLEFT", 4, -22 })
  local function Put()
    menu.mooPlacing = true
    menu:SetParent(holder)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    if menu.SetScale then menu:SetScale(0.75) end
    menu.mooPlacing = false
  end
  M:AfterCombat("micro", Put)
  hooksecurefunc(menu, "SetPoint", function(self)
    if self.mooPlacing then return end
    M:After(0, "micro menu", function() M:AfterCombat("micro", Put) end)
  end)
  local acc = 0
  holder:SetAlpha(0.2)
  holder:SetScript("OnUpdate", M:Safe("micro fade", function(self, elapsed)
    acc = acc + elapsed
    if acc < 0.1 then return end
    acc = 0
    local over = menu.IsMouseOver and menu:IsMouseOver(8, -8, -8, 8)
    self:SetAlpha(over and 1 or 0.2)
  end))
end

---------------------------------------------------------------------------

function L:Enable()
  local opt = M:Opt("layout")
  -- the bars
  for _, def in ipairs(BARS) do
    local h = Holder(def)
    if def.side and not opt.sideBars then h:Hide() end
  end
  local size, gap = opt.size, opt.gap
  local bottom = (M:IsActive("databar") or M:IsWanted("databar")) and 26 or 6
  M:Mover(holders.bar1, "bar1", "Action bar 1", { "BOTTOM", UIParent, "BOTTOM", 0, bottom })
  M:Mover(holders.bar2, "bar2", "Action bar 2", { "BOTTOM", holders.bar1, "TOP", 0, gap })
  M:Mover(holders.bar3, "bar3", "Action bar 3", { "BOTTOM", holders.bar2, "TOP", 0, gap })
  M:Mover(holders.bar4, "bar4", "Action bar 4", { "RIGHT", UIParent, "RIGHT", -4, 0 })
  M:Mover(holders.bar5, "bar5", "Action bar 5", { "RIGHT", holders.bar4, "LEFT", -gap, 0 })
  if opt.xp then XPBars(holders.bar3) end
  M:Mover(holders.pet, "petbar", "Pet bar", { "BOTTOMRIGHT", holders.bar3, "TOPRIGHT", 0, opt.xp and 24 or gap })
  M:Mover(holders.stance, "stancebar", "Stance bar", { "BOTTOMLEFT", holders.bar3, "TOPLEFT", 0, opt.xp and 24 or gap })
  RegisterStateDriver(holders.pet, "visibility", "[@pet,exists,nopossessbar] show; hide")
  -- Blizzard's bar frames go; their buttons are ours now
  self:Place()
  for _, name in ipairs(BLIZZARD_BARS) do
    local f = M.Child(_G, name)
    if f then M:Kill(f, true) end
  end
  if opt.hideBags then
    local bags = M.Child(_G, "BagsBar")
    if bags then M:Kill(bags, true) end
  end
  if opt.micro then Micro() end
  -- after Edit Mode applies its layout, and when the pet bar or stances change
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_SHAPESHIFT_FORMS", "PET_BAR_UPDATE", "UNIT_PET" }) do
    ns:On(e, function() M:After(0.1, "bar layout", function() L:Place() end) end)
  end
end
