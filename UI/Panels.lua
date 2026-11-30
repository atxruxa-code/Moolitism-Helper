-- Moo UI: panels
-- The frame of the new interface: a dark chat panel in the bottom left with its tabs on top, a
-- matching panel in the bottom right that the Moo Meter docks into, a thin top bar with the Moo
-- UI crest and the zone, and accent lines in your theme color. Also a splash on login.

local _, ns = ...
local M = ns.UI

local P = M:NewModule("panels", {
  label = "Panels",
  desc = "Dark chat and meter panels in the bottom corners, a top bar with the zone, accent lines, and a login splash.",
  conflicts = { "ElvUI" },
  defaults = { width = 520, height = 220, right = false, top = true, splash = true, dockMeter = false },
})

local function Accent(parent, point, rel, relPoint, w)
  local line = parent:CreateTexture(nil, "OVERLAY")
  line:SetTexture(M.WHITE)
  local c = M:Colors().accent
  line:SetVertexColor(c[1], c[2], c[3], 0.9)
  line:SetHeight(M:Pixel() * 2)
  line:SetPoint(point, rel, relPoint, 0, 0)
  if w then line:SetWidth(w) end
  return line
end

local function Panel(name, label, default)
  local opt = M:Opt("panels")
  local p = CreateFrame("Frame", name, UIParent)
  p:SetSize(opt.width, opt.height)
  p:SetFrameStrata("BACKGROUND")
  p:SetFrameLevel(1)
  M:Backdrop(p, 0.78)
  -- the tab strip
  local strip = CreateFrame("Frame", nil, p)
  strip:SetPoint("TOPLEFT", 1, -1)
  strip:SetPoint("TOPRIGHT", -1, -1)
  strip:SetHeight(22)
  local bg = strip:CreateTexture(nil, "BACKGROUND", nil, 1)
  bg:SetAllPoints()
  bg:SetTexture(M.WHITE)
  bg:SetVertexColor(0, 0, 0, 0.45)
  local line = Accent(strip, "BOTTOMLEFT", strip, "BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT", strip, "BOTTOMRIGHT")
  p.strip = strip
  M:Mover(p, name, label, default)
  return p
end

---------------------------------------------------------------------------
-- Chat in the left panel
---------------------------------------------------------------------------

local function DockChat(panel)
  local chat = M.Child(_G, "ChatFrame1")
  if not chat then return end
  local function Put()
    chat.mooPlacing = true
    if chat.SetMovable then chat:SetMovable(true) end
    if chat.SetUserPlaced then chat:SetUserPlaced(true) end
    chat:ClearAllPoints()
    chat:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -30)
    chat:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 8)
    if FCF_SavePositionAndDimensions then pcall(FCF_SavePositionAndDimensions, chat) end
    chat.mooPlacing = false
  end
  M:AfterCombat("dock chat", Put)
  hooksecurefunc(chat, "SetPoint", function(self)
    if self.mooPlacing then return end
    M:After(0, "dock chat", function() M:AfterCombat("dock chat", Put) end)
  end)
  -- the Blizzard chat background is drawn by the panel now
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local f = M.Child(_G, "ChatFrame" .. i)
    local bg = f and (M.Child(f, "Background") or M.Child(_G, "ChatFrame" .. i .. "Background"))
    if bg and bg.SetAlpha then bg:SetAlpha(0) end
    for _, side in ipairs({ "TopLeftTexture", "TopRightTexture", "BottomLeftTexture", "BottomRightTexture", "TopTexture", "BottomTexture", "LeftTexture", "RightTexture" }) do
      local t = M.Child(_G, "ChatFrame" .. i .. side)
      if t then t:SetAlpha(0) end
    end
  end
end

---------------------------------------------------------------------------
-- The Moo Meter in the right panel
---------------------------------------------------------------------------

