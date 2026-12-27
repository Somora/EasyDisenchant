local addon = EasyDisenchant
local providers = {}

local function ValidPrice(value)
    if (issecretvalue and issecretvalue(value)) or (canaccessvalue and not canaccessvalue(value)) then return nil end
    if type(value) ~= "number" or value ~= value or value <= 0 or value == math.huge then return nil end
    value = math.floor(value)
    return value > 0 and value or nil
end

providers.TSM = function(kind, item)
    if not TSM_API or type(TSM_API.GetCustomPriceValue) ~= "function" or type(TSM_API.ToItemString) ~= "function" then return nil end
    local itemString = TSM_API.ToItemString(item.link)
    if not itemString then return nil end
    return TSM_API.GetCustomPriceValue(kind == "AH" and "DBMarket" or "Destroy", itemString)
end

providers.AUCTIONATOR = function(kind, item)
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    local fn = api and api[kind == "AH" and "GetAuctionPriceByItemLink" or "GetDisenchantPriceByItemLink"]
    if type(fn) ~= "function" then return nil end
    return fn("EasyDisenchant", item.link)
end

function addon:ResetPriceCache()
    self.priceCache = {}
end

function addon:GetItemPrice(item, kind)
    if not item or not item.link or (kind ~= "AH" and kind ~= "DE") then return nil, nil, "unavailable" end
    if kind == "AH" and item.isBound then return nil, nil, "bound" end
    if kind == "DE" and EasyDisenchantDB.selectedAction ~= "DISENCHANT" then return nil, nil, "not_disenchant" end
    local preference = EasyDisenchantDB.pricing[kind == "AH" and "ahSource" or "deSource"]
    local order = preference == "AUTO" and {"TSM", "AUCTIONATOR"} or {preference}
    self.priceCache = self.priceCache or {}
    local key = kind .. ":" .. tostring(preference) .. ":" .. item.link
    local cached = self.priceCache[key]
    if cached then return cached.value, cached.source, cached.reason end
    for _, source in ipairs(order) do
        local provider = providers[source]
        if provider then
            -- Optional integrations may not be initialized, or may reject an item.
            local ok, value = pcall(provider, kind, item)
            value = ok and ValidPrice(value) or nil
            if value then
                self.priceCache[key] = {value=value, source=source}
                return value, source
            end
        end
    end
    self.priceCache[key] = {reason="unavailable"}
    return nil, nil, "unavailable"
end

function addon:FormatPrice(value)
    if not value then return "—" end
    local gold, silver, copper = self.FormatMoneyParts(value)
    if gold > 0 then return string.format("%dg %02ds", gold, silver) end
    return string.format("%ds %02dc", silver, copper)
end

function addon:GetPriceDescription(kind, source, reason)
    if reason == "bound" then return "Not applicable: this item is bound and cannot be auctioned." end
    if reason == "not_disenchant" then return "DE estimates are only shown for Disenchant." end
    if not source then return "No estimate available. Install a supported price addon and update its price data. Some items or clients have no DE data." end
    if source == "TSM" then
        return kind == "AH" and "Source: TSM DBMarket (estimated market value)." or "Source: TSM Destroy (estimated average material value, using TSM's configured material price source)."
    end
    return kind == "AH" and "Source: Auctionator (last stored scan price)." or "Source: Auctionator (estimated disenchant material value)."
end

-- Comparison is an estimate of opportunity cost, not guaranteed profit.
-- Missing or non-applicable values cannot be treated as zero.
function addon:GetDisenchantMargin(item)
    if EasyDisenchantDB.selectedAction ~= "DISENCHANT" then return nil end
    local ah, ahSource = self:GetItemPrice(item, "AH")
    local de, deSource = self:GetItemPrice(item, "DE")
    if not ah or not de then return nil end
    return de-ah, ahSource, deSource
end

function addon:GetValueWarning(item)
    if not item or EasyDisenchantDB.selectedAction ~= "DISENCHANT" or not EasyDisenchantDB.pricing.warnValuable then return nil end
    if item.inGearSet then return "Equipment set item — check before destroying." end
    if item.quality and item.quality >= 4 then return "Epic or higher quality — review before destroying." end
    local ah = self:GetItemPrice(item, "AH")
    local de = self:GetItemPrice(item, "DE")
    local threshold = EasyDisenchantDB.pricing.warnGold * 10000
    if ah and threshold > 0 and ah >= threshold then return "High estimated AH value ("..self:FormatPrice(ah)..")." end
    if ah and de and ah > de then return "Estimated AH value exceeds DE value." end
end

function addon:FormatMargin(value)
    if value == nil then return "unknown" end
    local g,s,c = self.FormatMoneyParts(math.abs(value))
    return string.format("%s%dg %ds %dc",value < 0 and "-" or "+",g,s,c)
end
