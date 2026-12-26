local FakeUI = require("tests.helpers.fake_ui")

local function loadAddonFromToc(addonName, ns)
  for line in io.lines("WhisperMessenger.toc") do
    if line ~= "" and string.sub(line, 1, 2) ~= "##" and not string.match(line, "%.xml$") then
      local chunk = assert(loadfile(line))
      chunk(addonName, ns)
    end
  end
end

return function(version, build, toc, configureFactory)
  local savedRequire = require
  local factory = FakeUI.NewFactory()
  if configureFactory then
    configureFactory(factory)
  end
  local createdFrames = {}
  local conversationKey = "wow::WOW::jaina-proudmoore"

  _G.require = nil
  _G.WOW_PROJECT_ID = nil
  rawset(_G, "GetBuildInfo", function()
    return version, build, "", toc
  end)
  _G.UIParent = factory.CreateFrame("Frame", "UIParent", nil)
  _G.SlashCmdList = {}

  _G.C_ChatInfo = nil
  _G.C_FriendList = nil
  _G.C_BattleNet = nil
  _G.C_GuildInfo = nil
  _G.C_AddOns = nil
  _G.C_DateAndTime = nil
  _G.C_Timer = nil
  _G.C_Club = nil
  _G.CreateColor = nil
  _G.Ambiguate = nil
  _G.UnitFullName = nil
  _G.GetNormalizedRealmName = nil
  _G.CLASS_ICON_TCOORDS = nil

  rawset(_G, "UnitName", function()
    return "Arthas"
  end)
  rawset(_G, "UnitClass", function()
    return "Warrior", "Warrior"
  end)
  rawset(_G, "GetRealmName", function()
    return "Deathwing"
  end)
  rawset(_G, "time", function()
    return 12345
  end)

  _G.WhisperMessengerDB = {
    conversations = {
      [conversationKey] = {
        displayName = "Jaina-Proudmoore",
        channel = "WOW",
        messages = { { text = "hello" } },
        unreadCount = 0,
        lastActivityAt = 10,
        conversationKey = conversationKey,
      },
    },
    contacts = {},
    pendingHydration = {},
    schemaVersion = 1,
  }
  if version == "5.4.8" then
    rawset(_G, "GetServerID", function()
      return 42
    end)
    local db = _G.WhisperMessengerDB
    db.realms = { ["reborn-42"] = { conversations = db.conversations, ignored = {} } }
    db.conversations = nil
    db.filters = { rules = {}, seededPresets = {} }
  end
  _G.WhisperMessengerCharacterDB = {
    window = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0, width = 920, height = 580 },
    icon = { anchorPoint = "CENTER", relativePoint = "CENTER", x = 0, y = 0 },
  }

  rawset(_G, "CreateFrame", function(frameType, name, parent, template)
    local frame = factory.CreateFrame(frameType, name, parent, template)
    createdFrames[#createdFrames + 1] = frame
    function frame:RegisterEvent(eventName)
      self.events = self.events or {}
      self.events[eventName] = true
    end
    function frame:UnregisterEvent(eventName)
      if self.events then
        self.events[eventName] = nil
      end
    end
    return frame
  end)

  local registered = {}
  rawset(_G, "RegisterAddonMessagePrefix", function(prefix)
    registered[prefix] = true
    return true
  end)
  local sent
  rawset(_G, "SendChatMessage", function(text, channel, _language, target)
    sent = { text = text, channel = channel, target = target }
  end)

  local ns = {}
  loadAddonFromToc("WhisperMessenger", ns)

  local isMoP = version == "5.4.8"
  _G.C_ChatInfo.RegisterAddonMessagePrefix("TEST")
  assert((registered.TEST == true) == isMoP, "only MoP registers addon prefixes with the client")
  assert(ns.WrathCompat.IsInstalled() == not isMoP, "Wrath must only activate on 3.3.5a")
  assert(ns.MoPCompat and ns.MoPCompat.IsInstalled() == isMoP, "MoP must only activate on 5.4.8")
  assert(ns.LegacyCompat and ns.LegacyCompatTimer and ns.LegacyCompatWidgets, "both clients use the shared adapters")
  assert(ns.LegacyCompatTimer.UsesPrivateScheduler(_G) == not isMoP, "only Wrath bypasses the client timer")
  assert(type(_G.C_Timer) == "table" and type(_G.C_Timer.After) == "function", "expected the timer shim")
  assert(type(_G.C_ChatInfo) == "table", "expected the chat shim")
  assert(type(_G.C_ChatInfo.SendChatMessage) == "function", "expected chat sending")
  assert(type(_G.C_FriendList) == "table", "expected the friend list shim")
  assert(type(_G.CreateColor) == "function", "expected CreateColor")
  assert(_G.Ambiguate("Arthas-Deathwing", "none") == "Arthas", "expected own-realm names to be shortened")
  assert(_G.GetNormalizedRealmName() == "Deathwing", "expected the normalized realm shim")

  local _, englishClass, globalClassID = _G.UnitClass("player")
  assert(englishClass == "Warrior" and globalClassID == nil, "the global UnitClass must stay untouched")
  local _, _, classID, classTag = ns.LegacyCompatWidgets.UnitClass("player")
  assert(classTag == "WARRIOR" and classID == 1, "expected Widgets.UnitClass to expose the class token")

  local eventFrame = nil
  for _, frame in ipairs(createdFrames) do
    if frame.scripts and frame.scripts.OnEvent then
      eventFrame = frame
      break
    end
  end
  assert(eventFrame ~= nil, "expected addon load event frame")
  eventFrame.scripts.OnEvent(eventFrame, "ADDON_LOADED", "WhisperMessenger")

  local runtime = ns.Bootstrap.runtime
  assert(runtime ~= nil, "expected runtime after addon load")

  runtime.toggle()
  assert(runtime.window ~= nil, "expected the messenger window to build on " .. version)
  assert(runtime.window.contacts.rows[1] ~= nil, "expected a contact row for the preloaded conversation")
  assert(runtime.window.frame.template == nil, "expected BackdropTemplate to be dropped for this client")

  runtime.window.contacts.rows[1].scripts.OnClick()
  assert(runtime.activeConversationKey == conversationKey, "expected the contact click to select the conversation")

  eventFrame.scripts.OnEvent(eventFrame, "CHAT_MSG_WHISPER", "ping", "Jaina-Proudmoore", "", "", "", "", 0, 0, "", 0, 101, "0x0000000000000001")
  ns.LegacyCompatTimer.Advance(0.5)
  assert(runtime.window.conversation.transcript.lines[2] == "ping", "expected a live whisper in the selected conversation")

  runtime.window.composer.input:SetText("pong")
  runtime.window.composer.sendButton.scripts.OnClick()
  assert(sent and sent.text == "pong" and sent.channel == "WHISPER" and sent.target == "Jaina-Proudmoore", "expected a reply via SendChatMessage")

  _G.require = savedRequire
end
