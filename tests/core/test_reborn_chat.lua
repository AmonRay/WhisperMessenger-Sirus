local FlavorCompat = require("WhisperMessenger.Core.FlavorCompat")
local DirectHooks = require("WhisperMessenger.Core.Bootstrap.AutoOpenCoordinator.DirectHooks")

return function()
  FlavorCompat.isMoP548 = true
  local hook, nextFrame
  rawset(_G, "SLASH_WHISPER1", "/cw")
  rawset(_G, "ChatFrame_SendTell", function() end)
  rawset(_G, "hooksecurefunc", function(name, fn)
    if name == "ChatFrame_SendTell" then
      hook = fn
    end
  end)
  _G.C_Timer = {
    After = function(_delay, fn)
      nextFrame = fn
    end,
  }
  local box = { setText = 1, text = "/cw Jaina " }
  local function no()
    return false
  end
  DirectHooks.Install({ isCompetitiveContent = no }, {
    onSendTell = function()
      return true
    end,
  }, {
    isSuspended = no,
    getNumChatWindows = function()
      return 1
    end,
    getEditBox = function()
      return box
    end,
  })
  hook("Jaina")
  if nextFrame then
    nextFrame()
  end
  assert(box.setText == 0, "queued /cw must not overwrite the messenger draft")
end
