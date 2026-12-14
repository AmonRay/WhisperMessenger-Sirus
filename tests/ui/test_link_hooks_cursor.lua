local LinkHooksEnv = require("tests.helpers.link_hooks_env")

return function()
  local env = LinkHooksEnv.New({
    chatFrameUtil = false,
    globalInsertLink = function(link)
      local active = _G.ChatEdit_GetActiveWindow()
      if active then
        active:Insert(" " .. link)
        return true
      end
      return false
    end,
  })
  local input = env.NewInput(function(self, value)
    if self.ignoreInsert then
      return
    end
    self.text = self.text:sub(1, self.cursor) .. value .. self.text:sub(self.cursor + 1)
    self.cursor = self.cursor + #value
  end)
  input.focused = true
  function input:GetText()
    return self.text
  end
  function input:GetCursorPosition()
    return self.cursor
  end
  function input:SetText(value)
    self.text = value
    self.cursor = #value
  end
  function input:SetCursorPosition(cursor)
    self.cursor = cursor
  end
  env.LinkHooks.RegisterInput(input)
  for _, link in ipairs({ "|Hitem:6948|h[Камень]|h", "|Hspell:123|h[Щит]|h", "Player-Realm" }) do
    env.Reset()
    input.text = "Вот ссылка"
    input.cursor = #"Вот"
    _G.ChatEdit_InsertLink(link)
    assert(input.text == "Вот " .. link .. " ссылка", "the native insertion must land once at the cursor: " .. input.text)
  end
  env.Reset()
  input.text = "Вот ссылка"
  input.cursor = #"Вот"
  _G.ChatEdit_InsertLink("[Квест (1)]")
  local first = "Вот |cffffff00|Hquest:1:0|h[Квест]|h|r"
  assert(input.text == first .. " ссылка" and input.cursor == #first, "replace only the quest text before the cursor")
  env.Reset()
  input.text = "Вот  ссылка"
  input.cursor = #"Вот "
  input.ignoreInsert = true
  local item = "|Hitem:6948|h[Камень]|h"
  _G.ChatEdit_InsertLink(item)
  assert(input.text == "Вот " .. item .. " ссылка" and input.cursor == #"Вот " + #item, "fallback respects the cursor")
  env.Restore()
end
