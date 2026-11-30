-- Moo UI: core
-- A full interface replacement that lives inside Moolitism Helper: unit frames, nameplates,
-- action bar styling, bags, minimap, chat, tooltips, an info bar, raid tools and a pile of
-- quality-of-life helpers. Everything is a module that can be switched off, and nothing
-- changes until you run the installer (/mooui).
--
-- Ground rules, because this client is strict:
--   * Secure frames (unit frames, buttons that cast) are only created, moved or reparented
--     out of combat. Anything that needs to happen in combat waits for it to end (AfterCombat).
--   * Health, power and names can be "secret" values in combat. They go straight into status
--     bars and font strings, which accept them; Moo UI never does arithmetic on them.
--   * Every script and event handler runs inside ns.Safe, so a bug is recorded once
--     (/moo errors) and that piece switches off instead of erroring every frame.
--   * A module steps aside when a dedicated addon for the same job is loaded.

local _, ns = ...

local M = {}
ns.UI = M
M.modules, M.order = {}, {}

local IsSecret = issecretvalue or function() return false end
M.IsSecret = IsSecret

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

M.DEFAULTS = {
  installed = false,   -- the installer finished (Moo UI is on)
  declined = false,    -- "not now" on the welcome screen
  theme = "moo",       -- see M.THEME_ORDER
  scale = 1,           -- every Moo UI frame is drawn at this size (the /mooui slider)
  textBoost = 2,       -- Moo UI's own text, this many points larger than its base sizes
  pixelScale = false,  -- set the UI scale so one pixel is one screen pixel
  modules = {},        -- key -> true/false (missing = the module's default)
  pos = {},            -- mover key -> { point, x, y } relative to UIParent
  opt = {},            -- module key -> its own settings table
}

local function Merge(t, d)
  for k, v in pairs(d) do
    if t[k] == nil then
      if type(v) == "table" then t[k] = {} Merge(t[k], v) else t[k] = v end
    elseif type(v) == "table" and type(t[k]) == "table" then
      Merge(t[k], v)
    end
  end
end

function M:InitDB()
  ns.db.ui = type(ns.db.ui) == "table" and ns.db.ui or {}
  self.db = ns.db.ui
  Merge(self.db, self.DEFAULTS)
  if not (self.THEME_NAMES[self.db.theme]) then self.db.theme = "moo" end
  self.db.scale = math.max(0.5, math.min(2, tonumber(self.db.scale) or 1))
  self.db.textBoost = math.max(0, math.min(8, math.floor(tonumber(self.db.textBoost) or 2)))
  self.TEXT_BOOST = self.db.textBoost
  -- 4.1.1: the first layout hid the bag bar and micro menu, emptied the pet bar, used small buttons
  -- and text, and docked the meter over the quest tracker. Those options go back to the new defaults.
  if (tonumber(self.db.rev) or 0) < 2 then
    local reset = { layout = { "size", "gap", "sideBars", "micro", "hideBags" }, panels = { "width", "height", "right", "dockMeter" },
      skins = { "fonts" }, databar = { "height" } }
    for mod, keys in pairs(reset) do
      local o = type(self.db.opt[mod]) == "table" and self.db.opt[mod]
      if o then for _, k in ipairs(keys) do o[k] = nil end end
    end
    for _, key in ipairs({ "petbar", "stancebar", "micro", "bar4", "bar5", "MooUIRightPanel" }) do self.db.pos[key] = nil end
    self.db.rev = 2
  end
  for key, pos in pairs(self.db.pos) do
    if type(pos) ~= "table" or type(pos[1]) ~= "string" or type(pos[2]) ~= "number" or type(pos[3]) ~= "number" then
      self.db.pos[key] = nil
    end
  end
end

-- a module's own settings, with its defaults filled in
function M:Opt(key)
  local mod = self.modules[key]
  self.db.opt[key] = type(self.db.opt[key]) == "table" and self.db.opt[key] or {}
  if mod and mod.defaults then Merge(self.db.opt[key], mod.defaults) end
  return self.db.opt[key]
end

---------------------------------------------------------------------------
-- Look and feel
---------------------------------------------------------------------------

M.WHITE = "Interface\\Buttons\\WHITE8X8"
M.BAR = "Interface\\Buttons\\WHITE8X8"
M.FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
M.NUMBER_FONT = NumberFontNormal and NumberFontNormal.GetFont and select(1, NumberFontNormal:GetFont()) or M.FONT

local THEMES = {
  moo = { bg = { 0.07, 0.06, 0.05, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.85, 0.70, 0.44 }, panel = { 0.12, 0.10, 0.08, 0.95 } },
  dark = { bg = { 0.06, 0.06, 0.07, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.60, 0.60, 0.65 }, panel = { 0.10, 0.10, 0.11, 0.95 } },
  ocean = { bg = { 0.04, 0.07, 0.10, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.25, 0.70, 0.95 }, panel = { 0.06, 0.10, 0.14, 0.95 } },
  fel = { bg = { 0.04, 0.08, 0.04, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.45, 0.95, 0.20 }, panel = { 0.06, 0.11, 0.06, 0.95 } },
  blood = { bg = { 0.09, 0.04, 0.04, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.90, 0.20, 0.20 }, panel = { 0.13, 0.06, 0.06, 0.95 } },
  frost = { bg = { 0.07, 0.08, 0.10, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.70, 0.88, 1.00 }, panel = { 0.10, 0.12, 0.15, 0.95 } },
  royal = { bg = { 0.07, 0.04, 0.10, 0.92 }, border = { 0, 0, 0, 1 }, accent = { 0.70, 0.45, 1.00 }, panel = { 0.10, 0.06, 0.14, 0.95 } },
}
M.THEME_ORDER = { "moo", "class", "dark", "ocean", "fel", "blood", "frost", "royal" }
M.THEME_NAMES = { moo = "Moo (cream and gold)", class = "Class color", dark = "Dark grey", ocean = "Ocean", fel = "Fel green",
  blood = "Blood red", frost = "Frost", royal = "Royal purple" }

function M:ClassColor(class)
  local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS or {})[class]
  if c then return c.r, c.g, c.b end
  return 0.6, 0.6, 0.6
