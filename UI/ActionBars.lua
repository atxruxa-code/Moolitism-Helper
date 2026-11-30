-- Moo UI: action bars
-- Your action bars stay the game's own (so they keep working in combat and Edit Mode still
-- places them), restyled: square cropped icons with thin borders, the end-cap art gone, short
-- keybind labels, cleaner counts, and cooldown numbers on every cooldown in the game.
-- /mooui kb turns on quick keybinding: point at a button and press a key.

local _, ns = ...
local M = ns.UI

local AB = M:NewModule("actionbars", {
  label = "Action bar style",
  desc = "Square icons, thin borders, short keybinds, no end-cap art, cooldown numbers everywhere, and /mooui kb quick binding.",
  conflicts = { "Bartender4", "Dominos", "ElvUI", "OmniCC" },
  defaults = { macroNames = false, cooldownNumbers = true, hideArt = true, shortKeys = true },
})

-- every bar the game has, with the binding command each button uses
local BARS = {
  { "ActionButton", 12, "ACTIONBUTTON" },
  { "MultiBarBottomLeftButton", 12, "MULTIACTIONBAR1BUTTON" },
  { "MultiBarBottomRightButton", 12, "MULTIACTIONBAR2BUTTON" },
  { "MultiBarRightButton", 12, "MULTIACTIONBAR3BUTTON" },
  { "MultiBarLeftButton", 12, "MULTIACTIONBAR4BUTTON" },
  { "MultiBar5Button", 12, "MULTIACTIONBAR5BUTTON" },
  { "MultiBar6Button", 12, "MULTIACTIONBAR6BUTTON" },
  { "MultiBar7Button", 12, "MULTIACTIONBAR7BUTTON" },
  { "PetActionButton", 10, "BONUSACTIONBUTTON" },
  { "StanceButton", 10, "SHAPESHIFTBUTTON" },
}
AB.BARS = BARS

-- "SHIFT-MOUSEWHEELUP" -> "SWU"
local KEY_SHORT = {
  { "SHIFT%-", "S" }, { "CTRL%-", "C" }, { "ALT%-", "A" }, { "META%-", "M" },
  { "MOUSEWHEELUP", "WU" }, { "MOUSEWHEELDOWN", "WD" }, { "BUTTON", "M" }, { "MIDDLEMOUSE", "M3" },
  { "NUMPAD", "N" }, { "PAGEUP", "PU" }, { "PAGEDOWN", "PD" }, { "SPACE", "Sp" }, { "INSERT", "Ins" },
  { "DELETE", "Del" }, { "HOME", "Hm" }, { "END", "End" }, { "BACKSPACE", "Bs" }, { "CAPSLOCK", "Cap" },
  { "Mouse Button ", "M" }, { "Middle Mouse", "M3" }, { "Mouse Wheel Up", "WU" }, { "Mouse Wheel Down", "WD" },
  { "Num Pad ", "N" }, { "Shift%-", "S" }, { "Ctrl%-", "C" }, { "Alt%-", "A" }, { "Spacebar", "Sp" },
  { "s%-", "S" }, { "c%-", "C" }, { "a%-", "A" },
}
function AB.ShortKey(text)
  if type(text) ~= "string" or M.IsSecret(text) or text == "" then return text end
  if RANGE_INDICATOR and text == RANGE_INDICATOR then return text end
  for _, p in ipairs(KEY_SHORT) do text = text:gsub(p[1], p[2]) end
  return text
end

local styled = {}

local ART_KEYS = { "NormalTexture", "SlotBackground", "SlotArt", "FlyoutBorderShadow", "Border", "IconMask", "BorderShadow", "RightDivider", "BottomDivider" }
local function HideButtonArt(button)
  for _, key in ipairs(ART_KEYS) do
    local t = M.Child(button, key)
    if t and t.SetAlpha then t:SetAlpha(0) end
  end
  local normal = button.GetNormalTexture and button:GetNormalTexture()
  if normal then normal:SetAlpha(0) end
  local nt = M.Child(_G, (button:GetName() or "") .. "NormalTexture")
  if nt then nt:SetAlpha(0) end
end
AB.HideButtonArt = HideButtonArt

