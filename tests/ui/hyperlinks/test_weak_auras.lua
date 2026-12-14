local FakeUI = require("tests.helpers.fake_ui")
local BubbleFrame = require("WhisperMessenger.UI.ChatBubble.BubbleFrame")
local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")

local token = "[WeakAuras: Тестер - Щит [героик] (12)]"
local link = "|HBNplayer::weakauras|h|cFF8800FF[Тестер |r|cFF8800FF- Щит [героик] (12)]|h|r"

local function render(direction, text)
  local factory = FakeUI.NewFactory()
  local content = factory.CreateFrame("Frame", nil, nil)
  local message = { text = text, kind = "user", direction = direction, sentAt = 1000, playerName = "Тестер", channel = "WOW" }
  local bubble = BubbleFrame.CreateBubble(factory, content, message, { paneWidth = 400, showIcon = false, persistentFactory = factory })
  assert(message.text == text)
  return bubble.text:GetText(), bubble.frame._linkHTML
end

return function()
  FlavorCompat.isWrath335 = true
  rawset(_G, "WeakAuras", {})
  rawset(_G, "UnitInParty", nil)
  rawset(_G, "UnitInRaid", nil)
  rawset(_G, "BNGetNumFriends", nil)
  local text, html = render("in", token .. " https://wago.io/test")
  assert(text:sub(1, #link) == link, "expected a clickable WeakAuras share, got " .. text)
  assert(text:find("|Haddon:WhisperMessenger:url:https://wago.io/test|h", 1, true))
  assert(html:IsShown() and html.text == text)
  local calls = 0
  rawset(_G, "SetItemRef", function(id, label)
    assert(id == "BNplayer::weakauras")
    local author, aura = label:match("|HBNplayer::weakauras|h|cFF8800FF%[([^%s]+) |r|cFF8800FF%- (.*)%]|h")
    assert(author == "Тестер" and aura == "Щит [героик] (12)")
    calls = calls + 1
  end)
  local id = html.text:match("|H(.-)|h")
  html.scripts.OnHyperlinkClick(html, id, html.text:match("^(|H.-|h.-|h)"), "LeftButton")
  assert(calls == 1)
  assert(render("in", token) == link, "a share from outside the party should work on click")
  assert(calls == 1, "rendering alone must not request an aura")
  assert(render("out", "a " .. token .. " " .. token) == "a " .. link .. " " .. link)
  assert(render("out", link) == link)
  assert(render("out", "[WeakAuras: Тестер - |cff123456Щит|r [героик] (12)]") == link)
  local malformed = "[WeakAuras: Тестер - |Tbad|t]"
  assert(render("out", malformed) == malformed)
  rawset(_G, "WeakAuras", nil)
  assert(render("out", token) == token)
end
