local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local UrlFormatter = ns.UIHyperlinksUrlFormatter or require("WhisperMessenger.UI.Hyperlinks.UrlFormatter")
local CombatItemRef = ns.UIHyperlinksCombatItemRef or require("WhisperMessenger.UI.Hyperlinks.CombatItemRef")
local FlavorCompat = ns.FlavorCompat or require("WhisperMessenger.Core.FlavorCompat")
local PlayerLinkCodec = ns.UIHyperlinksPlayerLinkCodec or require("WhisperMessenger.UI.Hyperlinks.PlayerLinkCodec")

local LinkClicks = {}

local INLINE_LINK_TEMPLATE = "InlineHyperlinkFrameTemplate"
local CURSOR_MENU = { atCursor = true }

-- SetScript raises on a widget type the client has no such script for: on
-- 3.3.5a a plain frame, button or font string has no hyperlink scripts at all.
-- A link such a surface cannot report is not an error; it just stays inert.
local function setScriptIfSupported(widget, scriptName, handler)
  if widget == nil or type(widget.SetScript) ~= "function" then
    return false
  end
  return (pcall(widget.SetScript, widget, scriptName, handler)) == true
end

LinkClicks.SetScriptIfSupported = setScriptIfSupported

-- Template for a frame that shows links. With InlineHyperlinkFrameTemplate
-- the game runs its own secure click handler; flavors without it get
-- extraTemplate alone (may be nil). The second value says which one it is.
function LinkClicks.LinkFrameTemplate(extraTemplate)
  if not FlavorCompat.HasTemplate(INLINE_LINK_TEMPLATE) then
    return extraTemplate, false
  end
  if extraTemplate == nil then
    return INLINE_LINK_TEMPLATE, true
  end
  return extraTemplate .. ", " .. INLINE_LINK_TEMPLATE, true
end

-- Builds a link frame with LinkFrameTemplate and marks it _wmSecureLinks
-- when it asked for the secure template and the frame has the template's
-- click script. A frame marked secure gets no click script of its own (see
-- BindClick), so one that lost the template would have dead links. The flag
-- is decided once per frame: a pooled frame handed out again may carry our
-- own click script from BindClick, which is not the template's.
function LinkClicks.CreateLinkFrame(factory, frameType, name, parent, extraTemplate)
  local template, usedSecure = LinkClicks.LinkFrameTemplate(extraTemplate)
  local frame = factory.CreateFrame(frameType, name, parent, template)
  if frame._wmSecureLinks == nil then
    frame._wmSecureLinks = usedSecure and frame.GetScript ~= nil and frame:GetScript("OnHyperlinkClick") ~= nil
  end
  return frame
end

local function resolveManualCopy()
  if type(ns.ChatBubbleContextMenuManualCopyClipboard) == "table" then
    return ns.ChatBubbleContextMenuManualCopyClipboard
  end

  if type(require) == "function" then
    local ok, loaded = pcall(require, "WhisperMessenger.UI.ChatBubble.ContextMenu.ManualCopy.Clipboard")
    if ok and type(loaded) == "table" then
      return loaded
    end
  end

  return nil
end

-- Resolved at click time: the contact menu loads after this file.
local function resolveContactMenu()
  if type(ns.ContactsListContextMenu) == "table" then
    return ns.ContactsListContextMenu
  end

  if type(require) == "function" then
    local ok, loaded = pcall(require, "WhisperMessenger.UI.ContactsList.ContextMenu")
    if ok and type(loaded) == "table" then
      return loaded
    end
  end

  return nil
end

local function resolveLinkHooks()
  if type(ns.ComposerLinkHooks) == "table" then
    return ns.ComposerLinkHooks
  end

  if type(require) == "function" then
    local ok, loaded = pcall(require, "WhisperMessenger.UI.Composer.LinkHooks")
    if ok and type(loaded) == "table" then
      return loaded
    end
  end

  return nil
end

