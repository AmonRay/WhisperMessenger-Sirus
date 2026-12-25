local bootstrap = require("tests.helpers.legacy_bootstrap")

return function()
  bootstrap("3.3.5", "12340", 30300)
end
