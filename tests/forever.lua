-- Run from the repository root with Lua 5.1: lua tests/forever.lua
NUM_BAG_SLOTS = 4
function LibStub() return {} end
function CreateFrame()
    return { SetScript=function() end, RegisterEvent=function() end }
end
-- Shared spell metadata intentionally includes all three actions on both clients.
C_Spell = {GetSpellName=function(id) return "Spell" .. id end}

local function loadClient(project, camelot, savedAction)
    WOW_PROJECT_ID = project
    WOW_PROJECT_CAMELOT = camelot
    EasyDisenchantDB = { selectedAction=savedAction, blacklist={[123]="Keep me"}, minimap={hide=true} }
    assert(loadfile("Core.lua"))("EasyDisenchant")
    EasyDisenchant:InitializeDatabase()
    assert(EasyDisenchantDB.blacklist[123] == "Keep me")
    assert(EasyDisenchantDB.minimap.hide)
    return EasyDisenchant, EasyDisenchant:GetActionOptions()
end

for _, savedAction in ipairs({"MILL", "PROSPECT", "DISENCHANT", "INVALID"}) do
    local addon, options = loadClient(18, 18, savedAction)
    assert(addon.isForever and #options == 1 and options[1].value == "DISENCHANT")
    assert(EasyDisenchantDB.selectedAction == "DISENCHANT")
    assert(addon:GetSpellToCast("DISENCHANT") == "Spell13262")
    assert(addon:GetSpellToCast("MILL") == nil and addon:GetSpellToCast("PROSPECT") == nil)
    assert(addon.actions.MILL == nil and addon.actions.PROSPECT == nil)
end
for _, savedAction in ipairs({"DISENCHANT", "MILL", "PROSPECT"}) do
    local addon, options = loadClient(1, nil, savedAction)
    assert(not addon.isForever and #options == 3)
    assert(options[1].value == "DISENCHANT" and options[2].value == "MILL" and options[3].value == "PROSPECT")
    assert(EasyDisenchantDB.selectedAction == savedAction)
    assert(addon:GetSpellToCast(savedAction))
end
local addon = loadClient(nil, nil, "INVALID")
assert(not addon.isForever and EasyDisenchantDB.selectedAction == "DISENCHANT")
addon = loadClient(1, 18, "MILL")
assert(not addon.isForever and EasyDisenchantDB.selectedAction == "MILL")
print("PASS: Forever action availability, saved selection migration, Retail actions, missing project constants")
