local Protocol = require("WhisperMessenger.Model.MessageReactionProtocol")
local Reactions = require("WhisperMessenger.Model.MessageReactions")
local Store = require("WhisperMessenger.Model.ConversationStore")

local function newState()
  return { store = Store.New() }
end

local function line(wireId)
  return { direction = "in", kind = "user", text = "test", sentAt = 100, wireId = wireId }
end

local function checkScans()
  local reads = 0
  local mt = {
    __index = function(_, key)
      if key == "wireId" then
        reads = reads + 1
      end
    end,
  }
  local state = newState()
  for i = 1, 10 do
    local messages = {}
    for j = 1, 100 do
      messages[j] = setmetatable({}, mt)
    end
    state.store.conversations[i] = { messages = messages }
  end
  for i = 1, 50 do
    local now = 1700000000 + i
    local id = Protocol.NewWireId(state, now)
    Store.AppendOutgoing(state.store, "out", { direction = "out", kind = "user", text = "ok", wireId = id, sentAt = now })
  end
  assert(reads == 1000, "ordinary sends should scan existing history once, got " .. reads .. " reads")
end

local function checkCollisionBurst()
  local reads = 0
  local mt = {
    __index = function(_, key)
      if key == "wireId" then
        reads = reads + 1
      end
    end,
  }
  local state = newState()
  local messages = { setmetatable({}, mt) }
  state.store.conversations.peer = { messages = messages }
  for i = 1, 9 do
    messages[#messages + 1] = line("1" .. i)
  end
  assert(Protocol.NewWireId(state, 1) == "1a")
  assert(reads == 1, "consecutive IDs already found in this scan must not rescan history, got " .. reads .. " passes")
end

local function checkStoredIds()
  local state = newState()
  state.store.conversations.old = { messages = { line("11"), line("12"), line("14") } }
  assert(Protocol.NewWireId(state, 1) == "13", "skip saved collisions")
  Store.Remove(state.store, "old")
  assert(Protocol.NewWireId(state, 1) == "14", "removed messages no longer reserve an ID")
  Store.AppendIncoming(state.store, "sender", line("15"))
  assert(Protocol.NewWireId(state, 1) == "16", "avoid an appended incoming ID")
  Store.InsertOutgoingChronological(state.store, "sender", line("17"))
  assert(Protocol.NewWireId(state, 1) == "18", "avoid an inserted ID")
  Store.AppendOutgoing(state.store, "sender", line("19"))
  assert(Protocol.NewWireId(state, 1) == "1a", "avoid an outgoing ID")
  state.store.conversations = { replacement = { messages = { line("1b") } } }
  assert(Protocol.NewWireId(state, 1) == "1c", "a replaced history must be searched")
end

local function checkIdentity(metadataFirst)
  local state = newState()
  assert(Protocol.NewWireId(state, 1) == "11")
  local message = line()
  Store.AppendIncoming(state.store, "sender", message)
  local identity = { type = "identity", wireId = "12", sourceFingerprint = Protocol.Fingerprint(message.text) }
  if metadataFirst then
    Reactions.RecordIdentity(state, "peer", "sender", identity, 100)
    Reactions.AttachIncomingIdentity(state, "peer", "sender", message, 101)
  else
    Reactions.AttachIncomingIdentity(state, "peer", "sender", message, 100)
    Reactions.RecordIdentity(state, "peer", "sender", identity, 101)
  end
  assert(Protocol.NewWireId(state, 1) == "13", "a paired identity must be visible after indexing")
end

local function checkClock()
  local state = newState()
  state.store.conversations.old = { messages = { line("12"), line("113") } }
  assert(Protocol.NewWireId(state, 100) == "2s1")
  assert(Protocol.NewWireId(state, 1) == "13", "a clock rollback must find older IDs")
  state.messageReactionWireSequence = 38
  assert(Protocol.NewWireId(state, 1) == "114", "compare the full ID even when 11+3 and 1+13 are identical")
end

local function checkDamagedRecords()
  local state = newState()
  state.store.conversations = { false, 1, {}, { messages = 1 }, { messages = { false, 7, line(11), line({}), line("11") } } }
  assert(Protocol.NewWireId(state, 1) == "12", "skip invalid records without hiding valid IDs")
end

return function()
  checkScans()
  checkCollisionBurst()
  checkStoredIds()
  checkIdentity(true)
  checkIdentity(false)
  checkClock()
  checkDamagedRecords()
end
