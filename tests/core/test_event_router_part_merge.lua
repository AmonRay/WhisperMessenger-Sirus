local Store = require("WhisperMessenger.Model.ConversationStore")
local Protocol = require("WhisperMessenger.Model.MessageReactionProtocol")
local MessageParts = require("WhisperMessenger.Model.MessageParts")
local Router = require("WhisperMessenger.Core.EventRouter")

-- The router folds the parts of a long whisper into one bubble: after an
-- incoming part is stored, after its identity or manifest pairs with a
-- stored part, and after the sender's echo resolves a pending part.
local KEY = "wow::WOW::arthas-area52"
local PARTS = {
  { text = "one" },
  { text = "two", join = " " },
  { text = "three", join = " " },
}

local clock = 100

local function newState()
  clock = 100
  return {
    localProfileId = "me",
    store = Store.New({ maxMessagesPerConversation = 20, maxConversations = 10 }),
    availabilityByGUID = {},
    pendingOutgoing = {},
    now = function()
      return clock
    end,
  }
end

local function addon(state, text)
  return Router.HandleEvent(state, "CHAT_MSG_ADDON", { prefix = "WMRX", text = text, channel = "WHISPER", playerName = "Arthas-Area52" })
end

local function whisper(state, text, lineID)
  return Router.HandleEvent(state, "CHAT_MSG_WHISPER", { text = text, playerName = "Arthas-Area52", guid = "Player-1", lineID = lineID })
end

local function messages(state)
  return state.store.conversations[KEY].messages
end

