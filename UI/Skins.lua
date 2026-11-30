-- Moo UI: skins
-- Every window of the game in the same flat style: the ornate borders, portraits and parchment go,
-- replaced by a dark panel with a thin border and an accent line. Covers the character sheet,
-- spellbook, talents, quest log, map, friends, guild, merchants, mail, bank, trainers, the auction
-- house, achievements, collections, the game menu, popups, loot and more (windows that load later
-- are skinned when they load). Also swaps the game's fonts for a cleaner narrow face.

local _, ns = ...
local M = ns.UI

local S = M:NewModule("skins", {
  label = "Window skins and fonts",
  desc = "Flat dark skins for every game window (character, spellbook, quests, map, merchants, mail, auction house...), plus cleaner fonts across the whole game.",
  conflicts = { "ElvUI", "AddOnSkins", "Aurora" },
  defaults = { fonts = false, windows = true, tracker = true },
})

M.NARROW = "Fonts\\ARIALN.TTF"

---------------------------------------------------------------------------
-- Fonts
---------------------------------------------------------------------------

-- the font objects the game's interface is built from; size and outline stay, the face changes
local FONT_OBJECTS = { "GameFontNormal", "GameFontNormalSmall", "GameFontNormalLarge", "GameFontNormalHuge",
  "GameFontHighlight", "GameFontHighlightSmall", "GameFontHighlightLarge", "GameFontHighlightMedium",
  "GameFontHighlightSmallLeft", "GameFontHighlightLeft", "GameFontDisable", "GameFontDisableSmall", "GameFontGreen",
  "GameFontRed", "GameFontBlack", "GameFontWhite", "GameFontNormalMed3", "GameFontNormalSmall2", "GameFontHighlightSmall2",
  "GameFontNormalLeft", "GameFontNormalOutline", "GameFontHighlightOutline", "NumberFontNormal", "NumberFontNormalSmall",
  "NumberFontNormalLarge", "NumberFontNormalHuge", "NumberFont_Outline_Med", "NumberFont_Outline_Large", "NumberFont_Shadow_Med",
  "SystemFont_Small", "SystemFont_Med1", "SystemFont_Med2", "SystemFont_Med3", "SystemFont_Large", "SystemFont_Huge1",
  "SystemFont_Outline_Small", "SystemFont_Outline", "SystemFont_Shadow_Small", "SystemFont_Shadow_Med1", "SystemFont_Shadow_Med2",
  "SystemFont_Shadow_Med3", "SystemFont_Shadow_Large", "SystemFont_Shadow_Huge1", "SystemFont_Tiny", "SystemFont_InverseShadow_Small",
  "QuestFont", "QuestFont_Large", "QuestFont_Shadow_Small", "QuestFontNormalSmall", "QuestTitleFont", "QuestFontHighlight",
  "ObjectiveFont", "ObjectiveTrackerLineFont", "ObjectiveTrackerHeaderFont", "GameTooltipHeader", "GameTooltipText",
  "GameTooltipTextSmall", "Tooltip_Med", "Tooltip_Small", "FriendsFont_Normal", "FriendsFont_Small", "FriendsFont_Large",
  "FriendsFont_UserText", "AchievementFont_Small", "ReputationDetailFont", "SpellFont_Small", "InvoiceFont_Med",
  "InvoiceFont_Small", "MailTextFontNormal", "SubSpellFont", "DialogButtonNormalText", "DialogButtonHighlightText",
  "ZoneTextFont", "SubZoneTextFont", "PVPInfoTextFont", "ErrorFont", "CombatTextFont", "PVPArenaTextString",
  "GameFont_Gigantic", "Game11Font", "Game12Font", "Game13Font", "Game15Font", "Game18Font", "Game20Font", "Game24Font",
  "Game27Font", "Game30Font", "Game32Font", "Game36Font", "Game40Font", "Game46Font", "Game48Font", "Game60Font",
  "Game72Font", "Game11Font_o1", "Game12Font_o1", "Game13Font_o1", "Game15Font_o1", "Fancy12Font", "Fancy14Font",
  "Fancy16Font", "Fancy18Font", "Fancy20Font", "Fancy22Font", "Fancy24Font", "Fancy27Font", "Fancy30Font", "Fancy32Font",
  "Fancy48Font", "SplashHeaderFont", "MailFont_Large", "PriceFont", "GameFontNormalTiny", "GameFontHighlightExtraSmall",
  "GameFontNormalShadowHuge2", "Number12Font", "Number13Font", "Number15Font", "Number18Font", "Number11Font",
  "SystemFont_LargeNamePlate", "SystemFont_NamePlate", "SystemFont_LargeNamePlateFixed", "SystemFont_NamePlateFixed",
  "SystemFont_NamePlateCastBar", "ChatFontNormal", "ChatFontSmall" }

