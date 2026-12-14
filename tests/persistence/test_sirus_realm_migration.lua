local SavedState = require("WhisperMessenger.Persistence.SavedState")

return function()
  local x3, x5 = "neverestx3", "sirusx5"
  local key = "wow::WOW::alex"
  local party = "party::tank::1::guid"
  local unknown = "wow::WOW::unknown"
  local db = {
    settings = { language = "ruRU" },
    playerClasses = { tank = "WARRIOR", mage = "MAGE" },
    conversations = {
      [key] = { messages = { { direction = "out", text = "three", senderName = "Mage" } } },
      [unknown] = { messages = { { direction = "in", text = "unknown", playerName = "Tank" } } },
      [party] = { messages = {}, channel = "PARTY" },
      ["guild::friends"] = { ownerProfileId = "tank", messages = {} },
    },
    filters = { rules = { { name = "custom" } }, ignored = { ["alex-proxyeusirusx5-3.3.5a+"] = { name = "Alex" } } },
    channelMessages = { entries = { alex = { text = "unknown realm" } } },
    widgetPreviewAcknowledgedAt = 42,
  }
  local five = SavedState.OpenRealm(db, x5, "tank")
  assert(five.conversations[party] and five.conversations["guild::friends"])
  assert(not five.conversations[key] and not five.conversations[unknown])
  assert(five.filters.ignored["alex-sirusx5"] and five.filters.rules[1].name == "custom")
  assert(five.playerClasses.tank and not five.playerClasses.mage)
  assert(not five.widgetPreviewAcknowledgedAt and not five.channelMessages.entries)
  assert(db.unassigned.conversations[unknown].messages[1].text == "unknown")
  five.conversations[key] = { messages = { { text = "five" } } }
  local three = SavedState.OpenRealm(db, x3, "mage")
  assert(three.conversations[key].messages[1].text == "three" and not three.conversations[party])
  assert(not next(three.filters.ignored))
  assert(not db.unassigned.conversations[key])
  assert(SavedState.OpenRealm(db, x5, "tank").conversations[key].messages[1].text == "five")
  assert(three.settings == five.settings and not db.realms[x3].settings)
  local savedDialogs, savedShow = _G.StaticPopupDialogs, _G.StaticPopup_Show
  local shown
  _G.StaticPopupDialogs = {}
  rawset(_G, "StaticPopup_Show", function(name)
    shown = _G.StaticPopupDialogs[name]
    return shown
  end)
  local prompt = require("WhisperMessenger.UI.Shared.ReloadPrompt")
  local function ask()
    prompt.ShowRealmChoice("Neverest x3", 1, function(keep)
      SavedState.ResolveUnassigned(db, x3, keep)
    end)
  end
  ask()
  assert(shown and shown.button3 and shown.hideOnEscape)
  local original = shown
  shown.OnAlt()
  assert(shown ~= original and db.unassigned.conversations[unknown], "deletion needs confirmation")
  ask()
  shown.OnAccept()
  assert(three.conversations[unknown] and not db.unassigned and not five.conversations[unknown])
  db.unassigned = { conversations = { other = { messages = {} } } }
  ask()
  shown.OnAlt()
  shown.OnAccept()
  assert(not db.unassigned and not three.conversations.other and three.conversations[key])
  _G.StaticPopupDialogs = savedDialogs
  rawset(_G, "StaticPopup_Show", savedShow)
  local other = {
    conversations = {
      [key] = { messages = { { direction = "out", senderName = "Other-Neverestx3-3.3.5a+" } } },
      [unknown] = { messages = { { direction = "out", senderName = "Tank" }, { direction = "out", senderName = "Mage" } } },
    },
    filters = { ignored = { ["alex-neverestx3-3.3.5a+"] = { name = "Alex" } } },
  }
  SavedState.OpenRealm(other, x5, "tank")
  assert(SavedState.PendingCount(other) == 1, "an identified foreign chat must never be offered for deletion")
  SavedState.ResolveUnassigned(other, x5, false)
  assert(other.realms[x3].conversations[key] and other.realms[x3].ignored["alex-neverestx3"])

  local guild = { ownerProfileId = "tank", messages = { { direction = "out", senderName = "Alt" } } }
  local shared = { conversations = { ["guild::same"] = guild } }
  SavedState.OpenRealm(shared, x5, "tank")
  assert(SavedState.PendingCount(shared) == 1, "wait for all authors")
  SavedState.OpenRealm(shared, x5, "alt")
  assert(shared.realms[x5].conversations["guild::same"] == guild, "same-realm alts share a guild")
  assert(not shared.unassigned)
  local mixed = { conversations = { ["guild::same"] = guild } }
  SavedState.OpenRealm(mixed, x5, "tank")
  SavedState.OpenRealm(mixed, x3, "alt")
  assert(SavedState.PendingCount(mixed) == 1, "keep conflicting owners out of both realms")

  local qualified = "wow::WOW::alex-proxyeusirusx5-3.3.5a+"
  local late = { conversations = { [qualified] = { messages = { { id = "a", sentAt = 1 } }, draft = "saved" } } }
  local current = SavedState.OpenRealm(late, x5, "tank")
  current.conversations[key] = { messages = { { id = "a", sentAt = 1 }, { id = "b", sentAt = 2 } } }
  SavedState.ResolveUnassigned(late, x5, true)
  assert(not current.conversations[qualified], "same-realm proxy must not create a duplicate contact")
  assert(#current.conversations[key].messages == 2 and current.conversations[key].draft == "saved")
end
