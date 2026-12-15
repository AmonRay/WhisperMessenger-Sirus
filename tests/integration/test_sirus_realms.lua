local Bootstrap = require("WhisperMessenger.Bootstrap")
local Router = require("WhisperMessenger.Core.EventRouter")
local FakeUI = require("tests.helpers.fake_ui")
local Identity = require("WhisperMessenger.Model.Identity")
local IgnoreList = require("WhisperMessenger.Model.Filters.IgnoreList")
local ChannelKey = require("WhisperMessenger.Model.ChannelMessageKey")
local SavedState = require("WhisperMessenger.Persistence.SavedState")
local Relationship = require("WhisperMessenger.Model.Relationship")

local X3 = "Neverest x3 - 3.3.5a+"
local X5 = "Sirus x5 - 3.3.5a+"
local KEY = "wow::WOW::alex"

local function login(db, realm, name, character)
  local factory = FakeUI.NewFactory()
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.SlashCmdList = {}
  rawset(_G, "GetRealmName", function()
    return realm
  end)
  rawset(_G, "GetNormalizedRealmName", function()
    return (realm:gsub(" ", ""))
  end)
  rawset(_G, "UnitFullName", function()
    return name, _G.GetNormalizedRealmName()
  end)
  return Bootstrap.Initialize(factory, {
    accountState = db,
    characterState = character or {},
    now = function()
      return 12345
    end,
  })
end

local function whisper(rt, text, player)
  Router.HandleEvent(rt, "CHAT_MSG_WHISPER", { text = text, playerName = player or "Alex", lineID = 101 })
end

return function()
  local db = { settings = { windowScale = 1, notificationSound = "ping" } }
  local first = login(db, X3, "Hero")
  local item = { channel = "WOW", displayName = "Alex", guid = "Player-1", conversationKey = KEY }
  rawset(_G, "C_FriendList", {
    IsFriend = function()
      return true
    end,
  })
  assert(Relationship.Resolve(item, first).primary == "friend")
  whisper(first, "three")
  first.store.conversations[KEY].draft = "only here"
  first.store.conversations[KEY].pinned = true
  first.accountState.widgetPreviewAcknowledgedAt = 123
  first.accountState.mergedCharacters[KEY] = { bnetKey = "bnet::BN::1" }
  first.accountState.filters.ignored["test"] = {}
  first.channelMessageStore.entries.test = { sentAt = 12345, text = "trade" }

  rawset(_G, "C_FriendList", {})
  local five = login(db, X5, "Hero", { activeConversationKey = KEY })
  assert(not Relationship.Resolve(item, five), "friend status leaked between realms")
  assert(next(five.store.conversations) == nil, "x3 chat leaked to x5")
  assert(five.activeConversationKey == nil and five.accountState.widgetPreviewAcknowledgedAt == nil)
  assert(not five.accountState.mergedCharacters[KEY] and not five.accountState.filters.ignored.test)
  assert(not five.channelMessageStore.entries.test and five.accountState.settings.notificationSound == "ping")
  whisper(five, "five")
  assert(not five.store.conversations[KEY].pinned and not five.store.conversations[KEY].draft)
  local ignoreKey = IgnoreList.Key("Alex")
  local channelKey = ChannelKey.Normalize("Alex-Sirusx5-3.3.5a+")
  for _, prefix in ipairs({ "Proxy ", "ProxyEU ", "" }) do
    local rt = login(db, prefix .. X5, "Alt")
    assert(rt.store.conversations[KEY].lastPreview == "five")
    assert(IgnoreList.Key("Alex") == ignoreKey)
    assert(ChannelKey.Normalize("Alex-" .. _G.GetNormalizedRealmName()) == channelKey)
    assert(Identity.FromWhisper("Alex-Sirusx5-3.3.5a+").contactKey == "WOW::alex")
    assert(Identity.FromWhisper("Alex-ProxyEUSirusx5-3.3.5a+").contactKey == "WOW::alex")
    assert(Identity.FromWhisper("Alex-Neverestx3-3.3.5a+").contactKey ~= "WOW::alex")
  end
  local again = login(db, "ProxyEU " .. X3, "Hero")
  assert(again.localProfileId == first.localProfileId)
  assert(again.store.conversations[KEY].draft == "only here" and again.store.conversations[KEY].lastPreview == "three")
  assert(again.store.conversations[KEY].unreadCount == 1 and again.store.conversations[KEY].pinned)
  assert(db.conversations == nil and db.realms.sirusx5 and db.realms.neverestx3)
  assert(SavedState.RealmKey("ProxyEU Sirus x5 - 3.3.5a+") == "sirusx5")
  assert(SavedState.RealmKey("Proxy Sirus x5") == "sirusx5")
  assert(SavedState.RealmKey("ProxyEUSirus x5") == "sirusx5")
  assert(SavedState.RealmKey("Legacy x3 - 3.3.5a+") ~= "neverestx3")
  assert(SavedState.RealmKey("ProxyEU Sirus x5 - 3.3.5a+") == SavedState.RealmKey("proxyeusirusx53.3.5a+"))
  rawset(_G, "GetServerID", function()
    return 57
  end)
  local fallback = login(db, "", "Hero")
  assert(fallback.store.conversations[KEY].lastPreview == "five", "missing name during load must use the Sirus server id")
  rawset(_G, "GetServerID", function()
    return 901
  end)
  local unknown = login(db, "", "Hero")
  whisper(unknown, "new server")
  assert(unknown.realmKey == "server901" and not db.conversations, "unknown server must not recreate shared history")
  rawset(_G, "GetServerID", nil)
  local other = login(db, "New Realm", "Hero")
  assert(other.realmKey and not other.store.conversations[KEY])
  assert(not db.conversations)
end
