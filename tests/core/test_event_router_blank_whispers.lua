require("tests.helpers.fake_ui")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")
local Store = require("WhisperMessenger.Model.ConversationStore")

local function runtime()
  return {
    store = Store.New(),
    localProfileId = "me",
    now = function()
      return 100
    end,
    accountState = { settings = {} },
    availabilityByGUID = {},
  }
end

local function whisper(state, text, player)
  return EventBridge.RouteLiveEvent(state, nil, "CHAT_MSG_WHISPER", text, player, "", "", "", "", "", "", "", "", 0, "0x0000000000000001")
end

return function()
  do
    local state = runtime()
    whisper(state, "|cffff0000|r", "Arthas")
    assert(next(state.store.conversations) == nil, "empty color markup must not open a conversation")
  end

  do
    local state = runtime()
    for _, text in ipairs({ "||", "||cffff0000||r", "|TInterface\\Icons\\INV_Misc_QuestionMark:16|t", "|cffff0000Привет|r" }) do
      local chat = whisper(state, text, "Arthas")
      assert(chat and chat.lastPreview == text, "visible content must be preserved: " .. text)
    end
  end

  do
    local state = runtime()
    EventBridge.RouteLiveEvent(state, nil, "CHAT_MSG_BN_WHISPER", " ", "Friend", "", "", "", "", "", "", "", "", 2, nil, 42)
    assert(next(state.store.conversations) == nil, "a blank Battle.net whisper must not open a conversation")
  end

  do
    local state = runtime()
    EventBridge.RouteReplayedEvent(state, nil, "CHAT_MSG_WHISPER", 80, "", "Arthas")
    assert(next(state.store.conversations) == nil, "replaying a blank whisper must not create a conversation")
  end

  do
    local state = runtime()
    whisper(state, "", "Arthas")
    assert(next(state.store.conversations) == nil, "empty incoming text must not open a conversation")
  end

  do
    local state = runtime()
    local message = "  |cffffff00|Hquest:123:80|h[Задание]|h|r  "
    local chat = whisper(state, message, "Arthas")
    whisper(state, "  \t ", "Arthas")
    assert(#chat.messages == 1 and chat.unreadCount == 1, "whitespace must not create an unread line")
    assert(chat.lastPreview == message and chat.messages[1].text == message, "the original link and spacing must survive")
  end

  do
    local state = runtime()
    whisper(state, "Привет", "Arthas")
    local key = state.lastIncomingWhisperKey
    whisper(state, nil, "Jaina")
    assert(state.lastIncomingWhisperKey == key, "a missing whisper body must not change the reply target")
  end
end
