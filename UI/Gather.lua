-- Moo UI: Moo Gather
-- Remembers every herb, ore vein, fishing spot and chest you gather from, with where it was, and
-- shows them as pins on your world map and minimap so you can plan a route. Your gathering is the
-- only source (nothing is downloaded or shared), and it's kept per account.

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end

local G = M:NewModule("gather", {
  label = "Moo Gather",
  desc = "Remembers where you gathered herbs, ore, fish and treasure, and pins them on your world map and minimap.",
  conflicts = { "GatherMate2", "Gatherer", "Routes" },
  defaults = { worldMap = true, minimap = true },
})

-- what a gathering cast is called, and the pin color for it
local KINDS = {
  ["Herb Gathering"] = { "herb", { 0.3, 0.95, 0.3 } }, ["Herbalism"] = { "herb", { 0.3, 0.95, 0.3 } },
  ["Mining"] = { "ore", { 0.95, 0.7, 0.3 } }, ["Fishing"] = { "fish", { 0.3, 0.7, 1 } },
  ["Opening"] = { "chest", { 1, 0.9, 0.3 } }, ["Skinning"] = { "skin", { 0.85, 0.55, 0.4 } },
}
G.KINDS = KINDS
local COLOR = { herb = { 0.3, 0.95, 0.3 }, ore = { 0.95, 0.7, 0.3 }, fish = { 0.3, 0.7, 1 }, chest = { 1, 0.9, 0.3 }, skin = { 0.85, 0.55, 0.4 } }

-- the zoomed minimap's width in yards (outdoors, indoors) for zoom levels 0..5
local MINIMAP_YARDS = {
  outdoor = { 466.6667, 400, 333.3333, 266.6667, 200, 133.3333 },
  indoor = { 300, 240, 180, 120, 80, 50 },
}

local function DB()
  M.db.gather = type(M.db.gather) == "table" and M.db.gather or {}
  return M.db.gather
end

