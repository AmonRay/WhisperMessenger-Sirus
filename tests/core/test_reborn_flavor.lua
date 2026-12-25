local function detect(version, toc, project)
  local original, originalProject = _G.GetBuildInfo, _G.WOW_PROJECT_ID
  _G.WOW_PROJECT_ID = project
  rawset(_G, "GetBuildInfo", function()
    return version, "18414", "", toc
  end)
  local flavor = assert(loadfile("Core/FlavorCompat.lua"))("WhisperMessenger", {})
  _G.GetBuildInfo, _G.WOW_PROJECT_ID = original, originalProject
  return flavor
end

return function()
  assert(detect("5.4.8", 50400).isMoP548, "Reborn interface")
  assert(detect("5.4.8", 50408, 19).isMoP548, "modified client with project constants")
  assert(not detect("5.4.8", 30300).isWrath335, "Reborn version wins over a legacy interface number")
  assert(not detect("5.5.0", 50500, 19).isMoP548, "exclude Mists Classic")
  assert(not detect("3.3.5", 30300).isMoP548, "exclude Wrath")
end
