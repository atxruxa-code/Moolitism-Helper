-- Moo UI: quality of life
-- The small things: repair and sell junk at merchants, faster looting, fewer red error messages
-- in combat, item levels on your character sheet, "Open all" for mail, optional quest
-- auto-accept and turn-in (hold Shift to skip), and a cow-themed AFK screen.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end

local Q = M:NewModule("qol", {
  label = "Quality of life",
  desc = "Auto repair, sell junk, fast loot, quieter error messages, item levels, open-all mail, an AFK screen, optional quest automation.",
  conflicts = {},
  defaults = { repair = true, guildRepair = true, sellJunk = true, fastLoot = true, errors = true, itemLevels = true,
    mail = true, afk = true, quests = false },
})
M.QoL = Q

local function Money(c) return GetCoinTextureString and GetCoinTextureString(c) or tostring(c) end

---------------------------------------------------------------------------
-- Merchants
---------------------------------------------------------------------------

function Q:Repair()
  if not CanMerchantRepair or not CanMerchantRepair() then return end
  local cost, can = GetRepairAllCost()
  if not can or not cost or cost <= 0 then return end
  local opt = M:Opt("qol")
  if opt.guildRepair and IsInGuild() and CanGuildBankRepair and CanGuildBankRepair() then
    local limit = GetGuildBankWithdrawMoney and GetGuildBankWithdrawMoney()
    if not limit or limit == -1 or limit >= cost then
      RepairAllItems(true)
      ns:Print("Repaired for " .. Money(cost) .. " (guild bank). Moo.")
      return
    end
  end
  if GetMoney() >= cost then
    RepairAllItems()
    ns:Print("Repaired for " .. Money(cost) .. ".")
  else
    ns:Print("Not enough gold to repair (" .. Money(cost) .. ").")
  end
end

