local Social = require("WhisperMessenger.Core.LegacyCompat.Social")

return function()
  local env = {
    C_FriendList = {
      IsInvisible = function()
        return true
      end,
    },
    GetNumWhoResults = function()
      return 1, 3
    end,
    GetWhoInfo = function(index)
      if index == 1 then
        return "Jaina", "Knights", 80, "Human", "Mage", "Dalaran", "MAGE", 3, 0, 0, 90011
      end
    end,
  }
  Social.Install(env)
  local api = env.C_FriendList
  assert(api.GetNumWhoResults and api.GetNumWhoResults() == 1, "read the number of available rows")
  local row = api.GetWhoInfo(1)
  assert(row.fullName == "Jaina" and row.fullGuildName == "Knights" and row.level == 80)
  assert(row.raceStr == "Human" and row.classStr == "Mage" and row.area == "Dalaran")
  assert(row.filename == "MAGE" and row.gender == 3)
  assert(api.GetWhoInfo(2) == nil)
  assert(api.IsInvisible(), "preserve native Sirus helpers")
  local empty = Social.CreateFriendList({})
  assert(empty.GetNumWhoResults() == 0 and empty.GetWhoInfo(1) == nil, "missing APIs yield no rows")
end
