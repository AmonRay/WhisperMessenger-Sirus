local SoundPlayer = require("WhisperMessenger.Core.SoundPlayer")
local FakeSharedSounds = require("tests.helpers.fake_shared_sounds")

local OWN_FILE = "Interface\\AddOns\\WhisperMessenger\\Media\\notification.wav"
local SHARED = { { "Boom", "Interface\\AddOns\\Media\\boom.ogg" } }

-- Records every PlaySound / PlaySoundFile call made by fn().
local function recordPlays(fn)
  local plays = {}
  local savedSound = rawget(_G, "PlaySound")
  local savedFile = rawget(_G, "PlaySoundFile")
  local savedGetCvar = rawget(_G, "GetCVar")
  local savedSetCvar = rawget(_G, "SetCVar")
  local cvarCalls = 0
  rawset(_G, "PlaySound", function(soundId, channel)
    plays[#plays + 1] = { api = "PlaySound", sound = soundId, channel = channel }
  end)
  rawset(_G, "PlaySoundFile", function(path, channel)
    plays[#plays + 1] = { api = "PlaySoundFile", sound = path, channel = channel }
  end)
  rawset(_G, "GetCVar", function()
    return "1"
  end)
  rawset(_G, "SetCVar", function()
    cvarCalls = cvarCalls + 1
  end)
  local ok, err = pcall(fn)
  rawset(_G, "PlaySound", savedSound)
  rawset(_G, "PlaySoundFile", savedFile)
  rawset(_G, "GetCVar", savedGetCvar)
  rawset(_G, "SetCVar", savedSetCvar)
  assert(ok, err)
  return plays, cvarCalls
end

return function()
  -- test_wim_plays_without_an_external_addon
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ notificationSound = "wim", soundChannel = "SFX" })
    end)
    assert(plays[1].sound == "Interface\\AddOns\\WhisperMessenger\\Media\\wisp.ogg" and plays[1].channel == "SFX", "WIM sound")
  end

  -- test_play_uses_correct_sound_id_for_key
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ notificationSound = "ping" })
    end)
    assert(#plays == 1 and plays[1].api == "PlaySound" and plays[1].sound == 5274, "Ping plays SoundKit 5274")
    assert(plays[1].channel == "Master", "the default channel is Master, got " .. tostring(plays[1].channel))
  end

  -- test_play_defaults_to_our_loud_file
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({})
    end)
    assert(#plays == 1 and plays[1].api == "PlaySoundFile", "the default plays our own file through PlaySoundFile")
    assert(plays[1].sound == OWN_FILE, "the default file is the shipped chime, got " .. tostring(plays[1].sound))
    assert(plays[1].channel == "Master", "the default file plays on Master")
  end

  -- test_unknown_key_plays_our_loud_file
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ notificationSound = "from-a-newer-build" })
    end)
    assert(#plays == 1 and plays[1].sound == OWN_FILE, "an unknown saved key falls back to our file")
  end

  -- test_saved_channel_applies_to_sound_kit
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ notificationSound = "ping", soundChannel = "Dialog" })
    end)
    assert(plays[1].channel == "Dialog", "a saved channel plays the SoundKit there, got " .. tostring(plays[1].channel))
  end

  -- test_saved_channel_applies_to_our_file
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ soundChannel = "SFX" })
    end)
    assert(plays[1].sound == OWN_FILE and plays[1].channel == "SFX", "a saved channel plays our file there")
  end

  -- test_unknown_channel_falls_back_to_master
  do
    local plays = recordPlays(function()
      SoundPlayer.Play({ notificationSound = "bell", soundChannel = "Nope" })
    end)
    assert(plays[1].channel == "Master", "an unknown channel falls back to Master, got " .. tostring(plays[1].channel))
  end

  -- test_preview_uses_the_given_channel
  do
    local plays = recordPlays(function()
      SoundPlayer.PlayKey("bell", "Music")
    end)
    assert(plays[1].sound == 5275 and plays[1].channel == "Music", "a preview plays on the channel the picker passes")
  end

  -- test_preview_does_not_touch_cvars
  do
    local _, cvarCalls = recordPlays(function()
      SoundPlayer.PlayKey("ping")
    end)
    assert(cvarCalls == 0, "preview must not change game sound CVars")
  end

  -- test_play_defaults_do_not_touch_cvars
  do
    local _, cvarCalls = recordPlays(function()
      SoundPlayer.Play({})
    end)
    assert(cvarCalls == 0, "playing the alert must not change game sound CVars")
  end

  -- test_preview_shared_media_sound_plays_its_file_on_master
  do
    local plays
    FakeSharedSounds.with(SHARED, function()
      plays = recordPlays(function()
        SoundPlayer.PlayKey(SoundPlayer.SharedMediaKey("Boom"))
      end)
    end)
    assert(#plays == 1 and plays[1].api == "PlaySoundFile", "SharedMedia pick previews through PlaySoundFile")
    assert(plays[1].sound == "Interface\\AddOns\\Media\\boom.ogg" and plays[1].channel == "Master", "plays the fetched file on Master")
  end

  -- test_play_saved_shared_media_sound_plays_its_file
  do
    local plays
    FakeSharedSounds.with(SHARED, function()
      plays = recordPlays(function()
        SoundPlayer.Play({ notificationSound = SoundPlayer.SharedMediaKey("Boom"), soundChannel = "Ambience" })
      end)
    end)
    assert(#plays == 1 and plays[1].sound == "Interface\\AddOns\\Media\\boom.ogg", "saved SharedMedia name plays its file")
    assert(plays[1].channel == "Ambience", "a shared file follows the saved channel too")
  end

  -- test_play_missing_shared_media_sound_plays_the_default
  do
    local plays
    FakeSharedSounds.with(SHARED, function()
      plays = recordPlays(function()
        SoundPlayer.Play({ notificationSound = SoundPlayer.SharedMediaKey("Gone") })
      end)
    end)
    assert(#plays == 1 and plays[1].sound == OWN_FILE, "a vanished SharedMedia sound falls back to our chime")
  end

  -- test_play_shared_media_sound_without_shared_media_plays_the_default
  do
    local plays
    FakeSharedSounds.with(nil, function()
      plays = recordPlays(function()
        SoundPlayer.Play({ notificationSound = SoundPlayer.SharedMediaKey("Boom") })
      end)
    end)
    assert(#plays == 1 and plays[1].sound == OWN_FILE, "no SharedMedia addon falls back to our chime")
  end

  -- test_list_shared_sounds_skips_lsm_none
  do
    local names
    FakeSharedSounds.with({ { "None", "Interface\\Quiet.ogg" }, { "Boom", "boom.ogg" } }, function()
      names = SoundPlayer.ListSharedSounds()
    end)
    assert(#names == 1 and names[1] == "Boom", "SharedMedia's silent None entry is not offered")
  end

  -- test_list_shared_sounds_without_shared_media_is_empty
  do
    local names
    FakeSharedSounds.with(nil, function()
      names = SoundPlayer.ListSharedSounds()
    end)
    assert(#names == 0, "no SharedMedia addon lists no shared sounds")
  end

  -- test_loud_chime_is_the_first_builtin
  do
    assert(SoundPlayer.DEFAULT_SOUND_KEY == "loud", "the default pick is our own chime")
    assert(SoundPlayer.BUILTIN_SOUNDS[1].key == "loud", "our chime leads the built-in list")
    assert(SoundPlayer.BUILTIN_SOUNDS[1].label == "Loud chime", "the pick has a player-readable name")
  end

  -- test_raid_warning_sound_shows_its_full_name
  do
    local raidWarning
    for _, sound in ipairs(SoundPlayer.BUILTIN_SOUNDS) do
      if sound.key == "raid_warning" then
        raidWarning = sound
      end
    end
    assert(raidWarning, "saved key raid_warning still exists")
    assert(raidWarning.label == "Raid Warning", "full-width rows spell out Raid Warning, got " .. tostring(raidWarning.label))
  end

  -- test_channel_options_cover_the_game_sliders
  do
    local keys = {}
    for _, channel in ipairs(SoundPlayer.CHANNELS) do
      keys[#keys + 1] = channel.key
    end
    assert(
      table.concat(keys, ",") == "Master,SFX,Ambience,Music,Dialog",
      "the channel list follows the game sliders, got " .. table.concat(keys, ",")
    )
    assert(SoundPlayer.NormalizeChannel("Dialog") == "Dialog", "a known channel is kept")
    assert(SoundPlayer.NormalizeChannel(nil) == "Master", "nil loads as Master")
    assert(SoundPlayer.NormalizeChannel("dialog") == "Master", "channel keys are case-sensitive, an unknown one loads as Master")
  end
end
