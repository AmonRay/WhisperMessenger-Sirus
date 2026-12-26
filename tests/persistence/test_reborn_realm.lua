local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local SavedState = require("WhisperMessenger.Persistence.SavedState")

return function()
  FlavorCompat.isMoP548 = true
  local id = 42
  rawset(_G, "GetServerID", function()
    return id
  end)
  local function realm(name)
    return SavedState.CurrentRealm({
      getRealmName = function()
        return name
      end,
    })
  end

  local key, name = realm("Reborn")
  assert(key == "reborn-42" and name == "Reborn", "Reborn must not reuse Soulseeker history")
  assert(realm("ProxyEU Soulseeker x1") == key, "server ID wins over an old realm name")
  id = 57
  assert(realm("Reborn") == "reborn-57", "different worlds have separate histories")
  id = 0
  assert(realm("Sirus x5") == "reborn-sirusx5", "missing ID must not expose Wrath history")
  FlavorCompat.isMoP548 = false
  id = 42
  assert(realm("Reborn") == "soulseekerx1", "Wrath keeps its server map")
end
