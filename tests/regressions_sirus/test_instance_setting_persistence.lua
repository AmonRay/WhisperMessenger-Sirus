local Schema = require("WhisperMessenger.Persistence.Schema")
local Migrations = require("WhisperMessenger.Persistence.Migrations")

return function()
  -- test_new_account_defaults_to_unrestricted_messenger
  local fresh = Migrations.Apply(Schema.NewAccountState(), Schema)
  assert(fresh.settings == nil, "new accounts do not create settings tables")
  assert(fresh.blockChatInInstances == nil, "the policy must not be saved at account root")

  -- test_existing_settings_object_and_other_preferences_survive_migration
  for _, case in ipairs({ { value = false }, { value = true }, {}, { value = "true" }, { value = 1 }, { value = 0 }, { value = {} } }) do
    local settings = { blockChatInInstances = case.value, hideOnCombat = true, language = "ruRU" }
    local state = Schema.NewAccountState()
    state.settings = settings
    local result = Migrations.Apply(state, Schema)
    assert(result.settings == settings, "migration must reuse the existing settings object")
    assert(settings.hideOnCombat == true and settings.language == "ruRU", "other settings must remain intact")
    -- Untouched: a missing or non-boolean value reads as false at the use site
    -- (settings.blockChatInInstances == true), and an explicit value survives.
    assert(settings.blockChatInInstances == case.value, "explicit values survive migration unchanged")
    assert(Migrations.Apply(result, Schema).settings == settings, "repeated migration must preserve object identity")
    assert(settings.blockChatInInstances == case.value, "repeated migration must preserve the policy")
  end
end
