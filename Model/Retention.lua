local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

local Retention = {}

-- "Forever" retention: a century, not 0 or nil, so the age checks need no
-- special case and an older addon version still reads it as a max age
-- instead of wiping history after a downgrade.
Retention.FOREVER_SECONDS = 100 * 365 * 86400

local function resolveNow(now)
  if now ~= nil then
    return now
  end

  if type(_G.time) == "function" then
    return _G.time()
  end

  return os.time()
end

function Retention.IsExpired(timestamp, maxAgeSeconds, now)
  if type(maxAgeSeconds) ~= "number" then
    return false
  end

  -- A record with no timestamp yet (freshly ensured conversation, message
  -- missing sentAt) is unknown-age, not infinitely old — keep it.
  if timestamp == nil or timestamp == 0 then
    return false
  end

  now = resolveNow(now)
  return now - timestamp > maxAgeSeconds
end

-- A queued message waits for the player's Send now / Discard click, so age
-- and count limits never drop it.
function Retention.IsQueued(message)
  return message.delivery == "queued"
end

function Retention.TrimMessages(messages, maxMessages)
  if type(maxMessages) ~= "number" or maxMessages < 1 then
    return messages
  end

  local total = #messages
  local excess = total - maxMessages
  if excess <= 0 then
    return messages
  end

  -- One O(n) compaction pass: drop the oldest non-queued messages.
  local writeIndex = 1
  for readIndex = 1, total do
    local message = messages[readIndex]
    if excess > 0 and not Retention.IsQueued(message) then
      excess = excess - 1
    else
      messages[writeIndex] = message
      writeIndex = writeIndex + 1
    end
  end
  for index = writeIndex, total do
    messages[index] = nil
  end

  return messages
end

function Retention.EarlierBoundary(current, timestamp, maxAge)
  if type(timestamp) ~= "number" or timestamp == 0 or type(maxAge) ~= "number" then
    return current
  end
  local candidate = timestamp + maxAge
  if current == nil or candidate < current then
    return candidate
  end
  return current
end

function Retention.ExpireMessages(messages, maxAgeSeconds, now)
  if not messages or type(maxAgeSeconds) ~= "number" then
    return messages, math.huge
  end

  now = resolveNow(now)
  local boundary
  local total = #messages
  local writeIndex = 1
  for readIndex = 1, total do
    local message = messages[readIndex]
    local queued = Retention.IsQueued(message)
    if queued or not Retention.IsExpired(message.sentAt, maxAgeSeconds, now) then
      if not queued then
        boundary = Retention.EarlierBoundary(boundary, message.sentAt, maxAgeSeconds)
      end
      if writeIndex ~= readIndex then
        messages[writeIndex] = message
      end
      writeIndex = writeIndex + 1
    end
  end
  for index = writeIndex, total do
    messages[index] = nil
  end

  return messages, boundary or math.huge
end

ns.Retention = Retention

return Retention
