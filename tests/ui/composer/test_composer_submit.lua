local ComposerSubmit = require("WhisperMessenger.UI.Composer.ComposerSubmit")

local function build(options)
  options = options or {}
  local calls = { sent = 0, cleared = 0, drafts = {}, afterClear = 0 }
  local input = { text = options.text or "hello" }
  function input:GetText()
    return self.text
  end
  function input:SetText(text)
    self.text = text
  end
  local submit = ComposerSubmit.Create({
    input = input,
    replies = {
      current = function()
        return nil
      end,
      clear = function()
        calls.cleared = calls.cleared + 1
      end,
    },
    limit = { remember = function() end },
    sendFocus = { afterSend = function() end },
    selectedContact = { conversationKey = "me::WOW::a", displayName = "A", channel = "WOW" },
    onSend = function()
      calls.sent = calls.sent + 1
      return options.accepted
    end,
    onDraftChanged = function(key, text)
      calls.drafts[#calls.drafts + 1] = { key = key, text = text }
    end,
    isDisabled = function()
      return options.disabled == true
    end,
    afterClear = function()
      calls.afterClear = calls.afterClear + 1
    end,
  })
  return submit, input, calls
end

return function()
  do
    local text = "  |cFFFF0000 |r|cffffffff|r  "
    local submit, input, calls = build({ text = text })
    submit()
    assert(calls.sent == 0 and input.text == text and #calls.drafts == 0, "empty colors must not send or clear the draft")
  end

  do
    for _, text in ipairs({ "||", "|cffff0000Привет|r", "|Hquest:5:80|h[Задание]|h", "|Ticon:16|t" }) do
      local submit, _, calls = build({ text = text })
      submit()
      assert(calls.sent == 1, "visible content must be sent: " .. text)
    end
  end

  -- test_disabled_composer_sends_nothing
  do
    local submit, input, calls = build({ disabled = true })
    submit()
    assert(calls.sent == 0, "a disabled composer sends nothing")
    assert(input.text == "hello", "and keeps the text")
  end

  -- test_empty_text_sends_nothing
  do
    local submit, _, calls = build({ text = "" })
    submit()
    assert(calls.sent == 0, "empty text sends nothing")
  end

  do
    local text = " \t  "
    local submit, input, calls = build({ text = text })
    submit()
    assert(calls.sent == 0, "whitespace alone must not trigger a send")
    assert(input.text == text and #calls.drafts == 0, "the current draft must be untouched")
    assert(calls.cleared == 0 and calls.afterClear == 0, "the reply and input must stay intact")
  end

  -- test_accepted_send_clears_and_reports
  do
    local submit, input, calls = build()
    submit()
    assert(calls.sent == 1, "the message goes out")
    assert(input.text == "", "the input empties")
    assert(#calls.drafts == 1 and calls.drafts[1].text == "", "the draft empties")
    assert(calls.afterClear == 1, "afterClear runs once, got " .. calls.afterClear)
  end

  -- test_refused_send_keeps_the_text
  do
    local submit, input, calls = build({ accepted = false })
    submit()
    assert(calls.sent == 1, "the send was tried")
    assert(input.text == "hello", "refused text stays")
    assert(calls.afterClear == 0, "nothing cleared")
  end

  print("PASS: test_composer_submit")
end
