local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")
local LegacyTimer = ns.LegacyCompatTimer or require("WhisperMessenger.Core.LegacyCompat.Timer")
local EditBoxInterop = ns.BootstrapAutoOpenEditBoxInterop or require("WhisperMessenger.Core.Bootstrap.AutoOpenCoordinator.EditBoxInterop")

local DirectHooks = {}

-- Shared predicate used by both DirectHooks and Poller.
-- Explicit whisper actions (/w, right-click whisper, or a typed whisper draft in
-- the default chat) still flow through this intercept path. AutoOpenHooks then
-- decides whether that action should open the messenger based on settings and
-- current window visibility.
function DirectHooks.shouldInterceptHook(runtime, deps)
  if deps.isSuspended() then
    return false
  end

  -- If the messenger is in a "soft" lock (competitive content or encounter),
  -- don't intercept new whisper intents so the default Blizzard chat handles
  -- them instead. This ensures the user can always communicate even when
  -- the addon is paused.
  local isCompetitive = runtime.isCompetitiveContent()
  local isVisible = deps.isWindowVisible and deps.isWindowVisible() or false

  if isCompetitive then
    return false
  end

  if deps.isInCombat and deps.isInCombat() then
    -- Combat still blocks a cold-open of the messenger, but if it's already
    -- visible the user is actively using it — keep routing so typing doesn't
    -- land in the default chat instead.
    if isVisible then
      return true
    end
    return false
  end
  return true
end

local function queuedWhisper(editBox, target)
  local command = _G["SLASH_WHISPER1"]
  return editBox.setText == 1 and type(command) == "string" and editBox.text == command .. " " .. target .. " "
end

function DirectHooks.Install(runtime, hooks, deps)
  local pending
  local function cancelClose(editBox)
    if pending and pending.box == editBox then
      pending = nil
    end
  end

  local function handleWhisperHook(target)
    if not DirectHooks.shouldInterceptHook(runtime, deps) or type(target) ~= "string" or target == "" then
      return
    end

    local editBox, index = EditBoxInterop.findFocusedEditBox(deps)
    if editBox then
      if deps.isInCombat and deps.isInCombat() then
        EditBoxInterop.markCombatDraft(editBox)
      end
      if EditBoxInterop.shouldPreserveCombatDraft(editBox) then
        return
      end
    end

    local focused = editBox ~= nil
    local legacyChat = FlavorCompat.UsesLegacyChat()
    if legacyChat and not focused then
      for i = 1, deps.getNumChatWindows() do
        local box = deps.getEditBox(i)
        if box and queuedWhisper(box, target) then
          editBox, index = box, i
          break
        end
      end
    end
    if not hooks.onSendTell(target, true) or not editBox then
      return
    end

    local request = { box = editBox, key = runtime.activeConversationKey }
    pending = request
    LegacyTimer.AfterOn(_G.C_Timer, 0, function()
      if pending ~= request then
        return
      end
      pending = nil
      if not DirectHooks.shouldInterceptHook(runtime, deps) or deps.getEditBox(index) ~= editBox then
        return
      end
      if legacyChat and editBox.setText == 1 then
        if not queuedWhisper(editBox, target) then
          return
        end
        editBox.setText = 0
      end
      if not focused or runtime.activeConversationKey ~= request.key then
        return
      end
      if legacyChat then
        local recipient = EditBoxInterop.readEditBoxState(editBox, "tellTarget")
        if recipient and recipient ~= target then
          return
        end
      end
      EditBoxInterop.closeEditBox(runtime, editBox, deps.deactivateChat)
    end)
  end

  if type(_G.hooksecurefunc) == "function" and type(_G.ChatFrame_SendTell) == "function" then
    pcall(_G.hooksecurefunc, "ChatFrame_SendTell", handleWhisperHook)
  end
  return cancelClose
end

ns.BootstrapAutoOpenDirectHooks = DirectHooks
return DirectHooks
