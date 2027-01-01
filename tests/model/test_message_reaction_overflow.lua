local Protocol = require("WhisperMessenger.Model.MessageReactionProtocol")
local Reactions = require("WhisperMessenger.Model.MessageReactions")

local function withSignedFormatter(fn)
  local format = string.format
  local function signedFormat(pattern, ...)
    for i = 1, select("#", ...) do
      local value = select(i, ...)
      if type(value) == "number" and value > 2147483647 then
        error("integer overflow attempting to store " .. value)
      end
    end
    return format(pattern, ...)
  end
  rawset(string, "format", signedFormat)
  local ok, err = pcall(fn)
  rawset(string, "format", format)
  assert(ok, err)
end

return function()
  -- test_group_message_matches_metadata_with_high_bit_set
  withSignedFormatter(function()
    local state = { store = { conversations = {} } }
    local message = { text = "Привет! " }
    Reactions.RecordIdentity(state, "Mage", "guild", { type = "identity", wireId = "wire2", sourceFingerprint = "91990788" }, 100)
    assert(Reactions.AttachIncomingIdentity(state, "Mage", "guild", message, 101))
  end)

  -- test_outgoing_identity_keeps_the_unsigned_wire_value
  withSignedFormatter(function()
    assert(Protocol.EncodeIdentity("wire1", "Привет!") == "1|I|wire1|e561ba68")
  end)
end
