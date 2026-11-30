-- Moo UI: the info bar
-- A thin bar along the bottom of the screen with live readouts: frame rate and latency, gold,
-- durability, free bag space, friends and guild online, experience, the time, and your moos.
-- Hover any of them for details; click to open the matching window.

local _, ns = ...
local M = ns.UI

local DB = M:NewModule("databar", {
  label = "Info bar",
  desc = "A bottom bar with fps and latency, gold, durability, bag space, friends, guild, XP, the time and your moos.",
  conflicts = { "Titan", "ChocolateBar", "Broker2FuBar" },
  defaults = { height = 24, left = { "system", "durability", "bags", "gold" }, right = { "xp", "friends", "guild", "moos", "time" } },
})

local function Tip(owner, title, lines)
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:ClearLines()
  GameTooltip:AddLine(title, 1, 0.82, 0)
  for _, l in ipairs(lines) do
    if type(l) == "table" then GameTooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1) else GameTooltip:AddLine(l, 0.8, 0.8, 0.8, true) end
  end
  GameTooltip:Show()
end

local function Color(text, r, g, b) return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, text) end
local function Label(text) local c = M:Colors().accent return Color(text, c[1], c[2], c[3]) end
-- green -> yellow -> red as a value goes from good to bad
local function Grade(fraction)
  fraction = math.max(0, math.min(1, fraction))
  if fraction < 0.5 then return fraction * 2, 1, 0 end
  return 1, 2 - fraction * 2, 0
end
DB.Grade = Grade

local function Durability()
  local low, worst = 1, nil
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 and cur / max < low then low, worst = cur / max, slot end
  end
  return low, worst
end

local function FreeSlots()
  local free, total = 0, 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local n = C_Container.GetContainerNumSlots(bag) or 0
    local f = C_Container.GetContainerNumFreeSlots(bag) or 0
    total, free = total + n, free + f
  end
  return free, total
end

local function SafeToggle(fn, ...)
  if InCombatLockdown() then ns:Print("Moo UI: that window can't open in combat.") return end
  if fn then pcall(fn, ...) end
end

