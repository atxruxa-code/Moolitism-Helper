-- Moo UI: chat
-- Flat tabs and input box, a copy button on every chat window (copy any line, or the whole
-- history), and web links you can click to copy. Lines the game keeps secret are left alone.

local _, ns = ...
local M = ns.UI

local CH = M:NewModule("chat", {
  label = "Chat",
  desc = "Flat chat tabs and input box, clickable links to copy, and a copy button on every chat window.",
  conflicts = { "Prat-3.0", "Chatter", "ElvUI", "Glass" },
  defaults = { urls = true, copy = true, editTop = false, history = true, emotes = true, whisperSound = true },
})

---------------------------------------------------------------------------
-- The copy window
---------------------------------------------------------------------------

local copy
local function CopyWindow()
  if copy then return copy end
  copy = CreateFrame("Frame", "MooUICopy", UIParent)
  copy:SetSize(560, 320)
  copy:SetPoint("CENTER")
  copy:SetFrameStrata("DIALOG")
  copy:EnableMouse(true)
  copy:SetMovable(true)
  copy:RegisterForDrag("LeftButton")
  copy:SetScript("OnDragStart", copy.StartMoving)
  copy:SetScript("OnDragStop", copy.StopMovingOrSizing)
  M:Backdrop(copy)
  tinsert(UISpecialFrames, "MooUICopy")
  copy.title = M:Text(copy, 12, "TOPLEFT", 10, -8)
  local close = CreateFrame("Button", nil, copy, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  local scroll = CreateFrame("ScrollFrame", nil, copy)
  scroll:SetPoint("TOPLEFT", 10, -28)
  scroll:SetPoint("BOTTOMRIGHT", -10, 10)
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local max = self:GetVerticalScrollRange() or 0
    self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 40)))
  end)
  local box = CreateFrame("EditBox", nil, scroll)
  box:SetMultiLine(true)
  box:SetAutoFocus(false)
  box:SetFontObject(ChatFontNormal or GameFontHighlight)
  box:SetWidth(530)
  box:SetScript("OnEscapePressed", function() copy:Hide() end)
  scroll:SetScrollChild(box)
  copy.box, copy.scroll = box, scroll
  copy:Hide()
  return copy
end

function CH:ShowCopy(title, text)
  local w = CopyWindow()
  w.title:SetText(title)
  w.box:SetText(text)
  w:Show()
  w.box:SetFocus()
  w.box:HighlightText()
  M:After(0, "copy scroll", function() w.scroll:SetVerticalScroll(w.scroll:GetVerticalScrollRange() or 0) end)
end

