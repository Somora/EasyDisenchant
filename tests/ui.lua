-- Mock-frame integration test; does not replace visual verification in WoW.
local methods = {}
local function object(name, parent)
    return setmetatable({name=name, parent=parent, scripts={}, attributes={}, shown=true}, {__index=methods})
end
for name in string.gmatch("SetAlpha SetAutoFocus SetBackdrop SetBackdropBorderColor SetBackdropColor SetColorTexture SetFrameLevel SetFrameStrata SetHighlightFontObject SetHighlightTexture SetHitRectInsets SetJustifyH SetMaxLetters SetMinMaxValues SetMovable SetNormalFontObject SetNormalTexture SetNumeric SetObeyStepOnDrag SetOrientation SetPushedTexture SetScale SetTextColor SetTexture SetThumbTexture SetValue SetValueStep SetVertexColor EnableMouse EnableMouseWheel RegisterForClicks RegisterForDrag RegisterEvent StartMoving StopMovingOrSizing ClearFocus", "%S+") do
    methods[name] = function() end
end
function methods:SetPoint(...) self.point = {...} end
function methods:ClearAllPoints() self.point = nil end
function methods:SetAllPoints() end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:SetClampedToScreen(value) self.clamped=value end
function methods:GetWidth() return self.width or 100 end
function methods:GetFrameLevel() return 1 end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent=p end
function methods:SetText(t) self.textValue=t end
function methods:GetText() return self.textValue or "" end
function methods:GetStringWidth() return #self:GetText()*6 end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:CreateFontString() return object(nil,self) end
methods.CreateTexture = methods.CreateFontString
methods.GetFontString = methods.CreateFontString
methods.GetThumbTexture = methods.CreateFontString
function methods:SetScript(event, fn) self.scripts[event]=fn end
function methods:HookScript(event, fn) self.scripts[event]=fn end
function methods:Show() self.shown=true end
function methods:Hide() self.shown=false end
function methods:IsShown() return self.shown end
function methods:SetShown(v) self.shown=v and true or false end
function methods:SetAttribute(k,v) self.attributes[k]=v end
function CreateFrame(_,name,parent) return object(name,parent) end
function RegisterStateDriver() end
local combat = false
function InCombatLockdown() return combat end
function LibStub() return {Show=function() end, Hide=function() end, Refresh=function() end} end
function wipe(t) for k in pairs(t) do t[k]=nil end end
floor, tinsert = math.floor, table.insert
UIParent, UISpecialFrames = object("UIParent"), {}
NUM_BAG_SLOTS = 4
COPPER_PER_SILVER, SILVER_PER_GOLD = 100, 100
HIGHLIGHT_FONT_COLOR, NORMAL_FONT_COLOR = {r=1,g=1,b=1}, {r=1,g=1,b=1}
ITEM_QUALITY_COLORS = {[2]=NORMAL_FONT_COLOR,[3]=NORMAL_FONT_COLOR,[4]=NORMAL_FONT_COLOR}
C_Spell = {GetSpellName=function(id) return tostring(id) end}
C_Container = {GetContainerNumSlots=function() return 0 end}
Settings = {RegisterCanvasLayoutCategory=function(panel) return panel end, RegisterAddOnCategory=function() end}
assert(loadfile("Core.lua"))("EasyDisenchant")
assert(loadfile("Pricing.lua"))()
assert(loadfile("UI.lua"))()
local addon = EasyDisenchant
addon:InitializeDatabase()
addon:InitializeUI()
addon:RegisterSettings()
addon:RefreshItems()
local frame = addon.mainFrame
assert(frame.clamped)
assert(frame.width == 890 and frame.rows[1].width == 834)
assert(frame.headerAH.shown and frame.headerDE.shown)
local item = {key="0:1", bagID=0,slotID=1,link="item:123",itemID=123,name="Test",quality=2,vendorPrice=76}
addon.state.items={item}
addon.state.selectedKey=item.key
addon:RefreshUI()
assert(frame.rows[1].ahPrice.text.textValue == "—")
assert(frame.rows[1].dePrice.text.textValue == "—")
Auctionator={API={v1={GetAuctionPriceByItemLink=function() return 12000000 end, GetDisenchantPriceByItemLink=function() return 37000 end}}}
addon:ResetPriceCache()
addon:RefreshUI()
assert(frame.rows[1].ahPrice.text.textValue == "1200g 00s")
assert(frame.rows[1].dePrice.text.textValue == "3g 70s")
local calls = 0
Auctionator.API.v1.GetAuctionPriceByItemLink = function() calls=calls+1; return 12000000 end
addon:ResetPriceCache()
addon:RefreshUI()
addon:SetSelectedItem(item.key)
addon:SetMainScrollOffset(0)
assert(calls == 1) -- Selection and scrolling reuse the same bag snapshot prices.
addon:RefreshItems()
addon.state.items={item}
addon:RefreshUI()
assert(calls == 2) -- A bag refresh invalidates the cached price.
EasyDisenchantDB.pricing.showAH=false
addon:RefreshUI()
assert(frame.width == 770 and not frame.headerAH.shown and frame.headerDE.shown)
EasyDisenchantDB.selectedAction="MILL"
addon:RefreshUI()
assert(frame.width == 650 and not frame.headerDE.shown)
EasyDisenchantDB.pricing.showAH=true
combat=true
addon:RefreshUI()
assert(frame.width == 650)
combat=false
addon:PLAYER_REGEN_ENABLED()
assert(frame.width == 770)
addon.settingsCategory.scripts.OnShow()
assert(addon.professionSettingsCheck.checked)
addon:SetProfessionButtonShown(false)
assert(not addon.professionSettingsCheck.checked)
addon.settingsCategory.scripts.OnHide()
print("PASS: full UI/settings construction, empty/populated prices, independent columns, compact layout and combat deferral")
