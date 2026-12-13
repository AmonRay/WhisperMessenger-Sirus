local StoreRetention = require("WhisperMessenger.Model.ConversationStore.StoreRetention")
local Retention = require("WhisperMessenger.Model.Retention")

return function()
  local messages = {
    { sentAt = 99 },
    { sentAt = 70 },
    { sentAt = 1, delivery = "queued" },
    { sentAt = 90 },
    { sentAt = 0 },
    {},
  }
  local state = {
    config = { messageMaxAge = 10 },
    conversations = { chat = { messages = messages, lastActivityAt = 99 } },
  }
  local checks = 0
  local original = Retention.IsQueued
  Retention.IsQueued = function(message)
    checks = checks + 1
    return original(message)
  end
  local total = #messages
  StoreRetention.Apply(state, 100)
  Retention.IsQueued = original
  assert(checks == total, "one pass should expire messages and find the next deadline, got " .. checks .. " queue checks")
  assert(#messages == 5 and messages[2].delivery == "queued" and messages[3].sentAt == 90)
  assert(state.messageRetentionAt.chat == 100, "the oldest surviving timestamp sets the deadline")
  StoreRetention.ExpireAll(state, 101)
  assert(#messages == 4 and state.messageRetentionAt.chat == 109, "the deadline moves past an expired message")
  StoreRetention.ExpireAll(state, 110)
  assert(#messages == 3 and state.messageRetentionAt.chat == math.huge, "queued and undated messages have no deadline")
  state.config.messageMaxAge = nil
  messages[4] = { sentAt = 1 }
  StoreRetention.Apply(state, 120)
  assert(#messages == 4 and state.messageRetentionAt.chat == math.huge, "disabling expiration leaves no deadline")

  state.config.messageMaxAge = 10
  state.conversations.empty = {}
  StoreRetention.AfterAppend(state, "chat", state.conversations.chat, { sentAt = 120 })
  assert(state.messageRetentionAt.empty == math.huge, "a conversation without a transcript has no deadline")
end
