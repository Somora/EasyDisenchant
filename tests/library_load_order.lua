-- Lua 5.1+.
-- Run from EasyDisenchant with EasyVault checked out alongside it:
-- lua tests/library_load_order.lua disenchant-first ../EasyVault
-- lua tests/library_load_order.lua vault-first ../EasyVault
-- lua tests/library_load_order.lua disenchant-only
-- Fresh Lua process per order to reproduce LibStub's shared global registry.
local order = (arg and arg[1]) or "disenchant-first"
local vaultPath = (arg and arg[2]) or "../EasyVault"
assert(order == "disenchant-first" or order == "vault-first" or order == "disenchant-only")

local frames, methods = {}, {}
local function noop() end
local function object(name, parent)
    return setmetatable({name=name, parent=parent, scripts={}, hooks={}, events={},
        attributes={}, shown=false}, {__index=methods})
end
for name in string.gmatch([[
SetAlpha SetAutoFocus SetBackdrop SetBackdropBorderColor SetBackdropColor SetColorTexture
SetFrameLevel SetFrameStrata SetFixedFrameStrata SetFixedFrameLevel SetHighlightFontObject
SetHighlightTexture SetHitRectInsets SetJustifyH SetMaxLetters SetMinMaxValues SetMovable
SetNormalFontObject SetNormalTexture SetNumeric SetObeyStepOnDrag SetOrientation
SetPushedTexture SetScale SetTextColor SetThumbTexture SetValue SetValueStep SetVertexColor
SetTexCoord SetBlendMode EnableMouse EnableMouseWheel RegisterForClicks RegisterForDrag StartMoving
StopMovingOrSizing ClearFocus SetOrder SetDuration SetFromAlpha SetToAlpha SetStartDelay
SetToFinalAlpha SetOwner AddLine LockHighlight UnlockHighlight Play Stop
]], "%S+") do
    methods[name] = noop
end
function methods:SetTexture(value) self.texture=value end
function methods:SetPoint(...) self.point={...} end
function methods:GetPoint() return unpack(self.point) end
function methods:ClearAllPoints() self.point=nil end
function methods:SetAllPoints() end
function methods:SetSize(w,h) self.width,self.height=w,h end
function methods:SetWidth(w) self.width=w end
function methods:SetHeight(h) self.height=h end
function methods:SetClampedToScreen(v) self.clamped=v end
function methods:GetWidth() return self.width or 140 end
function methods:GetHeight() return self.height or 140 end
function methods:GetFrameLevel() return 1 end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetParent(p) self.parent=p end
function methods:SetText(t) self.textValue=t end
function methods:GetText() return self.textValue or "" end
function methods:GetStringWidth() return #self:GetText()*6 end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:GetEffectiveScale() return 1 end
function methods:GetCenter() return 70,70 end
function methods:GetVertexColor() return 1,1,1,1 end
function methods:CreateFontString() return object(nil,self) end
methods.CreateTexture = methods.CreateFontString
methods.GetFontString = methods.CreateFontString
methods.GetThumbTexture = methods.CreateFontString
methods.CreateAnimationGroup = methods.CreateFontString
methods.CreateAnimation = methods.CreateFontString
function methods:SetScript(event,fn) self.scripts[event]=fn end
function methods:GetScript(event) return self.scripts[event] end
function methods:HookScript(event,fn)
    self.hooks[event]=self.hooks[event] or {}
    table.insert(self.hooks[event],fn)
end
function methods:RunScript(event,...)
    if self.scripts[event] then self.scripts[event](self,...) end
    for _, fn in ipairs(self.hooks[event] or {}) do fn(self,...) end
