local Localization = require("WhisperMessenger.Locale.Localization")

return function()
  Localization.Configure({
    language = "auto",
    getLocale = function()
      return "enUS"
    end,
  })
  assert(Localization.GetEffectiveLanguage() == "enUS", "enUS locale should resolve English")
  assert(Localization.Text("General Settings") == "General Settings", "English should return the source key")

  local checks = 0
  Localization.Configure({
    language = "auto",
    getLocale = function()
      checks = checks + 1
      return "ruRU"
    end,
  })
  assert(Localization.GetEffectiveLanguage() == "ruRU", "ruRU locale should auto-detect Russian")
  assert(Localization.Text("General Settings") == "Общие настройки", "Russian catalog should translate General Settings")

  assert(checks == 1, "the current locale should not be queried for every label")

  Localization.Configure({ language = "enUS" })
  assert(Localization.GetEffectiveLanguage() == "enUS", "explicit enUS should override ruRU auto-detection")
  assert(Localization.Text("General Settings") == "General Settings", "explicit English should return source key")

  Localization.Configure({
    language = "bogus",
    getLocale = function()
      return "ruRU"
    end,
  })
  assert(Localization.GetEffectiveLanguage() == "ruRU", "invalid explicit language should fall back to supported auto-detected locale")

  local options = Localization.LanguageOptions()
  assert(#options == 3, "the only choices should be auto, English and Russian")
  assert(options[1].key == "auto" and options[2].key == "enUS" and options[3].key == "ruRU")
  Localization.Configure({ language = "deDE" })
  assert(Localization.GetEffectiveLanguage() == "ruRU", "a retired language follows the client")
  Localization.Configure({
    language = "auto",
    getLocale = function()
      return "deDE"
    end,
  })
  assert(Localization.GetEffectiveLanguage() == "enUS", "unsupported client locales fall back to English")

  Localization.Configure({ language = "ruRU" })
  assert(Localization.Text("Current") == "Текущая")
  assert(Localization.Text("Window Scale") == "Масштаб окна")
  assert(
    Localization.Text("Historical group chat — read-only.") == "Исторический групповой чат — только чтение."
  )
  assert(Localization.Text("Window Scale", "enUS") == "Window Scale")
end
