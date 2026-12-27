EasyDisenchant = {}
local addon = EasyDisenchant
local addonName = ...
addon.isForever = WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")

BINDING_NAME_EASYDISENCHANT_TOGGLE_WINDOW = "Toggle Window"
BINDING_NAME_EASYDISENCHANT_TOGGLE_BLACKLIST = "Toggle Blacklist"
BINDING_NAME_EASYDISENCHANT_DISENCHANT_SELECTED = "Use Selected Action"
BINDING_NAME_EASYDISENCHANT_TOGGLE_ALL = "Toggle All Windows"

local frame = CreateFrame("Frame")
addon.frame = frame

local function ResolveSpellName(spellID, fallbackName)
    if C_Spell and C_Spell.GetSpellName then
        local spellName = C_Spell.GetSpellName(spellID)
        if spellName and spellName ~= "" then
            return spellName
        end
    end

    if GetSpellInfo then
        local spellName = GetSpellInfo(spellID)
        if spellName and spellName ~= "" then
            return spellName
        end
    end

    return fallbackName
end

addon.defaults = {
    minimap = {
        hide = false,
        minimapPos = 220,
    },
    windows = {
        main = nil,
        blacklist = nil,
    },
    filters = {
        rarity = "ALL",
        minItemLevel = 1,
        maxItemLevel = 9999,
        bindType = "ALL",
        search = "",
        ignoreGearSets = false,
    },
    blacklist = {},
    selectedAction = "DISENCHANT",
    selectedItem = nil,
    lockInCombat = true,
    showProfessionButton = true,
    autoNext = false,
    pricing = {
        showAH = true,
        showDE = true,
        ahSource = "AUTO",
        deSource = "AUTO",
        sortMode = "QUALITY",
        warnValuable = true,
        warnGold = 100,
    },
}

addon.state = {
    items = {},
    filteredOut = {},
    blacklistedCount = 0,
    filteredReasonCounts = {},
    selectedKey = nil,
    mainScrollOffset = 0,
    blacklistScrollOffset = 0,
}

