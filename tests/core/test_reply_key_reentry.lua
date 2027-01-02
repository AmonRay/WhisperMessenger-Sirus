local Binder = require("WhisperMessenger.Core.Bootstrap.ReplyKeyBinder")

return function()
  local binder
  local settings = { hideFromDefaultChat = true }
  local sets, clears = 0, 0
  binder = Binder.New({
    getSettings = function()
      return settings
    end,
    createFrame = function()
      return {}
    end,
    getBindingKey = function()
      return "R"
    end,
    setOverrideBindingClick = function()
      sets = sets + 1
      if sets < 5 then
        binder.sync()
      end
    end,
    clearOverrideBindings = function()
      clears = clears + 1
      if clears < 5 then
        binder.sync()
      end
    end,
  })
  binder.sync()
  assert(sets == 1, "synchronous UPDATE_BINDINGS repeated the override")
  settings.hideFromDefaultChat = false
  binder.sync()
  assert(clears == 1, "synchronous UPDATE_BINDINGS repeated the clear")
end
