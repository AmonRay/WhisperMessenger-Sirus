local MessageSplit = require("WhisperMessenger.Util.MessageSplit")

return function()
  local prefix = string.rep("a", 222)
  local token = "[WeakAuras: Тестер - Щит [героик] (12)]"
  local parts = MessageSplit.Split(prefix .. " " .. token, 255)
  assert(#parts == 2 and parts[1].text == prefix and parts[2].text == token, "a share must fit in one whisper, got " .. parts[1].text)
end
