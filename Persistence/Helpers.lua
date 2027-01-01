local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ChannelMessageKey = ns.ChannelMessageKey or require("WhisperMessenger.Model.ChannelMessageKey")
local ConversationMerge = ns.ConversationMerge or require("WhisperMessenger.Model.ConversationMerge")
local Helpers = {}

local function ownerRealm(owner, profiles)
  local suffix = string.match(owner, "^[^%-]+%-(.+)$")
  if suffix then
    return ChannelMessageKey.RealmKey(suffix)
  end
  return profiles[string.lower(owner)]
end

local function chatRealm(key, chat, profiles)
  local found
  local function matches(owner)
    if type(owner) ~= "string" or owner == "" then
      return true
    end
    local resolved = ownerRealm(owner, profiles)
    if not resolved or (found and found ~= resolved) then
      return false
    end
    found = resolved
    return true
  end
  local kind, id = string.match(key, "^([^:]+)::([^:]+)")
  if kind == "party" or kind == "raid" or kind == "instance" or kind == "channel" or kind == "officer" then
    if not matches(id) then
      return false
    end
  elseif id == "WOW" and kind ~= "wow" and kind ~= "current" and not matches(kind) then
    return false
  end
  if not matches(chat.ownerProfileId) then
    return false
  end
  for _, message in ipairs(chat.messages or {}) do
    if message.direction == "out" and not matches(message.profileId or message.senderName) then
      return false
    end
  end
  return found
end

local function transferChat(bucket, old, source, chat, realm)
  local key = source
  local base, suffix = string.match(source, "^[^:]+::WOW::([^%-]+)%-(.+)$")
  if base and ChannelMessageKey.RealmKey(suffix) == realm then
    key = "wow::WOW::" .. base
    chat.conversationKey = key
    chat.contactKey = "WOW::" .. base
  end
  local existing = bucket.conversations[key]
  if existing then
    local pair = { [key] = existing, legacy = chat }
    ConversationMerge.Rekey(pair, "legacy", key)
    existing.draft = existing.draft or chat.draft
  else
    bucket.conversations[key] = chat
  end
  old.conversations[source] = nil
  for character, link in pairs(old.mergedCharacters or {}) do
    if type(link) == "table" and link.bnetKey == key then
      bucket.mergedCharacters[character] = bucket.mergedCharacters[character] or link
      old.mergedCharacters[character] = nil
    end
  end
  if old.separatedCharacters and old.separatedCharacters[source] then
    bucket.separatedCharacters[key] = true
    old.separatedCharacters[source] = nil
  end
end

function Helpers.ClaimLegacy(getBucket, old, realm, profile, takeAll)
  local profiles = old.profiles or {}
  old.profiles = profiles
  if type(profile) == "string" and profile ~= "current" then
    local name = string.lower(string.match(profile, "^[^%-]+") or profile)
    if profiles[name] == nil then
      profiles[name] = realm
    elseif profiles[name] ~= realm then
      profiles[name] = false
    end
  end
  for key, chat in pairs(old.conversations or {}) do
    local destination = takeAll and realm or chatRealm(key, chat, profiles)
    if destination then
      transferChat(getBucket(destination), old, key, chat, destination)
    end
  end
  for name, tag in pairs(old.playerClasses or {}) do
    local destination = ownerRealm(name, profiles) or (takeAll and realm)
    if destination then
      local bucket = getBucket(destination)
      bucket.playerClasses[name] = bucket.playerClasses[name] or tag
      old.playerClasses[name] = nil
    end
  end
  for key, entry in pairs(old.ignored or {}) do
    local name, suffix = string.match(key, "^([^%-]+)%-(.+)$")
    local target = ChannelMessageKey.RealmKey(suffix)
    if target or takeAll then
      local bucket = getBucket(target or realm)
      local normalized = target and name .. "-" .. target or key
      bucket.ignored[normalized] = bucket.ignored[normalized] or entry
      old.ignored[key] = nil
    end
  end
end

local function copyHistory(value)
  if type(value) ~= "table" then
    return value
  end
  local result = {}
  for key, item in pairs(value) do
    result[key] = copyHistory(item)
  end
  return result
end

-- Copy once, leaving the original world intact. The normal store retention
-- pass applies the user's limits after both transcripts have been combined.
local DEFAULT_LIMIT, MAX_LIMIT, LIMIT_STEP = 200, 500, 10

function Helpers.ImportHistory(bucket, source, settings)
  if bucket.historyImported or not source or not next(source.conversations or {}) then
    return
  end
  local longest = DEFAULT_LIMIT
  for key, chat in pairs(source.conversations) do
    local previous = copyHistory(chat)
    local current = bucket.conversations[key]
    if current then
      local pair = { [key] = current, [1] = previous }
      ConversationMerge.Rekey(pair, 1, key)
      longest = math.max(longest, #current.messages)
    else
      bucket.conversations[key] = previous
    end
  end
  -- Round up to a slider step only when the player has not selected a cap.
  if longest > DEFAULT_LIMIT and settings.maxMessagesPerConversation == nil then
    settings.maxMessagesPerConversation = math.min(MAX_LIMIT, math.ceil(longest / LIMIT_STEP) * LIMIT_STEP)
  end
  bucket.historyImported = true
end

-- Apply defaults to a table: for each key in defaults, if target[key] is nil, set it
function Helpers.applyDefaults(target, defaults)
  if target == nil or defaults == nil then
    return target or {}
  end
  for key, value in pairs(defaults) do
    if target[key] == nil then
      target[key] = value
    end
  end
  return target
end

ns.PersistenceHelpers = Helpers
return Helpers
