-- Moo UI: minimap
-- A square minimap with a thin border, mouse-wheel zoom, the zone above it, the time and your
-- coordinates below it, and every addon's minimap button tucked into a drawer you open with
-- the little arrow. Right-click the map for tracking, middle-click for the calendar.

local _, ns = ...
local M = ns.UI

local MM = M:NewModule("minimap", {
  label = "Minimap",
  desc = "Square minimap with zoom on the mouse wheel, zone, clock and coordinates, and a drawer for addon buttons.",
  conflicts = { "SexyMap", "ElvUI", "BasicMinimap" },
  defaults = { size = 180, coords = true, clock = true, drawer = true },
})

local holder

local function Place()
  if InCombatLockdown() then return end
  Minimap.mooPlacing = true
  Minimap:ClearAllPoints()
  Minimap:SetPoint("CENTER", holder, "CENTER")
  Minimap.mooPlacing = false
end

local function HideArt()
  for _, name in ipairs({ "MinimapCompassTexture", "MinimapBorder", "MinimapBorderTop", "MiniMapWorldMapButton",
    "MinimapZoomIn", "MinimapZoomOut", "MinimapNorthTag", "MinimapZoneTextButton", "MiniMapTrackingBackground", "GameTimeFrame" }) do
    local f = M.Child(_G, name)
    if f and f.SetAlpha then f:SetAlpha(0) end
    if f and f.EnableMouse and f:GetObjectType() ~= "Texture" and f:GetObjectType() ~= "FontString" then f:EnableMouse(false) end
  end
  for _, key in ipairs({ "ZoomIn", "ZoomOut" }) do
    local z = M.Child(Minimap, key)
    if z then z:Hide() z:SetAlpha(0) end
  end
  local cluster = M.Child(_G, "MinimapCluster")
  if cluster then
    for _, key in ipairs({ "BorderTop", "ZoneTextButton", "Tracking" }) do
      local part = M.Child(cluster, key)
      if part and part.SetAlpha then part:SetAlpha(0) end
      if part and part.EnableMouse then part:EnableMouse(false) end
    end
  end
end

---------------------------------------------------------------------------
-- The addon-button drawer
---------------------------------------------------------------------------

local drawer, collected = nil, {}
local SKIP = { MinimapBackdrop = 1, MiniMapMailFrame = 1, MinimapCluster = 1, MooUIMinimapToggle = 1 }

local function IsAddonButton(child)
  local name = child.GetName and child:GetName()
  if not name or SKIP[name] or collected[child] then return false end
  if child:GetObjectType() ~= "Button" and child:GetObjectType() ~= "Frame" then return false end
  return name:find("^LibDBIcon10_") or name:find("MinimapButton") or name:find("MiniMapButton")
end

local function Arrange()
  local size, perRow, i = 28, 6, 0
  for child in pairs(collected) do
    if child:IsShown() or child.mooWasShown then
      child:ClearAllPoints()
      child:SetPoint("TOPLEFT", drawer, "TOPLEFT", 6 + (i % perRow) * (size + 2), -6 - math.floor(i / perRow) * (size + 2))
      i = i + 1
    end
  end
  local rows = math.max(1, math.ceil(i / perRow))
  drawer:SetSize(12 + math.min(math.max(i, 1), perRow) * (size + 2) - 2, 12 + rows * (size + 2) - 2)
  drawer.count = i
end

local function Collect()
  if InCombatLockdown() then return end
  local found = false
  for _, child in ipairs({ Minimap:GetChildren() }) do
    if IsAddonButton(child) and not (child.IsProtected and child:IsProtected()) then
      collected[child] = true
      child.mooWasShown = child:IsShown()
      child:SetParent(drawer)
      child:SetFrameLevel(drawer:GetFrameLevel() + 2)
      -- LibDBIcon moves its buttons around the map edge while dragging: keep them in the drawer
      if child.SetScript then child:SetScript("OnDragStart", nil) child:SetScript("OnDragStop", nil) end
      found = true
    end
  end
  if found then Arrange() end
end

---------------------------------------------------------------------------

local function Coords()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return "" end
  local map = C_Map.GetBestMapForUnit("player")
  if type(map) ~= "number" or M.IsSecret(map) then return "" end
  local pos = C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return "" end
  local x, y = pos:GetXY()
  if type(x) ~= "number" or M.IsSecret(x) or x == 0 then return "" end
  return ("%.1f, %.1f"):format(x * 100, y * 100)
end