return function()
  do
    local state = newState()
    whisper(state, "one", 1)
    Store.MarkRead(state.store, KEY)
    clock = 114
    whisper(state, "two", 2)
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    addon(state, MessageParts.EncodeManifest("abc1", { PARTS[1], PARTS[2] }))
    local chat = state.store.conversations[KEY]
    assert(chat.unreadCount == 1, "an unread continuation must remain unread after merging into a read line")
    assert(chat.lastIncomingAt == 114 and chat.lastActivityAt == 114, "a late continuation must keep its arrival time")
    assert(chat.lastIncomingLineID == 2 and chat.lastActivityLineID == 2, "the completion must keep its line ID")
  end

  do
    local state = newState()
    whisper(state, "one", 1)
    clock = 101
    whisper(state, "other", 2)
    clock = 102
    whisper(state, "two", 3)
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    addon(state, MessageParts.EncodeManifest("abc1", { PARTS[1], PARTS[2] }))
    local chat = state.store.conversations[KEY]
    assert(chat.lastIncomingAt == 101 and chat.lastActivityAt == 101, "the remaining line owns both preview times")
    assert(chat.lastIncomingLineID == 2 and chat.lastActivityLineID == 2, "the remaining line owns both preview IDs")
  end

  do
    local state = newState()
    local parts = { PARTS[1], PARTS[2], { text = "three", join = "" } }
    whisper(state, "one", 1)
    whisper(state, "three", 3)
    whisper(state, "two", 2)
    addon(state, MessageParts.EncodeManifest("abc1", parts))
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    assert(messages(state)[1].text == "one twothree", "late identity must preserve each part's own separator")
  end

  do
    local state = newState()
    local parts = { PARTS[1], PARTS[2], { text = "two", join = "" } }
    whisper(state, "one", 1)
    whisper(state, "two", 2)
    whisper(state, "two", 3)
    addon(state, MessageParts.EncodeManifest("abc1", parts))
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    local chat = state.store.conversations[KEY]
    assert(#chat.messages == 1 and chat.messages[1].text == "one twotwo", "equal parts are distinct positions")
    assert(chat.messages[1].parts == nil, "equal parts must complete the assembly")
    assert(chat.lastPreview == "one twotwo" and chat.lastIncomingPreview == "one twotwo", "previews must include the first part")
  end

  do
    local state = newState()
    local parts = { PARTS[1], PARTS[2], PARTS[3], { text = "four", join = " " } }
    whisper(state, "one", 1)
    whisper(state, "two", 2)
    whisper(state, "four", 4)
    addon(state, MessageParts.EncodeManifest("abc1", parts))
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    whisper(state, "three", 3)
    local chat = state.store.conversations[KEY]
    assert(#chat.messages == 1 and chat.messages[1].text == "one two three four", "late part in the wrong slot: " .. chat.messages[1].text)
    assert(chat.messages[1].parts == nil and chat.unreadCount == 1, "completed message must have no pending parts")
  end

  -- test_parts_stored_after_their_metadata_merge_on_arrival
  do
    local state = newState()
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    addon(state, MessageParts.EncodeManifest("abc1", PARTS))
    whisper(state, "one", 1)
    whisper(state, "two", 2)
    whisper(state, "three", 3)
    assert(#messages(state) == 1, "one bubble, got " .. #messages(state))
    assert(messages(state)[1].text == "one two three", "full text: " .. messages(state)[1].text)
    assert(state.store.conversations[KEY].unreadCount == 1, "one unread")
  end

  -- test_manifest_after_the_parts_merges_on_pairing
  do
    local state = newState()
    whisper(state, "one", 1)
    whisper(state, "two", 2)
    whisper(state, "three", 3)
    addon(state, Protocol.EncodeIdentity("abc1", "one"))
    local result, meta = addon(state, MessageParts.EncodeManifest("abc1", PARTS))
    assert(result and result.conversationKey == KEY, "returns the conversation")
    assert(meta ~= nil and meta.presence == "identity", "window refreshes")
    assert(#messages(state) == 1 and messages(state)[1].text == "one two three", "merged on pairing")
  end

  -- test_sender_echoes_merge_into_one_bubble
  do
    local state = newState()
    local target = { channel = "WOW", target = "Arthas-Area52", displayName = "Arthas-Area52", guid = "Player-1" }
    for index, part in ipairs(PARTS) do
      Router.RecordPendingSend(state, target, part.text, { wireId = "abc1", partIndex = index, partCount = 3, join = part.join })
    end
    for _, part in ipairs(PARTS) do
      Router.HandleEvent(state, "CHAT_MSG_WHISPER_INFORM", { text = part.text, playerName = "Arthas-Area52", guid = "Player-1" })
    end
    assert(#messages(state) == 1, "one bubble, got " .. #messages(state))
    local message = messages(state)[1]
    assert(message.text == "one two three" and message.direction == "out", "full text: " .. message.text)
    assert(message.partCount == 3 and message.parts == nil, "complete")
  end

  -- test_wire_id_reused_minutes_later_keeps_both_whispers
  do
    local state = newState()
    whisper(state, "first message", 1)
    addon(state, Protocol.EncodeIdentity("abc1", "first message"))
    clock = clock + 600
    whisper(state, "second message", 2)
    addon(state, Protocol.EncodeIdentity("abc1", "second message"))
    assert(#messages(state) == 2, "two bubbles, got " .. #messages(state))
    assert(messages(state)[1].text == "first message" and messages(state)[2].text == "second message", "texts intact")
    assert(state.store.conversations[KEY].unreadCount == 2, "both unread")
  end

  -- test_late_manifest_for_an_old_wire_id_leaves_the_old_whisper_alone
  do
    local state = newState()
    whisper(state, "I will pay 10000 gold", 1)
    addon(state, Protocol.EncodeIdentity("abc1", "I will pay 10000 gold"))
    clock = clock + 900
    local tail = "after you send the item first"
    whisper(state, tail, 2)
    addon(state, "1|P|abc1|2|" .. Protocol.Fingerprint(tail) .. "|s")
    assert(#messages(state) == 2, "two bubbles, got " .. #messages(state))
    assert(messages(state)[1].text == "I will pay 10000 gold", "old bubble unchanged: " .. messages(state)[1].text)
    assert(messages(state)[2].text == tail, "new whisper kept")
  end
end