local function copyExternalUrl(url)
  -- LaunchURL APIs are protected in addon context and trigger
  -- ADDON_ACTION_FORBIDDEN. Safe fallback is copy-to-clipboard.
  local manualCopy = resolveManualCopy()
  if type(manualCopy) == "table" and type(manualCopy.CopyText) == "function" then
    return manualCopy.CopyText(url) == true
  end

  return false
end

-- Our links carry the player links the addon encodes; the handlers below
-- want the plain ones. Decoding twice is harmless, so every path can call it.
local function decodeLink(link, text)
  link = PlayerLinkCodec.DecodeLink(link)
  if type(text) == "string" then
    text = PlayerLinkCodec.DecodeText(text)
  end
  return link, text
end

-- A shift-clicked player name goes straight into the focused composer.
-- Blizzard's chat handler would also send a /who for it, because none of
-- Blizzard's chat boxes is open while our composer has focus.
local function insertClickedPlayerName(link)
  local linkHooks = resolveLinkHooks()
  return linkHooks ~= nil and linkHooks.InsertClickedPlayerName(link)
end

-- Blizzard's own chat link handler, whichever one this flavor has: the 3.3.5a
-- client has the global ChatFrame_OnHyperlinkShow, later ones the chat frame
-- mixin. Both take (frame, link, text, button). Anything else (third-party
-- addons) is deliberately not consulted: see handleClickFallback.
local function blizzardChatClickHandler()
  local mixin = _G.ChatFrameMixin
  if type(mixin) == "table" and type(mixin.OnHyperlinkClick) == "function" then
    return mixin.OnHyperlinkClick
  end
  if type(_G.ChatFrame_OnHyperlinkShow) == "function" then
    return _G.ChatFrame_OnHyperlinkShow
  end
  return nil
end

local function chatLinkTarget(sourceFrame)
  if type(sourceFrame) == "table" then
    return sourceFrame
  end
  return _G.DEFAULT_CHAT_FRAME
end

local function isPlayerLink(link)
  return type(link) == "string" and string.match(link, "^player%a*:") ~= nil
end

-- Last resort for links the game's chat handler cannot take. Player links stay
-- out of the global SetItemRef: DBM-Core and Leatrix Plus replace it, and
-- Leatrix turns an alt+click on a player name into InviteUnit, a protected call
-- that is blocked in combat and blamed on the addon whose frame started it.
-- Our player clicks go to the chat handler above or nowhere.
local function handleClickFallback(link, text, button, sourceFrame)
  local handler = blizzardChatClickHandler()
  if handler ~= nil then
    handler(chatLinkTarget(sourceFrame), link, text, button)
    return true
  end

  if isPlayerLink(link) then
    return false
  end

  if type(_G.SetItemRef) == "function" then
    _G.SetItemRef(link, text, button, sourceFrame)
    return true
  end

  return false
end

function LinkClicks.HandleClick(link, text, button, sourceFrame)
  local externalUrl = UrlFormatter.ExtractExternalUrlFromLink(link)
  if externalUrl ~= nil then
    return copyExternalUrl(externalUrl)
  end

  link, text = decodeLink(link, text)
  if insertClickedPlayerName(link) then
    return true
  end

  return handleClickFallback(link, text, button, sourceFrame)
end

-- On Forever with the gamepad UI on a right-clicked player name opens WM's
-- own contact menu: Blizzard's chat-frame handler would open a Blizzard menu,
-- which taints from addon code there. The link is player:name:lineID:chatType:chatTarget, and a
-- name may hold spaces. The menu opens at the cursor: the frame can be a
-- whole transcript, far taller than the name. Returns true when the menu
-- took the click.
local function openContactMenu(frame, link, button)
  if not FlavorCompat.UsesOwnMenus() or button ~= "RightButton" or type(link) ~= "string" then
    return false
  end
  local name, lineID, chatType = string.match(link, "^player:([^:]+):?([^:]*):?([^:]*)")
  if name == nil then
    return false
  end
  local contactMenu = resolveContactMenu()
  if contactMenu == nil or type(contactMenu.Open) ~= "function" then
    return false
  end

  local keepsChatType = chatType ~= "" and chatType ~= "WHISPER"
  local item = {
    channel = "WOW",
    displayName = name,
    lineID = tonumber(lineID),
    chatType = keepsChatType and chatType or nil,
  }
  contactMenu.Open(item, frame, nil, nil, nil, CURSOR_MENU)
  return true