function MM:Enable()
  local opt = M:Opt("minimap")
  -- LibDBIcon and others ask this to draw buttons on a square map
  GetMinimapShape = function() return "SQUARE" end
  holder = CreateFrame("Frame", "MooUIMinimap", UIParent)
  holder:SetSize(opt.size, opt.size)
  M:Backdrop(holder, 1, 1)
  M:Mover(holder, "minimap", "Minimap", { "TOPRIGHT", UIParent, "TOPRIGHT", -12, -26 })
  Minimap:SetParent(holder)
  Minimap:SetSize(opt.size, opt.size)
  if Minimap.SetMaskTexture then Minimap:SetMaskTexture(M.WHITE) end
  Minimap:SetFrameLevel(holder:GetFrameLevel() + 1)
  Place()
  -- the game re-anchors the map when Edit Mode lays out the cluster: put it back
  hooksecurefunc(Minimap, "SetPoint", function(self)
    if self.mooPlacing then return end
    M:AfterCombat("minimap place", Place)
  end)
  HideArt()
  Minimap:EnableMouseWheel(true)
  Minimap:SetScript("OnMouseWheel", function(self, delta)
    local zoom = self:GetZoom() + (delta > 0 and 1 or -1)
    self:SetZoom(math.max(0, math.min(self:GetZoomLevels() - 1, zoom)))
  end)
  Minimap:HookScript("OnMouseUp", function(_, button)
    if button == "MiddleButton" then
      if ToggleCalendar then pcall(ToggleCalendar) end
    elseif button == "RightButton" then
      local tracking = M.Child(M.Child(_G, "MinimapCluster"), "Tracking")
      local b = M.Child(tracking, "Button") or tracking
      if b and b.OpenMenu then pcall(b.OpenMenu, b)
      elseif b and b.Click then pcall(b.Click, b) end
    end
  end)
  -- zone, clock, coordinates
  local zone = M:Text(holder, 12, "BOTTOM", 0, 0)
  zone:ClearAllPoints()
  zone:SetPoint("TOP", holder, "TOP", 0, -4)
  zone:SetWidth(opt.size - 10)
  zone:SetWordWrap(false)
  local strip = CreateFrame("Frame", nil, holder)
  strip:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -3)
  strip:SetPoint("TOPRIGHT", holder, "BOTTOMRIGHT", 0, -3)
  strip:SetHeight(18)
  M:Backdrop(strip)
  local clock = M:Text(strip, 11, "LEFT", 6, 0)
  local coords = M:Text(strip, 11, "RIGHT", -6, 0)
  local function Zone()
    local text = GetMinimapZoneText and GetMinimapZoneText() or ""
    local pvp = C_PvP and C_PvP.GetZonePVPInfo and C_PvP.GetZonePVPInfo() or (GetZonePVPInfo and GetZonePVPInfo())
    zone:SetText(text)
    if pvp == "sanctuary" then zone:SetTextColor(0.41, 0.8, 0.94)
    elseif pvp == "friendly" then zone:SetTextColor(0.1, 1, 0.1)
    elseif pvp == "hostile" then zone:SetTextColor(1, 0.1, 0.1)
    elseif pvp == "contested" then zone:SetTextColor(1, 0.7, 0)
    else zone:SetTextColor(1, 0.9, 0.7) end
  end
  ns:On("ZONE_CHANGED", Zone)
  ns:On("ZONE_CHANGED_INDOORS", Zone)
  ns:On("ZONE_CHANGED_NEW_AREA", Zone)
  ns:On("PLAYER_ENTERING_WORLD", Zone)
  Zone()
  local acc = 1
  strip:SetScript("OnUpdate", M:Safe("minimap clock", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.5 then return end
    acc = 0
    clock:SetText(opt.clock and date("%H:%M") or "")
    coords:SetText(opt.coords and Coords() or "")
  end))
  -- the drawer
  if opt.drawer then
    drawer = CreateFrame("Frame", "MooUIMinimapDrawer", holder)
    drawer:SetFrameStrata("MEDIUM")
    drawer:SetPoint("TOPRIGHT", holder, "TOPLEFT", -4, 0)
    M:Backdrop(drawer)
    drawer:Hide()
    local toggle = CreateFrame("Button", "MooUIMinimapToggle", holder)
    toggle:SetSize(16, 16)
    toggle:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 3, 3)
    toggle:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    M:Backdrop(toggle)
    toggle.text = M:Text(toggle, 11, "CENTER", 0, 0)
    toggle.text:SetText("<")
    toggle:SetScript("OnClick", function()
      Collect()
      drawer:SetShown(not drawer:IsShown())
      toggle.text:SetText(drawer:IsShown() and ">" or "<")
    end)
    toggle:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:SetText("Addon buttons", 1, 1, 1)
      GameTooltip:Show()
    end)
    toggle:SetScript("OnLeave", function() GameTooltip:Hide() end)
    M:After(3, "minimap buttons", Collect)
    M:After(12, "minimap buttons", Collect)
  end
end