function S:Fonts()
  local done = 0
  for _, name in ipairs(FONT_OBJECTS) do
    local fo = M.Child(_G, name)
    if fo and fo.GetFont and fo.SetFont then
      local _, size, flags = fo:GetFont()
      if type(size) == "number" and size > 0 then
        -- the narrow face reads a size smaller: give it one point back
        fo:SetFont(M.NARROW, math.floor(size + 1.5), flags or "")
        done = done + 1
      end
    end
  end
  STANDARD_TEXT_FONT = M.NARROW
  UNIT_NAME_FONT = M.NARROW
  NAMEPLATE_FONT = M.NARROW
  M.FONT = M.NARROW
  return done
end

---------------------------------------------------------------------------
-- Windows
---------------------------------------------------------------------------

-- the art every portrait window and dialog carries
local ART = { "NineSlice", "Bg", "Background", "TitleBg", "TopTileStreaks", "PortraitContainer", "portrait", "PortraitFrame",
  "PortraitButton", "TopLeftCorner", "TopRightCorner", "BotLeftCorner", "BotRightCorner", "TopBorder", "BottomBorder",
  "LeftBorder", "RightBorder", "Border", "BorderFrame", "TitleContainerBg", "BG", "Header" }
local INSETS = { "Inset", "LeftInset", "RightInset", "InsetFrame", "MainInset" }

local function Hide(t)
  if not t then return end
  if t.SetAlpha then t:SetAlpha(0) end
end

-- strip one frame's art and give it the flat look
function S:Window(f, keepBorder)
  if type(f) ~= "table" or f.mooSkinned or (f.IsForbidden and f:IsForbidden()) then return end
  f.mooSkinned = true
  for _, key in ipairs(ART) do
    local part = M.Child(f, key)
    -- keep the parts that hold buttons (the title bar of some windows holds the close button)
    if part and not (part.GetObjectType and part:GetObjectType() == "Button") then
      if key == "BorderFrame" and keepBorder then
        for _, k in ipairs({ "NineSlice", "Bg", "TitleBg", "TopTileStreaks", "PortraitContainer", "portrait" }) do Hide(M.Child(part, k)) end
      elseif key ~= "Header" or not M.Child(part, "Text") then
        Hide(part)
      end
    end
  end
  local name = f.GetName and f:GetName()
  if name then
    for _, suffix in ipairs({ "Portrait", "TitleBg", "Bg", "TopLeft", "TopRight", "BottomLeft", "BottomRight", "Top", "Bottom", "Left", "Right" }) do
      local t = M.Child(_G, name .. suffix)
      if t and t.GetObjectType and t:GetObjectType() == "Texture" then Hide(t) end
    end
  end
  for _, key in ipairs(INSETS) do
    local inset = M.Child(f, key)
    if inset then
      Hide(M.Child(inset, "NineSlice"))
      local bg = M.Child(inset, "Bg")
      if bg and bg.SetVertexColor then bg:SetAlpha(1) bg:SetTexture(M.WHITE) bg:SetVertexColor(0, 0, 0, 0.25) end
    end
  end
  -- the flat panel, drawn just under the window's own contents
  local bd = CreateFrame("Frame", nil, f)
  bd:SetAllPoints()
  bd:SetFrameLevel(math.max(0, (f:GetFrameLevel() or 1) - 1))
  M:Backdrop(bd, 0.94)
  local line = bd:CreateTexture(nil, "OVERLAY")
  line:SetTexture(M.WHITE)
  local c = M:Colors().accent
  line:SetVertexColor(c[1], c[2], c[3], 0.9)
  line:SetHeight(M:Pixel() * 2)
  line:SetPoint("TOPLEFT", bd, "TOPLEFT", 1, -24)
  line:SetPoint("TOPRIGHT", bd, "TOPRIGHT", -1, -24)
  f.mooBD = bd
  -- tabs along the bottom
  for i = 1, 12 do
    local tab = M.Child(_G, (name or "") .. "Tab" .. i) or M.Child(M.Child(f, "Tabs") or {}, i)
    if tab then self:Tab(tab) end
  end
