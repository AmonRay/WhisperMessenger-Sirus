local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local ScrollView = ns.ScrollView or require("WhisperMessenger.UI.ScrollView")
local UIHelpers = ns.UIHelpers or require("WhisperMessenger.UI.Helpers")
local Hyperlinks = ns.UIHyperlinks or require("WhisperMessenger.UI.Hyperlinks")
local Virtualization = ns.ConversationPaneTranscriptVirtualization or require("WhisperMessenger.UI.ConversationPane.TranscriptVirtualization")
local MessageReplies = ns.MessageReplies or require("WhisperMessenger.Model.MessageReplies")
local TranscriptRows = ns.ConversationPaneTranscriptRows or require("WhisperMessenger.UI.ConversationPane.TranscriptRows")
local RestrictedEmojis = ns.RestrictedEmojis or require("WhisperMessenger.Model.RestrictedEmojis")
local LegacyTimer = ns.LegacyCompatTimer or require("WhisperMessenger.Core.LegacyCompat.Timer")
local sizeValue = UIHelpers.sizeValue

local TranscriptView = {}

local TRANSCRIPT_LINE_HEIGHT = 16
local PENDING_RENDER_ATTEMPTS = 8
TranscriptView.TRANSCRIPT_SCROLL_STEP = 24
-- Render option that re-lays-out every bubble. Shared, never mutated.
TranscriptView.FORCE_RENDER = { force = true }

-- True when the transcript is scrolled to (within 1px of) its end.
function TranscriptView.IsAtEnd(transcript)
  local range = ScrollView.GetRange(transcript)
  return range <= 0 or ScrollView.GetOffset(transcript) >= range - 1
end

local function formatMessage(message)
  local body = Hyperlinks.FormatTextForDisplay(message and message.text or "", RestrictedEmojis.SenderOf(message))

  if message.kind == "system" then
    return "[System] " .. body
  end
  if message.direction == "out" then
    return "You: " .. body
  end
  return body
end

local function legacyMessage(message)
  local body = message and message.text or ""
  if message.kind == "system" then
    return "[System] " .. body
  end
  if message.direction == "out" then
    return "You: " .. body
  end
  return body
end

