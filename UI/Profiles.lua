-- Moo UI: profiles
-- Your whole Moo UI setup (theme, sizes, which parts are on, every option and frame position) as
-- one line of text: copy it to another character, or share it with a friend. Importing only reads
-- plain values (text, numbers, yes/no, lists); nothing in a profile is ever run as code.

local _, ns = ...
local M = ns.UI

local PREFIX = "MOOUI1:"
local FIELDS = { theme = true, scale = true, textBoost = true, pixelScale = true, snap = true, modules = true, pos = true, opt = true }

-- s<len>:<text>  n<number>;  b1 b0  t ... e
local function Encode(v, out)
  local kind = type(v)
  if kind == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
  elseif kind == "number" then out[#out + 1] = "n" .. tostring(v) .. ";"
  elseif kind == "boolean" then out[#out + 1] = v and "b1" or "b0"
  elseif kind == "table" then
    out[#out + 1] = "t"
    local keys = {}
    for k in pairs(v) do if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = k end end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(keys) do
      local val = v[k]
      local vt = type(val)
      if vt == "string" or vt == "number" or vt == "boolean" or vt == "table" then
        Encode(k, out)
        Encode(val, out)
      end
    end
    out[#out + 1] = "e"
  end
end

function M:ExportProfile()
  local t = {}
  for k in pairs(FIELDS) do t[k] = self.db[k] end
  local out = {}
  Encode(t, out)
  return PREFIX .. table.concat(out)
end

-- returns the decoded table, or nil and why
local function Decode(text)
  local pos, depth = 1, 0
  local function Value()
    local tag = text:sub(pos, pos)
    if tag == "s" then
      local len, colon = text:match("^(%d+)():", pos + 1)
      len = tonumber(len)
      if not len or len > 10000 then error("bad text") end
      local s = text:sub(colon + 1, colon + len)
      if #s ~= len then error("cut short") end
      pos = colon + 1 + len
      return s
    elseif tag == "n" then
      local num, after = text:match("^([%-%d%.eE]+);()", pos + 1)
      num = tonumber(num)
      if not num or num ~= num or num == math.huge or num == -math.huge then error("bad number") end
      pos = after
      return num
    elseif tag == "b" then
      local b = text:sub(pos + 1, pos + 1)
      pos = pos + 2
      if b ~= "1" and b ~= "0" then error("bad yes/no") end
      return b == "1"
    elseif tag == "t" then
      depth = depth + 1
      if depth > 8 then error("too deep") end
      pos = pos + 1
      local t, count = {}, 0
      while text:sub(pos, pos) ~= "e" do
        if pos > #text then error("cut short") end
        local k = Value()
        if type(k) ~= "string" and type(k) ~= "number" then error("bad key") end
        t[k] = Value()
        count = count + 1
        if count > 2000 then error("too big") end
      end
      pos = pos + 1
      depth = depth - 1
      return t
    end
    error("unexpected " .. tag)
  end
  local ok, result = pcall(Value)
  if not ok then return nil, tostring(result):gsub("^.-: ", "") end
  if pos <= #text then return nil, "extra text at the end" end
  return result
end
M.DecodeProfile = function(text)
  if type(text) ~= "string" then return nil, "no text" end
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  if text:sub(1, #PREFIX) ~= PREFIX then return nil, "that isn't a Moo UI profile" end
  return Decode(text:sub(#PREFIX + 1))
end

function M:ImportProfile(text)
  local t, why = self.DecodeProfile(text)
  if type(t) ~= "table" then return false, why or "that isn't a Moo UI profile" end
  for k, v in pairs(t) do
    if FIELDS[k] and (type(v) == type(self.DEFAULTS[k]) or self.DEFAULTS[k] == nil) then self.db[k] = v end
  end
  self:InitDB() -- re-checks every value
  return true
end

---------------------------------------------------------------------------
-- The import window
---------------------------------------------------------------------------

local paste
function M:ShowImport()
  if not paste then
    paste = CreateFrame("Frame", "MooUIImport", UIParent)
    paste:SetSize(520, 200)
    paste:SetPoint("CENTER")
    paste:SetFrameStrata("FULLSCREEN_DIALOG")
    paste:EnableMouse(true)
    M:Backdrop(paste, 0.97)
    tinsert(UISpecialFrames, "MooUIImport")
    local title = M:Text(paste, 13, "TOPLEFT", 12, -10)
    title:SetText("Paste a Moo UI profile (Ctrl+V), then Import")
    local box = CreateFrame("EditBox", nil, paste)
    box:SetMultiLine(true)
    box:SetAutoFocus(true)
    box:SetFontObject(ChatFontNormal or GameFontHighlight)
    box:SetPoint("TOPLEFT", 12, -34)
    box:SetPoint("BOTTOMRIGHT", -12, 44)
    M:Backdrop(box, 0.5)
    box:SetScript("OnEscapePressed", function() paste:Hide() end)
    paste.box = box
    paste.status = M:Text(paste, 11, "BOTTOMLEFT", 12, 16)
    local go = CreateFrame("Button", nil, paste)
    go:SetSize(100, 24)
    go:SetPoint("BOTTOMRIGHT", -12, 10)
    M:Backdrop(go)
    go.text = M:Text(go, 12, "CENTER", 0, 0)
    go.text:SetText("Import")
    go:SetScript("OnClick", function()
      local ok, why = M:ImportProfile(box:GetText())
      if ok then
        paste.status:SetText("|cff40ff40Imported. Reloading...|r")
        ReloadUI()
      else
        paste.status:SetText("|cffff4040" .. tostring(why) .. "|r")
      end
    end)
  end
  paste.box:SetText("")
  paste.status:SetText("")
  paste:Show()
end

function M:ShowExport()
  local text = self:ExportProfile()
  local chat = self.modules.chat
  if chat and chat.ShowCopy then chat:ShowCopy("Your Moo UI profile: copy it with Ctrl+C", text)
  else ns:Print(text) end
end
