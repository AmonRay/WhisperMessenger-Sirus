local FakeUI = require("tests.helpers.fake_ui")
local EventBridge = require("WhisperMessenger.Core.Bootstrap.EventBridge")

return function()
  -- Helpers: stub globals needed by SoundPlayer (called via EventBridge)

  local function stubSoundGlobals()
    local soundPlayed, filePlayed = nil, nil
    rawset(_G, "PlaySound", function(soundId, _channel)
      soundPlayed = soundId
    end)
    rawset(_G, "PlaySoundFile", function(path, _channel)
      filePlayed = path
    end)
    rawset(_G, "GetCVar", function()
      return "1"
    end)
    rawset(_G, "SetCVar", function() end)
    _G.C_Timer = {
      After = function(_delay, fn)
        fn()
      end,
    }
    return function()
      return soundPlayed, filePlayed
    end
  end

  -- test_incoming_whisper_plays_sound_when_enabled

  do
    local getSoundPlayed = stubSoundGlobals()

    local runtime = {
      store = { conversations = {}, config = {} },
      localProfileId = "me",
      now = function()
        return 100
      end,
      availabilityByGUID = {},
      accountState = { settings = { playSoundOnWhisper = true } },
    }

    EventBridge.RouteLiveEvent(runtime, nil, "CHAT_MSG_WHISPER", "hello", "Arthas", "", "", "", "", "", "", "", "", 1, "Player-1-ABC")

    local soundPlayed, filePlayed = getSoundPlayed()
    assert(
      filePlayed == "Interface\\AddOns\\WhisperMessenger\\Media\\notification.wav",
      "test_incoming_whisper_plays_sound_when_enabled: expected the loud chime file, got " .. tostring(filePlayed) .. " / " .. tostring(soundPlayed)
    )
  end

  -- test_incoming_whisper_no_sound_when_disabled

  do
    local getSoundPlayed = stubSoundGlobals()

    local runtime = {
      store = { conversations = {}, config = {} },
      localProfileId = "me",
      now = function()
        return 100
      end,
      availabilityByGUID = {},
      accountState = { settings = { playSoundOnWhisper = false } },
    }

    EventBridge.RouteLiveEvent(runtime, nil, "CHAT_MSG_WHISPER", "hello", "Arthas", "", "", "", "", "", "", "", "", 1, "Player-1-ABC")

    local soundPlayed, filePlayed = getSoundPlayed()
    assert(soundPlayed == nil and filePlayed == nil, "test_incoming_whisper_no_sound_when_disabled: expected no sound, got " .. tostring(soundPlayed))
  end

  -- test_unrouted_whisper_does_not_play_sound
  -- A BN whisper without a bnetAccountID cannot be stored anywhere; playing
  -- the notification would be a phantom alert with no visible message.
  do
    local getSoundPlayed = stubSoundGlobals()

    local runtime = {
      store = { conversations = {}, config = {} },
      localProfileId = "me",
      now = function()
        return 100
      end,
      availabilityByGUID = {},
      accountState = { settings = { playSoundOnWhisper = true } },
    }

    EventBridge.RouteLiveEvent(runtime, nil, "CHAT_MSG_BN_WHISPER", "hello", "Battle#1234", "", "", "", "", "", "", "", "", 1, nil)

    local soundPlayed, filePlayed = getSoundPlayed()
    assert(soundPlayed == nil and filePlayed == nil, "test_unrouted_whisper_does_not_play_sound: expected no sound, got " .. tostring(soundPlayed))
  end

  -- test_outgoing_whisper_does_not_play_sound

  do
    local getSoundPlayed = stubSoundGlobals()

    local runtime = {
      store = { conversations = {}, config = {} },
      localProfileId = "me",
      now = function()
        return 100
      end,
      availabilityByGUID = {},
      pendingOutgoing = {},
      accountState = { settings = { playSoundOnWhisper = true } },
    }

    EventBridge.RouteLiveEvent(runtime, nil, "CHAT_MSG_WHISPER_INFORM", "hello", "Arthas", "", "", "", "", "", "", "", "", 1, "Player-1-ABC")

    local soundPlayed, filePlayed = getSoundPlayed()
    assert(soundPlayed == nil and filePlayed == nil, "test_outgoing_whisper_does_not_play_sound: expected no sound, got " .. tostring(soundPlayed))
  end

  rawset(_G, "PlaySound", nil)
  rawset(_G, "PlaySoundFile", nil)
  rawset(_G, "GetCVar", nil)
  rawset(_G, "SetCVar", nil)
  _G.C_Timer = nil
end