local BAG_IDS = {}
for bag = 0, NUM_BAG_SLOTS do
    BAG_IDS[#BAG_IDS + 1] = bag
end

local ACTIONS = {
    DISENCHANT = {
        label = "Disenchant",
        fallbackSpell = ResolveSpellName(13262, "Disenchant"),
        canUseItem = function(item)
            if item.classID == Enum.ItemClass.Armor or item.classID == Enum.ItemClass.Weapon then
                return true
            end

            if item.classID == Enum.ItemClass.Profession then
                return true
            end

            return item.equipLoc == "INVTYPE_PROFESSION_TOOL" or item.equipLoc == "INVTYPE_PROFESSION_GEAR"
        end,
    },
    MILL = {
        label = "Mill",
        fallbackSpell = ResolveSpellName(51005, "Milling"),
        canUseItem = function(item)
            return item.classID == Enum.ItemClass.Tradegoods and item.subclassID == 9
        end,
    },
    PROSPECT = {
        label = "Prospect",
        fallbackSpell = ResolveSpellName(31252, "Prospecting"),
        canUseItem = function(item)
            return item.classID == Enum.ItemClass.Tradegoods and item.subclassID == 7
        end,
    },
}

-- Forever currently has neither Inscription nor Jewelcrafting. A spell name
-- existing in the shared client database does not mean the action is available.
if addon.isForever then
    ACTIONS.MILL = nil
    ACTIONS.PROSPECT = nil
end
addon.actions = ACTIONS

function addon:GetActionOptions()
    local options = {}
    for _, key in ipairs({ "DISENCHANT", "MILL", "PROSPECT" }) do
        local action = ACTIONS[key]
        if action then
            options[#options + 1] = { text = action.label, value = key }
        end
    end
    return options
end

local function DeepCopy(source)
    local result = {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            result[key] = DeepCopy(value)
        else
            result[key] = value
        end
    end
    return result
end

local function MergeDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = DeepCopy(value)
            else
                MergeDefaults(target[key], value)
            end
        elseif target[key] == nil then
            target[key] = value
        end
    end
end

local function GetSpellToCast(actionKey)
    local action = ACTIONS[actionKey]
    return action and action.fallbackSpell or nil
end

function addon:GetSpellToCast(actionKey)
    return GetSpellToCast(actionKey)
end

local FILTER_REASON_LABELS = {
    RARITY = "Rarity",
    ITEM_LEVEL = "iLvl",
    BIND = "Bind",
    SEARCH = "Search",
    BLACKLIST = "Blacklist",
    GEAR_SET = "Gear Set",
}

local SLOT_LABELS = {
    INVTYPE_HEAD = "Head",
    INVTYPE_NECK = "Neck",
    INVTYPE_SHOULDER = "Shoulder",
    INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest",
    INVTYPE_ROBE = "Chest",
    INVTYPE_WRIST = "Wrist",
    INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist",
    INVTYPE_LEGS = "Legs",
    INVTYPE_FEET = "Feet",
    INVTYPE_FINGER = "Ring",
    INVTYPE_TRINKET = "Trink",
    INVTYPE_SHIELD = "Shield",
    INVTYPE_HOLDABLE = "Offhand",
    INVTYPE_WEAPON = "1H",
    INVTYPE_2HWEAPON = "2H",
    INVTYPE_WEAPONMAINHAND = "Mainhand",
    INVTYPE_WEAPONOFFHAND = "Offhand",
    INVTYPE_RANGED = "Ranged",
    INVTYPE_RANGEDRIGHT = "Ranged",
    INVTYPE_THROWN = "Thrown",
    INVTYPE_RELIC = "Relic",
    INVTYPE_PROFESSION_TOOL = "Tool",
    INVTYPE_PROFESSION_GEAR = "Acc",
}

local TRACK_LABELS = {
    { pattern = "Explorer%s+%d+/%d+", label = "Expl" },
    { pattern = "Adventurer%s+%d+/%d+", label = "Adv" },
    { pattern = "Veteran%s+%d+/%d+", label = "Vet" },
    { pattern = "Champion%s+%d+/%d+", label = "Champ" },
    { pattern = "Hero%s+%d+/%d+", label = "Hero" },
    { pattern = "Myth%s+%d+/%d+", label = "Myth" },
}

function addon.FormatMoneyParts(value)
    local gold = floor(value / (COPPER_PER_SILVER * SILVER_PER_GOLD))
    local silver = floor((value % (COPPER_PER_SILVER * SILVER_PER_GOLD)) / COPPER_PER_SILVER)
    local copper = value % COPPER_PER_SILVER
    return gold, silver, copper
end

local function GetBindTypeText(bindType)
    if bindType == Enum.ItemBind.OnEquip then
        return "BoE"
    elseif bindType == Enum.ItemBind.OnAcquire or bindType == Enum.ItemBind.Quest then
        return "BoP"
    elseif bindType == Enum.ItemBind.ToWoWAccount or bindType == Enum.ItemBind.ToBnetAccount or bindType == Enum.ItemBind.ToBnetAccountUntilEquipped then
        return "Warband"
    end
    return ""
end

local function IsWarbandItem(location)
    if C_Item and C_Item.IsBoundToAccountUntilEquip and C_Item.IsBoundToAccountUntilEquip(location) then
        return true
    end
    if C_Item and C_Item.IsBoundToAccount and C_Item.IsBoundToAccount(location) then
        return true
    end
    return false
end

local function GetSlotText(equipLoc)
    if not equipLoc or equipLoc == "" then
        return ""
    end
    return SLOT_LABELS[equipLoc] or ""
end

local function GetTrackText(bagID, slotID)
    if not C_TooltipInfo or not C_TooltipInfo.GetBagItem then
        return ""
    end

    local tooltipData = C_TooltipInfo.GetBagItem(bagID, slotID)
    local lines = tooltipData and tooltipData.lines
    if not lines then
        return ""
    end

    for _, line in ipairs(lines) do
        local leftText = line and line.leftText
        if not (issecretvalue and issecretvalue(leftText)) and leftText and leftText ~= "" then
            for _, track in ipairs(TRACK_LABELS) do
                if string.match(leftText, track.pattern) then
                    return track.label
                end
            end
        end
    end

    return ""
end

local function Readable(value)
    return (not issecretvalue or not issecretvalue(value)) and (not canaccessvalue or canaccessvalue(value))
end

local function ReadItemGUID(location)
    if not C_Item or type(C_Item.GetItemGUID) ~= "function" then return nil end
    local ok,guid = pcall(C_Item.GetItemGUID,location)
    if ok and Readable(guid) and type(guid) == "string" and guid ~= "" then return guid end
end

local function BuildItemData(bagID, slotID)
    local location = ItemLocation:CreateFromBagAndSlot(bagID, slotID)
    if not C_Item.DoesItemExist(location) then
        return nil
    end

    local itemID = C_Item.GetItemID(location)
    if not itemID then
        return nil
    end

    local itemLink = C_Item.GetItemLink(location)
    if not itemLink then
        return nil
    end

    local itemName, _, itemQuality, itemLevel, _, _, _, _, itemEquipLoc, itemTexture, vendorPrice, classID, subclassID, bindType = C_Item.GetItemInfo(itemLink)
    if not itemName then
        return nil
    end

    local isWarband = IsWarbandItem(location)
    local itemSlotText = ""
    local itemTrackText = ""
    if EasyDisenchantDB and EasyDisenchantDB.selectedAction == "DISENCHANT" then
        itemSlotText = GetSlotText(itemEquipLoc)
        itemTrackText = GetTrackText(bagID, slotID)
    end

    return {
        key = bagID .. ":" .. slotID,
        guid = ReadItemGUID(location),
        bagID = bagID,
        slotID = slotID,
        location = location,
        link = itemLink,
        itemID = itemID,
        name = itemName or UNKNOWN,
        quality = itemQuality or 0,
        icon = itemTexture or 134400,
        itemLevel = C_Item.GetCurrentItemLevel(location) or itemLevel or 0,
        classID = classID,
        subclassID = subclassID,
        equipLoc = itemEquipLoc,
        slotText = itemSlotText,
        trackText = itemTrackText,
        vendorPrice = vendorPrice or 0,
        bindType = bindType,
        bindTypeText = isWarband and "Warband" or GetBindTypeText(bindType),
        isWarband = isWarband,
        isBound = C_Item.IsBound and C_Item.IsBound(location) or false,
    }
end

local function MatchesSearch(item, text)
    if text == "" then
        return true
    end
    return string.find(string.lower(item.name or ""), string.lower(text), 1, true) ~= nil
end

local function BuildGearSetLookup()
    local lookup = {}

    if not C_EquipmentSet or not C_EquipmentSet.GetEquipmentSetIDs or not C_EquipmentSet.GetItemLocations then
        return lookup
    end

    local setIDs = C_EquipmentSet.GetEquipmentSetIDs() or {}
    for _, setID in ipairs(setIDs) do
        local rawLocations = { C_EquipmentSet.GetItemLocations(setID) }
        local locations
        if #rawLocations == 1 and type(rawLocations[1]) == "table" then
            locations = rawLocations[1]
        else
            locations = rawLocations
        end

        for _, packedLocation in pairs(locations) do
            if packedLocation and packedLocation > 0 then
                local bags, bag, slot

                if EquipmentManager_GetLocationData then
                    local locationData = EquipmentManager_GetLocationData(packedLocation)
                    if locationData then
                        bags = locationData.isBags
                        bag = locationData.bag
                        slot = locationData.slot
                    end
                elseif EquipmentManager_UnpackLocation then
                    local _, _, unpackBags, _, unpackSlot, unpackBag = EquipmentManager_UnpackLocation(packedLocation)
                    bags = unpackBags
                    bag = unpackBag
                    slot = unpackSlot
                end

                if bags and bag and slot then
                    lookup[bag .. ":" .. slot] = true
                end
            end
        end
    end

    return lookup
end

local function MatchesFilters(item)
    local filters = EasyDisenchantDB.filters
    if EasyDisenchantDB.blacklist[item.itemID] then
        return false, "BLACKLIST"
    end

    local action = ACTIONS[EasyDisenchantDB.selectedAction]
    if not action or not action.canUseItem(item) then
        return false, "ACTION"
    end

    if filters.ignoreGearSets and item.inGearSet then
        return false, "GEAR_SET"
    end

    if filters.rarity == "ALL" and EasyDisenchantDB.selectedAction == "DISENCHANT" and item.quality < 2 then
        return false, "RARITY"
    end
    if filters.rarity ~= "ALL" and item.quality ~= filters.rarity then
        return false, "RARITY"
    end
    if item.itemLevel < filters.minItemLevel or item.itemLevel > filters.maxItemLevel then
        return false, "ITEM_LEVEL"
    end
    if filters.bindType == "BOE" and item.bindType ~= Enum.ItemBind.OnEquip then
        return false, "BIND"
    end
    if filters.bindType == "BOP" and item.bindType ~= Enum.ItemBind.OnAcquire and item.bindType ~= Enum.ItemBind.Quest then
        return false, "BIND"
    end
    if filters.bindType == "WARBAND" and not item.isWarband then
        return false, "BIND"
    end
    if not MatchesSearch(item, filters.search or "") then
        return false, "SEARCH"
    end
    return true, nil
end

local function IsActionCandidate(item)
    local action = ACTIONS[EasyDisenchantDB.selectedAction]
    return action and action.canUseItem(item) or false
end

local function ShouldHideFilteredItem(item, reason)
    if EasyDisenchantDB.selectedAction == "DISENCHANT" and reason == "RARITY" and (item.quality or 0) < 2 then
        return true
    end
    return false
end

-- Observe only a player-initiated secure click, never cast from Lua, and
-- select another row only after the matching cast succeeds and the original
-- item GUID is no longer carried. A moved item is not a consumed item.
local function TargetIsGone(guid)
    local ok, gone = pcall(function()
        for _, bag in ipairs(BAG_IDS) do
            local slots = C_Container.GetContainerNumSlots(bag)
            if not Readable(slots) or type(slots) ~= "number" or slots < 0 or slots > 1000 or slots ~= math.floor(slots) then return false end
            for slot=1,slots do
                local location=ItemLocation:CreateFromBagAndSlot(bag,slot)
                local exists=C_Item.DoesItemExist(location)
                if not Readable(exists) or type(exists)~="boolean" then return false end
                if exists then
                    local current=ReadItemGUID(location)
                    if not current or current==guid then return false end
                end
            end
        end
        return true
    end)
    return ok and gone
end

function addon:ObserveActionClick(item, actionKey, mouseButton, down)
    self.pendingDisenchant=nil
    if not EasyDisenchantDB.autoNext or InCombatLockdown() or actionKey~="DISENCHANT"
        or EasyDisenchantDB.selectedAction~="DISENCHANT" or down or mouseButton~="LeftButton"
        or not item or not item.guid or not item.location or ReadItemGUID(item.location) ~= item.guid
        or type(GetTime)~="function" then return end
    local started=GetTime()
    if not Readable(started) or type(started)~="number" or started~=started or started==math.huge then return end
    local ordered,found={},nil
    for i,candidate in ipairs(self.state.items) do
        if candidate.key==item.key and candidate.guid==item.guid then found=i;break end
    end
    if not found then return end
    local n=#self.state.items
    for step=1,n-1 do
        local candidate=self.state.items[(found+step-1)%n+1]
        if candidate.guid and candidate.guid~=item.guid then ordered[#ordered+1]=candidate.guid end
    end
    local pending={guid=item.guid,ordered=ordered,started=started,clickOpen=true}
    self.pendingDisenchant=pending
    if C_Timer and C_Timer.After then
        C_Timer.After(12,function() if self.pendingDisenchant==pending then self.pendingDisenchant=nil end end)
    end
end

function addon:EndObservedClick()
    -- The documented SENT event is synchronous. If no matching cast was sent
    -- inside this secure click, never associate a later independent spell.
    local p=self.pendingDisenchant
    if p then
        p.clickOpen=false
        if not p.castGUID then self.pendingDisenchant=nil end
    end
end

function addon:GetPendingDisenchant()
    local p=self.pendingDisenchant
    if not p then return nil end
    local now=GetTime()
    if InCombatLockdown() or not EasyDisenchantDB.autoNext or EasyDisenchantDB.selectedAction~="DISENCHANT"
        or not Readable(now) or type(now)~="number" or now~=now or now==math.huge or now<p.started or now-p.started>12 then
        self.pendingDisenchant=nil
        return nil
    end
    return p
end

function addon:UNIT_SPELLCAST_SENT(unit,target,castGUID,spellID)
    local p=self:GetPendingDisenchant()
    if not p then return end
    if not Readable(unit) then self.pendingDisenchant=nil;return end
    if unit~="player" then return end
    if not Readable(castGUID) or not Readable(spellID) or spellID~=13262
        or type(castGUID)~="string" or castGUID=="" or not p.clickOpen or p.castGUID then
        self.pendingDisenchant=nil
        return
    end
    p.castGUID=castGUID
end

function addon:CheckDisenchantConfirmation()
    local p=self:GetPendingDisenchant()
    if p and p.succeeded and p.bagObserved then
        -- One observation pair only. A present/unreadable GUID does not
        -- authorize a later unrelated bag change to count as a disenchant.
        self.pendingDisenchant=nil
        if TargetIsGone(p.guid) then
            self.state.nextCandidates=p.ordered
            return true
        end
    end
end

function addon:UNIT_SPELLCAST_SUCCEEDED(unit,castGUID,spellID)
    local p=self:GetPendingDisenchant()
    if not p then return end
    if not Readable(unit) or not Readable(castGUID) or not Readable(spellID) then self.pendingDisenchant=nil;return end
    if unit~="player" then return end
    if not p.castGUID or p.castGUID~=castGUID or spellID~=13262 then self.pendingDisenchant=nil;return end
    p.succeeded=true
    if self:CheckDisenchantConfirmation() then self:RefreshItems() end
end

function addon:CancelObservedDisenchant(unit,castGUID,spellID)
    local p=self:GetPendingDisenchant()
    if not p then return end
    if not Readable(unit) or not Readable(castGUID) or not Readable(spellID)
        or (unit=="player" and (not p.castGUID or p.castGUID==castGUID or spellID==13262)) then
        self.pendingDisenchant=nil
    end
end
addon.UNIT_SPELLCAST_FAILED=addon.CancelObservedDisenchant
addon.UNIT_SPELLCAST_FAILED_QUIET=addon.CancelObservedDisenchant
addon.UNIT_SPELLCAST_INTERRUPTED=addon.CancelObservedDisenchant

function addon:RefreshItems()
    -- Keep the displayed list and protected item targets in sync.
    if InCombatLockdown() then
        return
    end
    if self.ResetPriceCache then
        self:ResetPriceCache()
    end
    local previousSelected=self:GetSelectedItem()
    local actionChanged=self.state.lastAction~=EasyDisenchantDB.selectedAction
    self.state.lastAction=EasyDisenchantDB.selectedAction
    if actionChanged then self.state.initialSelectionDone=false;self.pendingDisenchant=nil;self.state.nextCandidates=nil end
    wipe(self.state.items)
    wipe(self.state.filteredOut)
    self.state.blacklistedCount = 0
    wipe(self.state.filteredReasonCounts)
    local gearSetLookup = BuildGearSetLookup()

    for _, bagID in ipairs(BAG_IDS) do
        local numSlots = C_Container.GetContainerNumSlots(bagID) or 0
        for slotID = 1, numSlots do
            local item = BuildItemData(bagID, slotID)
            if item then
                item.inGearSet = gearSetLookup[item.key] or false
                if IsActionCandidate(item) then
                    local ok, reason = MatchesFilters(item)
                    if ok then
                        self.state.items[#self.state.items + 1] = item
                    elseif not ShouldHideFilteredItem(item, reason) then
                        item.filteredReason = FILTER_REASON_LABELS[reason] or reason
                        self.state.filteredOut[#self.state.filteredOut + 1] = item
                        local label = FILTER_REASON_LABELS[reason] or reason
                        self.state.filteredReasonCounts[label] = (self.state.filteredReasonCounts[label] or 0) + 1
                        if reason == "BLACKLIST" then
                            self.state.blacklistedCount = (self.state.blacklistedCount or 0) + 1
                        end
                    else
                        item.filteredReason = nil
                    end
                end
            end
        end
    end

    local marginSort=EasyDisenchantDB.selectedAction=="DISENCHANT" and EasyDisenchantDB.pricing.sortMode=="MARGIN" and self.GetDisenchantMargin
    if marginSort then
        for _, item in ipairs(self.state.items) do item.margin=self:GetDisenchantMargin(item) end
    end
    table.sort(self.state.items, function(left, right)
        if marginSort then
            if (left.margin~=nil) ~= (right.margin~=nil) then return left.margin~=nil end
            if left.margin~=nil and left.margin~=right.margin then return left.margin>right.margin end
        end
        if left.quality ~= right.quality then
            return left.quality > right.quality
        end
        if left.itemLevel ~= right.itemLevel then
            return left.itemLevel > right.itemLevel
        end
        if left.name~=right.name then return left.name < right.name end
        return left.key<right.key
    end)

    table.sort(self.state.filteredOut, function(left, right)
        return left.name < right.name
    end)

    self.state.mainScrollOffset = math.min(self.state.mainScrollOffset or 0, math.max(0, #self.state.items - 10))

    if EasyDisenchantDB.selectedAction=="DISENCHANT" then
        self.state.selectedKey=nil
        local nextCandidates=self.state.nextCandidates
        self.state.nextCandidates=nil
        if nextCandidates then
            local byGUID={}
            for index,item in ipairs(self.state.items) do if item.guid then byGUID[item.guid]={item=item,index=index} end end
            for _,guid in ipairs(nextCandidates) do
                local candidate=byGUID[guid]
                if candidate then
                    self.state.selectedKey=candidate.item.key
                    if candidate.index <= self.state.mainScrollOffset or candidate.index > self.state.mainScrollOffset+10 then
                        self.state.mainScrollOffset=math.min(candidate.index-1,math.max(0,#self.state.items-10))
                    end
                    break
                end
            end
        elseif previousSelected then
            for _,item in ipairs(self.state.items) do
                if previousSelected.guid and item.guid==previousSelected.guid then
                    self.state.selectedKey=item.key;break
                end
            end
        end
        -- Initial population may select a row; losing a selection during a
        -- later bag update must not silently arm a different item.
        if not self.state.initialSelectionDone and self.state.items[1] then
            self.state.initialSelectionDone=true
            if not self.state.selectedKey then self.state.selectedKey=self.state.items[1].key end
        end
    else
        local stillExists=false
        for _,item in ipairs(self.state.items) do
            if item.key==self.state.selectedKey then stillExists=true;break end
        end
        if not stillExists then self.state.selectedKey=self.state.items[1] and self.state.items[1].key end
    end

    if self.RefreshUI then
        self:RefreshUI()
    end
end

function addon:GetSelectedItem()
    for _, item in ipairs(self.state.items) do
        if item.key == self.state.selectedKey then
            return item
        end
    end
    return nil
end

function addon:SetSelectedItem(itemKey)
    self.pendingDisenchant=nil
    self.state.selectedKey = itemKey
    if self.RefreshUI then
        self:RefreshUI()
    end
end

function addon:ShowMessage(text)
    UIErrorsFrame:AddMessage("|cff4cc9f0EasyDisenchant:|r " .. text, 1.0, 0.82, 0)
end

function addon:GetExcludedBreakdownText(limit)
    local parts = {}
    for reason, count in pairs(self.state.filteredReasonCounts or {}) do
        if count and count > 0 then
            parts[#parts + 1] = {
                reason = reason,
                count = count,
            }
        end
    end

    table.sort(parts, function(left, right)
        if left.count ~= right.count then
            return left.count > right.count
        end
        return left.reason < right.reason
    end)

    local shown = {}
    local maxShown = math.min(limit or #parts, #parts)
    for index = 1, maxShown do
        local part = parts[index]
        shown[#shown + 1] = string.format("%d by %s", part.count, part.reason)
    end

    if #parts > maxShown then
        local remaining = 0
        for index = maxShown + 1, #parts do
            remaining = remaining + parts[index].count
        end
        shown[#shown + 1] = string.format("%d other", remaining)
    end

    return table.concat(shown, ", ")
end

function addon:IsLockedByCombat()
    return InCombatLockdown()
end

function addon:BlacklistItem(item)
    self.pendingDisenchant=nil
    if not item then
        return
    end
    EasyDisenchantDB.blacklist[item.itemID] = item.name
    if self.state.selectedKey == item.key then
        self.state.selectedKey = nil
    end
    self:RefreshItems()
end

function addon:RemoveFromBlacklist(itemID)
    self.pendingDisenchant=nil
    EasyDisenchantDB.blacklist[itemID] = nil
    self:RefreshItems()
end

function addon:ResetTransientFilters()
    self.pendingDisenchant=nil
    EasyDisenchantDB.filters.rarity = "ALL"
    EasyDisenchantDB.filters.bindType = "ALL"
    if self.RefreshFilterSelectors then
        self:RefreshFilterSelectors()
    end
    self:RefreshItems()
end

function addon:ToggleWindow()
    if InCombatLockdown() then
        self:ShowMessage("The window cannot be toggled during combat.")
        return
    end
    if not self.mainFrame then
        return
    end
    if self.mainFrame:IsShown() then
        self:ResetTransientFilters()
        if self.blacklistFrame and self.blacklistFrame:IsShown() then
            self.blacklistFrame:Hide()
        end
        self.mainFrame:Hide()
    else
        self.mainFrame:Show()
        if self.RefreshFilterSelectors then
            self:RefreshFilterSelectors()
        end
        self:RefreshItems()
    end
end

function addon:ToggleBlacklistWindow()
    if not self.blacklistFrame then
        return
    end
    if self.blacklistFrame:IsShown() then
        self.blacklistFrame:Hide()
    else
        self.blacklistFrame:Show()
        self:RefreshBlacklistUI()
    end
end

function addon:ToggleAllWindows()
    if InCombatLockdown() then
        self:ShowMessage("The windows cannot be toggled during combat.")
        return
    end
    self:ToggleWindow()
    self:ToggleBlacklistWindow()
end

function addon:GetBlacklistEntries()
    local entries = {}
    for itemID, label in pairs(EasyDisenchantDB.blacklist) do
        entries[#entries + 1] = { itemID = itemID, label = label }
    end
    table.sort(entries, function(left, right)
        return tostring(left.label) < tostring(right.label)
    end)
    return entries
end

function addon:SetMainScrollOffset(offset)
    self.state.mainScrollOffset = math.max(0, floor(offset or 0))
    if self.RefreshUI then
        self:RefreshUI()
    end
end

function addon:SetBlacklistScrollOffset(offset)
    self.state.blacklistScrollOffset = math.max(0, floor(offset or 0))
    if self.RefreshBlacklistUI then
        self:RefreshBlacklistUI()
    end
end

function addon:InitializeDatabase()
    if type(EasyDisenchantDB) ~= "table" then
        EasyDisenchantDB = DeepCopy(self.defaults)
    else
        MergeDefaults(EasyDisenchantDB, self.defaults)
    end

    if EasyDisenchantDB.minimap.hide == nil and EasyDisenchantDB.minimap.hidden ~= nil then
        EasyDisenchantDB.minimap.hide = EasyDisenchantDB.minimap.hidden
    end

    if EasyDisenchantDB.minimap.minimapPos == nil and EasyDisenchantDB.minimap.angle ~= nil then
        EasyDisenchantDB.minimap.minimapPos = EasyDisenchantDB.minimap.angle
    end

    if not ACTIONS[EasyDisenchantDB.selectedAction] then
        EasyDisenchantDB.selectedAction = "DISENCHANT"
        EasyDisenchantDB.selectedItem = nil
        self.state.selectedKey = nil
    end
    if EasyDisenchantDB.pricing.sortMode~="MARGIN" then EasyDisenchantDB.pricing.sortMode="QUALITY" end
    local warning=EasyDisenchantDB.pricing.warnGold
    if type(warning)~="number" or warning~=warning or warning<0 or warning>1000000 then EasyDisenchantDB.pricing.warnGold=100 end
    EasyDisenchantDB.autoNext=EasyDisenchantDB.autoNext==true
    EasyDisenchantDB.pricing.warnValuable=EasyDisenchantDB.pricing.warnValuable~=false
    for _, key in ipairs({"ahSource", "deSource"}) do
        local source = EasyDisenchantDB.pricing[key]
        if source ~= "AUTO" and source ~= "TSM" and source ~= "AUCTIONATOR" then
            EasyDisenchantDB.pricing[key] = "AUTO"
        end
    end
end

function addon:RegisterMinimapLauncher()
    if self.ldbLauncher then
        return
    end

    self.ldbLauncher = LDB:NewDataObject(addonName or "EasyDisenchant", {
        type = "launcher",
        icon = "Interface\\Icons\\INV_Enchant_Disenchant",
        label = "EasyDisenchant",
        OnClick = function(_, button)
            if IsShiftKeyDown() then
                EasyDisenchantDB.minimap.hide = false
                EasyDisenchantDB.minimap.minimapPos = 220
                self:RefreshMinimapButton()
                return
            end

            if button == "RightButton" then
                self:ToggleBlacklistWindow()
            else
                self:ToggleWindow()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("EasyDisenchant")
            tooltip:AddLine("Left-click: toggle main window", 1, 1, 1)
            tooltip:AddLine("Right-click: toggle blacklist", 1, 1, 1)
            tooltip:AddLine("Shift-click: reset minimap button position", 1, 1, 1)
        end,
    })

    LDBIcon:Register("EasyDisenchant", self.ldbLauncher, EasyDisenchantDB.minimap)
end

function addon:HandleSlashCommand(message)
    local command = string.lower(strtrim(message or ""))
    if command == "help" or command == "?" then
        self:ShowMessage("Commands: /sde, /sde blacklist, /sde minimap, /sde button [show|hide], /sde refresh, /sde resetpos")
        return
    end
    if command == "button" or command == "button show" or command == "button hide" then
        local show = command == "button show" or (command == "button" and not EasyDisenchantDB.showProfessionButton)
        self:SetProfessionButtonShown(show)
        self:ShowMessage((show and "Professions button enabled." or "Professions button hidden.") .. (InCombatLockdown() and " Applies after combat." or ""))
        return
    end
    if command == "refresh" then
        self:RefreshItems()
        return
    end
    if command == "blacklist" then
        self:ToggleBlacklistWindow()
        return
    end
    if command == "minimap" then
        EasyDisenchantDB.minimap.hide = false
        EasyDisenchantDB.minimap.minimapPos = EasyDisenchantDB.minimap.minimapPos or 220
        if self.RefreshMinimapButton then
            self:RefreshMinimapButton()
        end
        self:ShowMessage("Minimap button restored.")
        return
    end
    if command == "resetpos" then
        if InCombatLockdown() then
            self:ShowMessage("Window positions cannot be reset during combat.")
            return
        end
        if self.ResetWindowPositions then
            self:ResetWindowPositions()
        end
        self:ShowMessage("Window positions reset.")
        return
    end
    self:ToggleWindow()
end

function addon:RegisterSlashCommands()
    SLASH_EASYDISENCHANT1 = "/easydisenchant"
    SLASH_EASYDISENCHANT2 = "/ed"
    SLASH_EASYDISENCHANT3 = "/sde"
    SlashCmdList.EASYDISENCHANT = function(message)
        addon:HandleSlashCommand(message)
    end
end

function addon:RegisterCompartment()
end

frame:SetScript("OnEvent", function(_, event, ...)
    if addon[event] then
        addon[event](addon, ...)
    end
end)

function addon:ADDON_LOADED(loadedAddon)
    if loadedAddon == "Blizzard_Professions" and self.UpdateProfessionButton then
        self:UpdateProfessionButton()
    end
    if loadedAddon ~= "EasyDisenchant" then
        return
    end
    self:InitializeDatabase()
    self:RegisterSlashCommands()
    self:RegisterCompartment()
    if self.InitializeUI then
        self:InitializeUI()
    end
    self:RegisterMinimapLauncher()
    self:RegisterSettings()
    self:RefreshItems()
end

function addon:BAG_UPDATE_DELAYED()
    local p=self:GetPendingDisenchant()
    if p then p.bagObserved=true;self:CheckDisenchantConfirmation() end
    self:RefreshItems()
end

function addon:PLAYER_REGEN_DISABLED()
    self.pendingDisenchant=nil
    if self.RefreshCombatState then
        self:RefreshCombatState()
    end
end

function addon:PLAYER_REGEN_ENABLED()
    self:RefreshItems()
    if self.mainFrame and self.mainFrame:IsShown() and self.escapeFrame then
        self.escapeFrame:Show()
    end
    if self.UpdateProfessionButton then
        self:UpdateProfessionButton()
    end
    if self.RefreshCombatState then
        self:RefreshCombatState()
    end
end

function addon:SKILL_LINES_CHANGED()
    self.pendingDisenchant=nil
    self:RefreshItems()
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("SKILL_LINES_CHANGED")
for _,event in ipairs({"UNIT_SPELLCAST_SENT","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED","UNIT_SPELLCAST_FAILED_QUIET","UNIT_SPELLCAST_INTERRUPTED"}) do
    frame:RegisterEvent(event)
end

function EasyDisenchant_ToggleWindow()
    addon:ToggleWindow()
end

function EasyDisenchant_ToggleBlacklist()
    addon:ToggleBlacklistWindow()
end

function EasyDisenchant_DispatchSelected()
    addon:ShowMessage("Use the EasyDisenchant window buttons to perform actions.")
end

function EasyDisenchant_ToggleAll()
    addon:ToggleAllWindows()
end

function EasyDisenchant_AddonCompartmentClick(_, buttonName)
    if IsShiftKeyDown() then
        EasyDisenchantDB.minimap.hide = not EasyDisenchantDB.minimap.hide
        addon:RefreshMinimapButton()
        return
    end

    if buttonName == "RightButton" then
        addon:ToggleBlacklistWindow()
    else
        addon:ToggleWindow()
    end
end

function EasyDisenchant_AddonCompartmentEnter(_, menuButtonFrame)
    if not menuButtonFrame then
        return
    end

    if MenuUtil and MenuUtil.ShowTooltip then
        MenuUtil.ShowTooltip(menuButtonFrame, function(tooltip)
            tooltip:AddLine("EasyDisenchant")
            tooltip:AddLine("Left-click: toggle main window", 1, 1, 1)
            tooltip:AddLine("Right-click: toggle blacklist", 1, 1, 1)
            tooltip:AddLine("Shift-click: toggle minimap icon", 1, 1, 1)
        end)
    end
end

function EasyDisenchant_AddonCompartmentLeave(_, menuButtonFrame)
    if MenuUtil and MenuUtil.HideTooltip and menuButtonFrame then
        MenuUtil.HideTooltip(menuButtonFrame)
    end
end
