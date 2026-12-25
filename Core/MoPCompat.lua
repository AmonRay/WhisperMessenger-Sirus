local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")
local LegacyCompat = ns.LegacyCompat or require("WhisperMessenger.Core.LegacyCompat")
local MoPCompat = {}
local installed = false

function MoPCompat.IsInstalled()
  return installed
end

function MoPCompat.Install(env)
  env = env or _G
  if installed or not FlavorCompat.IsMoP548(env) then
    return false
  end

  -- Reborn supports prefix registration and can supply part of C_Timer.
  LegacyCompat.Install(env, {
    prefixes = {
      RegisterAddonMessagePrefix = env.RegisterAddonMessagePrefix,
      IsAddonMessagePrefixRegistered = env.IsAddonMessagePrefixRegistered,
    },
  })
  installed = true
  return true
end

ns.MoPCompat = MoPCompat
MoPCompat.Install(_G)
return MoPCompat
