return function()
  local interfaceLine = nil
  for line in io.lines("WhisperMessenger.toc") do
    if string.sub(line, 1, 14) == "## Interface: " then
      interfaceLine = line
      break
    end
  end

  assert(interfaceLine ~= nil, "the TOC must declare an Interface line")
  local value = string.match(interfaceLine, "^## Interface:%s*([0-9]+)")
  assert(value == "50400", "the base Interface line must be 50400 for Sirus Reborn 5.4.8, got " .. tostring(value))
end
