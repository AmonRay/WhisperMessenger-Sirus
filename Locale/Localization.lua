local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Localization = {}

local DEFAULT_LANGUAGE = "enUS"
local AUTO_LANGUAGE = "auto"

local supportedLanguages = {
  enUS = true,
  ruRU = true,
}

local configuredLanguage = AUTO_LANGUAGE
local getLocaleFn = function()
  local getLocale = _G and _G["GetLocale"] or nil
  if type(getLocale) == "function" then
    return getLocale()
  end
  return DEFAULT_LANGUAGE
end

-- Each non-English locale ships its own catalog file. They populate
-- `ns.Locale_<code>` when loaded by the WoW client (TOC order). For tests that
-- run under the lupa harness, `require` falls back to a direct module load.
local function loadCatalog(code, modulePath)
  local cached = ns["Locale_" .. code]
  if cached ~= nil then
    return cached
  end
  if type(require) == "function" then
    local ok, catalog = pcall(require, modulePath)
    if ok then
      return catalog
    end
  end
  return nil
end

local catalogs = {
  ruRU = loadCatalog("ruRU", "WhisperMessenger.Locale.ruRU"),
}

function Localization.NormalizeLanguage(language)
  if supportedLanguages[language] then
    return language
  end
  return AUTO_LANGUAGE
end

local clientLocale

local function detectLocale()
  if not clientLocale then
    local ok, locale = pcall(getLocaleFn)
    clientLocale = ok and supportedLanguages[locale] and locale or DEFAULT_LANGUAGE
  end
  return clientLocale
end

function Localization.Configure(options)
  options = options or {}
  if type(options.getLocale) == "function" then
    getLocaleFn = options.getLocale
  end
  clientLocale = nil
  configuredLanguage = Localization.NormalizeLanguage(options.language)
end

function Localization.GetEffectiveLanguage(languageOverride)
  local language = configuredLanguage
  if languageOverride ~= nil then
    language = Localization.NormalizeLanguage(languageOverride)
  end
  if language == AUTO_LANGUAGE then
    return detectLocale()
  end
  return language
end

-- Symbolic keys and their English text. A catalog may translate either the
-- symbolic key or the English text, so older translations keep working.
local ENGLISH = {
  BLOCK_CHAT_IN_INSTANCES = "Block chat in Mythic+, battlegrounds and arenas",
  BLOCK_CHAT_IN_INSTANCES_TOOLTIP = "When enabled, prevent sending messages there. Off by default; game chat restrictions still apply.",
}
Localization.ENGLISH = ENGLISH

function Localization.Text(key, languageOverride)
  local effective = Localization.GetEffectiveLanguage(languageOverride)
  local catalog = catalogs[effective]
  if catalog and catalog[key] then
    return catalog[key]
  end
  local english = ENGLISH[key]
  if english ~= nil then
    if catalog and catalog[english] then
      return catalog[english]
    end
    return english
  end
  return key
end

-- True when text in this language can show without a reload. nil, "", "auto"
-- and unsupported values mean the client's locale, as in Configure.
function Localization.IsLanguageLoaded(language)
  local resolved = Localization.NormalizeLanguage(language)
  if resolved == AUTO_LANGUAGE then
    resolved = detectLocale()
  end
  return resolved == DEFAULT_LANGUAGE or catalogs[resolved] ~= nil
end

-- Frees every catalog but the active one. Catalog files only run at load, so
-- a released language comes back only after a reload.
function Localization.ReleaseUnusedCatalogs()
  local active = Localization.GetEffectiveLanguage()
  for code in pairs(catalogs) do
    if code ~= active then
      catalogs[code] = nil
      ns["Locale_" .. code] = nil
    end
  end
end

-- Each language is displayed using its own native name (autonym) so the
-- picker is readable to anyone who can use that locale. The tooltip is the
-- only string here that gets translated into the user's current language.
local LANGUAGE_PICKER_ORDER = {
  { key = "enUS", label = "English", tooltipKey = "Use English for the addon's interface." },
  { key = "ruRU", label = "Русский", tooltipKey = "Use Russian for the addon's interface." },
}

function Localization.LanguageOptions(languageOverride)
  local options = {
    {
      key = AUTO_LANGUAGE,
      label = Localization.Text("Auto", languageOverride),
      tooltip = Localization.Text("Use World of Warcraft's current locale.", languageOverride),
    },
  }
  for _, entry in ipairs(LANGUAGE_PICKER_ORDER) do
    options[#options + 1] = {
      key = entry.key,
      label = entry.label,
      tooltip = Localization.Text(entry.tooltipKey, languageOverride),
    }
  end
  return options
end

ns.Localization = Localization

return Localization
