local ChatInfo = require("WhisperMessenger.Core.LegacyCompat.ChatInfo")
local Widgets = require("WhisperMessenger.Core.LegacyCompat.Widgets")

local function test_register_uses_client_result()
  local api = ChatInfo.Create({}, {
    RegisterAddonMessagePrefix = function(prefix)
      return prefix ~= "WMRX"
    end,
  })
  assert(api.RegisterAddonMessagePrefix("WMRX") == false, "honor rejected registration")
end

local function test_query_checks_registered_prefix()
  local api = ChatInfo.Create({}, {
    IsAddonMessagePrefixRegistered = function(prefix)
      return prefix == "WMRX"
    end,
  })
  assert(not api.IsAddonMessagePrefixRegistered("unknown"), "unknown prefix must be unregistered")
end

local function test_partial_chat_api_keeps_native_send()
  local native = function() end
  local env = { C_ChatInfo = { SendChatMessage = native } }
  ChatInfo.Install(env)
  assert(env.C_ChatInfo.SendChatMessage == native and env.C_ChatInfo.SendAddonMessage, "complete partial API")
end

local function test_monk_without_class_id()
  local original = _G.UnitClass
  rawset(_G, "UnitClass", function()
    return "Monk", "MONK"
  end)
  local _, _, id = Widgets.UnitClass("player")
  _G.UnitClass = original
  assert(id == 10, "missing monk ID")
end

return function()
  test_register_uses_client_result()
  test_query_checks_registered_prefix()
  test_partial_chat_api_keeps_native_send()
  test_monk_without_class_id()
end
