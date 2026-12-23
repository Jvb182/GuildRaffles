local _,G=...

-- Forever 1.60.1. Item IDs are stable across languages. Source for the
-- Scarce drops: Wowhead's Forever item pages, /forever/item=<itemID>.
-- A Scarce reagent also has an ordinary color. Check this before quality.
local scarce={
    [249391]=true, [249425]=true, [249426]=true, -- Pyrite, Bauxite, Pitchblende
    [249399]=true, [249424]=true, [249274]=true, -- Frilled Lichen, Rosecap, Stranglevine
    [249427]=true, [249428]=true, [249429]=true, -- Pristine Leather, Hide, Scale
}

-- The client reports reagent status, not drop sources. Auto-suggest bulk
-- credit only for known gathered or looted materials. All other reagents
-- still appear for host review, including items added in later patches.
local farmable={}
for _,id in ipairs({
    2589,2592,4306,4338,14047,14256, -- cloth
    2318,2319,4234,4304,8170,783,4232,4235,8169,8171, -- leather and hides
    2770,2771,2772,2775,2776,3858,7911,10620, -- raw ore
    2835,2836,2838,7912,12365, -- stone
    765,785,2447,2449,2450,2452,2453,3355,3356,3357,3358,3369,3818,3819,
    3820,3821,4625,8153,8831,8836,8838,8839,8845,8846,13463,13464,13465,
    13466,13467,13468, -- herbs
    774,818,1206,1210,1529,1705,3864,7909,7910,12361,12363,12364,12799,12800, -- gems
}) do farmable[id]=true end

local rates,tiers={},{}
for i,tier in ipairs(G.reagentTiers) do
    if i<=3 then rates[i]=tier[2] end
    tiers[tier[2]]=tier[1]:match("^%S+")
end

local function scarceTooltip(inbox,slot)
    if not G.features.mailCredits or not inbox or not C_TooltipInfo or not C_TooltipInfo.GetInboxItem then return false end
    local data=C_TooltipInfo.GetInboxItem(inbox,slot)
    for _,line in ipairs(data and data.lines or {}) do
        -- A name, flavor text or a phrase containing "scarce" is insufficient.
        if G.clean(line.leftText)=="Scarce" or G.clean(line.rightText)=="Scarce" then return true end
    end
    return false
end

local function pending()
    return {blocked=true,reason="Item data unavailable. Wait a moment and scan again."}
end

-- Forever GetItemInfo returns itemQuality at 3 and isCraftingReagent at 17.
local function itemMetadata(...)
    return select(1,...),select(3,...),select(17,...)
end
local function inspectItem(id)
    return itemMetadata(C_Item.GetItemInfo(id))
end

-- nil means a confirmed non-reagent. Missing or restricted metadata must
-- never turn an attachment into an ordinary white reagent.
function G.reagentInfo(id,inbox,slot)
    local ok,name,quality,reagent=pcall(inspectItem,id)
    if not ok or (issecretvalue and (issecretvalue(name) or issecretvalue(quality) or issecretvalue(reagent))) then
        return pending()
    end
    if not name or reagent==nil then
        if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        return pending()
    end
    if not reagent then return end
    local isScarce=scarce[id]
    if not isScarce then
        local readable,marked=pcall(scarceTooltip,inbox,slot)
        if not readable then return pending() end
        isScarce=marked
    end
    local rate=isScarce and 10 or rates[quality]
    local result={quality=quality,rate=rate,tier=tiers[rate]}
    if not rate then
        result.reason="Unrated reagent. Verify it is farmable and choose tickets per item."
    elseif not isScarce and not farmable[id] then
        result.reason="Verify this reagent is farmable and confirm tickets per item."
    end
    return result
end

-- Build one exact roster index per scan. A short name in a regional realm
-- never proves which character sent the letter, even if only one matches.
function G.reagentRoster()
    local members,complete=G.guildRoster()
    local roster={}
    for _,name in ipairs(members) do roster[name]=true end
    return function(sender)
        local name=G.identity(sender)
        if not name then return nil,"Sender needs a full character name." end
        if not roster[name] then
            return nil,complete and "Sender is outside the guild." or "Guild roster unavailable or incomplete. Scan again."
        end
        return name
    end
end

function G.reagentAward(row,reviewed,override)
    if row.blocked then return nil,row.reason end
    if row.reason and (not reviewed or not override) then return nil,"Verify eligibility and select a rate first." end
    local rate=override or row.rate
    if not tiers[rate] or (override and override~=row.rate and (not reviewed or not row.reason)) then
        return nil,"Check the rate before crediting this item."
    end
    return row.count*rate,tiers[rate],rate
end
