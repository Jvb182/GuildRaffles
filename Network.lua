local _, G = ...
local prefix = "GuildDraw2"
local chunkSize, maxChunks = 194, 440
G.sharedLock = setmetatable({}, { __mode = "k" })
local function fields(s, sep)
    local t = {}
    for part in (s .. sep):gmatch("(.-)%" .. sep) do t[#t+1] = part end
    return t
end

-- Only printable delimiter-free fields go on the wire. No executable deserialization.
local function itemsText(b)
    local items = {}
    for _,item in ipairs(b.items) do items[#items+1] = item.id .. "x" .. item.qty end
    return table.concat(items,",")
end

function G.pack(r)
    local lines = { table.concat({ r.id, r.rev, r.phase, r.title, r.unit, r.rate }, "^") }
    for _, b in ipairs(r.bundles) do
        lines[#lines+1] = table.concat({ "B", b.title, b.category, b.contents, itemsText(b), b.roll or 0 }, "^")
    end
    for _, name in ipairs(G.names(r)) do
        local p = r.people[name]
        local row = { "P", name, p.donated, p.extra, p.seq }
        for i = 1, #r.bundles do
            if p.bids[i] then
                row[#row+1] = i .. (p.proxy[i] and "h" or "x") .. p.bids[i]
            end
        end
        lines[#lines+1] = table.concat(row, "^")
    end
    return table.concat(lines, "~")
end

local function parse(host, text)
    local lines = fields(text, "~")
    assert(#lines <= 225)
    local h = fields(lines[1], "^")
    assert(#h == 6 and h[1]:match("^%d+$") and #h[1] <= 16)
    local r = assert(G.new(h[4], h[5], h[6], h[1]))
    r.host, r.rev = host, assert(G.number(h[2], 99999999))
    local results = {}
    for i = 2, #lines do
        local row = fields(lines[i], "^")
        if row[1] == "B" then
            assert(#row == 6 and r.phase == "draft")
            local index = #r.bundles + 1
            local items = {}
            for id,qty in row[5]:gmatch("(%d+)x(%d+)") do
                assert(#items < 12)
                items[#items+1] = { id=tonumber(id), qty=tonumber(qty) }
            end
            assert(G.bundle(r, index, row[2], tonumber(row[3]), row[4], items))
            results[index] = assert(G.number(row[6]))
        else
            assert(row[1] == "P" and #row >= 5 and #row <= 29)
            if r.phase == "draft" then assert(G.advance(r)) end
            local name = row[2]
            assert(G.ledgerName(name) == name and not r.people[name])
            -- Replicate the host's exact ledger, independent of our local roster.
            assert(G.credit(r, name, row[3], row[4], true))
            for j = 6, #row do
                local index, mode, amount = row[j]:match("^(%d+)([hx])(%d+)$")
                assert(G.bid(r, name, tonumber(index), amount, j-6, mode == "h"))
            end
            r.people[name].seq = assert(G.number(row[5], 99999999))
        end
    end
    if r.phase == "draft" then assert(G.advance(r)) end
    if h[3] == "locked" or h[3] == "done" then assert(G.advance(r)) end
    if h[3] == "cancelled" then assert(G.cancel(r)) end
    for i, roll in ipairs(results) do
        if roll > 0 then assert(G.record(r, i, roll)) end
    end
    assert(r.phase == h[3] and G.pack(r) == text)
    return r
end

function G.decode(host, text)
    if #text > 84000 or text:find("[|%c]") then return end
    local ok, r = pcall(parse, host, text)
    if ok then return r end
end

local function consistent(old, current)
    if not old then return true end
    if old.rev > current.rev or old.title ~= current.title or old.rate ~= current.rate
        or old.unit ~= current.unit or #old.bundles ~= #current.bundles then return false end
    if old.rev == current.rev then return G.pack(old) == G.pack(current) end
    for i, b in ipairs(old.bundles) do
        local new = current.bundles[i]
        if b.title ~= new.title or b.contents ~= new.contents or itemsText(b) ~= itemsText(new)
            or b.category ~= new.category or (b.roll and b.roll ~= new.roll) then return false end
    end
    if old.phase == "done" or old.phase == "cancelled" then return false end
    if old.phase == "locked" then
        if current.phase ~= "locked" and current.phase ~= "done" then return false end
        -- Compare the frozen ledger without version or roll fields.
        local a = G.pack(old):match("~P%^.*")
        local b = G.pack(current):match("~P%^.*")
        if a ~= b then return false end
    end
    return true
end

local sending, dirty, nextPublish, serial = nil, false, 0, 0
local inbox, lastRequest = {}, -10
function G.resetNetwork()
    sending, dirty, nextPublish = nil, false, 0
    inbox, lastRequest = {}, -10
end
local function send(message)
    if not G.guild() then return false end
    local ok, code = pcall(C_ChatInfo.SendAddonMessage, prefix, G.guildID .. ":" .. message, "GUILD")
    return ok and (code == nil or code == true or code == 0)
end

function G.discover()
    if not G.guild() then return G.notice(G.guildUnavailable()) end
    if GetTime() - lastRequest < 3 then return end
    lastRequest = GetTime()
    if not send("Q") then G.notice("Guild channel unavailable. Try Refresh again.") end
end

function G.publish()
    dirty = true
end

function G.submit(r, index, amount)
    if not G.guild() or G.db.boards[G.key(r)] ~= r then return G.notice("Refresh the current guild board first.") end
    if G.pending then return G.notice("Waiting for the host to confirm your previous entry.") end
    local p = r.people[G.me]
    if not p then return G.notice("Ask the host to credit your tickets first.") end
    if not amount or amount > G.balance(r, G.me) + (p.bids[index] or 0) then
        return G.notice("Enter a whole number within your ticket balance.")
    end
    local message = table.concat({ "E", r.host, r.id, index, amount, p.seq }, "^")
    if not send(message) then return G.notice("Could not send your entry. Try Refresh.") end
    G.pending = { key = G.key(r), host = r.host, seq = p.seq, index = index,
        amount = amount, untilTime = GetTime()+18, deadline = GetTime()+180 }
    G.notice("Waiting for host confirmation…")
end

local function receiveBoard(sender, packed)
    local board = G.decode(sender, packed)
    if not board then return end
    local key = G.key(board)
    local old = G.db.boards[key]
    if not consistent(old, board) then return end
    G.remember(board)
    G.seen[key] = GetTime()
    local pending = G.pending
    if pending and pending.key == key then
        local p = board.people[G.me]
        if p and p.seq > pending.seq then
            G.pending = nil
            if (p.bids[pending.index] or 0) == pending.amount then
                G.notice("Entry confirmed by " .. G.short(sender) .. ".")
            else G.notice("The host changed your entry. Check the ledger.") end
        elseif board.phase ~= "open" then
            G.pending = nil
            G.notice("Entries closed. Check the final ledger.")
        end
        if not G.pending and G.current and G.current ~= key then G.render() end
    end
    if G.current == key or not G.current then G.render() end
end

function G.receive(tag, text, channel, sender)
    if tag ~= prefix or channel ~= "GUILD" or not G.guild() then return end
    if issecretvalue and (issecretvalue(sender) or issecretvalue(text)) then return end
    if type(text) ~= "string" or #text > 255 then return end
    local scope = G.guildID .. ":"
    if text:sub(1,#scope) ~= scope then return end
    text = text:sub(#scope+1)
    sender = G.identity(sender)
    if not sender or sender == G.me then return end
    local hosted = G.db.boards[G.db.hosted]
    if text == "Q" then
        if hosted and hosted.phase ~= "draft" then G.publish() end
        return
    end
    if text:sub(1,2) == "E^" then
        local parts = fields(text, "^")
        if #parts ~= 6 or parts[2] ~= G.me or not hosted or hosted.id ~= parts[3] or hosted.phase ~= "open" then return end
        local i, n, seq = G.number(parts[4], 24), G.number(parts[5]), G.number(parts[6], 99999999)
        if G.bid(hosted, sender, i, n, seq) then
            G.changed(hosted)
        else G.publish() end
        return
    end
    local id, part, total, chunk = text:match("^S(%d+):(%d+):(%d+):(.+)$")
    part, total = tonumber(part), tonumber(total)
    if not id or #id > 18 or part < 1 or part > total or total > maxChunks or #chunk > chunkSize then return end
    local packet = inbox[sender]
    if not packet or packet.id ~= id then
        local count = 0
        for _ in pairs(inbox) do count = count + 1 end
        if count >= 20 and not packet then return end
        packet = { id = id, parts = {}, left = total, size = total, expires = GetTime()+100 }
        inbox[sender] = packet
    end
    if packet.size ~= total or packet.parts[part] then return end
    packet.parts[part] = chunk
    packet.left = packet.left - 1
    -- A large snapshot can take over a minute, even without retries.
    local pending = G.pending
    if pending and pending.host == sender then
        pending.untilTime = math.min(pending.deadline, GetTime()+18)
    end
    if packet.left == 0 then
        inbox[sender] = nil
        receiveBoard(sender, table.concat(packet.parts))
    end
end

-- A packet must not split a UTF-8 character in a player or item name.
local function splitBoard(data)
    local chunks, start = {}, 1
    while start <= #data do
        local nextStart = math.min(start+chunkSize,#data+1)
        while nextStart>start and data:byte(nextStart) and data:byte(nextStart)>=128 and data:byte(nextStart)<192 do
            nextStart = nextStart-1
        end
        if nextStart==start then return end
        chunks[#chunks+1] = data:sub(start,nextStart-1)
        start = nextStart
    end
    return chunks
end

function G.networkTick()
    local now = GetTime()
    for sender, packet in pairs(inbox) do
        if now > packet.expires then inbox[sender] = nil end
    end
    if G.pending and now > G.pending.untilTime then
        G.pending = nil
        G.notice("Entry unconfirmed. Refresh and check the ledger before trying again.")
        G.render()
        if G.current ~= "demo" then G.discover() end
    end
    if not (dirty or sending) or not G.db or not G.guild() then return end
    local r = G.db.boards[G.db.hosted]
    if dirty and not sending and now >= nextPublish then
        dirty = false
        if not r or r.phase == "draft" then return end
        local chunks = splitBoard(G.pack(r))
        if not chunks or #chunks>maxChunks then return G.notice("Could not encode this board for guild sync.") end
        serial = (serial+1) % 10000
        sending = { parts = chunks, count = #chunks, i = 1, board = r, phase = r.phase,
            id = GetServerTime() .. string.format("%04d", serial), failures = 0, guild = G.db }
        nextPublish = now + 1.5
    end
    if not sending then return end
    if sending.guild ~= G.db then sending = nil return end
    if sending.retry and now < sending.retry then return end
    local i = sending.i
    local message = "S" .. sending.id .. ":" .. i .. ":" .. sending.count .. ":" .. sending.parts[i]
    if send(message) then
        sending.i, sending.failures = i + 1, 0
        if i == sending.count then
            if (sending.phase=="done" or sending.phase=="cancelled") and G.db.finalKey==G.key(sending.board) then
                G.db.finalKey = nil
                if G.page=="Create" then G.notice("Final ledger sent. You can create the next draft.") end
            end
            if sending.phase=="locked" and not G.sharedLock[sending.board] then
                G.sharedLock[sending.board] = true
                if G.board()==sending.board then G.notice("Locked ledger sent. Ready to draw.") end
            end
            sending = nil
        end
    else
        sending.failures = sending.failures + 1
        if sending.failures > 5 then
            sending = nil
            G.notice("Guild sync stalled. Use Refresh to share the latest board.")
        else sending.retry = now + sending.failures end
    end
end

function G.networkStart()
    C_ChatInfo.RegisterAddonMessagePrefix(prefix)
    C_Timer.NewTicker(0.18, G.networkTick)
end