local function DockMeter(panel)
  local function Put()
    local meter = M.Child(_G, "MooHelperMeter")
    if not meter or meter.mooDocked then return meter ~= nil end
    meter.mooDocked = true
    meter:ClearAllPoints()
    meter:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, -2)
    meter:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
    if meter.SetMovable then meter:SetMovable(false) end
    if meter.SetBackdropColor then meter:SetBackdropColor(0, 0, 0, 0) meter:SetBackdropBorderColor(0, 0, 0, 0) end
    return true
  end
  if not Put() then
    -- the meter is built the first time it opens
    local tries = 0
    local watcher = CreateFrame("Frame")
    watcher:SetScript("OnUpdate", M:Safe("dock meter", function(self, elapsed)
      tries = tries + elapsed
      if tries > 1 then tries = 0 if Put() then self:SetScript("OnUpdate", nil) end end
    end))
  end
  panel.label = M:Text(panel.strip, 11, "LEFT", 8, 0)
  panel.label:SetText("Moo Meter")
  local c = M:Colors().accent
  panel.label:SetTextColor(c[1], c[2], c[3])
end

---------------------------------------------------------------------------
-- The top bar and the splash
---------------------------------------------------------------------------

local function TopBar()
  local bar = CreateFrame("Frame", "MooUITopBar", UIParent)
  bar:SetHeight(18)
  bar:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
  bar:SetFrameStrata("BACKGROUND")
  M:Backdrop(bar, 0.8)
  local line = Accent(bar, "BOTTOMLEFT", bar, "BOTTOMLEFT")
  line:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT")
  local crest = bar:CreateTexture(nil, "ARTWORK")
  crest:SetTexture("Interface\\Icons\\Ability_Mount_Kodo_01")
  crest:SetSize(14, 14)
  crest:SetPoint("CENTER", -46, 0)
  M:CropIcon(crest)
  local title = M:Text(bar, 12, "CENTER", 6, 0)
  local c = M:Colors().accent
  title:SetText("MOO UI")
  title:SetTextColor(c[1], c[2], c[3])
  local zone = M:Text(bar, 11, "RIGHT", -230, 0)
  local function Zone()
    local z, sub = GetRealZoneText and GetRealZoneText() or "", GetSubZoneText and GetSubZoneText() or ""
    zone:SetText(sub ~= "" and sub ~= z and (z .. "  -  " .. sub) or z)
  end
  for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do ns:On(e, Zone) end
  Zone()
  return bar
end

function P:Splash()
  local f = CreateFrame("Frame", "MooUISplash", UIParent)
  f:SetSize(520, 120)
  f:SetPoint("CENTER", 0, 160)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  local icon = f:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Icons\\Ability_Mount_Kodo_01")
  icon:SetSize(72, 72)
  icon:SetPoint("LEFT", 20, 0)
  M:CropIcon(icon)
  local title = M:Text(f, 44, "LEFT", 108, 12, "THICKOUTLINE")
  local c = M:Colors().accent
  title:SetText("MOO UI")
  title:SetTextColor(c[1], c[2], c[3])
  local sub = M:Text(f, 15, "LEFT", 112, -26)
  sub:SetText(("Welcome back, %s. The herd is ready."):format(UnitName("player") or "cow"))
  local t = 0
  f:SetAlpha(0)
  f:SetScript("OnUpdate", M:Safe("splash", function(self, elapsed)
    t = t + elapsed
    local a = t < 0.6 and t / 0.6 or (t < 2.6 and 1 or math.max(0, 1 - (t - 2.6) / 1))
    self:SetAlpha(a)
    if t > 3.7 then self:Hide() self:SetScript("OnUpdate", nil) end
  end))
end

function P:Enable()
  local opt = M:Opt("panels")
  local bottom = M:IsWanted("databar") and 24 or 4
  local left = Panel("MooUIChatPanel", "Chat panel", { "BOTTOMLEFT", UIParent, "BOTTOMLEFT", 4, bottom })
  local tabs = M.Child(_G, "GeneralDockManager")
  if tabs then
    M:AfterCombat("chat tabs", function()
      tabs:ClearAllPoints()
      tabs:SetPoint("BOTTOMLEFT", left.strip, "BOTTOMLEFT", 2, 1)
      tabs:SetPoint("BOTTOMRIGHT", left.strip, "BOTTOMRIGHT", -2, 1)
    end)
  end
  DockChat(left)
  if opt.right then
    local right = Panel("MooUIRightPanel", "Right panel", { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -4, bottom })
    if opt.dockMeter then DockMeter(right) end
  end
  if opt.top then TopBar() end
  if opt.splash then M:After(1.5, "splash", function() P:Splash() end) end
end
