-- Moo UI: bags
-- All your bags in one window: quality borders, item levels on gear, search, sort, free slots and
-- gold, and a junk button. Item buttons are the game's own container buttons, so clicking,
-- dragging, selling and using items all work as usual. Steps aside for Baganator and friends.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end

local BG = M:NewModule("bags", {
  label = "One bag",
  desc = "Every bag in one window, with search, sort, item levels, quality borders and a sell-junk button.",
  conflicts = { "Baganator", "Bagnon", "AdiBags", "ArkInventory", "BetterBags", "ElvUI", "Combuctor", "OneBag3" },
  defaults = { columns = 12, size = 34, itemLevels = true },
})

local frame
local holders, buttons = {}, {} -- bag -> holder frame; list of buttons in display order

local function BagList()
  local last = (NUM_BAG_SLOTS or 4) + (NUM_REAGENTBAG_SLOTS or 0)
  local list = {}
  for bag = 0, last do list[#list + 1] = bag end
  return list
end

local function Holder(bag)
  if holders[bag] then return holders[bag] end
  local h = CreateFrame("Frame", nil, frame)
  h:SetID(bag) -- the container buttons read their bag from their parent's ID
  h:SetAllPoints()
  holders[bag] = h
  return h
end

local nextButton = 0
local function NewButton(bag)
  nextButton = nextButton + 1
  local b = CreateFrame("ItemButton", "MooUIBagItem" .. nextButton, Holder(bag), "ContainerFrameItemButtonTemplate")
  if type(b.UpdateTextures) == "function" then b:UpdateTextures() end -- the template's own art set-up (as Baganator does)
  local size = M:Opt("bags").size
  b:SetSize(size, size)
  M:Backdrop(b)
  local icon = M.Child(b, "icon") or M.Child(_G, (b:GetName() or "") .. "IconTexture")
  if icon then M:CropIcon(icon) icon:ClearAllPoints() icon:SetPoint("TOPLEFT", 1, -1) icon:SetPoint("BOTTOMRIGHT", -1, 1) end
  local normal = b.GetNormalTexture and b:GetNormalTexture()
  if normal then normal:SetAlpha(0) end
  if M.Child(b, "IconBorder") then b.IconBorder:SetAlpha(0) end
  b.ilvl = M:Text(b, 10, "TOPLEFT", 2, -2)
  b.junk = b:CreateTexture(nil, "OVERLAY")
  b.junk:SetTexture("Interface\\Buttons\\UI-GroupLoot-Coin-Up")
  b.junk:SetSize(12, 12)
  b.junk:SetPoint("TOPLEFT", 1, -1)
  b.junk:Hide()
  return b
end

local QUALITY = { [0] = { 0.62, 0.62, 0.62 } }
local function QualityColor(q)
  if not q or q < 1 then return nil end
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if c then return c.r, c.g, c.b end
  local r, g, b = C_Item and C_Item.GetItemQualityColor and C_Item.GetItemQualityColor(q)
  return r, g, b
end

local function UpdateButton(b)
  local bag, slot = b.bag, b.slot
  local info = C_Container.GetContainerItemInfo(bag, slot)
  local icon = info and info.iconFileID
  if SetItemButtonTexture then SetItemButtonTexture(b, icon) end
  if SetItemButtonCount then SetItemButtonCount(b, info and info.stackCount or 0) end
  if SetItemButtonDesaturated then SetItemButtonDesaturated(b, info and info.isLocked) end
  local link = info and info.hyperlink
  b.link = link
  local q = info and info.quality
  local r, g, bl = QualityColor(q)
  if r then M:SetBorderColor(b, r, g, bl, 1) else local c = M:Colors().border M:SetBorderColor(b, c[1], c[2], c[3], c[4]) end
  b.junk:SetShown(q == 0 and not (info and info.hasNoValue))
  -- item level on gear
  b.ilvl:SetText("")
  if link and M:Opt("bags").itemLevels and C_Item and C_Item.GetItemInfoInstant then
    local _, _, _, equipLoc, _, classID = C_Item.GetItemInfoInstant(link)
    if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_BAG" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and (classID == 2 or classID == 4) then
      local level
      if ItemLocation and C_Item.GetCurrentItemLevel then
        local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
        if loc and loc:IsValid() then level = C_Item.GetCurrentItemLevel(loc) end
      end
      if level and level > 1 then
        b.ilvl:SetText(level)
        if r then b.ilvl:SetTextColor(r, g, bl) else b.ilvl:SetTextColor(1, 1, 1) end
      end
    end
  end
  -- cooldowns
  local cd = M.Child(b, "Cooldown") or M.Child(_G, (b:GetName() or "") .. "Cooldown")
  if cd and C_Container.GetContainerItemCooldown and CooldownFrame_Set then
    local start, duration, enable = C_Container.GetContainerItemCooldown(bag, slot)
    if Plain(start) and Plain(duration) then CooldownFrame_Set(cd, start, duration, enable) end
  end
  -- search
  local query = frame.search and frame.search:GetText() or ""
  if query ~= "" then
    local name = link and C_Item.GetItemInfo and C_Item.GetItemInfo(link)
    local hit = name and name:lower():find(query:lower(), 1, true)
    b:SetAlpha(hit and 1 or 0.2)
  else
    b:SetAlpha(1)
  end
end

-- lay out a button for every slot (only out of combat: these buttons use items)
function BG:Layout()
  if not frame then return end
  if InCombatLockdown() then M:AfterCombat("bag layout", function() BG:Layout() end) return end
  local opt = M:Opt("bags")
  local size, cols, gap = opt.size, opt.columns, 4
  local used = 0
  local pools = {} -- bag -> its buttons
  for _, b in ipairs(buttons) do pools[b.bag] = pools[b.bag] or {} table.insert(pools[b.bag], b) b:Hide() end
  local ordered = {}
  for _, bag in ipairs(BagList()) do
    local slots = C_Container.GetContainerNumSlots(bag) or 0
    local pool = pools[bag] or {}
    for slot = 1, slots do
      local b = table.remove(pool, 1) or NewButton(bag)
      b.bag, b.slot = bag, slot
      b:SetID(slot)
      b:ClearAllPoints()
      local row, col = math.floor(used / cols), used % cols
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", 10 + col * (size + gap), -34 - row * (size + gap))
      b:Show()
      ordered[#ordered + 1] = b
      used = used + 1
    end
    for _, spare in ipairs(pool) do ordered[#ordered + 1] = spare end
  end
  buttons = ordered
  local rows = math.max(1, math.ceil(used / cols))
  frame:SetSize(20 + cols * (size + gap) - gap, 34 + rows * (size + gap) + 30)
  self:Update()
end

function BG:Update()
  if not frame or not frame:IsShown() then return end
  local free, total = 0, 0
  for _, b in ipairs(buttons) do
    if b:IsShown() then
      UpdateButton(b)
      total = total + 1
      if not C_Container.GetContainerItemInfo(b.bag, b.slot) then free = free + 1 end
    end
  end
  frame.slots:SetText(("%d / %d free"):format(free, total))
  frame.gold:SetText(GetCoinTextureString and GetCoinTextureString(GetMoney()) or tostring(GetMoney()))
end

local function Create()
  frame = CreateFrame("Frame", "MooUIBags", UIParent)
  frame:SetFrameStrata("HIGH")
  frame:SetToplevel(true)
  frame:EnableMouse(true)
  frame:SetClampedToScreen(true)
  M:Backdrop(frame)
  frame:Hide()
  tinsert(UISpecialFrames, "MooUIBags")
  frame.title = M:Text(frame, 13, "TOPLEFT", 10, -10)
  frame.title:SetText("Bags")
  local c = M:Colors().accent
  frame.title:SetTextColor(c[1], c[2], c[3])
  local search = CreateFrame("EditBox", "MooUIBagSearch", frame)
  search:SetSize(150, 18)
  search:SetPoint("TOPLEFT", 60, -8)
  search:SetAutoFocus(false)
  search:SetFontObject(ChatFontSmall or GameFontHighlightSmall)
  M:Backdrop(search)
  search:SetTextInsets(4, 4, 0, 0)
  search:SetScript("OnTextChanged", function() BG:Update() end)
  search:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
  frame.search = search
  local function Button(label, x, fn, tip)
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(54, 18)
    b:SetPoint("TOPRIGHT", x, -8)
    M:Backdrop(b)
    b.text = M:Text(b, 11, "CENTER", 0, 0)
    b.text:SetText(label)
    b:SetScript("OnClick", fn)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(tip, 1, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
  end
  Button("Close", -8, function() frame:Hide() end, "Close your bags.")
  Button("Sort", -66, function()
    if C_Container.SortBags then C_Container.SortBags() end
  end, "Tidy your bags.")
  Button("Junk", -124, function() if M.QoL then M.QoL:SellJunk(true) end end, "Sell grey items (at a merchant).")
  frame.slots = M:Text(frame, 11, "BOTTOMLEFT", 10, 10)
  frame.gold = M:Text(frame, 11, "BOTTOMRIGHT", -10, 10)
  frame:SetScript("OnShow", M:Safe("bags", function() BG:Layout() end))
  frame:SetScript("OnHide", function() if frame.search then frame.search:ClearFocus() end end)
  M:Mover(frame, "bags", "Bags", { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 230 })
end

function BG:Show() if frame and not frame:IsShown() then frame:Show() end end
function BG:Hide() if frame then frame:Hide() end end
function BG:Toggle() if frame then frame:SetShown(not frame:IsShown()) end end

-- the game's bag windows go away; its open/close calls drive ours
local function HideBlizzard()
  if ContainerFrameCombinedBags then M:Kill(ContainerFrameCombinedBags, true) end
  for i = 1, 13 do
    local f = _G["ContainerFrame" .. i]
    if f then M:Kill(f, true) end
  end
end

function BG:Enable()
  Create()
  HideBlizzard()
  local function Toggle() BG:Toggle() end
  local function Open() BG:Show() end
  local function Close() BG:Hide() end
  for name, fn in pairs({ ToggleAllBags = Toggle, ToggleBackpack = Toggle, OpenAllBags = Open, OpenBackpack = Open,
    CloseAllBags = Close, CloseBackpack = Close, ToggleBag = Toggle }) do
    if _G[name] then hooksecurefunc(name, function() fn() end) end
  end
  local timer
  local function Soon()
    if timer then return end
    timer = true
    M:After(0.05, "bags", function() timer = false BG:Update() end)
  end
  ns:On("BAG_UPDATE", Soon)
  ns:On("BAG_UPDATE_DELAYED", function() BG:Layout() end)
  ns:On("ITEM_LOCK_CHANGED", Soon)
  ns:On("BAG_UPDATE_COOLDOWN", Soon)
  ns:On("PLAYER_MONEY", Soon)
  ns:On("MERCHANT_SHOW", function() BG:Show() end)
  ns:On("MERCHANT_CLOSED", function() BG:Hide() end)
  ns:On("BANKFRAME_OPENED", function() BG:Show() end)
  ns:On("MAIL_SHOW", function() BG:Show() end)
end
