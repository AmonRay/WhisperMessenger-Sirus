local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local LegacyCompat = ns.LegacyCompat or require("WhisperMessenger.Core.LegacyCompat")
local ChatInfo = {}

function ChatInfo.Create(env, prefixes)
  local api = {}

  -- Legacy chat takes the language by its localized name ("всеобщий"); retail
  -- number IDs mean nothing here, so only names pass through.
  function api.SendChatMessage(text, chatType, language, target)
    local send = env.SendChatMessage
    if type(send) ~= "function" then
      return false
    end
    return send(text, chatType, type(language) == "string" and language or nil, target)
  end

  function api.SendAddonMessage(prefix, text, channel, target)
    local send = env.SendAddonMessage
    if type(send) ~= "function" then
      return false
    end
    return send(prefix, text, channel, target)
  end

  local function acceptPrefix()
    return true
  end

  api.RegisterAddonMessagePrefix = prefixes and prefixes.RegisterAddonMessagePrefix or acceptPrefix
  api.IsAddonMessagePrefixRegistered = prefixes and prefixes.IsAddonMessagePrefixRegistered or acceptPrefix

  function api.InChatMessagingLockdown()
    return false
  end

  function api.IsChatLineCensored(_lineID)
    return nil
  end

  function api.GetChannelInfoFromIdentifier(_identifier)
    return nil
  end

  return api
end

function ChatInfo.Install(env, prefixes)
  env = env or _G
  return LegacyCompat.InstallMissing(env, "C_ChatInfo", ChatInfo.Create(env, prefixes))
end

ns.LegacyCompatChatInfo = ChatInfo

return ChatInfo
