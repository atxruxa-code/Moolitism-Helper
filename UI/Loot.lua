-- Moo UI: Moo Loot
-- A compact loot window that opens at your cursor (quality-colored names, counts, click to take,
-- shift-click to link), and roll frames for group loot with Need, Greed and Pass and a timer bar.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end

local LT = M:NewModule("loot", {
  label = "Moo Loot",
  desc = "A compact loot window at your cursor and Moo-styled group loot roll frames.",
  conflicts = { "XLoot", "LovelyLoot", "ElvUI", "Butsu" },
  defaults = { rolls = true, atCursor = true },
})

local function QualityColor(q)
  local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c then return c.r, c.g, c.b end
  return 1, 1, 1
end

---------------------------------------------------------------------------
-- The loot window
---------------------------------------------------------------------------

local win
local ROW = 30

local function Row(i)
  local r = win.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, win)
  r:SetSize(230, ROW - 2)
  r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * ROW)
  r:RegisterForClicks("AnyUp")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW - 4, ROW - 4)
  r.icon:SetPoint("LEFT", 0, 0)
  M:CropIcon(r.icon)
  r.count = M:Text(r, 10, "BOTTOMRIGHT", 0, 0)
  r.count:ClearAllPoints()
  r.count:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 0, 1)
  r.name = M:Text(r, 12, "LEFT", ROW + 2, 0)
  r.name:SetPoint("RIGHT", -2, 0)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetTexture(M.WHITE)
  hl:SetVertexColor(1, 1, 1, 0.08)
  r:SetScript("OnClick", function(self)
    if IsModifiedClick and IsModifiedClick("CHATLINK") and self.link and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) return end
    LootSlot(self.slot)
  end)
  r:SetScript("OnEnter", function(self)
    if not self.slot then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetLootItem then pcall(GameTooltip.SetLootItem, GameTooltip, self.slot) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  win.rows[i] = r
  return r
end

function LT:Fill()
  local n = GetNumLootItems() or 0
  local shown = 0
  for slot = 1, n do
    local texture, name, quantity, _, quality, locked = GetLootSlotInfo(slot)
    if texture or name then
      shown = shown + 1
      local r = Row(shown)
      r.slot = slot
      r.link = GetLootSlotLink and GetLootSlotLink(slot)
      r.icon:SetTexture(texture)
      r.name:SetText(name or "")
      r.name:SetTextColor(QualityColor(quality))
      r.count:SetText((quantity or 0) > 1 and quantity or "")
      r.icon:SetDesaturated(locked and true or false)
      r:Show()
    end
  end
  for i = shown + 1, #win.rows do win.rows[i]:Hide() win.rows[i].slot = nil end
  win:SetHeight(30 + math.max(1, shown) * ROW)
  return shown
end

local function Open()
  if LT:Fill() == 0 then return end
  win:ClearAllPoints()
  if M:Opt("loot").atCursor and GetCursorPosition then
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale() or 1
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 30, y / s + 20)
  else
    win:SetPoint("CENTER", UIParent, "CENTER", -200, 0)
  end
  win:Show()
end

---------------------------------------------------------------------------
-- Roll frames
---------------------------------------------------------------------------

local rolls = {}
local ROLL_TYPES = { { 1, "Need", { 0.3, 0.9, 0.3 } }, { 2, "Greed", { 1, 0.8, 0.2 } }, { 0, "Pass", { 0.7, 0.7, 0.7 } } }