end

function S:Tab(tab)
  if tab.mooSkinned then return end
  tab.mooSkinned = true
  for _, key in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive", "LeftHighlight",
    "MiddleHighlight", "RightHighlight", "LeftDisabled", "MiddleDisabled", "RightDisabled" }) do
    Hide(M.Child(tab, key))
    local name = tab.GetName and tab:GetName()
    if name then Hide(M.Child(_G, name .. key)) end
  end
  local bd = CreateFrame("Frame", nil, tab)
  bd:SetPoint("TOPLEFT", 6, -3)
  bd:SetPoint("BOTTOMRIGHT", -6, 2)
  bd:SetFrameLevel(math.max(0, (tab:GetFrameLevel() or 1) - 1))
  M:Backdrop(bd, 0.9)
end

-- windows that exist from the start, and ones that come with a Blizzard addon
local WINDOWS = { "CharacterFrame", "SpellBookFrame", "FriendsFrame", "MerchantFrame", "MailFrame", "OpenMailFrame",
  "GossipFrame", "QuestFrame", "QuestLogFrame", "QuestLogDetailFrame", "WorldMapFrame", "PVEFrame", "DressUpFrame",
  "BankFrame", "TradeFrame", "LootFrame", "GameMenuFrame", "HelpFrame", "AddonList", "SettingsPanel", "ItemTextFrame",
  "TabardFrame", "GuildRegistrarFrame", "PetitionFrame", "TaxiFrame", "FlightMapFrame", "StaticPopup1", "StaticPopup2",
  "StaticPopup3", "StaticPopup4", "ReadyCheckFrame", "LFGDungeonReadyPopup", "LFGDungeonReadyDialog", "RaidParentFrame",
  "ChannelFrame", "CommunitiesFrame", "ColorPickerFrame", "VideoOptionsFrame", "InterfaceOptionsFrame", "PetStableFrame",
  "GroupLootFrame1", "GroupLootFrame2", "GroupLootFrame3", "GroupLootFrame4", "BonusRollFrame", "ProductChoiceFrame",
  "SplashFrame", "QuestLogPopupDetailFrame", "EquipmentFlyoutFrame", "PlayerChoiceFrame", "WardrobeFrame",
  "GuildFrame", "LookingForGuildFrame", "StackSplitFrame", "BattlefieldFrame", "HonorFrame" }
