local FakeUI = require("tests.helpers.fake_ui")
local FindUI = require("tests.helpers.find_ui")
local NotificationSettings = require("WhisperMessenger.UI.MessengerWindow.NotificationSettings")
local Localization = require("WhisperMessenger.Locale.Localization")

-- The sound channel row in Notifications: one game volume slider for every
-- alert sound, with a preview that plays the current whisper pick through the
-- newly picked channel.

local OWN_FILE = "Interface\\AddOns\\WhisperMessenger\\Media\\notification.wav"
local CHANNEL_LABEL = "Sound channel"

local function build(config)
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "UIParent", nil)
  local changes = {}
  local result = NotificationSettings.Create(factory, parent, config or {}, {
    onChange = function(key, value)
      changes[key] = value
    end,
  })
  return result, changes
end

local function channelRow(result)
  return FindUI.byLabel(result.frame, CHANNEL_LABEL)
end

local function channelOptions(result)
  return FindUI.dropdownOptions(channelRow(result))
end

local function shownChannel(result)
  return FindUI.ofType(channelRow(result), "Button")[1].label.text
end

local function optionByLabel(row, label)
  for _, button in ipairs(FindUI.dropdownOptions(row)) do
    if button.label.text == label then
      return button
    end
  end
  error("no option labelled " .. label)
end

local function recordPlays(fn)
  local plays = {}
  local savedSound = rawget(_G, "PlaySound")
  local savedFile = rawget(_G, "PlaySoundFile")
  rawset(_G, "PlaySound", function(soundId, channel)
    plays[#plays + 1] = { api = "PlaySound", sound = soundId, channel = channel }
  end)
  rawset(_G, "PlaySoundFile", function(path, channel)
    plays[#plays + 1] = { api = "PlaySoundFile", sound = path, channel = channel }
  end)
  local ok, err = pcall(fn)
  rawset(_G, "PlaySound", savedSound)
  rawset(_G, "PlaySoundFile", savedFile)
  assert(ok, err)
  return plays
end

return function()
  -- test_channel_row_lists_the_game_sliders
  do
    local result = build()
    assert(channelRow(result) ~= nil, "the channel row renders")
    assert(#channelOptions(result) == 5, "five game volume channels, got " .. #channelOptions(result))
    assert(shownChannel(result) == "Master volume", "Master volume is picked by default, got " .. tostring(shownChannel(result)))
  end

  -- test_pick_saves_channel_and_previews_current_sound
  do
    local result, changes = build()
    local plays = recordPlays(function()
      FindUI.click(optionByLabel(channelRow(result), "Dialog"))
    end)
    assert(changes.soundChannel == "Dialog", "picking Dialog saves it, got " .. tostring(changes.soundChannel))
    assert(#plays == 1 and plays[1].sound == OWN_FILE and plays[1].channel == "Dialog", "the preview plays the whisper pick on Dialog")
  end

  -- test_saved_channel_loads
  do
    local result = build({ soundChannel = "Music" })
    assert(shownChannel(result) == "Music", "a saved channel loads, got " .. tostring(shownChannel(result)))
  end

  -- test_unknown_saved_channel_shows_master
  do
    local result = build({ soundChannel = "DialogVolume" })
    assert(shownChannel(result) == "Master volume", "an unknown saved channel shows Master volume")
  end

  -- test_sound_preview_follows_the_channel
  do
    local result = build()
    recordPlays(function()
      FindUI.click(optionByLabel(channelRow(result), "Music"))
    end)
    local plays = recordPlays(function()
      FindUI.click(optionByLabel(FindUI.byLabel(result.frame, "Notification sound"), "Ping"))
    end)
    assert(#plays == 1 and plays[1].sound == 5274 and plays[1].channel == "Music", "a later sound preview uses the new channel")
  end

  -- test_reset_restores_master
  do
    local result, changes = build({ soundChannel = "Dialog", notificationSound = "ping" })
    FindUI.click(FindUI.byLabel(result.frame, "Reset to Defaults"))
    assert(changes.soundChannel == "Master", "Reset restores Master, got " .. tostring(changes.soundChannel))
    assert(shownChannel(result) == "Master volume", "the row shows Master again")
    local plays = recordPlays(function()
      FindUI.click(optionByLabel(channelRow(result), "Music"))
    end)
    assert(#plays == 1 and plays[1].sound == OWN_FILE and plays[1].channel == "Music", "preview the reset sound on the new channel")
  end

  -- test_russian_localizes_channel_rows
  do
    Localization.Configure({ language = "ruRU" })
    local result = build()
    result.setLanguage()
    assert(FindUI.text(result.frame, "Канал звука") ~= nil, "the row label is translated")
    local labels = {}
    for _, button in ipairs(FindUI.dropdownOptions(FindUI.byLabel(result.frame, "Канал звука"))) do
      labels[button.label.text] = true
    end
    assert(labels["Общая громкость"], "Master volume is translated")
    assert(labels["Диалоги"], "Dialog is translated")
    Localization.Configure({ language = "enUS" })
  end
end