local function StyleHotkey(button)
  local hk = M.Child(button, "HotKey") or M.Child(_G, (button:GetName() or "") .. "HotKey")
  if not hk then return end
  M:Font(hk, 11)
  hk:ClearAllPoints()
  hk:SetPoint("TOPRIGHT", -2, -2)
  if M:Opt("actionbars").shortKeys then
    local text = hk:GetText()
    local short = AB.ShortKey(text)
    if short ~= text then hk:SetText(short) end
  end
end

function AB:Style(button)
  if not button or styled[button] or (button.IsForbidden and button:IsForbidden()) then return end
  styled[button] = true
  local name = button:GetName() or ""
  local opt = M:Opt("actionbars")
  local icon = M.Child(button, "icon") or M.Child(button, "Icon") or M.Child(_G, name .. "Icon")
  if icon then
    M:CropIcon(icon)
    if M.Child(button, "IconMask") and icon.RemoveMaskTexture then pcall(icon.RemoveMaskTexture, icon, button.IconMask) end
    icon:ClearAllPoints()
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
  end
  -- the round slot art and borders, now and whenever the game redraws them
  HideButtonArt(button)
  for _, method in ipairs({ "UpdateButtonArt", "SetNormalAtlas", "SetNormalTexture", "UpdateFlyout" }) do
    if type(button[method]) == "function" then hooksecurefunc(button, method, function(self) HideButtonArt(self) end) end
  end
  -- a flat frame behind the icon
  local bd = CreateFrame("Frame", nil, button)
  bd:SetAllPoints()
  bd:SetFrameLevel(math.max(0, (button:GetFrameLevel() or 1) - 1))
  M:Backdrop(bd)
  button.mooBD = bd
  -- the pushed/checked/highlight glow as square overlays
  local function Square(tex, r, g, b, a)
    if not tex then return end
    tex:SetTexture(M.WHITE)
    tex:SetVertexColor(r, g, b, a)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", 1, -1)
    tex:SetPoint("BOTTOMRIGHT", -1, 1)
  end
  Square(button.GetHighlightTexture and button:GetHighlightTexture(), 1, 1, 1, 0.18)
  Square(button.GetPushedTexture and button:GetPushedTexture(), 1, 0.85, 0.4, 0.3)
  Square(button.GetCheckedTexture and button:GetCheckedTexture(), 0.85, 0.7, 0.44, 0.35)
  -- texts
  local count = M.Child(button, "Count") or M.Child(_G, name .. "Count")
  if count then M:Font(count, 12) count:ClearAllPoints() count:SetPoint("BOTTOMRIGHT", -2, 2) end
  local macro = M.Child(button, "Name") or M.Child(_G, name .. "Name")
  if macro then
    M:Font(macro, 9)
    macro:SetAlpha(opt.macroNames and 1 or 0)
  end
  StyleHotkey(button)
  if button.UpdateHotkeys then hooksecurefunc(button, "UpdateHotkeys", function(self) StyleHotkey(self) end) end
  local cd = M.Child(button, "cooldown") or M.Child(_G, name .. "Cooldown")
  if cd then
    cd:ClearAllPoints()
    cd:SetPoint("TOPLEFT", 1, -1)
    cd:SetPoint("BOTTOMRIGHT", -1, 1)
  end
end

function AB:StyleAll()
  for _, bar in ipairs(BARS) do
    for i = 1, bar[2] do
      local b = _G[bar[1] .. i]
      if b then self:Style(b) end
    end
  end
end

function AB:HideArt()
  local bar = MainActionBar or MainMenuBar
  if not bar then return end
  for _, key in ipairs({ "EndCaps", "BorderArt", "ActionBarPageNumber", "Background" }) do
    local part = M.Child(bar, key)
    if part and part.SetAlpha then part:SetAlpha(0) end
  end
  for _, name in ipairs({ "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap", "MainMenuBarArtFrameBackground" }) do
    local t = M.Child(_G, name)
    if t and t.SetAlpha then t:SetAlpha(0) end
  end
end

---------------------------------------------------------------------------
-- Cooldown numbers on every cooldown (buttons, items, auras)
---------------------------------------------------------------------------

local function CooldownText(cd)
  if (cd.IsForbidden and cd:IsForbidden()) or cd.mooText or cd.noCooldownCount then return end
  cd.mooText = true
  if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(false) end
  local fs = cd.GetCountdownFontString and cd:GetCountdownFontString()
  if fs then
    local w = cd:GetWidth()
    local size = (type(w) == "number" and w > 0) and math.max(9, math.min(18, math.floor(w * 0.42))) or 14
    M:Font(fs, size)
  end