local function transcriptContentHeight(transcript)
  if transcript.text and type(transcript.text.GetStringHeight) == "function" then
    local measuredHeight = transcript.text:GetStringHeight()
    if type(measuredHeight) == "number" and measuredHeight > 0 then
      return measuredHeight
    end
  end
  return math.max(#(transcript.lines or {}), 1) * TRANSCRIPT_LINE_HEIGHT
end

local function pointValue(target, fallback)
  if target and target.point ~= nil then
    return target.point
  end
  if target and type(target.GetPoint) == "function" then
    local point, relativeTo, relativePoint, offsetX, offsetY = target:GetPoint(1)
    if point ~= nil then
      return { point, relativeTo, relativePoint, offsetX, offsetY }
    end
  end
  return fallback
end

local function updateTranscriptLayout(transcript, snapToEnd)
  local scrollFrame = transcript.scrollFrame or transcript
  local appliedWidth

  for _ = 1, 3 do
    local transcriptWidth = sizeValue(scrollFrame, "GetWidth", "width", 0)
    if transcript.text and transcript.text.SetWidth and transcriptWidth ~= appliedWidth then
      transcript.text:SetWidth(transcriptWidth)
      appliedWidth = transcriptWidth
    end
    ScrollView.RefreshMetrics(transcript, transcriptContentHeight(transcript), snapToEnd == true)
    local settledWidth = sizeValue(scrollFrame, "GetWidth", "width", transcriptWidth)
    if transcript.text == nil or transcript.text.SetWidth == nil or settledWidth == appliedWidth then
      break
    end
  end

  transcript.point = pointValue(scrollFrame, transcript.point)
  transcript.width = sizeValue(scrollFrame, "GetWidth", "width", transcript.width or 0)
  transcript.height = sizeValue(scrollFrame, "GetHeight", "height", transcript.height or 0)
end

local function updateLines(transcript, messages, useHyperlinks)
  local lines = transcript.lines
  if lines == nil then
    lines = {}
    transcript.lines = lines
  end
  for index, message in ipairs(messages) do
    if useHyperlinks then
      lines[index] = formatMessage(message)
    else
      lines[index] = message.text or ""
    end
  end
  for index = #messages + 1, #lines do
    lines[index] = nil
  end
  return lines
end

-- A chat can be rendered before 3.3.5a has given its scroll frame a real
-- width (the pane opens or a contact is picked mid-layout). Such a render is
-- deferred; retry for a few frames so the history appears on its own instead
-- of waiting for the first wheel or scrollbar event.
local function schedulePendingRender(transcript)
  if transcript._renderRetryPending then
    return
  end
  local function attempt(remaining)
    if transcript._renderPendingWidth ~= true then
      transcript._renderRetryPending = nil
      return
    end
    local scrollFrame = transcript.scrollFrame
    if scrollFrame and scrollFrame.GetWidth and scrollFrame:GetWidth() > 0 then
      transcript._renderRetryPending = nil
      TranscriptView.RenderTranscript(transcript, transcript._allMessages)
      return
    end
    if remaining <= 0 then
      transcript._renderRetryPending = nil
      return
    end
    LegacyTimer.AfterOn(_G.C_Timer, 0, function()
      attempt(remaining - 1)
    end)
  end
  transcript._renderRetryPending = true
  LegacyTimer.AfterOn(_G.C_Timer, 0, function()
    attempt(PENDING_RENDER_ATTEMPTS)
  end)
end

-- 3.3.5a can reject SetVerticalScroll until the native scroll child rect has
-- settled, leaving the bubbles bound near the bottom while the view still
-- shows offset 0 (an empty pane above existing history). One refresh on the
-- next frame rebinds whatever offset the client actually kept.
local function scheduleViewportRefresh(transcript)
  if transcript._viewportRefreshPending then
    return
  end
  transcript._viewportRefreshPending = true
  LegacyTimer.AfterOn(_G.C_Timer, 0, function()
    transcript._viewportRefreshPending = nil
    TranscriptView.RefreshViewport(transcript)
  end)
end

local function updateVisibleLegacyText(transcript)
  if transcript.text == nil then
    return
  end
  local firstIndex = transcript._virtualFirstIndex
  local lastIndex = transcript._virtualLastIndex
  local visibleLines = transcript._visibleLegacyLines
  if visibleLines == nil then
    visibleLines = {}
    transcript._visibleLegacyLines = visibleLines
  end
  local count = 0
  if firstIndex and lastIndex then
    for index = firstIndex, lastIndex do
      count = count + 1
      local line = legacyMessage(transcript._allMessages[index])
      transcript.lines[index] = line
      visibleLines[count] = line
    end
  end
  for index = count + 1, #visibleLines do
    visibleLines[index] = nil
  end
  transcript.text:SetText(table.concat(visibleLines, "\n"))
  if transcript.text.Hide then
    transcript.text:Hide()
  end
end

local function layoutOptions(transcript)
  local options = transcript._virtualLayoutOptions
  if options == nil then
    options = {}
    transcript._virtualLayoutOptions = options
  end
  if transcript._onRevealCensored == nil then
    transcript._onRevealCensored = function()
      TranscriptView.RenderTranscript(transcript, transcript._allMessages)
    end
  end
  options.fallbackClassTag = transcript.fallbackClassTag
  options.senderFallbackClassTag = transcript.senderFallbackClassTag
  local contact = transcript.conversationContact
  options.conversationChannel = contact and contact.channel or nil
  options.conversationDisplayName = contact and contact.displayName or nil
  options.unreadDividerMessage = transcript.unreadDividerMessage
  options.onRevealCensored = transcript._onRevealCensored
  options.onReact = transcript.onReact
  options.canReact = transcript.canReact
  options.chatLocked = transcript.chatLocked
  options.seenReceipts = transcript.seenReceipts
  options.onMessageAction = transcript.onMessageAction
  options.onReply = transcript.onReply
  options.canReply = transcript.canReply
  options.onResend = transcript.onResend
  options.canResend = transcript.canResend
  options.onIgnoreSender = transcript.onIgnoreSender
  options.canIgnoreSender = transcript.canIgnoreSender
  options.onQuoteClick = transcript.onQuoteClick
  options.openPlayerMenu = transcript.openPlayerMenu
  return options
end

--- renderOptions may carry { force = true } for callers that change the
--- viewport size or theme colors, which the per-message row diff cannot see.
function TranscriptView.RenderTranscript(transcript, messages, renderOptions)
  local allMessages = messages or {}
  transcript._allMessages = allMessages

  if not transcript.factory then
    local lines = updateLines(transcript, allMessages, true)
    if transcript.text then
      transcript.text:SetText(table.concat(lines, "\n"))
    end
    updateTranscriptLayout(transcript, true)
    return lines
  end

  local lines = updateLines(transcript, allMessages, false)
  -- Hidden/anchored frames may have no real rect yet on 3.3.5a. Keep the
  -- messages, but do not cache bubble heights measured against a fake width.
  local scrollFrame = transcript.scrollFrame
  if scrollFrame and scrollFrame.GetWidth and scrollFrame:GetWidth() <= 0 then
    transcript._renderPendingWidth = true
    schedulePendingRender(transcript)
    return lines
  end
  transcript._renderPendingWidth = nil
  transcript._renderRetryPending = nil
  local paneWidth = sizeValue(scrollFrame, "GetWidth", "width", 400)
  local _, _, _, relaidOut = Virtualization.Render(transcript, allMessages, paneWidth, layoutOptions(transcript), renderOptions)
  if relaidOut then
    updateVisibleLegacyText(transcript)
  end

  if transcript.text and transcript.text.SetWidth then
    transcript.text:SetWidth(sizeValue(transcript.scrollFrame, "GetWidth", "width", paneWidth))
  end
  transcript.point = pointValue(transcript.scrollFrame, transcript.point)
  transcript.width = sizeValue(transcript.scrollFrame, "GetWidth", "width", transcript.width or 0)
  transcript.height = sizeValue(transcript.scrollFrame, "GetHeight", "height", transcript.height or 0)
  scheduleViewportRefresh(transcript)
  return lines
end

function TranscriptView.RefreshViewport(transcript)
  -- A metrics refresh is still sizing the viewport; re-rendering from its own
  -- slider update would undo the width and height it just computed.
  if transcript._metricsRefreshing then
    return false
  end
  -- A render skipped at zero width (hidden on 3.3.5a) kept the messages
  -- without rows. Bind them as soon as the viewport has a real width, and
  -- only then: a scroll must not re-render a bound or empty transcript.
  if transcript._renderPendingWidth and transcript.factory and transcript._allMessages then
    local scrollFrame = transcript.scrollFrame
    if scrollFrame and scrollFrame.GetWidth and scrollFrame:GetWidth() > 0 then
      TranscriptView.RenderTranscript(transcript, transcript._allMessages)
      return true
    end
  end
  if Virtualization.RefreshViewport(transcript) then
    updateVisibleLegacyText(transcript)
    return true
  end
  return false
end

-- Jump to a quoted message if it is still in history. Best effort: the
-- row offset is the virtualized estimate until that row is laid out.
function TranscriptView.ScrollToReply(transcript, replyTo)
  local state = transcript._virtualState
  local index = MessageReplies.Find(transcript._allMessages, replyTo)
  local row = state and index and state.rows[index]
  if row == nil then
    return false
  end
  ScrollView.SetVerticalScroll(transcript, row.offset - TranscriptRows.CONTENT_PAD)
  TranscriptView.RefreshViewport(transcript)
  return true
end

function TranscriptView.Reset(transcript)
  Virtualization.Reset(transcript)
  transcript._allMessages = nil
  transcript._renderPendingWidth = nil
end

TranscriptView._pointValue = pointValue
TranscriptView._updateTranscriptLayout = updateTranscriptLayout
TranscriptView._sizeValue = sizeValue

ns.ConversationPaneTranscriptView = TranscriptView

return TranscriptView
