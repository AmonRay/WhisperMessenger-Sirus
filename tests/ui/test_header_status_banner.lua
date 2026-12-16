local Availability = require("WhisperMessenger.Transport.Availability")
local ConversationPane = require("WhisperMessenger.UI.ConversationPane")
local FakeUI = require("tests.helpers.fake_ui")
local StatusLine = require("WhisperMessenger.UI.ConversationPane.StatusLine")

return function()
  -- The header detail line shows the human-readable availability label.
  local factory = FakeUI.NewFactory()
  local parent = factory.CreateFrame("Frame", "Parent", nil)
  parent:SetSize(600, 420)

  local contact = {
    displayName = "Arthas",
    className = "Hunter",
    channel = "WOW",
  }
  local conversation = { messages = {} }
  local pane = ConversationPane.Create(factory, parent, contact, conversation)

  local function detailFor(status)
    ConversationPane.Refresh(pane, contact, conversation, status)
    return pane.headerStatusDetail and pane.headerStatusDetail:GetText() or ""
  end

  -- WrongFaction should display as "Wrong Faction", not "WrongFaction"
  local expected = StatusLine.AVAILABILITY_DISPLAY["WrongFaction"].label
  local bannerText = detailFor(Availability.FromStatus("WrongFaction"))
  assert(bannerText == expected, "status detail should show '" .. expected .. "', got: '" .. bannerText .. "'")

  -- Offline should display as "Offline"
  bannerText = detailFor(Availability.FromStatus("Offline"))
  assert(bannerText == "Offline", "status detail should show 'Offline', got: '" .. bannerText .. "'")

  -- CanWhisper should display as "Online"
  bannerText = detailFor(Availability.FromStatus("CanWhisper"))
  assert(bannerText == "Online", "status detail should show 'Online', got: '" .. bannerText .. "'")

  -- nil status should clear the detail
  bannerText = detailFor(nil)
  assert(bannerText == "", "status detail should be empty for nil status, got: '" .. bannerText .. "'")
  -- test_header_status_ellipsizes_when_narrow_and_restores_when_wide
  do
    local contact = {
      channel = "BN",
      bnetAccountID = 42,
      displayName = "LongBattleTag#1234",
      name = "Tyrande",
      realmName = "Moon Guard",
      className = "Demon Hunter",
      factionName = "Alliance",
    }
    local conversation = { messages = {} }
    local status = Availability.FromStatus("CanWhisper")
    local fullStatus = "Tyrande-Moon Guard  -  Demon Hunter  -  Alliance"
    local fullDetail = "Online"
    local narrowPrefix = "Tyrande-Moon Guard  -  Demon H"
    local responsivePane = ConversationPane.Create(factory, parent, contact, conversation)

    ConversationPane.Refresh(responsivePane, contact, conversation, status)
    ConversationPane.Relayout(responsivePane, 299, 420)

    local statusLabel = responsivePane.headerStatus
    local detailLabel = responsivePane.headerStatusDetail
    assert(statusLabel.justifyH == "LEFT", "narrow status should be explicitly left justified, got: " .. tostring(statusLabel.justifyH))
    assert(
      string.sub(statusLabel:GetText(), 1, #narrowPrefix) == narrowPrefix,
      "narrow status should retain availability and class prefix, got: " .. statusLabel:GetText()
    )
    assert(string.sub(statusLabel:GetText(), -3) == "...", "narrow status should end in ellipsis, got: " .. statusLabel:GetText())
    assert(statusLabel.wordWrap == false, "narrow status should not wrap")
    assert(statusLabel.maxLines == 1, "narrow status should remain on one line")
    assert(statusLabel:GetStringWidth() <= statusLabel:GetWidth(), "narrow status width should not exceed its label width")

    -- Detail line (availability label) fits within the narrow width without truncation here
    assert(detailLabel:IsShown() == true, "detail line should show the availability info")
    assert(detailLabel:GetText() == fullDetail, "narrow detail should show availability label, got: " .. detailLabel:GetText())

    ConversationPane.Relayout(responsivePane, 900, 420)
    assert(statusLabel:GetText() == fullStatus, "wide relayout should restore the full status without refresh, got: " .. statusLabel:GetText())
    assert(detailLabel:GetText() == fullDetail, "wide relayout should keep the full detail text, got: " .. detailLabel:GetText())
  end
end
