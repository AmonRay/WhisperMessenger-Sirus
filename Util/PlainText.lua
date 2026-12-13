local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local gsub = string.gsub
local find = string.find
local byte = string.byte

-- A typed pipe arrives as "||"; park it so no code pattern reads past it.
local ESCAPED_PIPE = "||"
local PIPE = byte("|")
local PIPE_PLACEHOLDER = "\1"

-- Chat text without WoW's escape codes: colors, textures and atlases go,
-- a hyperlink keeps its "[Label]".
local PlainText = {}

function PlainText.HasContent(text)
  if type(text) ~= "string" then
    return false
  end
  local index = find(text, "%S")
  while index and byte(text, index) == PIPE do
    local _, last = find(text, "^|[rn]", index)
    if not last then
      _, last = find(text, "^|c%x%x%x%x%x%x%x%x", index)
    end
    if not last then
      _, last = find(text, "^|cn[^:|]+:", index)
    end
    if not last then
      return true
    end
    index = find(text, "%S", last + 1)
  end
  return index ~= nil
end

function PlainText.Strip(text)
  local plain = gsub(text, ESCAPED_PIPE, PIPE_PLACEHOLDER)
  plain = gsub(plain, "|H.-|h(.-)|h", "%1")
  plain = gsub(plain, "|c%x%x%x%x%x%x%x%x", "")
  plain = gsub(plain, "|cn[^:|]*:", "")
  plain = gsub(plain, "|r", "")
  plain = gsub(plain, "|T.-|t", "")
  plain = gsub(plain, "|A.-|a", "")
  plain = gsub(plain, PIPE_PLACEHOLDER, ESCAPED_PIPE)
  return plain
end

ns.PlainText = PlainText
return PlainText
