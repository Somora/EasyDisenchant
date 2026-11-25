-- Run from repository root: lua tests/pricing.lua
NUM_BAG_SLOTS = 4
function LibStub() return {} end
function CreateFrame() return {SetScript=function() end, RegisterEvent=function() end} end
local combat = false
function InCombatLockdown() return combat end
function strtrim(text) return text:match("^%s*(.-)%s*$") end
floor = math.floor
COPPER_PER_SILVER, SILVER_PER_GOLD = 100, 100
C_Spell = {GetSpellName=function(id) return tostring(id) end}
assert(loadfile("Core.lua"))("EasyDisenchant")
assert(loadfile("Pricing.lua"))()
assert(loadfile("UI.lua"))()
local addon = EasyDisenchant
addon:InitializeDatabase()
addon.ShowMessage = function() end
local item = {link="item:123:variant", itemID=123}
local function price(kind)
    addon:ResetPriceCache()
    return addon:GetItemPrice(item, kind)
end
assert(price("AH") == nil and price("DE") == nil)
assert(addon:FormatPrice(nil) == "—")
local tsmCalls, auctionCalls = 0, 0
TSM_API = {
    ToItemString=function(link) assert(link == item.link); return "i:123:variant" end,
    GetCustomPriceValue=function(expression, key)
        assert(key == "i:123:variant")
        tsmCalls = tsmCalls + 1
        return expression == "DBMarket" and 12000000 or 37000
    end,
}
Auctionator = {API={v1={
    GetAuctionPriceByItemLink=function(caller, link)
        assert(caller == "EasyDisenchant" and link == item.link)
        auctionCalls = auctionCalls + 1
        return 11000000
    end,
    GetDisenchantPriceByItemLink=function() return 35000 end,
}}}
local value, source = price("AH")
assert(value == 12000000 and source == "TSM" and auctionCalls == 0)
addon:GetItemPrice(item, "AH")
assert(tsmCalls == 1) -- Cached by full item link, kind and source preference.
value, source = price("DE")
assert(value == 37000 and source == "TSM")
EasyDisenchantDB.pricing.ahSource = "AUCTIONATOR"
value, source = price("AH")
assert(value == 11000000 and source == "AUCTIONATOR")
assert(price("DE") == 37000) -- Separate source settings.
EasyDisenchantDB.pricing.ahSource = "AUTO"
TSM_API.GetCustomPriceValue = function() error("provider not initialized") end
value, source = price("AH")
assert(value == 11000000 and source == "AUCTIONATOR")
EasyDisenchantDB.pricing.ahSource = "TSM"
assert(price("AH") == nil) -- Fixed provider does not silently change semantics.
EasyDisenchantDB.pricing.ahSource = "AUTO"
for _, invalid in ipairs({0, -1, math.huge, 0/0, "123", false}) do
    TSM_API.GetCustomPriceValue = function() return invalid end
    value, source = price("AH")
    assert(value == 11000000 and source == "AUCTIONATOR")
end
local secret = {}
function issecretvalue(v) return v == secret end
TSM_API.GetCustomPriceValue = function() return secret end
assert(price("AH") == 11000000)
item.isBound = true
local _, _, reason = price("AH")
assert(reason == "bound")
assert(price("DE") == 35000)
item.isBound = false
EasyDisenchantDB.selectedAction = "MILL"
_, _, reason = price("DE")
assert(reason == "not_disenchant")
EasyDisenchantDB.selectedAction = "DISENCHANT"
Auctionator.API.v1.GetDisenchantPriceByItemLink = nil
assert(price("DE") == nil)
assert(addon:FormatPrice(37000) == "3g 70s")
assert(addon:FormatPrice(76) == "0s 76c")

-- Slash commands persist, work before Professions loads and defer in combat.
assert(EasyDisenchantDB.showProfessionButton)
addon:HandleSlashCommand("button")
assert(not EasyDisenchantDB.showProfessionButton)
addon:HandleSlashCommand("button show")
assert(EasyDisenchantDB.showProfessionButton)
local shown = true
ProfessionsFrame = {}
addon.professionButton = {Hide=function() shown=false end}
combat = true
addon:HandleSlashCommand("button hide")
assert(not EasyDisenchantDB.showProfessionButton and shown)
combat = false
addon:UpdateProfessionButton()
assert(not shown)
EasyDisenchantDB.pricing.ahSource = "INVALID"
addon:InitializeDatabase()
assert(EasyDisenchantDB.pricing.ahSource == "AUTO")
print("PASS: providers, fallback, binding, variants, source preferences, missing/invalid prices, button commands and combat deferral")