end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:Show() self.shown=true; self:RunScript("OnShow") end
function methods:Hide() self.shown=false; self:RunScript("OnHide") end
function methods:IsShown() return self.shown end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:SetAttribute(k,v) self.attributes[k]=v end
function CreateFrame(_,name,parent)
    local f=object(name,parent)
    frames[#frames+1]=f
    if name then _G[name]=f end
    return f
end
function RegisterStateDriver() end
function InCombatLockdown() return false end
function wipe(t) for k in pairs(t) do t[k]=nil end end
function strtrim(s) return (s:gsub("^%s+",""):gsub("%s+$","")) end
function IsShiftKeyDown() return false end
function GetCursorPosition() return 100,100 end
unpack = unpack or table.unpack
math.atan2 = math.atan2 or function(y,x) return math.atan(y,x) end
securecallfunction = function(fn,...) return fn(...) end
floor, tinsert = math.floor, table.insert
UIParent, UISpecialFrames = object("UIParent"), {}
Minimap = object("Minimap",UIParent)
NUM_BAG_SLOTS = 4
COPPER_PER_SILVER, SILVER_PER_GOLD = 100,100
HIGHLIGHT_FONT_COLOR, NORMAL_FONT_COLOR = {r=1,g=1,b=1},{r=1,g=1,b=1}
ITEM_QUALITY_COLORS = {[2]=NORMAL_FONT_COLOR,[3]=NORMAL_FONT_COLOR,[4]=NORMAL_FONT_COLOR}
C_Spell = {GetSpellName=function(id) return tostring(id) end}
C_Container = {GetContainerNumSlots=function() return 0 end}
Settings = {RegisterCanvasLayoutCategory=function(panel) return panel end,RegisterAddOnCategory=noop}
SlashCmdList = {}
UIErrorsFrame = {AddMessage=noop}
local loads=0
C_AddOns = {LoadAddOn=function(name)
    assert(name=="Blizzard_WeeklyRewards")
    loads=loads+1
    WeeklyRewardsFrame=CreateFrame("Frame","WeeklyRewardsFrame",UIParent)
    return true
end}
function ShowUIPanel(frame) frame:SetPoint("CENTER",UIParent,"CENTER",0,0); frame:Show() end
function HideUIPanel(frame) frame:Hide() end

local function event(eventName,...)
    for _, f in ipairs(frames) do
        if f.events[eventName] then f:RunScript("OnEvent",eventName,...) end
    end
end

-- Read the actual TOC so missing or wrongly ordered dependencies fail.
local function loadAddon(path,name)
    local toc=assert(io.open(path.."/"..name..".toc","r"))
    for line in toc:lines() do
        line=line:gsub("\\","/"):gsub("^%s+",""):gsub("%s+$","")
        if line:sub(-4)==".lua" and line:sub(1,1)~="#" then
            assert(loadfile(path.."/"..line))(name,{})
        end
    end
    toc:close()
    event("ADDON_LOADED",name)
end

EasyDisenchantDB={minimap={minimapPos=91,hide=false}}
EasyVaultDB={minimap={angle=37}}
if order=="vault-first" then
    loadAddon(vaultPath,"EasyVault")
    loadAddon(".","EasyDisenchant")
else
    loadAddon(".","EasyDisenchant")
    if order=="disenchant-first" then loadAddon(vaultPath,"EasyVault") end
end
event("PLAYER_LOGIN")

local ldb, icons=LibStub("LibDataBroker-1.1"),LibStub("LibDBIcon-1.0")
assert(type(ldb.RegisterCallback)=="function","shared library must expose standard callbacks")
local sde=assert(icons:GetMinimapButton("EasyDisenchant"))
local data=assert(ldb:GetDataObjectByName("EasyDisenchant"))
assert(ldb:GetNameByDataObject(data)=="EasyDisenchant")
assert(sde.db==EasyDisenchantDB.minimap and sde.db.minimapPos==91 and sde:IsShown())

-- An actual change to a broker attribute must propagate to its icon.
data.icon=12345
assert(sde.icon.texture==12345,"icon callback failed")
if order~="disenchant-only" then
    local vault=assert(icons:GetMinimapButton("EasyVault"))
    local vaultData=assert(ldb:GetDataObjectByName("EasyVault"))
    assert(ldb:GetNameByDataObject(vaultData)=="EasyVault")
    assert(vault.db==EasyVaultDB.minimap and vault.db.minimapPos==37 and vault:IsShown())
    vaultData.icon=98765
    assert(vault.icon.texture==98765 and sde.icon.texture==12345)
    vault:RunScript("OnClick","LeftButton")
    assert(loads==1 and WeeklyRewardsFrame:IsShown())
    vault:RunScript("OnClick","LeftButton")
    assert(not WeeklyRewardsFrame:IsShown())
end

-- Exercise SDE's real user-facing launcher routes and settings visibility.
sde:RunScript("OnClick","LeftButton")
assert(EasyDisenchant.mainFrame:IsShown())
sde:RunScript("OnClick","RightButton")
assert(EasyDisenchant.blacklistFrame:IsShown())
EasyDisenchantDB.minimap.hide=true
EasyDisenchant:RefreshMinimapButton()
assert(not sde:IsShown())
EasyDisenchantDB.minimap.hide=false
EasyDisenchant:RefreshMinimapButton()
assert(sde:IsShown())
IsShiftKeyDown=function() return true end
sde:RunScript("OnClick","LeftButton")
assert(EasyDisenchantDB.minimap.minimapPos==220)
print("PASS: real TOC/launcher initialization, LDB callbacks and minimap interactions ("..order..")")
