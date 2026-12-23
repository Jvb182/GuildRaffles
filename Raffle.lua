local _, G = ...
-- Build flags are independent of saved character preferences. See MAILBOX.md.
G.features = { mailCredits = false }
local floor = math.floor
G.types = { "Pets", "Cosmetics", "Professions", "Other" }
G.phases = { draft = "Draft", open = "Entries open", locked = "Entries locked", done = "Complete", cancelled = "Cancelled" }

function G.clean(s)
    return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("[|~^%c]", " "):gsub("%s+", " "):match("^%s*(.-)%s*$"))
end

function G.number(n, limit)
    if type(n) == "string" and n:match("^%d+$") then n = tonumber(n) end
    if type(n) == "number" and n >= 0 and n <= (limit or 100000) and n == floor(n) then return n end
end

local function titleCase(name)
    -- Bytewise case conversion in some locales corrupts UTF-8 character names.
    local first=name:sub(1,1):gsub("[a-z]",string.upper)
    return first .. name:sub(2):gsub("[A-Z]",string.lower)
end

-- Forever uses both names. Addon messages can append an internal realm.
function G.identity(raw)
    if type(raw) ~= "string" or #raw > 90 then return end
    local trimmed = raw:match("^%s*(.-)%s*$")
    if G.regional then
        local display = trimmed:match("^([^-]+)") or ""
        local first,last = display:match("^([%a\128-\255']+)%s+([%a\128-\255']+)$")
        if not first or #first > 48 or #last > 48 then return end
        return titleCase(first) .. " " .. titleCase(last)
    end
    local name, realm = trimmed:match("^([^%s%-]+)%-(.+)$")
    if not name then name, realm = trimmed, "" end
    if name == "" or #name > 48 or name:find("[^%a\128-\255]") then return end
    if realm == "" then realm = G.realm end
    realm = realm:gsub("%s", "")
    if realm == "" or realm:find("[^%w'\128-\255%-]") then return end
    if realm:lower() == G.realm:lower() then realm = G.realm end
    return titleCase(name) .. "-" .. realm
end

-- A host can keep a first-name-only row for manual entries. Never use
-- that shortcut to identify a network sender or the owner of a roll.
function G.ledgerName(raw)
    local full = G.identity(raw)
    if full or not G.regional or type(raw)~="string" then return full end
    local first = raw:match("^%s*([%a\128-\255']+)%s*$")
    if first and #first<=48 and first:find("[%a\128-\255]") then return titleCase(first) end
end

function G.matchDonor(r, first)
    local match, ambiguous
    local function check(full)
        if full and full:match("^(%S+) ") == first then
            if match and match ~= full then ambiguous = true end
            match = full
        end
    end
    check(r.host)
    for name in pairs(r.people) do check(name) end
    if G.rosterMatches then
        local matches = G.rosterMatches(first)
        for _,name in ipairs(matches) do check(name) end
    end
    if ambiguous then return nil, "More than one "..first..". Add the last name to choose the right player." end
    return match or first
end

function G.short(name)
    local character, realm = name:match("^([^-]+)%-(.+)$")
    if realm and realm:lower() == G.realm:lower() then return character end
    return name
end

-- Weighted mail uses one point per ticket. This keeps the ledger, manual
-- corrections, transfers and older clients on the same arithmetic.
G.reagentUnit="Reagent points"
G.reagentTiers={{"White / Apprentice",1},{"Green / Journeyman",2},{"Blue / Expert",5},{"Scarce",10}}
G.reagentRates="White 1   /   Green 2   /   Blue 5   /   Scarce 10"
function G.rateLabel(r)
    if r.reagents then return "Farmable crafting reagents" end
    return r.rate.." "..r.unit.." per ticket"
end

function G.new(title, unit, rate, id)
    title, unit, rate = G.clean(title), G.clean(unit), G.number(rate)
    if title == "" or #title > 58 then return nil, "Give the raffle a name up to 58 bytes." end
    if unit == "" or #unit > 32 or not rate or rate == 0 then return nil, "Enter an entry item and a positive number per ticket." end
    return { id = id, title = title, unit = unit, rate = rate, host = G.me,
        phase = "draft", rev = 1, people = {}, bundles = {} }
end