end

-- the current colors: bg, border, accent (r, g, b tables)
function M:Colors()
  local theme = self.db and self.db.theme or "moo"
  if theme == "class" then
    local t = THEMES.dark
    local r, g, b = self:ClassColor(select(2, UnitClass("player")))
    return { bg = t.bg, border = t.border, accent = { r, g, b }, panel = t.panel }
  end
  return THEMES[theme] or THEMES.moo
end

-- one physical screen pixel in UIParent units
function M:Pixel()
  local h
  if GetPhysicalScreenSize then h = select(2, GetPhysicalScreenSize()) end
  local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  if type(h) ~= "number" or h <= 0 or type(scale) ~= "number" or scale <= 0 then return 1 end
  return 768 / h / scale
end

-- a flat background with a 1-pixel border, drawn with plain textures (no templates needed)
function M:Backdrop(f, bgAlpha, inset)
  if f.mooBG then return f.mooBG end
  local c = self:Colors()
  local px = self:Pixel()
  local d = { textures = {} }
  local bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetTexture(self.WHITE)
  bg:SetVertexColor(c.bg[1], c.bg[2], c.bg[3], bgAlpha or c.bg[4])
  bg:SetPoint("TOPLEFT", -(inset or 0), inset or 0)
  bg:SetPoint("BOTTOMRIGHT", inset or 0, -(inset or 0))
  d.bg = bg
  local function Edge(p1, p2, horizontal)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    t:SetTexture(self.WHITE)
    t:SetVertexColor(c.border[1], c.border[2], c.border[3], c.border[4])
    t:SetPoint(p1, bg, p1)
    t:SetPoint(p2, bg, p2)
    if horizontal then t:SetHeight(px) else t:SetWidth(px) end
    d.textures[#d.textures + 1] = t
    return t
  end
  Edge("TOPLEFT", "TOPRIGHT", true)
  Edge("BOTTOMLEFT", "BOTTOMRIGHT", true)
  Edge("TOPLEFT", "BOTTOMLEFT", false)
  Edge("TOPRIGHT", "BOTTOMRIGHT", false)
  f.mooBG = d
  return d
end

function M:SetBorderColor(f, r, g, b, a)
  if not f.mooBG then return end
  for _, t in ipairs(f.mooBG.textures) do t:SetVertexColor(r, g, b, a or 1) end
end

M.TEXT_BOOST = 2 -- Moo UI's own text is drawn this many points larger than its base sizes (db.textBoost)
function M:Font(fs, size, flags)
  if fs and fs.SetFont then fs:SetFont(self.FONT, (size or 12) + self.TEXT_BOOST, flags or "OUTLINE") end
  return fs
end

function M:Text(parent, size, point, x, y, flags, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  self:Font(fs, size, flags)
  if point then fs:SetPoint(point, x or 0, y or 0) end
  fs:SetShadowOffset(0, 0)
  return fs
end

function M:StatusBar(parent, r, g, b)
  local bar = CreateFrame("StatusBar", nil, parent)
  bar:SetStatusBarTexture(self.BAR)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(1)
  if r then bar:SetStatusBarColor(r, g, b) end
  local bg = bar:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetTexture(self.WHITE)
  bg:SetVertexColor(0.1, 0.1, 0.1, 0.85)
  bar.bg = bg
  return bar
end

-- hide a frame's own art (used when skinning Blizzard frames)
function M:StripTextures(f, keep)
  if not f or not f.GetRegions then return end
  for _, region in ipairs({ f:GetRegions() }) do
    if region and region.GetObjectType and region:GetObjectType() == "Texture" and region ~= keep and not (keep and keep[region]) then
      region:SetAlpha(0)
    end
  end
end

-- a child region or frame the game hangs on one of its frames (button.HotKey, tooltip.NineSlice...),
-- or nil when that version of the game doesn't have it
function M.Child(f, key)
  if type(f) ~= "table" then return nil end
  local v = f[key]
  if type(v) == "table" then return v end
  return nil
end

-- the square icon crop every skinned button uses
function M:CropIcon(tex) if tex and tex.SetTexCoord then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end end

---------------------------------------------------------------------------
-- Combat-safe helpers
---------------------------------------------------------------------------

local pending, pendingOrder = {}, {}
-- run fn now, or as soon as combat ends (the latest fn per key wins)
function M:AfterCombat(key, fn)
  if not InCombatLockdown() then
    local ok, err = pcall(fn)
    if not ok then ns:LogError("Moo UI " .. key .. ": " .. tostring(err), "Moo UI " .. key) end
    return true
  end
  if not pending[key] then pendingOrder[#pendingOrder + 1] = key end
  pending[key] = fn
  return false
end

-- Blizzard frames we replace go here: a parent that is never shown
local hider = CreateFrame("Frame", "MooUIHider", UIParent)
hider:Hide()
M.hider = hider
function M:Kill(frame, keepEvents)
  if not frame then return end
  self:AfterCombat("kill " .. tostring(frame.GetName and frame:GetName() or frame), function()
    if not keepEvents and frame.UnregisterAllEvents then frame:UnregisterAllEvents() end
    frame:SetParent(hider)
    if frame.Hide then frame:Hide() end
  end)
end

function M:AddonLoaded(name)
  if C_AddOns and C_AddOns.IsAddOnLoaded then
    local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
    return ok and loaded and true or false
  end
  return IsAddOnLoaded and IsAddOnLoaded(name) and true or false
end

---------------------------------------------------------------------------
-- Modules
---------------------------------------------------------------------------
-- def = { label, desc, default = true/false, conflicts = { "AddonName", ... }, defaults = {...},
--         Enable = function(self) ... end }  (Enable runs once, at login or right after combat)

function M:NewModule(key, def)
  def.key = key
  self.modules[key] = def
  self.order[#self.order + 1] = key
  return def
end

function M:IsWanted(key)
  local mod = self.modules[key]
  if not mod or not self.db or not self.db.installed then return false end
  local v = self.db.modules[key]
  if v == nil then return mod.default ~= false end
  return v == true
end

-- the loaded addon that does this module's job, if any
function M:Conflict(key)
  local mod = self.modules[key]
  for _, name in ipairs(mod and mod.conflicts or {}) do
    if self:AddonLoaded(name) then return name end
  end
end

function M:IsActive(key) local mod = self.modules[key] return mod and mod.active == true end

local function EnableModule(mod)
  if mod.active then return end
  local other = M:Conflict(mod.key)
  if other then mod.skipped = other return end
  mod.active = true
  local ok, err = xpcall(function() mod:Enable() end, function(e)
    return tostring(e) .. ((debugstack and ("\n" .. tostring(debugstack(2, 6, 0)))) or "")
  end)
  if not ok then
    mod.failed = true
    ns:LogError("Moo UI " .. mod.key .. ": " .. tostring(err), "Moo UI " .. mod.key)
  end
end

function M:EnableModules()
  for _, key in ipairs(self.order) do
    if self:IsWanted(key) then
      local mod = self.modules[key]
      -- everything is set up out of combat; a /reload mid-fight finishes the job afterwards
      self:AfterCombat("enable " .. key, function() EnableModule(mod) end)
    end
  end
end

-- event and timer wrappers for modules
function M:On(event, where, fn) return ns:On(event, function(...) fn(...) end) end
function M:Safe(where, fn) return ns.Safe("Moo UI " .. where, fn) end
function M:After(sec, where, fn) C_Timer.After(sec, self:Safe(where, fn)) end

---------------------------------------------------------------------------
-- Movers: /mooui move shows a box over every Moo UI frame; drag it, and it stays
---------------------------------------------------------------------------

M.movers = {}
local moving = false

local function ApplyPosition(entry)
  local f = entry.frame
  local pos = M.db.pos[entry.key]
  local scale = M.db.scale or 1
  if f.SetScale and not entry.noScale then f:SetScale(scale) else scale = 1 end
  f:ClearAllPoints()
  if pos then
    -- saved in screen (UIParent) units; a scaled frame's offsets are in its own units
    f:SetPoint(pos[1], UIParent, pos[1], pos[2] / scale, pos[3] / scale)
  else
    local d = entry.default
    f:SetPoint(d[1], d[2] or UIParent, d[3] or d[1], d[4] or 0, d[5] or 0)
  end
end

-- default = { point, relativeTo, relativePoint, x, y }
function M:Mover(frame, key, label, default)
  local entry = { frame = frame, key = key, label = label, default = default }
  -- a Blizzard frame we only place (totems, the minimap's insides) keeps the game's own size
  if frame.GetName and frame:GetName() and not frame:GetName():find("^MooUI") then entry.noScale = true end
  self.movers[key] = entry
  self:AfterCombat("place " .. key, function() ApplyPosition(entry) end)
  return entry
end

local SNAP = 8
local selected -- the box the arrow keys move
local function SavePosition(entry, exact)
  local box = entry.box
  local scale = box:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local left, bottom = box:GetLeft(), box:GetBottom()
  if type(left) ~= "number" or type(bottom) ~= "number" then return end
  left, bottom = left * scale, bottom * scale
  if M.db.snap ~= false and not exact then
    left, bottom = math.floor(left / SNAP + 0.5) * SNAP, math.floor(bottom / SNAP + 0.5) * SNAP
  end
  M.db.pos[entry.key] = { "BOTTOMLEFT", math.floor(left + 0.5), math.floor(bottom + 0.5) }
  ApplyPosition(entry)
  box:ClearAllPoints()
  box:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", M.db.pos[entry.key][2] / scale, M.db.pos[entry.key][3] / scale)
end
M.SavePosition = SavePosition

local function Select(entry)
  if selected and selected.box then
    local c = M:Colors().accent
    M:SetBorderColor(selected.box, c[1], c[2], c[3], 1)
  end
  selected = entry
  if entry and entry.box then M:SetBorderColor(entry.box, 1, 1, 1, 1) end
end

-- arrow keys move the selected frame a pixel (ten with Shift)
function M:Nudge(dx, dy)
  if not selected or InCombatLockdown() then return end
  local pos = self.db.pos[selected.key]
  if not pos then SavePosition(selected, true) pos = self.db.pos[selected.key] end
  if not pos then return end
  local step = IsShiftKeyDown and IsShiftKeyDown() and 10 or 1
  pos[2], pos[3] = pos[2] + dx * step, pos[3] + dy * step
  ApplyPosition(selected)
  selected.box:ClearAllPoints()
  selected.box:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", pos[2], pos[3])
end

-- the grid and toolbar shown while moving frames
local grid, toolbar, keys
local function Grid()
  if grid then return grid end
  grid = CreateFrame("Frame", "MooUIGrid", UIParent)
  grid:SetAllPoints(UIParent)
  grid:SetFrameStrata("BACKGROUND")
  grid.lines = {}
  local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
  local c = M:Colors().accent
  local function Line(vertical, offset, center)
    local t = grid:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(M.WHITE)
    if center then t:SetVertexColor(c[1], c[2], c[3], 0.6) else t:SetVertexColor(1, 1, 1, 0.08) end
    if vertical then
      t:SetSize(1, h)
      t:SetPoint("TOP", grid, "TOP", offset, 0)
    else
      t:SetSize(w, 1)
      t:SetPoint("LEFT", grid, "LEFT", 0, offset)
    end
    grid.lines[#grid.lines + 1] = t
  end
  for x = 0, w / 2, 32 do Line(true, x, x == 0) if x > 0 then Line(true, -x) end end
  for y = 0, h / 2, 32 do Line(false, y, y == 0) if y > 0 then Line(false, -y) end end
  grid:Hide()
  return grid
end

local function Toolbar()
  if toolbar then return toolbar end
  toolbar = CreateFrame("Frame", "MooUIMoverBar", UIParent)
  toolbar:SetSize(420, 30)
  toolbar:SetPoint("TOP", UIParent, "TOP", 0, -60)
  toolbar:SetFrameStrata("FULLSCREEN_DIALOG")
  M:Backdrop(toolbar, 0.95)
  local function Btn(i, label, fn)
    local b = CreateFrame("Button", nil, toolbar)
    b:SetSize(96, 22)
    b:SetPoint("LEFT", 6 + (i - 1) * 102, 0)
    M:Backdrop(b)
    b.text = M:Text(b, 11, "CENTER", 0, 0)
    b.text:SetText(label)
    b:SetScript("OnClick", function(self) fn(self) end)
    return b
  end
  toolbar.grid = Btn(1, "Grid: on", function(self)
    local g = Grid()
    g:SetShown(not g:IsShown())
    self.text:SetText("Grid: " .. (g:IsShown() and "on" or "off"))
  end)
  toolbar.snap = Btn(2, "Snap: " .. (M.db.snap == false and "off" or "on"), function(self)
    M.db.snap = M.db.snap == false
    self.text:SetText("Snap: " .. (M.db.snap == false and "off" or "on"))
  end)
  Btn(3, "Reset all", function() M:ResetPositions() M:ToggleMovers(false) M:ToggleMovers(true) end)
  Btn(4, "Done", function() M:ToggleMovers(false) end)
  -- arrow keys nudge the selected frame; other keys pass through to the game
  keys = CreateFrame("Frame", "MooUIMoverKeys", UIParent)
  keys:EnableKeyboard(true)
  keys:SetScript("OnKeyDown", function(self, key)
    local d = ({ UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } })[key]
    if d and selected then
      if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end
      M:Nudge(d[1], d[2])
    elseif self.SetPropagateKeyboardInput then
      self:SetPropagateKeyboardInput(true)
    end
  end)
  toolbar:Hide()
  keys:Hide()
  return toolbar
end

local function Box(entry)
  if entry.box then return entry.box end
  local box = CreateFrame("Frame", nil, UIParent)
  box:SetFrameStrata("DIALOG")
  box:SetMovable(true)
  box:EnableMouse(true)
  box:RegisterForDrag("LeftButton")
  box:SetClampedToScreen(true)
  M:Backdrop(box, 0.55)
  local c = M:Colors().accent
  M:SetBorderColor(box, c[1], c[2], c[3], 1)
  box.mooBG.bg:SetVertexColor(c[1] * 0.4, c[2] * 0.4, c[3] * 0.4, 0.55)
  box.label = M:Text(box, 11, "CENTER", 0, 0)
  box.label:SetText(entry.label)
  box:SetScript("OnDragStart", function(self) if not InCombatLockdown() then Select(entry) self:StartMoving() end end)
  box:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then Select(entry) end end)
  box:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if not InCombatLockdown() then SavePosition(entry) end
  end)
  box:SetScript("OnMouseUp", function(_, button)
    if button == "RightButton" and not InCombatLockdown() then
      M.db.pos[entry.key] = nil
      ApplyPosition(entry)
      M:PlaceBox(entry)
    end
  end)
  entry.box = box
  return box
end

function M:PlaceBox(entry)
  local box, f = Box(entry), entry.frame
  box:ClearAllPoints()
  box:SetAllPoints(f)
  local w, h = f:GetSize()
  if type(w) ~= "number" or w < 8 or type(h) ~= "number" or h < 8 then
    box:ClearAllPoints()
    box:SetPoint("CENTER", f, "CENTER")
    box:SetSize(80, 24)
  end
end

function M:ToggleMovers(on)
  if InCombatLockdown() then ns:Print("Moo UI: frames can't be moved in combat.") return end
  if on == nil then on = not moving end
  moving = on
  for _, entry in pairs(self.movers) do
    if on then
      self:PlaceBox(entry)
      -- detach the box from the frame while dragging, so the frame follows on drop
      local l, b = entry.box:GetLeft(), entry.box:GetBottom()
      local w, h = entry.box:GetSize()
      if type(l) == "number" and type(b) == "number" then
        entry.box:ClearAllPoints()
        entry.box:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
        entry.box:SetSize(w, h)
      end
      entry.box:Show()
    elseif entry.box then
      entry.box:Hide()
    end
  end
  Toolbar()
  Grid():SetShown(on)
  toolbar:SetShown(on)
  keys:SetShown(on)
  if toolbar.grid then toolbar.grid.text:SetText("Grid: " .. (on and "on" or "off")) end
  if not on then Select(nil) end
  if on then ns:Print("Moo UI: drag the boxes to move frames (they snap to the grid), click one and use the arrow keys to nudge it, right-click to put it back.") end
end
function M:IsMoving() return moving end

-- the size slider: every Moo UI frame at once
function M:ApplyScale(v)
  self.db.scale = math.max(0.5, math.min(2, tonumber(v) or 1))
  self:AfterCombat("ui scale apply", function()
    for _, entry in pairs(self.movers) do ApplyPosition(entry) end
  end)
end

function M:ResetPositions()
  if InCombatLockdown() then return end
  wipe(self.db.pos)
  for _, entry in pairs(self.movers) do ApplyPosition(entry) end
end

---------------------------------------------------------------------------
-- Start-up
---------------------------------------------------------------------------

ns:On("PLAYER_LOGIN", function()
  M:InitDB()
  if M.db.installed then
    if M.db.pixelScale then M:ApplyPixelScale() end
    M:EnableModules()
  elseif not M.db.declined and M.ShowInstaller then
    M:After(3, "installer", function() if not InCombatLockdown() then M:ShowInstaller() end end)
  end
end)

ns:On("PLAYER_REGEN_ENABLED", function()
  local keys = pendingOrder
  pendingOrder = {}
  for _, key in ipairs(keys) do
    local fn = pending[key]
    pending[key] = nil
    if fn then
      local ok, err = pcall(fn)
      if not ok then ns:LogError("Moo UI " .. key .. ": " .. tostring(err), "Moo UI " .. key) end
    end
  end
end)

-- one pixel = one screen pixel (an account setting the player chose in the installer)
function M:ApplyPixelScale()
  local h
  if GetPhysicalScreenSize then h = select(2, GetPhysicalScreenSize()) end
  if type(h) ~= "number" or h <= 0 then return end
  local scale = math.max(0.64, math.min(1.15, 768 / h))
  self:AfterCombat("ui scale", function()
    if SetCVar then
      SetCVar("useUiScale", "1")
      SetCVar("uiScale", tostring(scale))
    end
    UIParent:SetScale(scale)
  end)
end
