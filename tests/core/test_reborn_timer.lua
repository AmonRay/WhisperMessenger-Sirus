local MoPCompat = require("WhisperMessenger.Core.MoPCompat")
local Timer = require("WhisperMessenger.Core.LegacyCompat.Timer")

return function()
  local calls = 0
  local function native()
    calls = calls + 1
  end
  local partial = { After = native }
  local env = {
    C_Timer = partial,
    GetBuildInfo = function()
      return "5.4.8", "18414", "", 50400
    end,
  }
  assert(MoPCompat.Install(env), "activate the MoP timer policy")
  Timer.Schedule(1, function() end, env)
  assert(calls == 1, "MoP uses the native timer")
  assert(env.C_Timer == partial and partial.After == native, "keep native timer")
  assert(partial.NewTicker and partial.NewTimer, "supply missing timers on Reborn")
end
