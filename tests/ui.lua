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

-- Real list and secure-button callbacks: use mock bag GUIDs to distinguish
-- consumed items from movement, unrelated casts and unreadable inventory.
local bag = {}
local itemData = {
    [101]={name="Alpha",quality=2,ah=50,de=100},
    [102]={name="Beta",quality=4,ah=nil,de=100},
    [103]={name="Gamma",quality=2,ah=10000,de=2000},
    [104]={name="Delta",quality=2,ah=10,de=10},
}
Enum={ItemClass={Armor=4,Weapon=2,Profession=19},ItemBind={OnEquip=2,OnAcquire=1,Quest=4,ToWoWAccount=5,ToBnetAccount=6,ToBnetAccountUntilEquipped=7}}
ItemLocation={CreateFromBagAndSlot=function(_,bagID,slot) return {bagID=bagID,slot=slot} end}
C_Container.GetContainerNumSlots=function(bagID) return bagID==0 and 5 or 0 end
local function slot(loc) return loc.bagID==0 and bag[loc.slot] end
C_Item={
    DoesItemExist=function(loc) return slot(loc) and true or false end,
    GetItemGUID=function(loc) return slot(loc).guid end,
    GetItemID=function(loc) return slot(loc).id end,
    GetItemLink=function(loc) return "item:"..slot(loc).id end,
    GetCurrentItemLevel=function() return 5 end,
    IsBound=function() return false end,
    GetItemInfo=function(link)
        local d=itemData[tonumber(link:match("%d+"))]
        return d.name,link,d.quality,5,nil,nil,nil,nil,"INVTYPE_HEAD",1,5,4,0,2
    end,
}
Auctionator.API.v1.GetAuctionPriceByItemLink=function(_,link) return itemData[tonumber(link:match("%d+"))].ah end
Auctionator.API.v1.GetDisenchantPriceByItemLink=function(_,link) return itemData[tonumber(link:match("%d+"))].de end
local function repopulate()
    bag={{id=101,guid="A"},{id=102,guid="B"},{id=103,guid="C"},{id=104,guid="D"}}
    addon:RefreshItems()
end
EasyDisenchantDB.selectedAction="DISENCHANT"
EasyDisenchantDB.filters.rarity="ALL"
EasyDisenchantDB.pricing.showAH=true
EasyDisenchantDB.pricing.sortMode="QUALITY"
repopulate()
assert(addon.state.items[1].guid=="B")
frame.marginSortButton.scripts.OnClick()
assert(EasyDisenchantDB.pricing.sortMode=="MARGIN")
assert(addon.state.items[1].guid=="A" and addon.state.items[2].guid=="D" and addon.state.items[3].guid=="C" and addon.state.items[4].guid=="B")
assert(addon:GetDisenchantMargin(addon.state.items[1])==50)
assert(addon:GetDisenchantMargin(addon.state.items[2])==0)
assert(addon:GetDisenchantMargin(addon.state.items[3])==-8000)
assert(addon:GetDisenchantMargin(addon.state.items[4])==nil)
assert(addon:GetValueWarning(addon.state.items[3]):find("AH value exceeds",1,true))
assert(addon:GetValueWarning(addon.state.items[4]):find("Epic",1,true))
assert(frame.rows[3].name:GetText():find("!",1,true) and frame.rows[4].name:GetText():find("!",1,true))
addon:SetSelectedItem("0:3")
assert(frame.valueWarning:GetText():find("AH value exceeds",1,true))
local now=100
function GetTime() return now end
local function event(name,...) addon.frame.scripts.OnEvent(addon.frame,name,...) end
frame.autoNextCheck:SetChecked(true)
frame.autoNextCheck.scripts.OnClick(frame.autoNextCheck)
assert(EasyDisenchantDB.autoNext)
local function activate(key,cast,send)
    addon:SetSelectedItem(key)
    local button=frame.actionButton
    assert(button.attributes.type=="spell")
    button.scripts.PreClick(button,"LeftButton",false)
    if send~=false then event("UNIT_SPELLCAST_SENT","player","",cast,13262) end
    button.scripts.PostClick(button,"LeftButton",false)
end
activate("0:1","Cast-A")
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-A",13262)
assert(addon:GetSelectedItem().guid=="A")
bag[1]=nil
event("BAG_UPDATE_DELAYED")
assert(addon:GetSelectedItem().guid=="D" and frame.actionButton.attributes["target-slot"]==4)
-- Reversed event order must not select until the cast success is observed.
repopulate();activate("0:1","Cast-B")
bag[1]=nil;event("BAG_UPDATE_DELAYED")
assert(not addon:GetSelectedItem() and not frame.actionButton.attributes.type)
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-B",13262)
assert(addon:GetSelectedItem().guid=="D")
-- Failure, wrong cast, missing sent event, elapsed time, wrong spell, disabled
-- auto-next, combat and movement never advance to another item.
local function noAdvance(cast,action,send)
    repopulate();activate("0:1",cast,send)
    action()
    bag[1]=nil;event("BAG_UPDATE_DELAYED")
    assert(not addon:GetSelectedItem() and not frame.actionButton.attributes.type)
end
noAdvance("Cast-C",function() event("UNIT_SPELLCAST_FAILED","player","Cast-C",13262) end)
noAdvance("Cast-D",function() event("UNIT_SPELLCAST_SUCCEEDED","player","Wrong",13262) end)
noAdvance("Cast-E",function() event("UNIT_SPELLCAST_SENT","player","","Unrelated",13262);event("UNIT_SPELLCAST_SUCCEEDED","player","Unrelated",13262) end,false)
noAdvance("Cast-F",function() now=now+13;event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-F",13262) end)
noAdvance("Cast-G",function() event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-G",1) end)
EasyDisenchantDB.autoNext=false
noAdvance("Cast-H",function() event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-H",13262) end)
EasyDisenchantDB.autoNext=true
noAdvance("Cast-I",function() combat=true;event("PLAYER_REGEN_DISABLED");combat=false;event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-I",13262) end)
repopulate();activate("0:1","Cast-J")
bag[5]=bag[1];bag[1]=nil
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-J",13262)
event("BAG_UPDATE_DELAYED")
assert(addon:GetSelectedItem().guid=="A" and addon:GetSelectedItem().slotID==5)
assert(not addon.pendingDisenchant)
bag[5]=nil;event("BAG_UPDATE_DELAYED");assert(not addon:GetSelectedItem())
-- Unreadable identity on another occupied slot refuses confirmation.
repopulate();activate("0:1","Cast-K")
bag[2].guid=nil;bag[1]=nil
event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-K",13262)
event("BAG_UPDATE_DELAYED")
assert(not addon:GetSelectedItem())
-- User selection during a pending click is never overwritten.
repopulate();activate("0:1","Cast-L")
addon:SetSelectedItem("0:3")
bag[1]=nil;event("UNIT_SPELLCAST_SUCCEEDED","player","Cast-L",13262);event("BAG_UPDATE_DELAYED")
assert(addon:GetSelectedItem().guid=="C")
print("PASS: known positive/zero/negative vs unknown margin sorting, visible warnings and optional next selection only after matching cast and GUID disappearance")