-- the plain text of a chat window's history (secret lines are skipped)
function CH:History(chat)
  local lines = {}
  if not chat.GetNumMessages then return "" end
  for i = 1, chat:GetNumMessages() do
    local text = chat:GetMessageInfo(i)
    if type(text) == "string" and not M.IsSecret(text) then
      text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      lines[#lines + 1] = text
    end
  end
  return table.concat(lines, "\n")
end

---------------------------------------------------------------------------
-- Links
---------------------------------------------------------------------------

local URL_PATTERNS = {
  "(https?://[%w_%.%~%-/%%%?%=%&%#%+:;,@!]+)",
  "(www%.[%w_%-]+%.[%w_%.%~%-/%%%?%=%&%#%+:;,@!]+)",
}

local function Linkify(text)
  local changed = false
  for _, pattern in ipairs(URL_PATTERNS) do
    text = text:gsub(pattern, function(url)
      if url:find("|", 1, true) then return url end
      changed = true
      return ("|cff7fbfff|Haddon:MooUI:url:%s|h[%s]|h|r"):format(url, url)
    end)
    if changed then break end
  end
  return changed, text
end
CH.Linkify = Linkify

-- :moo: and friends become little pictures
local EMOTES = {
  [":moo:"] = "Interface\\Icons\\Ability_Mount_Kodo_01", [":cow:"] = "Interface\\Icons\\Ability_Mount_Kodo_01",
  [":milk:"] = "Interface\\Icons\\INV_Drink_15", [":hay:"] = "Interface\\Icons\\INV_Misc_Herb_15",
  [":gg:"] = "Interface\\Icons\\Achievement_GuildPerk_EverybodysFriend", [":rip:"] = "Interface\\Icons\\Ability_Creature_Cursed_02",
  [":gold:"] = "Interface\\MoneyFrame\\UI-GoldIcon", [":heart:"] = "Interface\\Icons\\INV_ValentinesCandy",
  [":fire:"] = "Interface\\Icons\\Spell_Fire_Fire", [":skull:"] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8",
  [":star:"] = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1",
}
CH.EMOTES = EMOTES
function CH.Emotes(text)
  if not text:find(":", 1, true) then return false, text end
  local changed = false
  text = text:gsub("(:%a+:)", function(code)
    local tex = EMOTES[code:lower()]
    if not tex then return code end
    changed = true
    return ("|T%s:16:16|t"):format(tex)
  end)
  return changed, text
end

local function UrlFilter(_, _, msg, ...)
  if type(msg) ~= "string" or M.IsSecret(msg) then return false end
  local opt = M:Opt("chat")
  local changed, text = false, msg
  if opt.urls and (msg:find("http", 1, true) or msg:find("www.", 1, true)) then
    local c, t = Linkify(text)
    changed, text = changed or c, t
  end
  if opt.emotes then
    local c, t = CH.Emotes(text)
    changed, text = changed or c, t
  end
  if changed then return false, text, ... end
  return false
end

---------------------------------------------------------------------------
-- History: the last lines of your main chat come back after a reload
---------------------------------------------------------------------------

local HISTORY_MAX = 60
function CH:SaveHistory()
  local chat = M.Child(_G, "ChatFrame1")
  if not chat or not chat.GetNumMessages then return end
  local lines = {}
  local n = chat:GetNumMessages()
  for i = math.max(1, n - HISTORY_MAX + 1), n do
    local text, r, g, b = chat:GetMessageInfo(i)
    if type(text) == "string" and not M.IsSecret(text) and not text:find("|Haddon:MooUI", 1, true) and not text:find("^|cff777777") then
      lines[#lines + 1] = { text, r, g, b }
    end
  end
  ns.char.chatHistory = lines
end

function CH:RestoreHistory()
  local lines = ns.char and ns.char.chatHistory
  local chat = M.Child(_G, "ChatFrame1")
  if type(lines) ~= "table" or not chat or #lines == 0 then return end
  for _, l in ipairs(lines) do
    if type(l) == "table" and type(l[1]) == "string" then
      -- greyed, and without links that could go stale
      local text = l[1]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      chat:AddMessage("|cff777777" .. text .. "|r")
    end
  end
  chat:AddMessage("|cff777777-------- chat before your reload --------|r")
end

local lastOpen = 0
local function OpenLink(link)
  if type(link) ~= "string" then return end
  local url = link:match("^addon:MooUI:url:(.+)$")
  if not url or GetTime() - lastOpen < 0.2 then return end
  lastOpen = GetTime()
  CH:ShowCopy("Copy this link (Ctrl+C)", url)
end

---------------------------------------------------------------------------
-- Look
---------------------------------------------------------------------------

local function StyleTab(i)
  local tab = _G["ChatFrame" .. i .. "Tab"]
  if not tab then return end
  for _, key in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight", "SelectedLeft", "SelectedMiddle", "SelectedRight" }) do
    local t = M.Child(tab, key) or M.Child(_G, (tab:GetName() or "") .. key)
    if t and t.SetAlpha then t:SetAlpha(0) end
  end
  local text = M.Child(tab, "Text") or M.Child(_G, (tab:GetName() or "") .. "Text")
  if text then M:Font(text, 12) end
end

local function StyleEditBox(chat, i)
  local eb = M.Child(chat, "editBox") or M.Child(_G, "ChatFrame" .. i .. "EditBox")
  if not eb or eb.mooStyled then return end
  eb.mooStyled = true
  for _, key in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
    local t = M.Child(eb, key) or M.Child(_G, (eb:GetName() or "") .. key)
    if t and t.SetAlpha then t:SetAlpha(0) end
  end
  local bd = CreateFrame("Frame", nil, eb)
  bd:SetPoint("TOPLEFT", 2, -4)
  bd:SetPoint("BOTTOMRIGHT", -2, 4)
  bd:SetFrameLevel(math.max(0, eb:GetFrameLevel() - 1))
  M:Backdrop(bd)
  if M:Opt("chat").editTop then
    eb:ClearAllPoints()
    eb:SetPoint("BOTTOMLEFT", chat, "TOPLEFT", -5, 22)
    eb:SetPoint("BOTTOMRIGHT", chat, "TOPRIGHT", 5, 22)
  end
end

local function CopyButton(chat, i)
  if chat.mooCopy then return end
  local b = CreateFrame("Button", nil, chat)
  b:SetSize(18, 18)
  b:SetPoint("TOPRIGHT", chat, "TOPRIGHT", 2, 2)
  b:SetFrameLevel(chat:GetFrameLevel() + 6)
  M:Backdrop(b)
  b.text = M:Text(b, 10, "CENTER", 0, 0)
  b.text:SetText("C")
  b:SetAlpha(0.25)
  b:SetScript("OnEnter", function(self)
    self:SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Copy this chat window", 1, 1, 1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) self:SetAlpha(0.25) GameTooltip:Hide() end)
  b:SetScript("OnClick", function()
    local title = _G["ChatFrame" .. i .. "Tab"] and _G["ChatFrame" .. i .. "Tab"]:GetText() or "Chat"
    CH:ShowCopy("Copy: " .. tostring(title), CH:History(chat))
  end)
  chat.mooCopy = b
end

function CH:StyleWindow(i)
  local chat = _G["ChatFrame" .. i]
  if not chat then return end
  StyleTab(i)
  StyleEditBox(chat, i)
  local bf = M.Child(_G, "ChatFrame" .. i .. "ButtonFrame") or M.Child(chat, "buttonFrame")
  if bf then bf:SetAlpha(0) bf:EnableMouse(false) end
  if M:Opt("chat").copy then CopyButton(chat, i) end
  if not chat.mooLinkHook then
    chat.mooLinkHook = true
    chat:HookScript("OnHyperlinkClick", function(_, link) OpenLink(link) end)
  end
end

function CH:Enable()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do self:StyleWindow(i) end
  -- temporary windows (whispers in their own tab)
  if FCF_OpenTemporaryWindow then
    hooksecurefunc("FCF_OpenTemporaryWindow", function()
      M:After(0, "chat style", function()
        for _, name in ipairs(CHAT_FRAMES or {}) do
          local id = tonumber(name:match("(%d+)$"))
          if id then CH:StyleWindow(id) end
        end
      end)
    end)
  end
  if ChatFrame_AddMessageEventFilter then
    for _, event in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
      "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
      "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_BN_WHISPER",
      "CHAT_MSG_BN_WHISPER_INFORM" }) do
      ChatFrame_AddMessageEventFilter(event, UrlFilter)
    end
  end
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link) OpenLink(link) end, CH)
  end
  local opt = M:Opt("chat")
  if opt.history then
    ns:On("PLAYER_LOGOUT", function() CH:SaveHistory() end)
    M:After(0.5, "chat history", function() CH:RestoreHistory() end)
  end
  if opt.whisperSound then
    local last = 0
    local function Ding()
      if GetTime() - last < 3 then return end
      last = GetTime()
      if PlaySound and SOUNDKIT and SOUNDKIT.TELL_MESSAGE then pcall(PlaySound, SOUNDKIT.TELL_MESSAGE, "Master") end
    end
    ns:On("CHAT_MSG_WHISPER", Ding)
    ns:On("CHAT_MSG_BN_WHISPER", Ding)
  end
end