end

-- Our own frame's click script (see BindClick).
local function routeClick(frame, link, text, button)
  link, text = decodeLink(link, text)
  if insertClickedPlayerName(link) then
    return
  end

  if CombatItemRef.TryPin(link) then
    return
  end

  if openContactMenu(frame, link, button) then
    return
  end

  -- Our URL links are an addon: link: 3.3.5a's SetItemRef has no branch for
  -- that type and falls through to ItemRefTooltip:SetHyperlink, which throws
  -- "Unknown link type". They only need the copy popup, so they never reach
  -- Blizzard's chat handler.
  local externalUrl = UrlFormatter.ExtractExternalUrlFromLink(link)
  if externalUrl ~= nil then
    copyExternalUrl(externalUrl)
    return
  end

  local chatClickHandler = blizzardChatClickHandler()
  if chatClickHandler == nil then
    LinkClicks.HandleClick(link, text, button, frame)
    return
  end

  chatClickHandler(frame, link, text, button)
end

-- After the template's own click (Blizzard code calling SetItemRef), handles
-- what SetItemRef skips: our encoded player links (it ignores addon links) and
-- URL links. Every other link was already handled by the template.
local function afterSecureClick(frame, link, text, button)
  if PlayerLinkCodec.IsEncoded(link) then
    routeClick(frame, link, text, button)
    return
  end

  local externalUrl = UrlFormatter.ExtractExternalUrlFromLink(link)
  if externalUrl ~= nil then
    copyExternalUrl(externalUrl)
  end
end

local function onSecureLinkClick(self, link, text, button)
  local routed, err = pcall(afterSecureClick, self, link, text, button)
  if self._wmOnLinkClick then
    self._wmOnLinkClick()
  end
  if not routed then
    error(err, 0)
  end
end

-- Link clicks on frame. onLinkClick runs once after every click, even when
-- our routing throws (the error is rethrown after it, so it still surfaces).
-- On a secure frame it runs from a post-hook, so it may not run at all when
-- the template's own handler (Blizzard's SetItemRef) throws first.
--
-- A frame with the secure template (_wmSecureLinks) keeps the template's own
-- click script, so a click opens Blizzard windows untainted. BindClick only
-- post-hooks it (once per frame; a rebind swaps the callback) for encoded
-- player links and URL links, see afterSecureClick.
--
-- Any other frame gets an addon click script, so the click runs tainted
-- whatever it calls, even Blizzard's own chat-frame click handler (a plain
-- item click in combat then made ShowUIPanel print "Interface action
-- failed"). Clicks go to that handler, except a shift-clicked player name for
-- the focused composer, a plain tooltip-link click in combat (CombatItemRef)
-- and, on Forever with the gamepad UI on, a right-clicked player name
-- (openContactMenu). Without the handler, the click goes through HandleClick.
function LinkClicks.BindClick(frame, onLinkClick)
  if frame._wmSecureLinks then
    frame._wmOnLinkClick = onLinkClick
    if not frame._wmSecureClickHooked then
      frame:HookScript("OnHyperlinkClick", onSecureLinkClick)
      frame._wmSecureClickHooked = true
    end
    return
  end

  setScriptIfSupported(frame, "OnHyperlinkClick", function(self, link, text, button)
    local routed, err = pcall(routeClick, self, link, text, button)
    if onLinkClick then
      onLinkClick()
    end
    if not routed then
      error(err, 0)
    end
  end)
end

ns.UIHyperlinksLinkClicks = LinkClicks
return LinkClicks