end

function AB:CooldownNumbers()
  local sample = M.Child(_G, "ActionButton1Cooldown") or M.Child(M.Child(_G, "ActionButton1"), "cooldown")
  local mt = sample and getmetatable(sample)
  local index = mt and mt.__index
  if type(index) == "table" and index.SetCooldown then
    hooksecurefunc(index, "SetCooldown", function(cd) CooldownText(cd) end)
  end
  -- the game's own setting, which its buttons follow
  if SetCVar then pcall(SetCVar, "countdownForCooldowns", "1") end
end

---------------------------------------------------------------------------
-- Quick keybinding: /mooui kb, then point at a button and press a key (Escape clears it)
---------------------------------------------------------------------------

local binder
local function BindingCommand(button)
  if not button then return end
  local name = button:GetName()
  if not name then return end
  for _, bar in ipairs(BARS) do
    local index = name:match("^" .. bar[1] .. "(%d+)$")
    if index then return bar[3] .. index end
  end
end

local IGNORE = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, UNKNOWN = 1, LMETA = 1, RMETA = 1 }
local MOUSE = { LeftButton = false, RightButton = false, MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

local function Bind(key)
  local button, cmd = binder.button, binder.command
  if not cmd or InCombatLockdown() then return end
  if key == "ESCAPE" then
    for _, k in ipairs({ GetBindingKey(cmd) }) do SetBinding(k) end
    ns:Print("Moo UI: cleared " .. (binder.label or cmd) .. ".")
  else
    if IGNORE[key] then return end
    local mods = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
    SetBinding(mods .. key, cmd)
    ns:Print(("Moo UI: %s bound to %s."):format(mods .. key, binder.label or cmd))
  end
  if SaveBindings and GetCurrentBindingSet then SaveBindings(GetCurrentBindingSet()) end
  if button and button.UpdateHotkeys then pcall(button.UpdateHotkeys, button, button.buttonType) end
end

function AB:ToggleBinding(on)
  if InCombatLockdown() then ns:Print("Moo UI: keybinds can't change in combat.") return end
  if not binder then
    binder = CreateFrame("Button", "MooUIBinder", UIParent)
    binder:SetFrameStrata("DIALOG")
    binder:EnableMouse(true)
    binder:EnableKeyboard(true)
    binder:EnableMouseWheel(true)
    binder:RegisterForClicks("AnyUp")
    M:Backdrop(binder, 0.35)
    binder:SetScript("OnKeyDown", function(_, key) Bind(key) end)
    binder:SetScript("OnMouseWheel", function(_, delta) Bind(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    binder:SetScript("OnClick", function(_, button)
      local key = MOUSE[button]
      if key then Bind(key) end
    end)
    binder:SetScript("OnLeave", function(self) self:Hide() end)
    binder:Hide()
    -- follow the pointer over action buttons
    local watcher = CreateFrame("Frame")
    watcher:SetScript("OnUpdate", M:Safe("quick keybind", function()
      if not AB.binding or InCombatLockdown() then return end
      local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
      if focus == binder or not focus then return end
      local cmd = BindingCommand(focus)
      if cmd then
        binder.button, binder.command = focus, cmd
        binder.label = focus:GetName()
        binder:ClearAllPoints()
        binder:SetAllPoints(focus)
        binder:Show()
      end
    end))
    AB.watcher = watcher
  end
  if on == nil then on = not self.binding end
  self.binding = on
  if not on then binder:Hide() end
  ns:Print(on and "Moo UI keybinding: point at an action button and press a key (Escape clears it). /mooui kb again to finish."
    or "Moo UI keybinding finished.")
end

function AB:Enable()
  local opt = M:Opt("actionbars")
  self:StyleAll()
  if opt.hideArt then self:HideArt() end
  if opt.cooldownNumbers then self:CooldownNumbers() end
  -- bars that appear later (pet bar, stances) and hotkeys the game rewrites
  ns:On("UPDATE_BINDINGS", function() for b in pairs(styled) do StyleHotkey(b) end end)
  ns:On("PET_BAR_UPDATE", function() M:AfterCombat("style bars", function() AB:StyleAll() end) end)
  ns:On("UPDATE_SHAPESHIFT_FORMS", function() M:AfterCombat("style bars", function() AB:StyleAll() end) end)
end
