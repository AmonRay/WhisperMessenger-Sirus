local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local WeakAuraLinks = {}
local PREFIX = "[WeakAuras: "
local LINK = "|HBNplayer::weakauras|h|cFF8800FF[%s |r|cFF8800FF- %s]|h|r"

function WeakAuraLinks.EndAt(text, index)
  if string.sub(text, index, index + #PREFIX - 1) ~= PREFIX then
    return nil
  end
  local _, last = string.find(text, "^%b[]", index)
  if last then
    local token = string.sub(text, index, last)
    if string.find(token, "|", 1, true) then
      token = token:gsub("|c[Ff][Ff]%x%x%x%x%x%x", ""):gsub("|r", "")
    end
    local name, aura = string.match(token, "^%[WeakAuras: ([^%s|%[%]]+) %- ([^|\r\n]+)%]$")
    if name and string.find(aura, "%S") then
      return last, name, aura
    end
  end
  return nil
end

function WeakAuraLinks.Format(name, aura)
  return string.format(LINK, name, aura)
end

function WeakAuraLinks.Process(text, transform, formatShare)
  local start = string.find(text, PREFIX, 1, true)
  if not start then
    return transform(text)
  end

  local output = {}
  local cursor = 1
  while start do
    local last, name, aura = WeakAuraLinks.EndAt(text, start)
    if last then
      if start > cursor then
        output[#output + 1] = transform(string.sub(text, cursor, start - 1))
      end
      output[#output + 1] = formatShare and formatShare(name, aura) or string.sub(text, start, last)
      cursor = last + 1
    end
    start = string.find(text, PREFIX, last and cursor or start + #PREFIX, true)
  end
  if cursor <= #text then
    output[#output + 1] = transform(string.sub(text, cursor))
  end
  return table.concat(output)
end

local function unchanged(text)
  return text
end

local function omit()
  return " "
end

function WeakAuraLinks.WithoutShares(text)
  return WeakAuraLinks.Process(text, unchanged, omit)
end

ns.WeakAuraLinks = WeakAuraLinks
return WeakAuraLinks
