local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Localization = ns.Localization or require("WhisperMessenger.Locale.Localization")

-- Game popup asking to reload the interface now. Reload UI runs onAccept,
-- then reloads; Cancel runs onCancel.
local ReloadPrompt = {}

ReloadPrompt.DIALOG = "WHISPER_MESSENGER_RELOAD_UI"

local REALM_CHOICE = "WHISPER_MESSENGER_REALM_CHOICE"
local REALM_DELETE = "WHISPER_MESSENGER_REALM_DELETE"

function ReloadPrompt.ShowRealmChoice(realm, count, decide)
  if type(_G.StaticPopup_Show) ~= "function" or type(_G.StaticPopupDialogs) ~= "table" then
    return false
  end
  local text = Localization.Text
  local prompt = text("Old chats without a known realm: %d. Move all of them to %s? Choose Later to decide at your next login.")
  _G.StaticPopupDialogs[REALM_DELETE] = {
    text = "WhisperMessenger\n" .. string.format(text("Permanently delete %d unassigned chats? This cannot be undone."), count),
    button1 = text("Delete"),
    button2 = text("Cancel"),
    OnAccept = function()
      decide(false)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
  }
  _G.StaticPopupDialogs[REALM_CHOICE] = {
    text = "WhisperMessenger\n" .. string.format(prompt, count, realm),
    button1 = text("Move here"),
    button2 = text("Later"),
    button3 = text("Delete"),
    OnAccept = function()
      decide(true)
    end,
    OnAlt = function()
      _G.StaticPopup_Show(REALM_DELETE)
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
  }
  return _G.StaticPopup_Show(REALM_CHOICE) ~= nil
end

function ReloadPrompt.Show(text, onCancel, onAccept)
  if type(_G.StaticPopup_Show) ~= "function" then
    if onCancel then
      onCancel()
    end
    return
  end
  -- Never reassign the live StaticPopupDialogs table (taint); create it only in test stubs.
  if _G.StaticPopupDialogs == nil then
    _G.StaticPopupDialogs = {}
  end
  _G.StaticPopupDialogs[ReloadPrompt.DIALOG] = {
    text = text,
    -- The game's own localized labels.
    button1 = rawget(_G, "RELOADUI") or "Reload UI",
    button2 = rawget(_G, "CANCEL") or Localization.Text("Cancel"),
    OnAccept = function()
      if onAccept then
        onAccept()
      end
      if type(_G.ReloadUI) == "function" then
        _G.ReloadUI()
      end
    end,
    -- Showing the prompt again while it is up cancels the visible one with
    -- reason "override"; that is not the player's Cancel.
    noCancelOnReuse = true,
    OnCancel = function(_dialog, _data, reason)
      if onCancel and reason ~= "override" then
        onCancel()
      end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
  }
  _G.StaticPopup_Show(ReloadPrompt.DIALOG)
end

function ReloadPrompt.Hide()
  if type(_G.StaticPopup_Hide) == "function" then
    _G.StaticPopup_Hide(ReloadPrompt.DIALOG)
  end
end

ns.ReloadPrompt = ReloadPrompt
return ReloadPrompt
