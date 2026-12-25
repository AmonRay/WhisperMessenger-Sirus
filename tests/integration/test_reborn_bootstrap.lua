local bootstrap = require("tests.helpers.legacy_bootstrap")

-- Reborn advertises the XML template but plain frames reject its link scripts.
local function configureReborn(factory)
  rawset(_G, "C_XMLUtil", {
    GetTemplateInfo = function(name)
      if name == "InlineHyperlinkFrameTemplate" then
        return { type = "Frame" }
      end
    end,
  })
  local create = factory.CreateFrame
  factory.CreateFrame = function(frameType, ...)
    local frame = create(frameType, ...)
    if frameType == "Frame" then
      local get, set = frame.GetScript, frame.SetScript
      local function check(script)
        if script:match("^OnHyperlink") then
          error("Frame does not have a " .. script .. " script")
        end
      end
      frame.GetScript = function(self, script)
        check(script)
        return get(self, script)
      end
      frame.SetScript = function(self, script, handler)
        check(script)
        return set(self, script, handler)
      end
    end
    return frame
  end
end

return function()
  bootstrap("5.4.8", "18414", 50400, configureReborn)
end