local function PlayerPos()
  local map = Plain(C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player"))
  if not map then return end
  local pos = C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  if not pos then return end
  local x, y = pos:GetXY()
  if not Plain(x) or not Plain(y) or (x == 0 and y == 0) then return end
  return map, x, y
end

-- remember one node, merging with one already known within ~15 yards
function G:Record(kind, item)
  local map, x, y = PlayerPos()
  if not map then return false end
  local db = DB()
  db[map] = db[map] or {}
  local list = db[map]
  local w, h = 1000, 1000
  if C_Map.GetMapWorldSize then
    local ww, hh = C_Map.GetMapWorldSize(map)
    if Plain(ww) and ww > 0 then w, h = ww, hh end
  end
  for _, n in ipairs(list) do
    if n.k == kind and math.abs(n.x - x) * w < 15 and math.abs(n.y - y) * h < 15 then
      n.c = (n.c or 1) + 1
      n.i = item or n.i
      self:Refresh()
      return true
    end
  end
  list[#list + 1] = { k = kind, x = math.floor(x * 10000) / 10000, y = math.floor(y * 10000) / 10000, i = item, c = 1 }
  if #list > 2000 then table.remove(list, 1) end
  self:Refresh()
  return true
end

function G:Count()
  local n = 0
  for _, list in pairs(DB()) do if type(list) == "table" then n = n + #list end end
  return n
end

---------------------------------------------------------------------------
-- Pins
---------------------------------------------------------------------------

local function Pin(parent, pool, i, size)
  local p = pool[i]
  if p then return p end
  p = CreateFrame("Frame", nil, parent)
  p:SetSize(size, size)
  p.dot = p:CreateTexture(nil, "OVERLAY")
  p.dot:SetAllPoints()
  p.dot:SetTexture(M.WHITE)
  p.ring = p:CreateTexture(nil, "ARTWORK")
  p.ring:SetPoint("TOPLEFT", -1, 1)
  p.ring:SetPoint("BOTTOMRIGHT", 1, -1)
  p.ring:SetTexture(M.WHITE)
  p.ring:SetVertexColor(0, 0, 0, 1)
  p:EnableMouse(true)
  p:SetScript("OnEnter", function(self)
    local n = self.node
    if not n then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(n.i or n.k, 1, 1, 1)
    GameTooltip:AddLine(("Gathered here %d time%s"):format(n.c or 1, (n.c or 1) == 1 and "" or "s"), 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pool[i] = p
  return p
end

local mapPins, miniPins = {}, {}

function G:DrawWorldMap()
  local map = M.Child(_G, "WorldMapFrame")
  if not map or not map:IsShown() or not M:Opt("gather").worldMap then
    for _, p in ipairs(mapPins) do p:Hide() end
    return
  end
  local canvas = M.Child(M.Child(map, "ScrollContainer"), "Child")
  local mapID = map.GetMapID and Plain(map:GetMapID())
  local list = canvas and mapID and DB()[mapID] or {}
  local w, h = canvas and canvas:GetWidth(), canvas and canvas:GetHeight()
  local shown = 0
  if canvas and type(w) == "number" and w > 0 then
    for _, n in ipairs(list) do
      shown = shown + 1
      local p = Pin(canvas, mapPins, shown, 12)
      if p:GetParent() ~= canvas then p:SetParent(canvas) end
      p:SetFrameLevel(2000)
      p.node = n
      local c = COLOR[n.k] or { 1, 1, 1 }
      p.dot:SetVertexColor(c[1], c[2], c[3], 1)
      p:ClearAllPoints()
      p:SetPoint("CENTER", canvas, "TOPLEFT", n.x * w, -n.y * h)
      p:Show()
    end
  end
  for i = shown + 1, #mapPins do mapPins[i]:Hide() end
end

-- where a node sits on the minimap, in pixels from its center, or nil when it's off the edge
function G:MinimapOffset(n, map, px, py)
  if not C_Map.GetMapWorldSize then return end
  local ww, hh = C_Map.GetMapWorldSize(map)
  if not Plain(ww) or ww <= 0 then return end
  local indoor = IsIndoors and IsIndoors()
  local zoom = Minimap:GetZoom() or 0
  local yards = (indoor and MINIMAP_YARDS.indoor or MINIMAP_YARDS.outdoor)[zoom + 1] or 466
  local mw, mh = Minimap:GetWidth(), Minimap:GetHeight()
  local dx = (n.x - px) * ww / yards * mw
  local dy = -(n.y - py) * hh / yards * mh
  if math.abs(dx) > mw / 2 - 4 or math.abs(dy) > mh / 2 - 4 then return end
  return dx, dy
end

function G:DrawMinimap()
  local shown = 0
  local rotating = GetCVar and GetCVar("rotateMinimap") == "1"
  if M:Opt("gather").minimap and Minimap and not rotating then
    local map, px, py = PlayerPos()
    local list = map and DB()[map] or {}
    for _, n in ipairs(list) do
      local dx, dy = self:MinimapOffset(n, map, px, py)
      if dx then
        shown = shown + 1
        local p = Pin(Minimap, miniPins, shown, 8)
        p.node = n
        local c = COLOR[n.k] or { 1, 1, 1 }
        p.dot:SetVertexColor(c[1], c[2], c[3], 1)
        p:ClearAllPoints()
        p:SetPoint("CENTER", Minimap, "CENTER", dx, dy)
        p:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
        p:Show()
      end
    end
  end
  for i = shown + 1, #miniPins do miniPins[i]:Hide() end
end

function G:Refresh() self:DrawWorldMap() self:DrawMinimap() end

---------------------------------------------------------------------------
-- Watching for gathering
---------------------------------------------------------------------------

local pending -- { kind, at }

function G:Enable()
  DB()
  ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not Plain(spellID) then return end
    local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)
    name = Plain(name)
    local kind = name and KINDS[name]
    if kind then pending = { kind = kind[1], at = GetTime() } end
  end)
  ns:On("LOOT_OPENED", function()
    -- fishing waits for a bite, so it gets longer than a quick gather
    if not pending or GetTime() - pending.at > (pending.kind == "fish" and 30 or 6) then return end
    local item
    if GetLootSlotInfo and GetNumLootItems and GetNumLootItems() > 0 then item = Plain((select(2, GetLootSlotInfo(1)))) end
    G:Record(pending.kind, item)
    pending = nil
  end)
  local map = M.Child(_G, "WorldMapFrame")
  if map then
    map:HookScript("OnShow", M:Safe("gather map", function() G:DrawWorldMap() end))
    if type(map.OnMapChanged) == "function" then hooksecurefunc(map, "OnMapChanged", function() G:DrawWorldMap() end) end
  end
  local acc = 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", M:Safe("gather minimap", function(_, elapsed)
    acc = acc + elapsed
    if acc < 0.1 then return end
    acc = 0
    G:DrawMinimap()
  end))
  SLASH_MOOGATHER1 = "/mgather"
  SlashCmdList.MOOGATHER = function(msg)
    if (msg or ""):lower() == "clear" then M.db.gather = {} G:Refresh() ns:Print("Moo Gather: forgot every node.") return end
    ns:Print(("Moo Gather knows %d node(s). /mgather clear forgets them."):format(G:Count()))
  end
end
