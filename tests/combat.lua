-- Run from the repository root with Lua 5.1: lua tests/combat.lua
local combat = false
NUM_BAG_SLOTS = 4
floor = math.floor
function InCombatLockdown() return combat end
function LibStub() return {} end
function CreateFrame()
    return { SetScript = function() end, RegisterEvent = function() end }
end
function wipe(t) for k in pairs(t) do t[k] = nil end end
C_Spell = { GetSpellName = function(id) return "Spell" .. id end }
C_Container = { GetContainerNumSlots = function() return 0 end }
assert(loadfile("Core.lua"))("EasyDisenchant")
assert(loadfile("UI.lua"))()
local addon = EasyDisenchant
addon:InitializeDatabase()
addon.ShowMessage = function() end

-- Exercise the actual local helpers without exposing them as addon APIs.
local function findFunction(fn, name, seen)
    seen = seen or {}
    if seen[fn] then return end
    seen[fn] = true
    for i = 1, 100 do
        local key, value = debug.getupvalue(fn, i)
        if not key then break end
        if key == name then return value end
        if type(value) == "function" then
            local found = findFunction(value, name, seen)
            if found then return found end
        end
    end
end
local configure = assert(findFunction(addon.RefreshUI, "ConfigureSecureActionButton"))
local register = assert(findFunction(addon.InitializeUI, "RegisterActionCombatLock"))
local button = { attributes = {} }
function button:SetAttribute(key, value) self.attributes[key] = value end
function button:GetAttribute(key) return self.attributes[key] end
function RegisterStateDriver(target, state, condition)
    assert(target == button and state == "combat" and condition == "[combat] combat; safe")
end
register(button)
local item = { bagID = 0, slotID = 1 }
configure(button, item, "DISENCHANT")
assert(button.attributes.type == "spell" and button.attributes["target-slot"] == 1)
combat = true
local transition = assert(loadstring("return function(self, newstate) " .. button.attributes["_onstate-combat"] .. " end"))()
transition(button, "combat")
assert(button.attributes.type == nil and button.attributes.type1 == nil)
configure(button, {bagID=0, slotID=2}, "MILL")
assert(button.attributes.type == nil and button.attributes["target-slot"] == 1)
combat = false
transition(button, "safe")
assert(button.attributes.type == nil) -- Stay disarmed until fresh data arrives.
configure(button, {bagID=0, slotID=2}, "MILL")
assert(button.attributes.type == "spell" and button.attributes["target-slot"] == 2)
configure(button, nil, "MILL")
assert(button.attributes.type == nil and button.attributes["target-slot"] == nil)

-- Bag/UI refreshes and protected window operations must not run in combat.
local sentinel = {}
addon.state.items = { sentinel }
addon.mainFrame = { IsShown=function() error("protected window accessed") end }
combat = true
EasyDisenchantDB.lockInCombat = false
assert(addon:IsLockedByCombat())
addon:RefreshItems()
assert(addon.state.items[1] == sentinel)
addon:RefreshUI()
addon:ToggleWindow()
addon:ToggleAllWindows()
addon:ResetWindowPositions()

combat = false
local refreshed = 0
addon.mainFrame = nil
addon.RefreshUI = function() refreshed = refreshed + 1 end
addon:PLAYER_REGEN_ENABLED()
assert(#addon.state.items == 0 and refreshed == 1)

-- Secret tooltip strings must never reach pattern matching.
local getTrack = assert(findFunction(addon.RefreshItems, "GetTrackText"))
local secret = {}
function issecretvalue(value) return value == secret end
C_TooltipInfo = {GetBagItem=function()
    return {lines={{leftText=secret}, {leftText="Veteran 2/8"}}}
end}
assert(getTrack(0, 1) == "Vet")

-- A hidden profession launcher must be shown through the frame's OnShow hook.
local hooks, shown = {}, false
local anchor = {}
ProfessionsFrame = {
    CraftingPage={SchematicForm=anchor},
    IsShown=function() return true end,
    HookScript=function(_, event, handler) hooks[event] = handler end,
}
addon.professionButton = {
    SetParent=function(_, parent) assert(parent == ProfessionsFrame) end,
    ClearAllPoints=function() end,
    SetPoint=function(_, _, target) assert(target == anchor) end,
    Show=function() shown = true end,
    Hide=function() shown = false end,
}
addon:UpdateProfessionButton()
assert(shown and hooks.OnShow and hooks.OnHide)
hooks.OnHide()
assert(not shown)
hooks.OnShow()
assert(shown)
addon.isForever = true
ProfessionsFrame.CraftingPage = nil
addon.professionButton.SetPoint = function(_, point, target, relativePoint, x, y)
    assert(point == "BOTTOMRIGHT" and target == ProfessionsFrame)
    assert(relativePoint == "TOPRIGHT" and x == -40 and y == 6)
end
addon:UpdateProfessionButton()
assert(shown)
print("PASS: combat action lock, deferred refresh, window guards, secret tooltip text, profession hooks")
