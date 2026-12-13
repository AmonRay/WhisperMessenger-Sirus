local FakeUI = require("tests.helpers.fake_ui")
local Bootstrap = require("WhisperMessenger.Bootstrap")
local Localization = require("WhisperMessenger.Locale.Localization")
local RestrictionState = require("tests.helpers.restriction_state")

local function initialize(settings)
  local factory = FakeUI.NewFactory()
  local savedUIParent = _G.UIParent
  local savedSuspended = RestrictionState.Suspended()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  RestrictionState.SetSuspended(false)

  local ok, runtime = pcall(Bootstrap.Initialize, factory, {
    accountState = {
      schemaVersion = 1,
      conversations = {},
      settings = settings,
    },
    characterState = {
      window = { x = 0, y = 0, width = 900, height = 560 },
      icon = {},
    },
  })

  _G.UIParent = savedUIParent
  RestrictionState.SetSuspended(savedSuspended)
  assert(ok, runtime)
  return runtime
end

return function()
  -- test_startup_keeps_only_the_saved_language
  assert(Localization.IsLanguageLoaded("ruRU") == true, "every catalog is loaded before startup")
  local settings = { interfaceLanguage = "deDE" }
  local savedGetLocale = _G.GetLocale
  _G.GetLocale = function()
    return "ruRU"
  end
  initialize(settings)
  _G.GetLocale = savedGetLocale
  assert(settings.interfaceLanguage == "auto", "a retired language must not stay selected")
  assert(Localization.IsLanguageLoaded("ruRU") == true, "startup keeps the client language")
  assert(Localization.Text("General Settings", "ruRU") == "Общие настройки", "active language still translates")
end
