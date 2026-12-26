require("tests.helpers.fake_ui")
local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local Social = require("WhisperMessenger.Core.LegacyCompat.Social")
local WhoLookup = require("WhisperMessenger.Transport.WhoLookup")
local Events = require("WhisperMessenger.Core.SeenLevelEvents")
local Env = require("tests.helpers.who_lookup_env")

return function()
  FlavorCompat.isMoP548 = true
  local env = Env.New()
  WhoLookup._reset()
  local sent
  rawset(_G, "SendWho", function(filter)
    sent = filter
  end)
  rawset(_G, "hooksecurefunc", function(name, hook)
    assert(name == "SendWho", "hook the global used by other addons")
    local original = _G[name]
    _G[name] = function(filter)
      original(filter)
      hook(filter)
    end
  end)
  rawset(_G, "GetNumWhoResults", function()
    return 2, 2
  end)
  rawset(_G, "GetWhoInfo", function(i)
    if i == 1 then
      return "Jaina", "Knights", 80, "Вульпера (Альянс)", "Монахиня", "Даларан", "MONK", 3, 0, 0, 90011
    end
    return "Jainax", "", 25, "Human", "Mage", "Stormwind", "MAGE", 2
  end)
  _G.C_FriendList = Social.CreateFriendList(_G)
  local rt = env.runtime
  rt.friendListApi = _G.C_FriendList
  rt.localProfileId = "wow"
  rt.seenLevelEvents = Events
  Events._reset()
  Events.Init(rt)
  Events.SetEnabled(true)
  WhoLookup.Init(rt)
  local key = "wow::WOW::jaina"
  local chat = Env.AddStranger(env, key, "Jaina")
  _G.SendWho("other")
  assert(not WhoLookup.TryFor(rt, key), "respect another addon's query")
  env.clock = env.clock + WhoLookup.WINDOW_SECONDS + 1
  Env.FireDueTimers(env)
  assert(WhoLookup.TryFor(rt, key) and sent == "x-Jaina")
  local frame = Events._frame
  frame:GetScript("OnEvent")(frame, "WHO_LIST_UPDATE")
  assert(chat.characterLevel == 80 and chat.classTag == "MONK", "ignore a longer name with the same prefix")
  assert(chat.raceName == "Вульпера", "strip the faction suffix")
end
