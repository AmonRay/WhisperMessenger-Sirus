local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local WhoLookup = require("WhisperMessenger.Transport.WhoLookup")
local Env = require("tests.helpers.who_lookup_env")

return function()
  FlavorCompat.isMoP548 = true
  Env.Case("quiet Reborn query", {}, function(env)
    Env.AddStranger(env, "key", "Jaina-WoW")
    assert(WhoLookup.TryFor(env.runtime, "key"))
    assert(env.sent[1] == "x-Jaina", tostring(env.sent[1]))
  end)
  Env.Case("visible Reborn query", {}, function(env)
    assert(WhoLookup.SendVisible("Jaina-WoW"))
    assert(env.sent[1] == "x-Jaina", tostring(env.sent[1]))
  end)
end
