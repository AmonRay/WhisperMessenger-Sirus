local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local LinkHooks = require("WhisperMessenger.UI.Composer.LinkHooks")
local FakeUI = require("tests.helpers.fake_ui")

return function()
  FlavorCompat.isMoP548 = true
  local calls = 0
  rawset(_G, "hooksecurefunc", function() end)
  rawset(_G, "ChatEdit_GetActiveWindow", function() end)
  rawset(_G, "ChatEdit_FocusActiveWindow", function()
    calls = calls + 1
  end)
  local input = FakeUI.NewFactory().CreateFrame("EditBox", nil, nil)
  LinkHooks.RegisterInput(input, true)
  input:SetFocus()
  _G.ChatEdit_FocusActiveWindow()
  assert(calls == 0, "native chat must not steal focus on Reborn")
  input:ClearFocus()
  _G.ChatEdit_FocusActiveWindow()
  assert(calls == 1, "restore native focus after leaving the composer")
end
