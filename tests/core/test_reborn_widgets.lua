local MoPCompat = require("WhisperMessenger.Core.MoPCompat")

return function()
  local suffix = "WoW"
  local env = {
    GetBuildInfo = function()
      return "5.4.8", "18414", "", 50400
    end,
    GetRealmName = function()
      return "Reborn"
    end,
    UnitFullName = function(unit)
      assert(unit == "player")
      return "Jaina", suffix
    end,
  }
  MoPCompat.Install(env)
  assert(env.GetNormalizedRealmName() == "WoW", "use the player suffix, not the realm label")
  assert(env.Ambiguate("Jaina-WoW", "none") == "Jaina", "the fallback shortens local names")
  suffix = ""
  assert(env.GetNormalizedRealmName() == "Reborn", "use the display realm while the player is unavailable")
end
