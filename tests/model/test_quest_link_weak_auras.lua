local QuestLinkText = require("WhisperMessenger.Model.QuestLinkText")
local Exchange = require("WhisperMessenger.Model.QuestLinkExchange")

return function()
  local token = "[WeakAuras: Тестер - Щит (12)]"
  assert(QuestLinkText.Rewrite(token) == token, "a share is not a quest: " .. QuestLinkText.Rewrite(token))
  assert(QuestLinkText.CanonicalizeForTransport(token) == token)
  local legacy = "|cffffff00|Hquest:12:0|h[WeakAuras: Тестер - Щит]|h|r"
  local quest = "|cffffff00|Hquest:1:0|h[Квест]|h|r"
  assert(QuestLinkText.Rewrite(legacy .. " " .. quest) == token .. " " .. quest, "restore a share from an older chat")
  assert(QuestLinkText.Rewrite(token .. " [Квест (1)]") == token .. " |cffffff00|Hquest:1:0|h[Квест]|h|r")
  assert(Exchange.Encode(token) == nil, "aura names must not generate quest metadata")
  local nested = "[WeakAuras: Тестер - Щит [Защита (13)]]"
  assert(Exchange.Encode(token .. " " .. nested .. " [Квест (1)]") == "1:Квест")
  local inbox = {}
  Exchange.RecordIncoming(inbox, "Tester", "1:Защита", 10)
  local share = "[WeakAuras: Тестер - Щит [Защита]]"
  assert(Exchange.Splice(inbox, "Tester", share, 11) == share, "queued quests must not rewrite a share")
  assert(Exchange.Splice(inbox, "Tester", share .. " [Защита]", 12) == share .. " |cffffff00|Hquest:1:0|h[Защита]|h|r")
end
