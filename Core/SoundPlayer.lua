local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Our own alert sound ships at full scale (peak just under 0 dBFS) instead of
-- borrowing a Blizzard SoundKit, which the game mixes well below the ceiling.
-- The engine still applies the selected game volume channel, so this only
-- makes the alert stand out against the rest of the game's audio.
local OWN_SOUND_FILE = "Interface\\AddOns\\WhisperMessenger\\Media\\notification.wav"

local SOUND_OPTIONS = {
  { key = "loud", label = "Loud chime", file = OWN_SOUND_FILE },
  { key = "wim", label = "WIM", file = "Interface\\AddOns\\WhisperMessenger\\Media\\wisp.ogg" },
  { key = "whisper", label = "Whisper", soundId = 3081 },
  { key = "ping", label = "Ping", soundId = 5274 },
  { key = "chime", label = "Chime", soundId = 6674 },
  { key = "bell", label = "Bell", soundId = 5275 },
  { key = "raid_warning", label = "Raid Warning", soundId = 8959 },
  { key = "ready", label = "Ready", soundId = 23404 },
  { key = "queue", label = "Queue", soundId = 31578 },
  { key = "alert", label = "Alert", soundId = 54129 },
  { key = "sigil", label = "Sigil", soundId = 111370 },
  { key = "map", label = "Map", soundId = 1210 },
  { key = "ding", label = "Ding", soundId = 12889 },
  { key = "glyph", label = "Glyph", soundId = 18019 },
  { key = "orb", label = "Orb", soundId = 32585 },
  { key = "spark", label = "Spark", soundId = 38326 },
  { key = "echo", label = "Echo", soundId = 39516 },
  { key = "pulse", label = "Pulse", soundId = 40033 },
}

local SOUND_BY_KEY = {}
for _, entry in ipairs(SOUND_OPTIONS) do
  SOUND_BY_KEY[entry.key] = entry
end

local DEFAULT_SOUND_KEY = "loud"
-- Saved keys for SharedMedia sounds; built-in keys never contain ":".
local SHARED_MEDIA_PREFIX = "lsm:"
-- LibSharedMedia's own silent entry; the toggle already turns sound off.
local SHARED_MEDIA_SILENT = "None"

-- The game's own volume channels. A file or SoundKit is mixed through one of
-- them, so a quieter Master slider still lowers it.
local CHANNEL_OPTIONS = {
  { key = "Master", label = "Master volume" },
  { key = "SFX", label = "Sound effects" },
  { key = "Ambience", label = "Ambience" },
  { key = "Music", label = "Music" },
  { key = "Dialog", label = "Dialog" },
}

local CHANNEL_BY_KEY = {}
for _, channel in ipairs(CHANNEL_OPTIONS) do
  CHANNEL_BY_KEY[channel.key] = true
end

local DEFAULT_CHANNEL = "Master"

local SoundPlayer = {}

SoundPlayer.DEFAULT_SOUND_KEY = DEFAULT_SOUND_KEY
SoundPlayer.DEFAULT_CHANNEL = DEFAULT_CHANNEL
SoundPlayer.BUILTIN_SOUNDS = SOUND_OPTIONS
SoundPlayer.CHANNELS = CHANNEL_OPTIONS

-- A saved channel from a newer build or a hand-edited file falls back here.
function SoundPlayer.NormalizeChannel(channel)
  if type(channel) == "string" and CHANNEL_BY_KEY[channel] then
    return channel
  end
  return DEFAULT_CHANNEL
end

local function sharedMedia()
  local libStub = _G.LibStub
  if type(libStub) ~= "table" then
    return nil
  end
  local ok, lsm = pcall(libStub, "LibSharedMedia-3.0", true)
  if ok and type(lsm) == "table" then
    return lsm
  end
  return nil
end

local function fetchSharedSound(name)
  local lsm = sharedMedia()
  if not lsm or type(lsm.Fetch) ~= "function" then
    return nil
  end
  local ok, path = pcall(lsm.Fetch, lsm, "sound", name, true)
  if ok and (type(path) == "string" or type(path) == "number") then
    return path
  end
  return nil
end

function SoundPlayer.SharedMediaKey(name)
  return SHARED_MEDIA_PREFIX .. name
end

-- Names of the sounds other addons registered with LibSharedMedia.
function SoundPlayer.ListSharedSounds()
  local names = {}
  local lsm = sharedMedia()
  if not lsm or type(lsm.List) ~= "function" then
    return names
  end
  local ok, listed = pcall(lsm.List, lsm, "sound")
  if not ok or type(listed) ~= "table" then
    return names
  end
  for _, name in ipairs(listed) do
    if type(name) == "string" and name ~= "" and name ~= SHARED_MEDIA_SILENT then
      names[#names + 1] = name
    end
  end
  return names
end

-- Plays one built-in pick on the saved channel. Do not toggle global sound
-- CVars; changing them can leak unrelated game audio.
local function playEntry(entry, channel)
  channel = SoundPlayer.NormalizeChannel(channel)
  if entry.file then
    _G.PlaySoundFile(entry.file, channel)
  else
    _G.PlaySound(entry.soundId, channel)
  end
end

-- A SharedMedia sound whose addon is gone plays the default instead.
local function playKey(soundKey, channel)
  if type(soundKey) == "string" and string.sub(soundKey, 1, #SHARED_MEDIA_PREFIX) == SHARED_MEDIA_PREFIX then
    local path = fetchSharedSound(string.sub(soundKey, #SHARED_MEDIA_PREFIX + 1))
    if path then
      _G.PlaySoundFile(path, SoundPlayer.NormalizeChannel(channel))
      return
    end
  end
  playEntry(SOUND_BY_KEY[soundKey] or SOUND_BY_KEY[DEFAULT_SOUND_KEY], channel)
end

function SoundPlayer.Play(settings)
  playKey(settings.notificationSound or DEFAULT_SOUND_KEY, settings.soundChannel)
end

function SoundPlayer.PlayKey(soundKey, channel)
  playKey(soundKey, channel)
end

ns.SoundPlayer = SoundPlayer

return SoundPlayer
