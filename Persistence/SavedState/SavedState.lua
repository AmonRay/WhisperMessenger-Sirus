local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Schema = ns.Schema or require("WhisperMessenger.Persistence.Schema")
local Migrations = ns.Migrations or require("WhisperMessenger.Persistence.Migrations")
local Helpers = ns.PersistenceHelpers or require("WhisperMessenger.Persistence.Helpers")
local ConversationMerge = ns.ConversationMerge or require("WhisperMessenger.Model.ConversationMerge")
local ChannelMessageKey = ns.ChannelMessageKey or require("WhisperMessenger.Model.ChannelMessageKey")

local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")

local SavedState = {}
SavedState.RealmKey = ChannelMessageKey.RealmKey

local SERVER_KEYS = { [57] = "sirusx5", [22] = "neverestx3", [42] = "soulseekerx1", [9] = "scourgex2", [33] = "algalonx4", [5] = "legacyx10" }

local function serverId()
  if type(_G.GetServerID) == "function" then
    local ok, value = pcall(_G.GetServerID)
    local id = ok and tonumber(value)
    if id and id > 0 then
      return id
    end
  end
end

function SavedState.CurrentRealm(options)
  local getName = options.getRealmName or _G.GetRealmName
  local name = getName and getName()
  if FlavorCompat.isMoP548 then
    -- Reborn reuses Wrath server IDs. Never route a Reborn login into SERVER_KEYS.
    name = type(name) == "string" and name ~= "" and name or "unknown"
    local id = serverId() or SavedState.RealmKey(name) or string.lower(name)
    return "reborn-" .. id, name
  end
  local key = SavedState.RealmKey(name)
  if not key then
    local normal = options.getNormalizedRealmName or _G.GetNormalizedRealmName
    local fallback = normal and normal()
    key = SavedState.RealmKey(fallback)
    if key then
      name = fallback
    end
  end
  if not key then
    local id = serverId()
    if id then
      key = SERVER_KEYS[id] or ("server" .. id)
      name = key
    end
  end
  if not key and options.accountState and options.accountState.realms then
    name = type(name) == "string" and name ~= "" and name or "unknown"
    key = "realm:" .. string.lower(name)
  end
  return key, name
end

local REALM_FIELDS = {
  conversations = true,
  channelMessages = true,
  mergedCharacters = true,
  separatedCharacters = true,
  playerClasses = true,
  widgetPreviewAcknowledgedAt = true,
}

local function prepareRealms(db)
  local old = {}
  for field in pairs(REALM_FIELDS) do
    old[field], db[field] = db[field], nil
  end
  db.filters = db.filters or {}
  old.ignored, db.filters.ignored = db.filters.ignored, nil
  db.filters.rules = db.filters.rules or {}
  db.filters.seededPresets = db.filters.seededPresets or {}
  db.realms = {}
  if next(old.conversations or {}) or next(old.ignored or {}) then
    db.unassigned = old
  end
end

local function realmBucket(db, key)
  local bucket = db.realms[key]
  if not bucket then
    bucket = { conversations = {}, channelMessages = {}, playerClasses = {}, mergedCharacters = {}, separatedCharacters = {}, ignored = {} }
    db.realms[key] = bucket
  end
  return bucket
end

local function claim(db, key, profile, takeAll)
  local old = db.unassigned
  if old then
    Helpers.ClaimLegacy(function(destination)
      return realmBucket(db, destination)
    end, old, key, profile, takeAll)
    if not next(old.conversations or {}) and not next(old.ignored or {}) then
      db.unassigned = nil
    end
  end
end

function SavedState.OpenRealm(db, key, profile, realmName)
  if not db.realms then
    prepareRealms(db)
  end
  local bucket = realmBucket(db, key)
  claim(db, key, profile)
  db.settings = db.settings or {}
  -- A reused ID alone is not enough: the test world shared Soulseeker's ID.
  if FlavorCompat.isMoP548 then
    local id = tonumber(key:match("^reborn%-(%d+)$"))
    local source = SavedState.RealmKey(realmName)
    if id and source and (not SERVER_KEYS[id] or SERVER_KEYS[id] == source) then
      Helpers.ImportHistory(bucket, db.realms[source], db.settings)
    end
  end
  local filters = { ignored = bucket.ignored, rules = db.filters.rules, seededPresets = db.filters.seededPresets }
  return setmetatable({ settings = db.settings, filters = filters }, {
    __index = function(_, field)
      return (REALM_FIELDS[field] and bucket or db)[field]
    end,
    __newindex = function(_, field, value)
      local target = REALM_FIELDS[field] and bucket or db
      target[field] = value
    end,
  })
end

function SavedState.ResolveUnassigned(db, key, keep)
  if keep then
    claim(db, key, nil, true)
  end
  db.unassigned = nil
end

function SavedState.PendingCount(db)
  local count = 0
  for _ in pairs(db.unassigned and db.unassigned.conversations or {}) do
    count = count + 1
  end
  return count
end

local LegacyMigration = {}

local LEGACY_PROFILE_PREFIX = "current::"