local function RollFrame(i)
  local f = rolls[i]
  if f then return f end
  f = CreateFrame("Frame", "MooUIRoll" .. i, UIParent)
  f:SetSize(320, 44)
  f:SetFrameStrata("HIGH")
  M:Backdrop(f)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(36, 36)
  f.icon:SetPoint("LEFT", 4, 0)
  M:CropIcon(f.icon)
  f.name = M:Text(f, 12, "TOPLEFT", 46, -6)
  f.name:SetWidth(160)
  f.name:SetWordWrap(false)
  f.name:SetJustifyH("LEFT")
  f.timer = M:StatusBar(f, 0.85, 0.7, 0.44)
  f.timer:SetPoint("BOTTOMLEFT", 46, 6)
  f.timer:SetSize(160, 8)
  f.buttons = {}
  for j, def in ipairs(ROLL_TYPES) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(36, 32)
    b:SetPoint("RIGHT", -6 - (3 - j) * 38, 0)
    M:Backdrop(b)
    b.text = M:Text(b, 10, "CENTER", 0, 0)
    b.text:SetText(def[2])
    b.text:SetTextColor(def[3][1], def[3][2], def[3][3])
    b:SetScript("OnClick", function()
      if f.rollID and RollOnLoot then RollOnLoot(f.rollID, def[1]) end
      f:Hide()
      f.rollID = nil
    end)
    f.buttons[def[2]] = b
  end
  f:SetScript("OnUpdate", M:Safe("loot roll", function(self)
    if not self.rollID or not GetLootRollTimeLeft then return end
    local left = Plain(GetLootRollTimeLeft(self.rollID))
    if left then self.timer:SetValue(left) end
    if left and left <= 0 then self:Hide() self.rollID = nil end
  end))
  f:SetScript("OnEnter", function(self)
    if not self.rollID then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    if GameTooltip.SetLootRollItem then pcall(GameTooltip.SetLootRollItem, GameTooltip, self.rollID) end
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:EnableMouse(true)
  f:Hide()
  rolls[i] = f
  return f
end

function LT:StartRoll(rollID, duration)
  if not GetLootRollItemInfo then return end
  local texture, name, count, quality, _, canNeed, canGreed = GetLootRollItemInfo(rollID)
  local f
  for i = 1, 4 do
    local r = RollFrame(i)
    if not r:IsShown() then f = r break end
  end
  if not f then return end
  f.rollID = rollID
  f.icon:SetTexture(texture)
  f.name:SetText(((count or 1) > 1 and (count .. "x ") or "") .. (name or "?"))
  f.name:SetTextColor(QualityColor(quality))
  f.timer:SetMinMaxValues(0, duration or 60000)
  f.timer:SetValue(duration or 60000)
  f.buttons.Need:SetEnabled(canNeed ~= false)
  f.buttons.Need:SetAlpha(canNeed == false and 0.35 or 1)
  f.buttons.Greed:SetEnabled(canGreed ~= false)
  f.buttons.Greed:SetAlpha(canGreed == false and 0.35 or 1)
  f:Show()
end

function LT:CancelRoll(rollID)
  for _, f in ipairs(rolls) do if f.rollID == rollID then f:Hide() f.rollID = nil end end
end

function LT:Enable()
  local opt = M:Opt("loot")
  win = CreateFrame("Frame", "MooUILoot", UIParent)
  win:SetSize(242, 60)
  win:SetFrameStrata("DIALOG")
  win:SetToplevel(true)
  win:EnableMouse(true)
  win:SetClampedToScreen(true)
  M:Backdrop(win)
  win.rows = {}
  win.title = M:Text(win, 12, "TOPLEFT", 8, -7)
  win.title:SetText("Loot")
  local c = M:Colors().accent
  win.title:SetTextColor(c[1], c[2], c[3])
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  close:SetScript("OnClick", function() if CloseLoot then CloseLoot() end end)
  win:Hide()
  tinsert(UISpecialFrames, "MooUILoot")
  win:SetScript("OnHide", function() if CloseLoot then CloseLoot() end end)
  -- the game's own loot window stops listening; ours takes the events
  local blizz = M.Child(_G, "LootFrame")
  if blizz then for _, e in ipairs({ "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_SLOT_CHANGED", "LOOT_CLOSED" }) do blizz:UnregisterEvent(e) end end
  ns:On("LOOT_OPENED", function() M:After(0, "loot", Open) end)
  ns:On("LOOT_SLOT_CLEARED", function() if win:IsShown() and LT:Fill() == 0 then win:Hide() end end)
  ns:On("LOOT_SLOT_CHANGED", function() if win:IsShown() then LT:Fill() end end)
  ns:On("LOOT_CLOSED", function() win:SetScript("OnHide", nil) win:Hide() win:SetScript("OnHide", function() if CloseLoot then CloseLoot() end end) end)
  -- group rolls (unless a roll helper addon handles them)
  if opt.rolls and not M:AddonLoaded("NeedRoll") then
    UIParent:UnregisterEvent("START_LOOT_ROLL")
    ns:On("START_LOOT_ROLL", function(rollID, duration) LT:StartRoll(rollID, duration) end)
    ns:On("CANCEL_LOOT_ROLL", function(rollID) LT:CancelRoll(rollID) end)
    for i = 1, 4 do
      local f = RollFrame(i)
      M:Mover(f, "roll" .. i, "Loot roll " .. i, { "TOP", UIParent, "TOP", 0, -250 - (i - 1) * 50 })
    end
  end
end
