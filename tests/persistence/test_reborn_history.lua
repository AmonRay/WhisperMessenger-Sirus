local SavedState = require("WhisperMessenger.Persistence.SavedState")
local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")

local function chat(text, at)
  return { messages = { { text = text, sentAt = at } }, lastActivityAt = at }
end

return function()
  FlavorCompat.isMoP548 = true
  local old = { a = chat("old", 10), b = chat("second", 20) }
  local recent = { a = chat("new", 30) }
  local db = {
    settings = {},
    filters = {},
    realms = {
      sirusx5 = { conversations = old },
      ["reborn-57"] = { conversations = recent, ignored = {} },
    },
  }

  -- test_reused_id_alone_does_not_import_another_world
  SavedState.OpenRealm(db, "reborn-57", "player", "Other")
  assert(not recent.b)

  -- test_same_world_merges_old_and_new_messages
  local view = SavedState.OpenRealm(db, "reborn-57", "player", "ProxyEU Sirus x5 - 3.3.5a+")
  assert(#view.conversations.a.messages == 2 and view.conversations.a.messages[1].text == "old", "missing previous history")
  assert(view.conversations.a.messages[2].text == "new")

  -- test_original_messages_are_independent
  view.conversations.b.messages[1].text = "changed"
  assert(old.b.messages[1].text == "second" and #old.a.messages == 1)

  -- test_migrate_other_matching_worlds_without_crossing_server_ids
  db.realms.neverestx3 = { conversations = { other = chat("three", 10) } }
  local three = SavedState.OpenRealm(db, "reborn-22", "player", "Proxy Neverest x3")
  assert(three.conversations.other and not three.conversations.a, "missing Neverest history")
  db.realms.soulseekerx1 = { conversations = { test = chat("one", 10) } }
  assert(not SavedState.OpenRealm(db, "reborn-42", "player", "Reborn").conversations.test)
  assert(SavedState.OpenRealm(db, "reborn-42", "player", "Soulseeker x1").conversations.test)

  -- test_default_limit_does_not_truncate_merged_history
  local function mergedLimit(limit)
    local prior = chat("old", 1)
    for i = 2, 200 do
      prior.messages[i] = { text = "old", sentAt = i }
    end
    local saved = {
      settings = { maxMessagesPerConversation = limit },
      filters = {},
      realms = {
        sirusx5 = { conversations = { guild = prior } },
        ["reborn-57"] = { conversations = { guild = chat("new", 201) }, ignored = {} },
      },
    }
    SavedState.OpenRealm(saved, "reborn-57", "player", "Sirus x5")
    return saved.settings.maxMessagesPerConversation or 200
  end
  assert(mergedLimit(nil) == 210, "merged history exceeds default limit")

  -- test_keep_explicit_history_limit
  assert(mergedLimit(100) == 100)

  -- test_deleted_chats_are_not_reimported_at_login
  view.conversations.b = nil
  SavedState.OpenRealm(db, "reborn-57", "player", "Sirus x5")
  assert(not recent.b and #recent.a.messages == 2)
end
