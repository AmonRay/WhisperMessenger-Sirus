local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local SlashCommand = ns.ComposerSlashCommand or require("WhisperMessenger.UI.Composer.SlashCommand")
local PlainText = ns.PlainText or require("WhisperMessenger.Util.PlainText")

-- Sending what the player typed: a slash command runs through the chat box,
-- anything else goes out as a whisper, and the composer clears on success.
local ComposerSubmit = {}

-- parts: input, replies, limit, sendFocus, selectedContact, onSend,
-- onDraftChanged, isDisabled(), afterClear() (runs once the input is cleared,
-- since SetText alone may not fire OnTextChanged).
-- Returns submit(), which sends the composer's text, and sendText(text),
-- which sends a given line (a quick reply) and leaves the draft alone.
function ComposerSubmit.Create(parts)
  local input, selectedContact = parts.input, parts.selectedContact

  local function clearAfterSend(keepFocus)
    if not keepFocus then
      parts.replies.clear()
    end
    input:SetText("")
    parts.limit.remember()
    if parts.onDraftChanged then
      parts.onDraftChanged(selectedContact.conversationKey, "")
    end
    if not keepFocus then
      parts.sendFocus.afterSend()
    end
    parts.afterClear()
  end

  local function sendText(text)
    if parts.isDisabled() then
      return false
    end
    if not PlainText.HasContent(text) then
      return false
    end

    local accepted = parts.onSend({
      conversationKey = selectedContact.conversationKey,
      target = selectedContact.displayName,
      displayName = selectedContact.displayName,
      channel = selectedContact.channel,
      bnetAccountID = selectedContact.bnetAccountID,
      conversationID = selectedContact.conversationID,
      guid = selectedContact.guid,
      gameAccountName = selectedContact.gameAccountName,
      text = text,
      replyTo = parts.replies.current(),
    })

    return accepted ~= false
  end

  return function()
    if parts.isDisabled() then
      return
    end

    local text = input.GetText and input:GetText() or input.text
    if text == nil or text == "" then
      return
    end

    -- A slash command never goes out as a whisper; with no chat box to run it, the text stays put.
    local command = SlashCommand.Parse(text)
    if command ~= nil then
      local ran, keepFocus = SlashCommand.Run(command)
      if ran then
        clearAfterSend(keepFocus)
      end
      return
    end

    if sendText(text) then
      clearAfterSend()
    end
  end,
    sendText
end

ns.ComposerSubmit = ComposerSubmit
return ComposerSubmit