function G.names(r)
    local names = {}
    for name in pairs(r.people) do names[#names+1] = name end
    table.sort(names)
    return names
end

function G.balance(r, name)
    local person = r.people[name]
    if not person then return 0, 0, 0 end
    local earned = floor(person.donated / r.rate) + person.extra + G.materialBonus(r,person)
    local used = 0
    for _, n in pairs(person.bids) do used = used + n end
    return earned - used, earned, used
end

-- Ranges are computed identically everywhere, independent of the order bids arrived.
function G.entries(r, index)
    local rows, total = {}, 0
    local excluded = {}
    if r.unique then
        local order = r.bundles[index].order or math.huge
        for _,b in ipairs(r.bundles) do
            if b.roll and b.order and b.order<order and b.winner then excluded[b.winner]=true end
        end
    end
    for _, name in ipairs(G.names(r)) do
        local person = r.people[name]
        local n = person.bids[index] or 0
        if n > 0 and not excluded[name] then
            rows[#rows+1] = { name = name, count = n, first = total + 1, last = total + n,
                proxy = person.proxy[index] }
            total = total + n
        end
    end
    return rows, total
end

function G.winner(r, index)
    local roll = r.bundles[index].roll
    if roll then
        for _, row in ipairs(G.entries(r, index)) do
            if row.last >= roll then return row.name end
        end
    end
end

function G.bundle(r, index, title, category, contents, items)
    if r.phase ~= "draft" then return nil, "Bundles are fixed once entries open." end
    if index < 1 or index > #r.bundles + 1 or index > 24 then return nil, "Up to 24 bundles per raffle." end
    title, contents = G.clean(title), G.clean(contents)
    if title == "" or #title > 45 or not G.types[category] then return nil, "Enter a short bundle name." end
    items = items or {}
    if (#items == 0 and contents == "") or #contents > 220 then return nil, "Add a linked item or a short prize description." end
    if #items > 12 then return nil, "Up to 12 items per bundle." end
    for _, row in ipairs(items) do
        if not G.number(row.id,9999999) or row.id < 1 or not G.number(row.qty,9999) or row.qty < 1 then
            return nil,"Use positive item IDs and quantities."
        end
    end
    for i, bundle in ipairs(r.bundles) do
        if i ~= index and title:lower() == bundle.title:lower() then return nil, "That bundle already exists." end
    end
    r.bundles[index] = { title = title, category = category, contents = contents, items = items }
    return true
end

function G.credit(r, name, donated, extra, fromSnapshot)
    if r.phase ~= "draft" and r.phase ~= "open" then return nil, "The ledger is locked." end
    name, donated, extra = G.ledgerName(name), G.number(donated, 10000000), G.number(extra)
    if not name or not donated or not extra then return nil, "Check the character name and totals." end
    local prior = name
    if G.regional and not fromSnapshot then
        if not name:find(" ") then
            local resolved, err = G.matchDonor(r,name)
            if not resolved then return nil,err end
            name = resolved
        end
        local first = name:match("^(%S+) ")
        prior = first and r.people[first] and first or name
    end
    local earnedNow = floor(donated/r.rate)+extra+G.materialBonus(r,r.people[prior])
    local members, total = 0, earnedNow
    for key in pairs(r.people) do
        members = members + 1
        if key:lower() == prior:lower() then
            if prior==name then name=key end
            prior=key
        else
            local _, earned = G.balance(r, key)
            total = total + earned
        end
    end
    if total > 100000 then return nil, "This raffle supports 100,000 tickets." end
    if not r.people[prior] and members >= 200 then return nil, "This raffle supports 200 players." end
    local _, _, used = G.balance(r, prior)
    if used > earnedNow then return nil, "Reduce their entries before lowering this credit." end
    local p = r.people[prior] or { bids = {}, proxy = {}, seq = 0 }
    if prior~=name then
        if r.people[name] then return nil,"Both names already have credits. Check the ledger." end
        r.people[prior] = nil
    end
    p.donated, p.extra = donated, extra
    r.people[name] = p
    return true,nil,name
end

function G.bid(r, name, index, amount, expected, proxy)
    if r.phase ~= "open" then return nil, "Entries are closed." end
    local p = r.people[name]
    if not p then return nil, "Ask the host to record your entry first." end
    if expected ~= p.seq then return nil, "Your entries changed. Check the ledger and try again." end
    amount = G.number(amount)
    if not r.bundles[index] or not amount then return nil, "Enter a whole ticket count." end
    if amount > G.balance(r, name) + (p.bids[index] or 0) then return nil, "You need more unspent tickets." end
    p.bids[index] = amount > 0 and amount or nil
    p.proxy[index] = amount > 0 and proxy or nil
    p.seq = p.seq + 1
    return true
end

function G.advance(r)
    if r.phase == "draft" then
        if #r.bundles == 0 then return nil, "Add at least one bundle." end
        r.phase = "open"
    elseif r.phase == "open" then
        local count = 0
        for name in pairs(r.people) do
            local _, _, used = G.balance(r, name)
            count = count + used
        end
        if count == 0 then return nil, "Place entries before locking the draw." end
        r.phase = "locked"
    else return nil, "This board is already locked." end
    return true
end

function G.cancel(r)
    if r.phase ~= "open" then return nil,"Only an empty open raffle can be cancelled." end
    for name in pairs(r.people) do
        local _,_,used = G.balance(r,name)
        if used > 0 then return nil,"Entries have been placed. Use Close entries to finish this raffle." end
    end
    r.phase = "cancelled"
    return true
end

function G.record(r, index, roll)
    local b = r.bundles[index]
    if r.phase ~= "locked" or not b or b.roll then return nil, "Only undrawn locked bundles can be rolled." end
    local _, total = G.entries(r, index)
    roll = G.number(roll, total)
    if not roll or roll == 0 then return nil, "Roll outside ticket range." end
    b.roll = roll
    b.order = 1
    for _,other in ipairs(r.bundles) do
        if other~=b and other.roll then b.order=math.max(b.order,(other.order or 0)+1) end
    end
    b.winner=G.winner(r,index)
    for i, bundle in ipairs(r.bundles) do
        local _, size = G.entries(r, i)
        if size > 0 and not bundle.roll then return true end
    end
    r.phase = "done"
    return true
end
