require("tests.helpers.fake_ui")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local Store = require("WhisperMessenger.Model.ConversationStore")
local Hyperlinks = require("WhisperMessenger.UI.Hyperlinks")
local SendParts = require("WhisperMessenger.Core.Bootstrap.SendParts")

return function()
  local runtime = {
    store = Store.New(),
    localProfileId = "me",
    now = function()
      return 100
    end,
    accountState = { settings = {} },
    availabilityByGUID = {},
  }
  local sender = "Tester-Realm"
  local token = "[WeakAuras: Tester-Realm - Щит (12)]"
  rawset(_G, "WeakAuras", {})
  local chat = EventBridge.RouteLiveEvent(runtime, nil, "CHAT_MSG_WHISPER", token, sender, "", "", "", "", "", "", "", "", 1, "0x0000000000000001")
  local message = chat.messages[1]
  assert(message.playerName == sender and message.text == token)
  local shown = Hyperlinks.FormatTextForDisplay(message.text)
  assert(shown == "|HBNplayer::weakauras|h|cFF8800FF[Tester-Realm |r|cFF8800FF- Щит (12)]|h|r")

  local payload = { channel = "WOW", text = "[WeakAuras: Tester-Realm - " .. string.rep("a", 256) .. "]" }
  local parts = SendParts.Split(payload)
  assert(parts and #parts == 1)
  local sent = SendParts.Send(runtime, payload, parts, {
    sendWhisper = function()
      error("a share over the 255-byte limit cannot be sent")
    end,
  })
  assert(sent == false)
end
