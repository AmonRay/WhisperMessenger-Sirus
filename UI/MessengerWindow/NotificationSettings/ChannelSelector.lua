local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Theme = ns.Theme or require("WhisperMessenger.UI.Theme")
local DropdownSelector = ns.MessengerWindowDropdownSelector or require("WhisperMessenger.UI.MessengerWindow.AppearanceSettings.DropdownSelector")
local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")
local SoundPlayer = ns.SoundPlayer or require("WhisperMessenger.Core.SoundPlayer")

local ChannelSelector = {}

ChannelSelector.DEFAULT_CHANNEL = SoundPlayer.DEFAULT_CHANNEL

-- The game's volume channels, with a plain name for each slider.
function ChannelSelector.Options()
  local options = {}
  for _, channel in ipairs(SoundPlayer.CHANNELS) do
    options[#options + 1] = { key = channel.key, label = Localization.Text(channel.label) }
  end
  return options
end

function ChannelSelector.Create(factory, parent, opts)
  opts = opts or {}
  return DropdownSelector.Create(factory, parent, {
    labelText = opts.labelText or Localization.Text("Sound channel"),
    optionsList = ChannelSelector.Options(),
    getOptions = ChannelSelector.Options,
    fallbackKey = ChannelSelector.DEFAULT_CHANNEL,
    initial = opts.initial,
    colors = opts.colors,
    onChange = opts.onChange,
    rowWidth = Theme.LAYOUT.SETTINGS_CONTROL_WIDTH,
    labelSpacing = Theme.LAYOUT.SETTINGS_LABEL_SPACING,
    buttonHeight = 26,
  })
end

ns.NotificationSettingsChannelSelector = ChannelSelector
return ChannelSelector
