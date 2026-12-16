local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local WrathTimer = ns.WrathCompatTimer or require("WhisperMessenger.Core.WrathCompat.Timer")

-- Runs a callback once its caller has gone quiet for a delay: each schedule
-- drops the one before. Without C_Timer.NewTimer it runs at once.
local Debounce = {}

function Debounce.New(seconds)
  local pending = nil
  local debounce = {}

  function debounce.cancel()
    if pending ~= nil then
      pending:Cancel()
      pending = nil
    end
  end

  function debounce.isPending()
    return pending ~= nil
  end

  function debounce.schedule(callback)
    debounce.cancel()
    local scheduled
    -- Only the newest timer may run the callback.
    local function fire()
      if pending ~= scheduled then
        return
      end
      pending = nil
      callback()
    end
    local timer = WrathTimer.TimerOn(_G.C_Timer, seconds, fire)
    if timer == nil then
      callback()
      return
    end
    scheduled = timer
    pending = timer
  end

  return debounce
end

ns.Debounce = Debounce
return Debounce
