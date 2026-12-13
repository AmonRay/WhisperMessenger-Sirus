local MessageSplit = require("WhisperMessenger.Util.MessageSplit")

return function()
  local longToken = "[WeakAuras: Alice - " .. string.rep("я", 117) .. "]"
  assert(#longToken == 255, #longToken)
  local padded = MessageSplit.Split(" " .. longToken, 255)
  assert(#padded == 1 and padded[1].text == longToken, "a standalone space must not precede the share: " .. #padded)
  local prefix = string.rep("a", 222)
  local token = "[WeakAuras: Тестер - Щит [героик] (12)]"
  local parts = MessageSplit.Split(prefix .. " " .. token, 255)
  assert(#parts == 2 and parts[1].text == prefix and parts[2].text == token, "a share must fit in one whisper, got " .. parts[1].text)
end
