local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- A protected command (/use, /target, /cast, ...) is the exception: run from
-- addon code the game blocks it (ADDON_ACTION_FORBIDDEN). On retail and the
-- later Classic clients the player's Enter on a box addon code prefilled is
-- blocked too, so the command goes to the copy dialog for the player to paste
-- into chat. The Sirus 3.3.5a client still runs that Enter, so it keeps the
-- chat hand-off instead of a copy dialog for every command.
local ChatPrefill = ns.ChatPrefill or require("WhisperMessenger.Util.ChatPrefill")
local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")
-- stylua: ignore start
local PopupUI = ns.ChatBubbleContextMenuManualCopyPopupUI or require("WhisperMessenger.UI.ChatBubble.ContextMenu.ManualCopy.PopupUI")
-- stylua: ignore end

local SlashCommand = {}

local COMMAND_PROMPT = "Press Ctrl+C to copy the command, then paste it into chat."

-- The command with leading spaces dropped, or nil when text is not a command.
function SlashCommand.Parse(text)
  if type(text) ~= "string" then
    return nil
  end
  return string.match(text, "^%s*(/.*)$")
end

local function registeredHandler(key)
  local cached = _G.hash_SlashCmdList and _G.hash_SlashCmdList[key]
  if type(cached) == "function" then
    return cached
  end
  for name, run in pairs(_G.SlashCmdList or {}) do
    local prefix = "SLASH_" .. name
    local i = 1
    while type(_G[prefix .. i]) == "string" do
      if string.upper(_G[prefix .. i]) == key and type(run) == "function" then
        return run
      end
      i = i + 1
    end
  end
end

-- Chat lockdown or competitive content (isCompetitive covers both): writing
-- Blizzard's edit box from addon code then taints its reply state until
-- /reload, so the command must not run.
-- Looked up at call time: RestrictedActions loads later in the TOC.
local function isRestricted()
  local RestrictedActions = ns.BootstrapRestrictedActions or require("WhisperMessenger.Core.Bootstrap.RestrictedActions")
  return RestrictedActions.New().isCompetitive()
end

-- Runs the command, or shows a protected one in the copy dialog; false when
-- the game's chat box or the copy dialog is unavailable, or chat is restricted.
function SlashCommand.Run(command)
  if isRestricted() then
    return false
  end
  local protected = ChatPrefill.IsProtectedCommand(command)
  if protected and FlavorCompat.isWrath335 ~= true then
    return PopupUI.ShowManualCopyDialog(command, { prompt = COMMAND_PROMPT }) == true
  end
  local editBox = _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.editBox
  local name, args = string.match(command, "^(/%S+)%s*(.-)%s*$")
  if name and not protected then
    local key = string.upper(name)
    local run = registeredHandler(key)
    if not run and key == "/VA" then
      run = registeredHandler("/WA")
    end
    if run then
      run(args, editBox)
      return true, true
    end
  end
  local handler = editBox and editBox.GetScript and editBox:GetScript("OnEnterPressed")
  if type(handler) ~= "function" or type(editBox.SetText) ~= "function" then
    return false
  end
  editBox:SetText(command)
  handler(editBox)
  return true
end

ns.ComposerSlashCommand = SlashCommand
return SlashCommand
