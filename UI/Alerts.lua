-- Moo UI: alerts
-- Big, clear messages for the moments that matter: a rare or treasure appearing on your minimap,
-- entering and leaving combat, gear about to break. Coordinates on the world map. Optional:
-- a screenshot when you level up or earn an achievement, and no talking-head pop-ups.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end

local A = M:NewModule("alerts", {
  label = "Alerts",
  desc = "Rare and treasure alerts, combat enter and leave flashes, low durability warnings, and world map coordinates.",
  conflicts = {},
  defaults = { rares = true, combat = true, durability = true, mapCoords = true, shotLevel = false, shotAchievement = false,
    hideTalkingHead = false },
})

---------------------------------------------------------------------------
-- The banner: one line of big text with a fade
---------------------------------------------------------------------------

local banner
local function Banner()
  if banner then return banner end
  banner = CreateFrame("Frame", "MooUIBanner", UIParent)
  banner:SetSize(600, 60)
  banner:SetFrameStrata("HIGH")
  banner.text = M:Text(banner, 22, "CENTER", 0, 8, "THICKOUTLINE")
  banner.sub = M:Text(banner, 13, "CENTER", 0, -16)
  banner:Hide()
  M:Mover(banner, "banner", "Alerts", { "TOP", UIParent, "TOP", 0, -170 })
  banner:SetScript("OnUpdate", M:Safe("alert banner", function(self)
    local t = GetTime() - self.started
    local a = t < 0.15 and t / 0.15 or (t < self.hold and 1 or math.max(0, 1 - (t - self.hold) / 0.6))
    self:SetAlpha(a)
    if t > self.hold + 0.6 then self:Hide() end
  end))
  return banner
end

function A:Show(text, sub, r, g, b, hold)
  local f = Banner()
  f.text:SetText(text)
  f.text:SetTextColor(r or 1, g or 0.82, b or 0)
  f.sub:SetText(sub or "")
  f.started, f.hold = GetTime(), hold or 1.6
  f:SetAlpha(0)
  f:Show()
end

---------------------------------------------------------------------------
-- Rares and treasures
---------------------------------------------------------------------------

local seen = {}
local function Vignette(guid)
  if not (C_VignetteInfo and C_VignetteInfo.GetVignetteInfo) or not Plain(guid) or seen[guid] then return end
  local info = C_VignetteInfo.GetVignetteInfo(guid)
  if not info then return end
  local name, atlas = Plain(info.name), Plain(info.atlasName)
  if not name or not atlas then return end
  local kind
  if atlas:find("Kill") or atlas:find("Rare") then kind = "RARE"
  elseif atlas:find("Loot") or atlas:find("Treasure") or atlas:find("Chest") then kind = "TREASURE" end
  if not kind then return end
  seen[guid] = GetTime()
  A:Show(kind .. ": " .. name, "On your minimap. Moo!", kind == "RARE" and 1 or 0.4, kind == "RARE" and 0.5 or 0.9, kind == "RARE" and 0.1 or 1, 3)
  if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master") end
end

---------------------------------------------------------------------------
-- Durability
---------------------------------------------------------------------------

local lastWarn = -1000
local function CheckDurability()
  if not GetInventoryItemDurability then return end
  local low
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    if cur and max and max > 0 then low = math.min(low or 1, cur / max) end
  end
  if low and low <= 0.2 and GetTime() - lastWarn > 300 then
    lastWarn = GetTime()
    A:Show(low == 0 and "GEAR BROKEN" or ("GEAR AT %d%%"):format(low * 100), "Find a repair vendor before it's too late.", 1, 0.25, 0.2, 3)
  end
end

---------------------------------------------------------------------------
-- World map coordinates
---------------------------------------------------------------------------

local function MapCoords()
  local map = M.Child(_G, "WorldMapFrame")
  if not map then return end
  local f = CreateFrame("Frame", "MooUIMapCoords", map)
  f:SetSize(300, 18)
  f:SetPoint("BOTTOM", map, "BOTTOM", 0, 4)
  f:SetFrameStrata("TOOLTIP")
  f.text = M:Text(f, 12, "CENTER", 0, 0)
  local acc = 0
  f:SetScript("OnUpdate", M:Safe("map coords", function(self, elapsed)
    acc = acc + elapsed
    if acc < 0.1 then return end
    acc = 0
    local parts = {}
    local mapID = Plain(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
    local pos = mapID and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(mapID, "player")
    local px, py
    if pos and pos.GetXY then px, py = pos:GetXY() end
    if Plain(px) and px > 0 then parts[#parts + 1] = ("You: %.1f, %.1f"):format(px * 100, py * 100) end
    local canvas = map.ScrollContainer
    if canvas and canvas.IsMouseOver and canvas:IsMouseOver() and canvas.GetNormalizedCursorPosition then
      local cx, cy = canvas:GetNormalizedCursorPosition()
      if type(cx) == "number" and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
        parts[#parts + 1] = ("Cursor: %.1f, %.1f"):format(cx * 100, cy * 100)
      end
    end
    self.text:SetText(table.concat(parts, "     "))
  end))
end

---------------------------------------------------------------------------

function A:Enable()
  local opt = M:Opt("alerts")
  if opt.rares then
    ns:On("VIGNETTE_MINIMAP_UPDATED", function(guid, onMinimap) if onMinimap then Vignette(guid) end end)
    ns:On("VIGNETTES_UPDATED", function()
      if not (C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
      for _, guid in ipairs(C_VignetteInfo.GetVignettes() or {}) do Vignette(guid) end
    end)
  end
  if opt.combat then
    ns:On("PLAYER_REGEN_DISABLED", function() A:Show("+ COMBAT", nil, 1, 0.25, 0.2, 0.6) end)
    ns:On("PLAYER_REGEN_ENABLED", function() A:Show("- COMBAT", nil, 0.3, 1, 0.4, 0.6) end)
  end
  if opt.durability then
    ns:On("UPDATE_INVENTORY_DURABILITY", CheckDurability)
    M:After(8, "durability", CheckDurability)
  end
  if opt.mapCoords then MapCoords() end
  if opt.shotLevel then
    ns:On("PLAYER_LEVEL_UP", function(level)
      A:Show("LEVEL " .. tostring(level), "Moo! Say cheese.", 1, 0.82, 0, 2.5)
      M:After(1, "level screenshot", function() if Screenshot then Screenshot() end end)
    end)
  end
  if opt.shotAchievement then
    ns:On("ACHIEVEMENT_EARNED", function() M:After(1, "achievement screenshot", function() if Screenshot then Screenshot() end end) end)
  end
  if opt.hideTalkingHead then
    local function Kill() local th = M.Child(_G, "TalkingHeadFrame") if th then M:Kill(th) end end
    Kill()
    ns:On("ADDON_LOADED", function(addon) if addon == "Blizzard_TalkingHeadUI" then Kill() end end)
  end
end