DB.TEXTS = {
  system = {
    interval = 1,
    update = function()
      local fps = GetFramerate and math.floor(GetFramerate() + 0.5) or 0
      local _, _, home, world = GetNetStats()
      local ms = math.max(home or 0, world or 0)
      local r, g, b = Grade(ms / 400)
      return ("%s %d  %s %s"):format(Label("fps"), fps, Label("ms"), Color(tostring(ms), r, g, b))
    end,
    tip = function(self)
      local _, _, home, world = GetNetStats()
      local lines = { { "Home latency", (home or 0) .. " ms" }, { "World latency", (world or 0) .. " ms" } }
      if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage and not InCombatLockdown() then
        UpdateAddOnMemoryUsage()
        lines[#lines + 1] = { "Moolitism Helper", ("%.1f MB"):format((GetAddOnMemoryUsage("Moolitism-Helper") or 0) / 1024) }
      end
      lines[#lines + 1] = "Click to collect garbage."
      Tip(self, "System", lines)
    end,
    click = function() collectgarbage("collect") ns:Print("Moo UI: memory tidied.") end,
  },
  durability = {
    interval = 5,
    update = function()
      local low = Durability()
      local r, g, b = Grade(1 - low)
      return Label("dur") .. " " .. Color(math.floor(low * 100) .. "%", r, g, b)
    end,
    tip = function(self)
      local lines = {}
      for slot = 1, 18 do
        local cur, max = GetInventoryItemDurability(slot)
        local link = GetInventoryItemLink("player", slot)
        if cur and max and max > 0 and link then lines[#lines + 1] = { link, math.floor(cur / max * 100) .. "%" } end
      end
      if #lines == 0 then lines[1] = "Nothing to repair." end
      Tip(self, "Durability", lines)
    end,
    click = function() SafeToggle(ToggleCharacter, "PaperDollFrame") end,
  },
  bags = {
    interval = 2,
    update = function()
      local free, total = FreeSlots()
      local r, g, b = Grade(1 - free / math.max(1, total))
      return Label("bags") .. " " .. Color(free .. "/" .. total, r, g, b)
    end,
    tip = function(self) local free, total = FreeSlots() Tip(self, "Bags", { { "Free", free }, { "Total", total }, "Click to open your bags." }) end,
    click = function() if ToggleAllBags then ToggleAllBags() end end,
  },
  gold = {
    interval = 2,
    update = function()
      local money = GetMoney()
      local gold = math.floor(money / 10000)
      return ("%s|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t"):format(BreakUpLargeNumbers and BreakUpLargeNumbers(gold) or gold)
    end,
    tip = function(self)
      local session = GetMoney() - (DB.startMoney or GetMoney())
      local text = GetCoinTextureString and GetCoinTextureString(math.abs(session)) or tostring(session)
      Tip(self, "Gold", { { "This session", (session < 0 and "-" or "+") .. text },
        { "On hand", GetCoinTextureString and GetCoinTextureString(GetMoney()) or tostring(GetMoney()) } })
    end,
    click = function() if ToggleAllBags then ToggleAllBags() end end,
  },
  friends = {
    interval = 10,
    update = function()
      local online = C_FriendList and C_FriendList.GetNumOnlineFriends and C_FriendList.GetNumOnlineFriends() or 0
      local bnet = BNGetNumFriends and select(2, BNGetNumFriends()) or 0
      return Label("friends") .. " " .. ((online or 0) + (bnet or 0))
    end,
    tip = function(self)
      local lines = {}
      if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, C_FriendList.GetNumFriends() do
          local info = C_FriendList.GetFriendInfoByIndex(i)
          if info and info.connected then lines[#lines + 1] = { info.name or "?", info.area or "" } end
          if #lines >= 25 then break end
        end
      end
      if #lines == 0 then lines[1] = "Nobody online. Moo alone." end
      Tip(self, "Friends online", lines)
    end,
    click = function() SafeToggle(ToggleFriendsFrame, 1) end,
  },
  guild = {
    interval = 15,
    update = function()
      if not IsInGuild() then return Label("guild") .. " -" end
      local _, online = GetNumGuildMembers()
      return Label("guild") .. " " .. (online or 0)
    end,
    tip = function(self)
      if not IsInGuild() then Tip(self, "Guild", { "You're not in a guild." }) return end
      local lines = {}
      for i = 1, (GetNumGuildMembers()) do
        local name, _, _, level, _, zone, _, _, online, _, class = GetGuildRosterInfo(i)
        if online and name then
          local r, g, b = M:ClassColor(class)
          lines[#lines + 1] = { Color(ns.ShortName(name) .. " (" .. (level or "?") .. ")", r, g, b), zone or "" }
        end
        if #lines >= 30 then lines[#lines + 1] = "..." break end
      end
      Tip(self, GetGuildInfo("player") or "Guild", lines)
    end,
    click = function() SafeToggle(ToggleGuildFrame) end,
  },
  xp = {
    interval = 2,
    update = function()
      local max = UnitXPMax("player")
      if (UnitLevel("player") or 0) >= (GetMaxPlayerLevel and GetMaxPlayerLevel() or 60) or not max or max <= 0 then
        return Label("lvl") .. " " .. (UnitLevel("player") or "?")
      end
      local pct = UnitXP("player") / max * 100
      local rested = GetXPExhaustion and GetXPExhaustion()
      return ("%s %.1f%%%s"):format(Label("xp"), pct, rested and rested > 0 and Color(" r", 0.3, 0.6, 1) or "")
    end,
    tip = function(self)
      local cur, max = UnitXP("player"), UnitXPMax("player")
      local rested = GetXPExhaustion and GetXPExhaustion() or 0
      Tip(self, "Experience", { { "Level", UnitLevel("player") }, { "XP", ("%s / %s"):format(cur, max) },
        { "To level", max - cur }, { "Rested", rested } })
    end,
  },
  moos = {
    interval = 3,
    update = function() return Label("moos") .. " " .. (ns.db and ns.db.stats and ns.db.stats.total or 0) end,
    tip = function(self) Tip(self, "Moos", { { "Lifetime moos", ns.db.stats.total or 0 }, "Click to open the Barn." }) end,
    click = function() if ns.OpenBarn then ns:OpenBarn() end end,
  },
  time = {
    interval = 1,
    update = function() return date("%H:%M") end,
    tip = function(self)
      local h, m = GetGameTime()
      Tip(self, "Time", { { "Local", date("%H:%M") }, { "Realm", ("%02d:%02d"):format(h or 0, m or 0) }, "Click for the calendar." })
    end,
    click = function() SafeToggle(ToggleCalendar) end,
  },
}

local function Slot(bar, key, side, index, width)
  local def = DB.TEXTS[key]
  if not def then return end
  local b = CreateFrame("Button", nil, bar)
  b:SetSize(width, bar:GetHeight())
  if side == "left" then b:SetPoint("LEFT", 8 + (index - 1) * width, 0) else b:SetPoint("RIGHT", -8 - (index - 1) * width, 0) end
  b.text = M:Text(b, 11, "CENTER", 0, 0)
  b:RegisterForClicks("AnyUp")
  b:SetScript("OnEnter", function(self) if def.tip then pcall(def.tip, self) end end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function() if def.click then def.click() end end)
  b.def, b.acc = def, def.interval
  return b
end

function DB:Enable()
  local opt = M:Opt("databar")
  local bar = CreateFrame("Frame", "MooUIInfoBar", UIParent)
  bar:SetHeight(opt.height)
  bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, 0)
  bar:SetFrameStrata("BACKGROUND")
  M:Backdrop(bar)
  local slots = {}
  for i, key in ipairs(opt.left) do slots[#slots + 1] = Slot(bar, key, "left", i, 110) end
  for i, key in ipairs(opt.right) do slots[#slots + 1] = Slot(bar, key, "right", i, 90) end
  self.bar, self.slots = bar, slots
  self.startMoney = GetMoney()
  bar:SetScript("OnUpdate", M:Safe("info bar", function(_, elapsed)
    for _, s in ipairs(slots) do
      s.acc = s.acc + elapsed
      if s.acc >= s.def.interval then
        s.acc = 0
        local ok, text = pcall(s.def.update)
        s.text:SetText(ok and text or "")
      end
    end
  end))
  if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
end