-- sell grey items, a few at a time so the merchant keeps up (and buyback can undo it)
function Q:SellJunk(manual)
  if not (MerchantFrame and MerchantFrame:IsShown()) then
    if manual then ns:Print("Open a merchant first.") end
    return
  end
  local list = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (C_Container.GetContainerNumSlots(bag) or 0) do
      local info = C_Container.GetContainerItemInfo(bag, slot)
      if info and info.quality == 0 and not info.hasNoValue and not info.isLocked then list[#list + 1] = { bag, slot, info } end
    end
  end
  if #list == 0 then if manual then ns:Print("No junk to sell.") end return end
  local total, i = 0, 0
  local function Next()
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end
    for _ = 1, 6 do
      i = i + 1
      local e = list[i]
      if not e then
        if total > 0 then ns:Print("Sold junk for " .. Money(total) .. ".") end
        return
      end
      local info = C_Container.GetContainerItemInfo(e[1], e[2])
      if info and info.hyperlink == e[3].hyperlink and not info.isLocked then
        local price = C_Item and C_Item.GetItemInfo and select(11, C_Item.GetItemInfo(info.hyperlink)) or 0
        total = total + (price or 0) * (info.stackCount or 1)
        C_Container.UseContainerItem(e[1], e[2])
      end
    end
    M:After(0.25, "sell junk", Next)
  end
  Next()
end

---------------------------------------------------------------------------
-- Looting, errors
---------------------------------------------------------------------------

local function FastLoot()
  -- auto-loot applies when the setting and the modifier key disagree (the game's own rule)
  local setting = GetCVarBool and GetCVarBool("autoLootDefault") and true or false
  local modifier = IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") and true or false
  if setting == modifier then return end
  for i = GetNumLootItems(), 1, -1 do LootSlot(i) end
end

-- the red text that floods the screen in combat
local SPAM = {}
for _, key in ipairs({ "ERR_ABILITY_COOLDOWN", "ERR_OUT_OF_RAGE", "ERR_OUT_OF_ENERGY", "ERR_OUT_OF_MANA", "ERR_OUT_OF_FOCUS",
  "ERR_NO_ATTACK_TARGET", "ERR_SPELL_COOLDOWN", "ERR_ITEM_COOLDOWN", "SPELL_FAILED_NO_COMBO_POINTS", "SPELL_FAILED_TARGETS_DEAD",
  "SPELL_FAILED_SPELL_IN_PROGRESS", "ERR_OUT_OF_RANGE", "SPELL_FAILED_UNIT_NOT_INFRONT", "ERR_BADATTACKFACING",
  "ERR_BADATTACKPOS", "SPELL_FAILED_MOVING", "SPELL_FAILED_NOT_READY", "ERR_GENERIC_NO_TARGET", "SPELL_FAILED_BAD_TARGETS",
  "OUT_OF_ENERGY", "OUT_OF_RAGE", "OUT_OF_MANA", "SPELL_FAILED_TOO_CLOSE", "ERR_NOEMOTEWHILERUNNING" }) do
  if type(_G[key]) == "string" then SPAM[_G[key]] = true end
end

local function ErrorFilter()
  if not UIErrorsFrame then return end
  UIErrorsFrame:UnregisterEvent("UI_ERROR_MESSAGE")
  ns:On("UI_ERROR_MESSAGE", function(_, msg)
    if msg == nil then return end
    if not M.IsSecret(msg) and type(msg) == "string" and SPAM[msg] and InCombatLockdown() then return end
    UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1, 1)
  end)
end

---------------------------------------------------------------------------
-- Item levels on the character sheet
---------------------------------------------------------------------------

local SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Shirt", "Tabard", "Wrist", "Hands", "Waist", "Legs", "Feet",
  "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }

local function UpdateItemLevels()
  if not (PaperDollFrame and PaperDollFrame:IsVisible()) then return end
  for _, slot in ipairs(SLOTS) do
    local button = _G["Character" .. slot .. "Slot"]
    if button then
      if not button.mooIlvl then button.mooIlvl = M:Text(button, 11, "BOTTOMRIGHT", -1, 2) end
      local id = button:GetID()
      local text = ""
      if id and ItemLocation and C_Item.GetCurrentItemLevel and GetInventoryItemLink("player", id) then
        local loc = ItemLocation:CreateFromEquipmentSlot(id)
        local level = loc and loc:IsValid() and C_Item.GetCurrentItemLevel(loc)
        local q = GetInventoryItemQuality("player", id)
        local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if level and level > 1 then
          text = tostring(level)
          if c then button.mooIlvl:SetTextColor(c.r, c.g, c.b) end
        end
      end
      button.mooIlvl:SetText(text)
    end
  end
end

---------------------------------------------------------------------------
-- Mail: open all
---------------------------------------------------------------------------

local opening = false
local function OpenAll(button)
  if opening then return end
  opening = true
  local index = GetInboxNumItems()
  local got, tries, lastIndex = 0, 0, nil
  local function Step()
    -- a letter that won't empty (full bags) is skipped after a few tries
    if index == lastIndex then tries = tries + 1 else tries, lastIndex = 0, index end
    if tries > 4 then index = index - 1 tries = 0 end
    if not (InboxFrame and InboxFrame:IsVisible()) or index < 1 then
      opening = false
      ns:Print(got > 0 and ("Opened %d letter(s). Moo."):format(got) or "Nothing to take.")
      if button then button:Enable() end
      return
    end
    local _, _, _, _, money, cod, _, items = GetInboxHeaderInfo(index)
    if (cod or 0) > 0 then index = index - 1
    elseif (money or 0) > 0 then TakeInboxMoney(index) got = got + 1
    elseif (items or 0) > 0 then
      for a = 1, (ATTACHMENTS_MAX_RECEIVE or 16) do
        if GetInboxItem(index, a) then TakeInboxItem(index, a) break end
      end
      got = got + 1
    else index = index - 1 end
    M:After(0.35, "mail", Step)
  end
  if button then button:Disable() end
  Step()
end

local function MailButton()
  if not InboxFrame or Q.mailButton then return end
  local b = CreateFrame("Button", "MooUIOpenAll", InboxFrame, "UIPanelButtonTemplate")
  b:SetSize(100, 22)
  b:SetPoint("TOP", InboxFrame, "TOP", 0, -36)
  b:SetText("Open all")
  b:SetScript("OnClick", function(self) OpenAll(self) end)
  Q.mailButton = b
end

---------------------------------------------------------------------------
-- Quests (off unless you turn it on; hold Shift to do it yourself)
---------------------------------------------------------------------------

local function QuestsOn() return M:Opt("qol").quests and not IsShiftKeyDown() end

local function QuestEvents()
  ns:On("QUEST_DETAIL", function() if QuestsOn() then AcceptQuest() end end)
  ns:On("QUEST_ACCEPT_CONFIRM", function() if QuestsOn() and ConfirmAcceptQuest then ConfirmAcceptQuest() end end)
  ns:On("QUEST_PROGRESS", function() if QuestsOn() and IsQuestCompletable() then CompleteQuest() end end)
  ns:On("QUEST_COMPLETE", function()
    if QuestsOn() and (GetNumQuestChoices() or 0) <= 1 then GetQuestReward(1) end
  end)
  ns:On("GOSSIP_SHOW", function()
    if not QuestsOn() or not C_GossipInfo then return end
    for _, q in ipairs(C_GossipInfo.GetActiveQuests and C_GossipInfo.GetActiveQuests() or {}) do
      if q.isComplete then C_GossipInfo.SelectActiveQuest(q.questID) return end
    end
    for _, q in ipairs(C_GossipInfo.GetAvailableQuests and C_GossipInfo.GetAvailableQuests() or {}) do
      C_GossipInfo.SelectAvailableQuest(q.questID)
      return
    end
  end)
end

---------------------------------------------------------------------------
-- The AFK screen
---------------------------------------------------------------------------

local afk
local AFK_LINES = {
  "The cow is grazing. Back soon.", "Moo. (This cow has stepped away from the keyboard.)",
  "Chewing cud. Do not disturb.", "Out standing in a field.", "Gone to find greener pastures. Brb.",
}

local function AFKScreen()
  local f = CreateFrame("Frame", "MooUIAFK", nil)
  f:SetAllPoints(WorldFrame or UIParent)
  f:SetFrameStrata("FULLSCREEN")
  local shade = f:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  shade:SetTexture(M.WHITE)
  shade:SetVertexColor(0, 0, 0, 0.35)
  local panel = CreateFrame("Frame", nil, f)
  panel:SetPoint("BOTTOMLEFT", 0, 0)
  panel:SetPoint("BOTTOMRIGHT", 0, 0)
  panel:SetHeight(110)
  M:Backdrop(panel)
  local icon = panel:CreateTexture(nil, "ARTWORK")
  icon:SetTexture("Interface\\Icons\\Ability_Mount_Kodo_01")
  icon:SetSize(80, 80)
  icon:SetPoint("LEFT", 20, 0)
  M:CropIcon(icon)
  f.title = M:Text(panel, 22, "TOPLEFT", 116, -18)
  f.line = M:Text(panel, 14, "TOPLEFT", 116, -50)
  f.timer = M:Text(panel, 28, "RIGHT", -30, 0)
  f.stats = M:Text(panel, 12, "BOTTOMLEFT", 116, 16)
  f:Hide()
  f:SetScript("OnUpdate", M:Safe("afk screen", function(self)
    local t = GetTime() - self.since
    self.timer:SetText(("%d:%02d"):format(t / 60, t % 60))
  end))
  return f
end

local function AFKChanged()
  local isAFK = Plain(UnitIsAFK("player"))
  if isAFK and not InCombatLockdown() and not afk:IsShown() then
    afk.since = GetTime()
    local name = UnitName("player")
    local c = M:Colors().accent
    afk.title:SetText(name or "Moo")
    afk.title:SetTextColor(c[1], c[2], c[3])
    afk.line:SetText(AFK_LINES[math.random(#AFK_LINES)])
    afk.stats:SetText(("%d lifetime moos  |  %s"):format(ns.db.stats.total or 0, date("%H:%M")))
    afk:Show()
    if MoveViewLeftStart then pcall(MoveViewLeftStart, 0.03) end
  elseif not isAFK and afk:IsShown() then
    afk:Hide()
    if MoveViewLeftStop then pcall(MoveViewLeftStop) end
  end
end

---------------------------------------------------------------------------

function Q:Enable()
  local opt = M:Opt("qol")
  ns:On("MERCHANT_SHOW", function()
    if opt.repair then Q:Repair() end
    if opt.sellJunk then M:After(0.3, "sell junk", function() Q:SellJunk(false) end) end
  end)
  if opt.fastLoot then ns:On("LOOT_READY", FastLoot) end
  if opt.errors then ErrorFilter() end
  if opt.itemLevels then
    ns:On("PLAYER_EQUIPMENT_CHANGED", UpdateItemLevels)
    if PaperDollFrame then PaperDollFrame:HookScript("OnShow", M:Safe("item levels", UpdateItemLevels)) end
  end
  if opt.mail then ns:On("MAIL_SHOW", MailButton) end
  QuestEvents()
  if opt.afk then
    afk = AFKScreen()
    ns:On("PLAYER_FLAGS_CHANGED", function(unit) if unit == "player" then AFKChanged() end end)
    ns:On("PLAYER_REGEN_DISABLED", function() if afk:IsShown() then afk:Hide() if MoveViewLeftStop then pcall(MoveViewLeftStop) end end end)
  end
end
