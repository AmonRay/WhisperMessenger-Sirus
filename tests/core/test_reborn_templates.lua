local MoPCompat = require("WhisperMessenger.Core.MoPCompat")
local Widgets = require("WhisperMessenger.Core.LegacyCompat.Widgets")

return function()
  local env = {
    GetBuildInfo = function()
      return "5.4.8", "18414", "", 50400
    end,
    C_XMLUtil = {
      GetTemplateInfo = function(name)
        if name == "BackdropTemplate" then
          return nil
        end
        return {}
      end,
    },
    CreateFrame = function(_kind, _name, _parent, template)
      return { template = template }
    end,
  }
  MoPCompat.Install(env)
  local factory = Widgets.WrapFactory(env)
  local function create(template)
    return factory.CreateFrame("Frame", nil, nil, template).template
  end
  assert(create("BackdropTemplate, ButtonFrameTemplate") == "ButtonFrameTemplate", "keep supported window templates")
  assert(create("PortraitFrameTemplate") == "PortraitFrameTemplate", "keep the retail frame")
  assert(create("TooltipBackdropTemplate") == "TooltipBackdropTemplate", "keep the preview backdrop")
  assert(create("BackdropTemplate") == nil, "drop absent backdrops")
end
