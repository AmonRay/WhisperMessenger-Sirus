local addonName, ns = ...
if type(ns) ~= "table" then
  ns = {}
end

-- Returns English tokens, like UnitFactionGroup: callers compare them with the
-- player's own faction and the faction icon; the UI translates them for display.
local Factions = {}

local tags = { [0] = "Horde", [1] = "Alliance", [2] = "Renegade" }
local codes = { Horde = 0, Alliance = 1, Renegade = 2 }

function Factions.IsSirus()
  local manager = rawget(_G, "C_FactionManager")
  return type(manager) == "table" and type(manager.GetOriginalFaction) == "function"
end

local function inInstance()
  return type(_G.IsInInstance) == "function" and _G.IsInInstance()
end

local function auraFaction(unit)
  local api = rawget(_G, "C_Unit")
  if api and type(api.GetFactionByDebuff) == "function" then
    return tags[api.GetFactionByDebuff(unit)]
  end
end

local function resolvePlayer(character)
  if not Factions.IsSirus() then
    return type(_G.UnitFactionGroup) == "function" and _G.UnitFactionGroup("player") or nil
  end
  local manager = rawget(_G, "C_FactionManager")
  local saved = character and character.sirusFaction
  if manager.IsFactionDataAvailable and not manager.IsFactionDataAvailable() then
    return saved
  end
  local original = tags[manager.GetOriginalFaction()]
  local current = manager.GetFactionOverride and tags[manager.GetFactionOverride()]
  if original == "Renegade" or current == "Renegade" then
    return "Renegade"
  end
  local aura = auraFaction("player")
  if aura == "Renegade" then
    return aura
  end
  if not original or inInstance() or aura or (current and current ~= original) then
    return saved
  end
  return original
end

local playerRuntime

function Factions.Player(character)
  if not character and playerRuntime and Factions.IsSirus() then
    return playerRuntime.localFaction
  end
  local ok, tag = pcall(resolvePlayer, character)
  if ok and tag and character and Factions.IsSirus() then
    character.sirusFaction = tag
  end
  return ok and tag or nil
end

function Factions.RefreshPlayer(runtime)
  if not runtime or not Factions.IsSirus() then
    return
  end
  local tag = Factions.Player(runtime.characterState)
  if tag and tag ~= runtime.localFaction then
    runtime.localFaction = tag
    if runtime.refreshWindow and runtime.isWindowVisible and runtime.isWindowVisible() then
      runtime.refreshWindow()
    end
  end
end

function Factions.Watch(runtime)
  if not Factions.IsSirus() then
    return
  end
  playerRuntime = runtime
  for _, chat in pairs(runtime.store.conversations) do
    if chat.channel == "WOW" then
      chat.factionName = chat.sirusFaction
      Factions.Observe(chat, chat.guid)
    end
  end
  local manager = rawget(_G, "C_FactionManager")
  if manager.RegisterCallback then
    manager.RegisterCallback(function()
      Factions.RefreshPlayer(runtime)
    end, true, true)
  end
end

function Factions.IsOpposite(a, b)
  return a ~= nil and b ~= nil and a ~= "" and b ~= "" and a ~= "Renegade" and b ~= "Renegade" and a ~= b
end

function Factions.IsKnown(tag)
  return codes[tag] ~= nil
end

function Factions.Remember(chat, tag)
  if not chat or chat.channel ~= "WOW" or not Factions.IsKnown(tag) then
    return false
  end
  local changed = chat.sirusFaction ~= tag or chat.factionName ~= tag
  chat.sirusFaction = tag
  chat.factionName = tag
  return changed
end

local function readUnit(unit, guid)
  if not _G.UnitIsPlayer(unit) or (guid and _G.UnitGUID(unit) ~= guid) then
    return nil
  end
  local aura = auraFaction(unit)
  if aura == "Renegade" then
    return aura
  end
  if aura then
    return nil
  end
  local tag = _G.UnitFactionGroup(unit)
  if tag == "Renegade" or not inInstance() then
    return tag
  end
end

function Factions.Observe(chat, unit)
  if not Factions.IsSirus() or not unit or not chat or chat.channel ~= "WOW" then
    return false
  end
  local ok, tag = pcall(readUnit, unit, chat.guid)
  return ok and Factions.Remember(chat, tag)
end

local ALLIANCE_RACES = {
  Human = true,
  Dwarf = true,
  NightElf = true,
  Gnome = true,
  Draenei = true,
  Worgen = true,
  VoidElf = true,
  LightforgedDraenei = true,
  DarkIronDwarf = true,
  KulTiran = true,
  Mechagnome = true,
}

local HORDE_RACES = {
  Orc = true,
  Scourge = true,
  Tauren = true,
  Troll = true,
  BloodElf = true,
  Goblin = true,
  Nightborne = true,
  HighmountainTauren = true,
  MagharOrc = true,
  ZandalariTroll = true,
  Vulpera = true,
}

function Factions.InferFaction(raceTag)
  if raceTag == nil or Factions.IsSirus() then
    return nil
  end
  -- raceTag may be a WoW secret/tainted string during mythic lockdown;
  -- using it as a table index throws "table index is secret". Guard with pcall.
  local ok, isAlliance = pcall(function()
    return ALLIANCE_RACES[raceTag]
  end)
  if ok and isAlliance then
    return "Alliance"
  end
  local ok2, isHorde = pcall(function()
    return HORDE_RACES[raceTag]
  end)
  if ok2 and isHorde then
    return "Horde"
  end
  -- Pandaren, Dracthyr, Earthen, unknown future neutral races, or tainted values.
  return nil
end

ns.IdentityFactions = Factions

return Factions
