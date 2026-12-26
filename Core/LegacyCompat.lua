local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local LegacyCompat = {}

-- Preserve native methods even when a namespace is incomplete.
function LegacyCompat.InstallMissing(env, key, fallback)
  local api = env[key]
  if type(api) ~= "table" then
    env[key] = fallback
    return true
  end
  local changed = false
  for name, method in pairs(fallback) do
    if api[name] == nil then
      api[name] = method
      changed = true
    end
  end
  return changed
end

-- Adapters load after this module and before either client installer.
function LegacyCompat.Install(env, options)
  local timer = ns.LegacyCompatTimer or require("WhisperMessenger.Core.LegacyCompat.Timer")
  local chat = ns.LegacyCompatChatInfo or require("WhisperMessenger.Core.LegacyCompat.ChatInfo")
  local social = ns.LegacyCompatSocial or require("WhisperMessenger.Core.LegacyCompat.Social")
  local widgets = ns.LegacyCompatWidgets or require("WhisperMessenger.Core.LegacyCompat.Widgets")

  timer.Install(env, options.privateTimer)
  chat.Install(env, options.prefixes)
  social.Install(env)
  widgets.Install(env, options)
end

ns.LegacyCompat = LegacyCompat
return LegacyCompat
