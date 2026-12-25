local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")
local LegacyCompat = ns.LegacyCompat or require("WhisperMessenger.Core.LegacyCompat")
local WrathCompat = {}
local installed = false

function WrathCompat.IsInstalled()
  return installed
end

function WrathCompat.Install(env)
  env = env or _G
  if installed or not FlavorCompat.IsWrath335(env) then
    return false
  end

  -- Sirus 3.3.5a can expose an unreliable C_Timer. Keep our own driver.
  LegacyCompat.Install(env, { privateTimer = true })
  installed = true
  return true
end

ns.WrathCompat = WrathCompat
WrathCompat.Install(_G)
return WrathCompat