local function rewriteLegacyConversationKey(conversationKey, localProfileId)
  if type(conversationKey) ~= "string" or type(localProfileId) ~= "string" then
    return conversationKey
  end

  if string.find(conversationKey, LEGACY_PROFILE_PREFIX, 1, true) ~= 1 then
    return conversationKey
  end

  return localProfileId .. string.sub(conversationKey, string.len("current") + 1)
end

local function hasProfileConversations(accountState, localProfileId)
  local prefix = (localProfileId or "") .. "::"
  for conversationKey in pairs(accountState.conversations or {}) do
    if string.find(conversationKey, prefix, 1, true) == 1 then
      return true
    end
  end

  return false
end

function LegacyMigration.MigrateCurrentProfile(accountState, characterState, localProfileId)
  if type(localProfileId) ~= "string" or localProfileId == "" then
    return
  end

  if hasProfileConversations(accountState, localProfileId) then
    local migratedActiveKey = rewriteLegacyConversationKey(characterState.activeConversationKey, localProfileId)
    if migratedActiveKey ~= characterState.activeConversationKey and accountState.conversations[migratedActiveKey] ~= nil then
      characterState.activeConversationKey = migratedActiveKey
    end
    return
  end

  local migratedKeys = {}
  for conversationKey, conversation in pairs(accountState.conversations or {}) do
    if string.find(conversationKey, LEGACY_PROFILE_PREFIX, 1, true) == 1 then
      local migratedKey = rewriteLegacyConversationKey(conversationKey, localProfileId)
      if accountState.conversations[migratedKey] == nil then
        accountState.conversations[migratedKey] = conversation
      end
      migratedKeys[conversationKey] = migratedKey
    end
  end

  for conversationKey in pairs(migratedKeys) do
    accountState.conversations[conversationKey] = nil
  end

  local migratedActiveKey = rewriteLegacyConversationKey(characterState.activeConversationKey, localProfileId)
  if migratedActiveKey ~= characterState.activeConversationKey and accountState.conversations[migratedActiveKey] ~= nil then
    characterState.activeConversationKey = migratedActiveKey
  end
end

local PrefixMigration = {}

local function updateActiveConversationKey(characterState, mappings)
  if characterState and characterState.activeConversationKey then
    characterState.activeConversationKey = mappings[characterState.activeConversationKey] or characterState.activeConversationKey
  end
end

function PrefixMigration.MigratePrefix(conversations, matchPattern, newPrefix, characterState, maxMessages)
  local migrations = {}
  for conversationKey in pairs(conversations or {}) do
    local pos = string.find(conversationKey, matchPattern, 1, true)
    if pos and string.find(conversationKey, newPrefix .. "::", 1, true) ~= 1 then
      migrations[conversationKey] = newPrefix .. string.sub(conversationKey, pos)
    end
  end

  local mappings = {}
  for oldKey, newKey in pairs(migrations) do
    local rekeyed = ConversationMerge.Rekey(conversations, oldKey, newKey, maxMessages)
    for sourceKey, destinationKey in pairs(rekeyed) do
      mappings[sourceKey] = destinationKey
    end
  end

  updateActiveConversationKey(characterState, mappings)
  return mappings
end

local CompactRename = {}

-- Copies the saved keys of the old "phone" mode to their compact names, once at load.
-- An existing compact value wins; `false` counts as set. Nothing happens without an old key,
-- so an empty settings table stays empty (fresh-install detection reads it).
function CompactRename.Migrate(account, character)
  local settings = type(account) == "table" and account.settings
  if type(settings) == "table" and settings.phoneLayout ~= nil then
    if settings.compactLayout == nil then
      settings.compactLayout = settings.phoneLayout
    end
    settings.phoneLayout = nil
  end

  if type(character) == "table" and character.phoneWindow ~= nil then
    if type(character.phoneWindow) == "table" and character.compactWindow == nil then
      character.compactWindow = character.phoneWindow
    end
    character.phoneWindow = nil
  end
end

function SavedState.Initialize(accountState, characterState, localProfileId)
  local account = Migrations.Apply(accountState, Schema)
  local defaults = Schema.NewCharacterState()
  local character = characterState or defaults

  character.window = character.window or defaults.window
  Helpers.applyDefaults(character.window, defaults.window)

  character.icon = character.icon or defaults.icon
  Helpers.applyDefaults(character.icon, defaults.icon)

  character.minimapIcon = character.minimapIcon or defaults.minimapIcon
  Helpers.applyDefaults(character.minimapIcon, defaults.minimapIcon)

  LegacyMigration.MigrateCurrentProfile(account, character, localProfileId)
  local maxMessages = (account.settings and account.settings.maxMessagesPerConversation) or 200
  PrefixMigration.MigratePrefix(account.conversations, "::BN::", "bnet", character, maxMessages)
  PrefixMigration.MigratePrefix(account.conversations, "::WOW::", "wow", character, maxMessages)
  CompactRename.Migrate(account, character)

  return account, character
end

SavedState.PrefixMigration = PrefixMigration
SavedState.CompactRename = CompactRename

ns.SavedState = SavedState
return SavedState