local LATER = {
  Blizzard_AuctionHouseUI = { "AuctionHouseFrame" }, Blizzard_AuctionUI = { "AuctionFrame" },
  Blizzard_TalentUI = { "PlayerTalentFrame", "TalentFrame" }, Blizzard_PlayerSpells = { "PlayerSpellsFrame" },
  Blizzard_ClassTalentUI = { "ClassTalentFrame" }, Blizzard_AchievementUI = { "AchievementFrame" },
  Blizzard_Collections = { "CollectionsJournal", "WardrobeFrame" }, Blizzard_TrainerUI = { "ClassTrainerFrame" },
  Blizzard_Professions = { "ProfessionsFrame" }, Blizzard_TradeSkillUI = { "TradeSkillFrame" },
  Blizzard_InspectUI = { "InspectFrame" }, Blizzard_Communities = { "CommunitiesFrame" },
  Blizzard_GuildUI = { "GuildFrame" }, Blizzard_Calendar = { "CalendarFrame" }, Blizzard_MacroUI = { "MacroFrame" },
  Blizzard_BindingUI = { "KeyBindingFrame" }, Blizzard_ItemSocketingUI = { "ItemSocketingFrame" },
  Blizzard_EncounterJournal = { "EncounterJournal" }, Blizzard_FlightMap = { "FlightMapFrame" },
  Blizzard_ItemUpgradeUI = { "ItemUpgradeFrame" }, Blizzard_EngravingUI = { "EngravingFrame" },
  Blizzard_GMSurveyUI = { "GMSurveyFrame" }, Blizzard_TimeManager = { "TimeManagerFrame" },
  Blizzard_CraftUI = { "CraftFrame" }, Blizzard_BattlefieldMap = { "BattlefieldMapFrame" },
}
S.WINDOWS, S.LATER = WINDOWS, LATER

function S:SkinList(list)
  local n = 0
  for _, name in ipairs(list) do
    local f = M.Child(_G, name)
    if f and not f.mooSkinned then
      local ok, err = pcall(self.Window, self, f, name == "WorldMapFrame")
      if ok then n = n + 1 else ns:LogError("Moo UI skin " .. name .. ": " .. tostring(err), "Moo UI skins") end
    end
  end
  return n
end

---------------------------------------------------------------------------
-- The objective tracker
---------------------------------------------------------------------------

function S:Tracker()
  local tracker = M.Child(_G, "ObjectiveTrackerFrame") or M.Child(_G, "QuestWatchFrame")
  if not tracker then return end
  local function Header(h)
    if not h or h.mooSkinned then return end
    h.mooSkinned = true
    Hide(M.Child(h, "Background"))
    local text = M.Child(h, "Text")
    if text then
      M:Font(text, 14)
      local c = M:Colors().accent
      text:SetTextColor(c[1], c[2], c[3])
    end
    local line = h:CreateTexture(nil, "OVERLAY")
    line:SetTexture(M.WHITE)
    local c = M:Colors().accent
    line:SetVertexColor(c[1], c[2], c[3], 0.8)
    line:SetHeight(M:Pixel() * 2)
    line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 2)
    line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -20, 2)
  end
  Header(M.Child(tracker, "Header") or M.Child(M.Child(tracker, "HeaderMenu"), "Title"))
  for _, child in ipairs({ tracker.GetChildren and tracker:GetChildren() }) do Header(M.Child(child, "Header")) end
  if type(tracker.Update) == "function" then
    hooksecurefunc(tracker, "Update", M:Safe("tracker skin", function()
      for _, child in ipairs({ tracker:GetChildren() }) do Header(M.Child(child, "Header")) end
    end))
  end
end

function S:Enable()
  local opt = M:Opt("skins")
  if opt.fonts then self:Fonts() end
  if opt.windows then
    self:SkinList(WINDOWS)
    for addon, list in pairs(LATER) do
      if M:AddonLoaded(addon) then self:SkinList(list) end
    end
    ns:On("ADDON_LOADED", function(addon)
      local list = LATER[addon]
      if list then M:After(0, "skins", function() S:SkinList(list) end) end
    end)
    -- popups and windows built on first use
    for _, e in ipairs({ "MERCHANT_SHOW", "MAIL_SHOW", "BANKFRAME_OPENED", "GOSSIP_SHOW", "QUEST_DETAIL", "TRADE_SHOW",
      "LOOT_OPENED", "START_LOOT_ROLL", "TRAINER_SHOW", "AUCTION_HOUSE_SHOW", "READY_CHECK", "LFG_PROPOSAL_SHOW" }) do
      ns:On(e, function() M:After(0, "skins", function() S:SkinList(WINDOWS) end) end)
    end
  end
  if opt.tracker then self:Tracker() end
end
