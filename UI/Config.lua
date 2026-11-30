-- Moo UI: the installer and the settings window
--   /mooui            settings (or the installer, the first time)
--   /mooui move       move frames            /mooui kb      quick keybinding
--   /mooui reset      put every frame back   /mooui install run the installer again
--   /mooui off        turn Moo UI off (back to the game's own interface after a reload)

local _, ns = ...
local M = ns.UI

-- friendly names for module options
local LABELS = {
  party = "Party frames", boss = "Boss frames", castbars = "Cast bars", auras = "Auras on frames", healthText = "Health text",
  classColor = "Class-colored health", comboPoints = "Combo points", threat = "Tank threat colors", percent = "Health percent",
  macroNames = "Macro names on buttons", cooldownNumbers = "Cooldown numbers everywhere", hideArt = "Hide bar end-cap art",
  shortKeys = "Short keybind labels", itemLevels = "Item levels", coords = "Coordinates", clock = "Clock", drawer = "Addon button drawer",
  urls = "Clickable web links", copy = "Copy button on chat", editTop = "Chat input above the chat",
  cursor = "Tooltips follow the cursor", ids = "Item and spell IDs", target = "Show the unit's target", hideInCombat = "Hide unit tooltips in combat",
  markers = "Marker bar in groups", fightClock = "Boss fight clock", sound = "Timer sounds",
  repair = "Auto repair", guildRepair = "Use guild funds to repair", sellJunk = "Sell junk at merchants", fastLoot = "Fast looting",
  errors = "Hide error spam in combat", mail = "Open-all button for mail", afk = "AFK screen", quests = "Auto accept and turn in quests (Shift skips)",
  portraits = "3D portraits", sideBars = "Side action bars", xp = "Experience and reputation bars", micro = "Slim micro menu",
  hideBags = "Hide the bag bar", right = "Right panel", top = "Top bar", splash = "Login splash", dockMeter = "Moo Meter in the right panel",
  fonts = "Cleaner fonts everywhere", windows = "Skin every game window", tracker = "Quest tracker style", hideBlizzard = "Hide Blizzard raid frames",
  rares = "Rare and treasure alerts", combat = "Combat enter/leave flash", durability = "Low durability warning",
  mapCoords = "World map coordinates", shotLevel = "Screenshot on level up", shotAchievement = "Screenshot on achievements",
  hideTalkingHead = "Hide talking heads",
  text = "Numbers on the bars", worldMap = "Pins on the world map", minimap = "Pins on the minimap", rolls = "Moo loot roll frames",
  atCursor = "Loot window at the cursor", debuffs = "Your debuffs on enemy plates", markers = "Quest, rare and elite marks",
  history = "Keep chat across reloads", emotes = ":moo: emotes in chat", whisperSound = "Sound on whispers",
}

---------------------------------------------------------------------------
-- Widgets
---------------------------------------------------------------------------

local function Button(parent, text, w, h, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 22)
  M:Backdrop(b)
  b.text = M:Text(b, 12, "CENTER", 0, 0)
  b.text:SetText(text)
  b:SetScript("OnEnter", function(self) local c = M:Colors().accent M:SetBorderColor(self, c[1], c[2], c[3], 1) end)
  b:SetScript("OnLeave", function(self) local c = M:Colors().border M:SetBorderColor(self, c[1], c[2], c[3], c[4]) end)
  b:SetScript("OnClick", function(self) onClick(self) end)
  return b
end

local function Check(parent, label, get, set, tip)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(260, 20)
  local box = CreateFrame("Frame", nil, b)
  box:SetSize(14, 14)
  box:SetPoint("LEFT", 0, 0)
  M:Backdrop(box)
  box.fill = box:CreateTexture(nil, "ARTWORK")
  box.fill:SetPoint("TOPLEFT", 3, -3)
  box.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  box.fill:SetTexture(M.WHITE)
  b.text = M:Text(b, 12, "LEFT", 20, 0, "")
  b.text:SetText(label)
  b.text:SetPoint("RIGHT", 0, 0)
  b.text:SetJustifyH("LEFT")
  function b:Refresh()
    local c = M:Colors().accent
    box.fill:SetVertexColor(c[1], c[2], c[3], 1)
    box.fill:SetShown(get() and true or false)
  end
  b:SetScript("OnClick", function(self) set(not get()) self:Refresh() if M.dirty then M:MarkDirty() end end)
  if tip then
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(tip, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  b:Refresh()
  return b
end

local function Window(name, w, h, title)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetClampedToScreen(true)
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  M:Backdrop(f, 0.97)
  tinsert(UISpecialFrames, name)
  local c = M:Colors().accent
  f.title = M:Text(f, 16, "TOPLEFT", 14, -12)
  f.title:SetText(title)
  f.title:SetTextColor(c[1], c[2], c[3])
  local close = Button(f, "x", 22, 22, function() f:Hide() end)
  close:SetPoint("TOPRIGHT", -8, -8)
  return f
end

-- a scrollable page; returns the content frame
local function Scroller(parent, top)
  local scroll = CreateFrame("ScrollFrame", nil, parent)
  scroll:SetPoint("TOPLEFT", 14, top)
  scroll:SetPoint("BOTTOMRIGHT", -14, 48)
  scroll:EnableMouseWheel(true)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(600, 10)
  scroll:SetScrollChild(content)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (content:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40)))
  end)
  return content, scroll
end

local function ModuleNote(key)
  local mod = M.modules[key]
  local other = M:Conflict(key)
  if other then return ("|cffff9933(%s is loaded, so this is skipped)|r"):format(other) end
  if mod.failed then return "|cffff4040(hit an error: /moo errors)|r" end
  return ""
end

---------------------------------------------------------------------------
-- The installer
---------------------------------------------------------------------------

local installer
local THEME_NAMES = M.THEME_NAMES

-- a slider: label, min, max, step, get, set (set runs as you drag)
local function Slider(parent, label, lo, hi, step, get, set, fmt)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(280, 36)
  holder.text = M:Text(holder, 11, "TOPLEFT", 0, 0, "")
  local s = CreateFrame("Slider", nil, holder)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(220, 12)
  s:SetPoint("TOPLEFT", 0, -18)
  M:Backdrop(s)
  local thumb = s:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(M.WHITE)
  thumb:SetSize(10, 14)
  local c = M:Colors().accent
  thumb:SetVertexColor(c[1], c[2], c[3], 1)
  s:SetThumbTexture(thumb)
  s:SetMinMaxValues(lo, hi)
  s:SetValueStep(step)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  local function Label(v) holder.text:SetText(("%s: %s"):format(label, (fmt or "%s"):format(v))) end
  s:SetValue(get())
  Label(get())
  s:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v / step + 0.5) * step
    Label(v)
    set(v)
  end)
  holder.slider = s
  return holder
end
M.ConfigSlider = Slider

local function InstallerPages(f)
  local pages = {}
  -- 1. welcome
  local p = CreateFrame("Frame", nil, f)
  p:SetAllPoints()
  local text = M:Text(p, 13, "TOPLEFT", 18, -46, "")
  text:SetPoint("RIGHT", -18, 0)
  text:SetJustifyH("LEFT")
  text:SetSpacing(4)
  text:SetText("Moo UI is a whole new interface, built into Moolitism Helper.\n\n" ..
    "Flat class-colored unit frames with cast bars and auras. Slim nameplates with threat colors. Restyled action " ..
    "bars with cooldown numbers and quick keybinding. One bag for everything. A square minimap. Cleaner chat " ..
    "with copyable links. Better tooltips. An info bar. Pull and break timers for your group. Auto repair, junk " ..
    "selling, fast loot, item levels, an AFK screen, and more.\n\n" ..
    "Every part can be switched off, and anything another addon already does (Baganator, Plater, Bartender...) " ..
    "is left to that addon. You can move every frame with /mooui move.\n\n" ..
    "Nothing changes until you finish this installer.")
  pages[1] = p
  -- 2. look
  p = CreateFrame("Frame", nil, f)
  p:SetAllPoints()
  local head = M:Text(p, 14, "TOPLEFT", 18, -46)
  head:SetText("Pick a look")
  local y = -76
  local themeChecks = {}
  for _, key in ipairs(M.THEME_ORDER) do
    local c = Check(p, THEME_NAMES[key], function() return M.db.theme == key end, function()
      M.db.theme = key
      for _, other in ipairs(themeChecks) do other:Refresh() end
    end)
    c:SetPoint("TOPLEFT", 24 + ((#themeChecks) % 2) * 280, y)
    themeChecks[#themeChecks + 1] = c
    if #themeChecks % 2 == 0 then y = y - 24 end
  end
  y = y - 16
  local px = Check(p, "Pixel-perfect scale (sets the game's UI scale so borders are exactly one pixel)",
    function() return M.db.pixelScale end, function(v) M.db.pixelScale = v end)
  px:SetWidth(560)
  px:SetPoint("TOPLEFT", 24, y)
  pages[2] = p
  -- 3. modules
  p = CreateFrame("Frame", nil, f)
  p:SetAllPoints()
  head = M:Text(p, 14, "TOPLEFT", 18, -46)
  head:SetText("Pick the parts you want")
  y = -76
  for _, key in ipairs(M.order) do
    local mod = M.modules[key]
    local c = Check(p, mod.label .. "  " .. ModuleNote(key), function()
      local v = M.db.modules[key]
      if v == nil then return mod.default ~= false end
      return v
    end, function(v) M.db.modules[key] = v end, mod.desc)
    c:SetWidth(560)
    c:SetPoint("TOPLEFT", 24, y)
    y = y - 24
  end
  pages[3] = p
  -- 4. done
  p = CreateFrame("Frame", nil, f)
  p:SetAllPoints()
  text = M:Text(p, 13, "TOPLEFT", 18, -46, "")
  text:SetPoint("RIGHT", -18, 0)
  text:SetJustifyH("LEFT")
  text:SetSpacing(4)
  text:SetText("All set. Click Finish to reload your interface with Moo UI.\n\n" ..
    "Afterwards:\n  /mooui  settings\n  /mooui move  move any frame (right-click a box to put it back)\n" ..
    "  /mooui kb  quick keybinding\n  /mpull 10  a pull timer for your group\n  /mooui off  back to the game's own interface\n\n" ..
    "If anything misbehaves, /moo errors shows what happened, and that part switches itself off. Moo.")
  pages[4] = p
  return pages
end

function M:ShowInstaller()
  if InCombatLockdown() then ns:Print("Moo UI: the installer opens after combat.") return end
  if not installer then
    installer = Window("MooUIInstaller", 620, 440, "Moo UI")
    local pages = InstallerPages(installer)
    installer.pages, installer.page = pages, 1
    installer.step = M:Text(installer, 11, "BOTTOMLEFT", 16, 18)
    local back, nextB
    local function Show()
      for i, pg in ipairs(pages) do pg:SetShown(i == installer.page) end
      installer.step:SetText(("Step %d of %d"):format(installer.page, #pages))
      back:SetShown(installer.page > 1)
      nextB.text:SetText(installer.page == #pages and "Finish" or (installer.page == 1 and "Install" or "Next"))
    end
    nextB = Button(installer, "Install", 100, 24, function()
      if installer.page < #pages then installer.page = installer.page + 1 Show() return end
      M.db.installed, M.db.declined = true, false
      ReloadUI()
    end)
    nextB:SetPoint("BOTTOMRIGHT", -14, 12)
    back = Button(installer, "Back", 80, 24, function() installer.page = installer.page - 1 Show() end)
    back:SetPoint("RIGHT", nextB, "LEFT", -8, 0)
    local later = Button(installer, "Not now", 80, 24, function()
      M.db.declined = true
      installer:Hide()
      ns:Print("Moo UI: no changes. Type /mooui whenever you want the new interface.")
    end)
    later:SetPoint("RIGHT", back, "LEFT", -8, 0)
    installer.Show2 = Show
  end
  installer.page = 1
  installer.Show2()
  installer:Show()
end

---------------------------------------------------------------------------
-- The settings window
---------------------------------------------------------------------------

local config
function M:MarkDirty()
  if config and config.reload then config.reload.text:SetText("|cffffd100Reload to apply|r") end
end
M.dirty = true

local function Section(content, y, text)
  local fs = M:Text(content, 14, "TOPLEFT", 0, y)
  local c = M:Colors().accent
  fs:SetTextColor(c[1], c[2], c[3])
  fs:SetText(text)
  return y - 24
end

local function BuildConfig()
  config = Window("MooUIConfig", 640, 520, "Moo UI settings")
  local content = Scroller(config, -44)
  local y = 0
  -- tools
  y = Section(content, y, "Tools")
  local tools = {
    { "Move frames", function() config:Hide() M:ToggleMovers(true) end },
    { "Keybind mode", function() config:Hide() if M.modules.actionbars.ToggleBinding then M.modules.actionbars:ToggleBinding(true) end end },
    { "Reset positions", function() M:ResetPositions() ns:Print("Moo UI: every frame is back in its place.") end },
    { "Installer", function() config:Hide() M:ShowInstaller() end },
    { "Export profile", function() M:ShowExport() end },
    { "Import profile", function() config:Hide() M:ShowImport() end },
  }
  for i, t in ipairs(tools) do
    local b = Button(content, t[1], 140, 22, t[2])
    b:SetPoint("TOPLEFT", ((i - 1) % 4) * 148, y - math.floor((i - 1) / 4) * 28)
  end
  y = y - 36 - math.floor((#tools - 1) / 4) * 28
  -- look
  y = Section(content, y, "Look")
  local themeChecks = {}
  for i, key in ipairs(M.THEME_ORDER) do
    local c = Check(content, THEME_NAMES[key], function() return M.db.theme == key end, function()
      M.db.theme = key
      for _, other in ipairs(themeChecks) do other:Refresh() end
      M:MarkDirty()
    end)
    c:SetWidth(190)
    c:SetPoint("TOPLEFT", ((i - 1) % 3) * 200, y)
    themeChecks[#themeChecks + 1] = c
    if i % 3 == 0 then y = y - 22 end
  end
  y = y - 30
  -- sizes
  local scale = Slider(content, "Moo UI size", 0.6, 1.6, 0.05, function() return M.db.scale end,
    function(v) M:ApplyScale(v) end, "%.2f")
  scale:SetPoint("TOPLEFT", 0, y)
  local text = Slider(content, "Text size (+points, after reload)", 0, 6, 1, function() return M.db.textBoost end,
    function(v) M.db.textBoost = v M:MarkDirty() end)
  text:SetPoint("TOPLEFT", 300, y)
  y = y - 44
  local buttons = Slider(content, "Action button size (after reload)", 30, 60, 2, function() return M:Opt("layout").size end,
    function(v) M:Opt("layout").size = v M:MarkDirty() end)
  buttons:SetPoint("TOPLEFT", 0, y)
  y = y - 44
  local px = Check(content, "Pixel-perfect scale", function() return M.db.pixelScale end, function(v) M.db.pixelScale = v end)
  px:SetPoint("TOPLEFT", 0, y)
  y = y - 34
  -- modules and their options
  y = Section(content, y, "Parts")
  for _, key in ipairs(M.order) do
    local mod = M.modules[key]
    local state = mod.active and "|cff40ff40on|r" or (mod.skipped and "|cffff9933skipped|r") or (mod.failed and "|cffff4040error|r") or "|cff999999off|r"
    local c = Check(content, ("%s  (%s)  %s"):format(mod.label, state, ModuleNote(key)), function()
      local v = M.db.modules[key]
      if v == nil then return mod.default ~= false end
      return v
    end, function(v) M.db.modules[key] = v end, mod.desc)
    c:SetWidth(600)
    c:SetPoint("TOPLEFT", 0, y)
    y = y - 22
    -- its yes/no options, two per row
    local opt = M:Opt(key)
    local keys = {}
    for k, v in pairs(mod.defaults or {}) do if type(v) == "boolean" then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) return (LABELS[a] or a) < (LABELS[b] or b) end)
    for i, k in ipairs(keys) do
      local oc = Check(content, LABELS[k] or k, function() return opt[k] end, function(v) opt[k] = v end)
      oc:SetWidth(270)
      oc:SetPoint("TOPLEFT", 24 + ((i - 1) % 2) * 290, y)
      if i % 2 == 0 or i == #keys then y = y - 20 end
    end
    y = y - 8
  end
  content:SetHeight(-y + 20)
  -- bottom row
  config.reload = Button(config, "Reload", 120, 24, function() ReloadUI() end)
  config.reload:SetPoint("BOTTOMRIGHT", -14, 12)
  local off = Button(config, "Turn Moo UI off", 140, 24, function()
    M.db.installed = false
    M.db.declined = true
    ReloadUI()
  end)
  off:SetPoint("BOTTOMLEFT", 14, 12)
end

function M:ShowConfig()
  if not self.db.installed then self:ShowInstaller() return end
  if InCombatLockdown() then ns:Print("Moo UI: settings open after combat.") return end
  if not config then BuildConfig() end
  config:Show()
end

function M:Slash(msg)
  msg = (msg or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  if not self.db then return end
  if msg == "move" or msg == "unlock" or msg == "lock" then
    if not self.db.installed then ns:Print("Moo UI isn't on yet: /mooui to install it.") return end
    self:ToggleMovers()
  elseif msg == "kb" or msg == "bind" or msg == "keybind" then
    if self:IsActive("actionbars") then self.modules.actionbars:ToggleBinding() else ns:Print("Moo UI: the action bar part is off.") end
  elseif msg == "reset" then
    self:ResetPositions()
    ns:Print("Moo UI: every frame is back in its place.")
  elseif msg == "export" then
    self:ShowExport()
  elseif msg == "import" then
    self:ShowImport()
  elseif msg == "install" then
    self:ShowInstaller()
  elseif msg == "off" then
    self.db.installed, self.db.declined = false, true
    ns:Print("Moo UI is off. /reload to get the game's own interface back; /mooui to turn it on again.")
  elseif msg == "status" then
    for _, key in ipairs(self.order) do
      local mod = self.modules[key]
      ns:Print(("%s: %s"):format(mod.label, mod.active and "on" or (mod.skipped and ("skipped, " .. mod.skipped .. " does it"))
        or (mod.failed and "error") or "off"))
    end
  else
    self:ShowConfig()
  end
end

SLASH_MOOUI1, SLASH_MOOUI2 = "/mooui", "/mui"
SlashCmdList.MOOUI = function(msg) M:Slash(msg) end
