local _, G = ...
G.seen = {}
G.page = "Bundles"
G.index = 1
G.amounts = {}

-- Club IDs can arrive after login. Never substitute a display name or a
-- rounded Lua number for an unknown ID.
local function guildIdentity()
    if not IsInGuild() then return end
    local name = GetGuildInfo("player")
    if issecretvalue and issecretvalue(name) then return end
    if not name or name == "" then return end
    if not C_Club or not C_Club.GetGuildClubId then return name end
    local ok, id = pcall(C_Club.GetGuildClubId)
    if not ok or (issecretvalue and issecretvalue(id)) then return name end
    if type(id) == "number" and id > 0 and id <= 9007199254740991 and id == math.floor(id) then
        id = string.format("%.0f", id)
    end
    if type(id) == "string" and #id <= 20 and id:match("^[1-9]%d*$") then return name, id end
    return name
end

function G.guild()
    if not G.guildID or (G.prefs and G.prefs.offline) then return false end
    local name, id = guildIdentity()
    return id == G.guildID and name == G.guildName
end

-- Read only the current guild's cached roster. Incomplete or restricted
-- member data must not turn a partial search into a unique match.
local function rosterMatches(first)
    local matches = {}
    local id = C_Club.GetGuildClubId()
    if C_Club.AreMembersReady and not C_Club.AreMembersReady(id) then return {} end
    for _,member in ipairs(C_Club.GetClubMembers(id)) do
        local info = C_Club.GetMemberInfo(id,member)
        local raw = info and info.name
        if (issecretvalue and issecretvalue(raw)) or not raw then return {} end
        local name = G.identity(raw)
        if not name then return {} end
        if name:match("^(%S+) ")==first then matches[#matches+1]=name end
    end
    return matches
end

function G.rosterMatches(first)
    if not G.guild() or not C_Club.GetClubMembers or not C_Club.GetMemberInfo then return {} end
    local ok,matches = pcall(rosterMatches,first)
    return ok and matches or {}
end

function G.guildUnavailable()
    if G.prefs and G.prefs.offline then return "Guild sync is off. Use Settings to reconnect." end
    if IsInGuild() then return "Waiting for WoW to identify your guild. Live sync is paused." end
    return "Join a guild to use live raffles. The demo works offline."
end

function G.key(r)
    return r.host .. ":" .. r.id
end

function G.remember(r)
    local db, key = G.db, G.key(r)
    if not db.boards[key] then
        if #db.order >= 30 then
            for i = #db.order, 1, -1 do
                local old = db.order[i]
                local copy=G.inheritedDraft(old)
                if old ~= db.hosted and old ~= G.current and not (G.pending and G.pending.key==old)
                    and db.boards[old].phase~="draft"
                    and not (copy and copy.phase=="draft") then
                    table.remove(db.order, i)
                    db.boards[old], G.seen[old] = nil, nil
                    G.observed[old],G.unverified[old]=nil,nil
                    break
                end
            end
        end
        if #db.order>=30 then
            G.notice("Storage full. Finish or discard an unused draft to add a board.")
            return false
        end
        table.insert(db.order,1,key)
    end
    db.boards[key] = r
    return true
end

function G.board()
    if G.current == "demo" then return G.demo end
    return G.db.boards[G.current]
end

function G.notice(text)
    G.message = text
    if G.footer then G.footer:SetText(text) end
end

function G.go(key, page)
    local leavingDemo = G.current == "demo"
    G.current, G.page, G.index = key, page or "Bundles", 1
    G.inspect, G.person = nil,nil
    G.amounts, G.proxy, G.offsets, G.form, G.confirm = {}, nil, {}, {}, nil
    G.guest,G.sub,G.search,G.aux,G.batchReview=nil,nil,{}, {},nil
    local board=G.board()
    if board and board.id~="demo" and board.host==G.me and (board.phase=="open" or board.phase=="draft") then
        G.db.forms=G.db.forms or {}
        G.db.forms[key]=G.db.forms[key] or {}
        G.form=G.db.forms[key]
    end
    G.notice("")
    G.render()
    local list = not key and not page and not leavingDemo
    local visiting = key ~= "demo" and G.board() and G.board().host ~= G.me
    if (list or visiting) and G.visible() and G.guild() then G.discover() end
end

function G.changed(r, info)
    r.rev = r.rev + 1
    if G.board() == r and G.confirm then
        G.confirm = nil
        G.notice("The raffle changed. Review the new totals before confirming.")
    end
    if r.id ~= "demo" and G.db.hosted==G.key(r) and (r.phase == "done" or r.phase == "cancelled") then
        G.db.finalKey = G.key(r)
    end
    if r.id ~= "demo" and r.phase ~= "draft" then
        G.publish(r)
        if G.db.forms and r.phase~="open" then G.db.forms[G.key(r)]=nil end
    end
    if info then G.notice(info) end
    if G.current == G.key(r) or r.id == "demo" or not G.current then G.render() end
end

function G.create(title, unit, rate)
    if not G.guild() then return G.notice(G.guildUnavailable()) end
    local existing = G.db.boards[G.db.hosted]
    if #G.db.order>=30 then
        local drafts=0
        for _,key in ipairs(G.db.order) do if G.db.boards[key].phase=="draft" then drafts=drafts+1 end end
        if drafts>=25 then return G.notice("Discard an unused draft before creating another.") end
    end
    if existing and G.db.finalKey == G.db.hosted then
        G.publish()
        return G.notice("Sharing the previous raffle's final ledger. Try Create draft again in a moment.")
    end
    local id
    repeat
        id=tostring(GetServerTime())..string.format("%04d",math.random(0,9999))
    until not G.db.boards[G.me..":"..id]
    local r, err = G.new(title, unit, rate, id)
    if not r then return G.notice(err) end
    G.activeOnly=nil
    if not G.remember(r) then return end
    if not existing or existing.phase=="done" or existing.phase=="cancelled" then G.db.hosted=G.key(r) end
    G.go(G.key(r), "Organize")
    return r
end

function G.demoStart()
    G.demo = G.demoBoard()
    G.go("demo")
end

local function changeGuild()
    local name, id = guildIdentity()
    if G.db and id == G.guildID then
        if name ~= G.guildName then G.guildName = name; G.render() end
        return
    end
    -- Version 1 used string keys for guild names. Leave those saves untouched
    -- and unreachable from live sync, even when the same name appears again.
    local db = { boards = {}, order = {} }
    if id then
        GuildDrawDB[2] = GuildDrawDB[2] or {}
        local byID = GuildDrawDB[2]
        byID[id] = byID[id] or db
        db = byID[id]
    end
    G.db, G.guildName, G.guildID = db, name, id
    G.resetNetwork()
    for _,r in pairs(db.boards) do
        for i,b in ipairs(r.bundles) do
            if b.roll and not b.order then b.order=i; b.winner=G.winner(r,i) end
        end
    end
    G.seen, G.pending, G.rolling = {}, nil, nil
    if G.current ~= "demo" then G.go(nil,"Bundles") end
    local hosted = G.db.boards[G.db.hosted]
    if hosted and hosted.phase=="locked" and hosted.pendingRoll then
        local i=hosted.pendingRoll
        if hosted.bundles[i] and not hosted.bundles[i].roll then
            G.late={board=hosted,index=i,total=select(2,G.entries(hosted,i))}
        else hosted.pendingRoll=nil end
    end
    if hosted and hosted.phase ~= "draft" then G.publish() end
end

-- Turn Blizzard's localized roll format into a matcher. Indexed placeholders can
-- reorder the name, result and range in non-English clients.
function G.parseRoll(format, text)
    local captures, pattern, cursor = {}, "^", 1
    local function literal(s) return (s:gsub("(%W)", "%%%1")) end
    while true do
        local a, b, position, spec = format:find("%%(%d*)%$?([sd])", cursor)
        if not a then break end
        captures[#captures+1] = tonumber(position) or #captures+1
        pattern = pattern .. literal(format:sub(cursor,a-1)) .. (spec == "s" and "(.+)" or "(%d+)")
        cursor = b + 1
    end
    if #captures ~= 4 then return end
    local result = { text:match(pattern .. literal(format:sub(cursor)) .. "$") }
    local values = {}
    for i, value in ipairs(result) do values[captures[i]] = value end
    return values[1], tonumber(values[2]), tonumber(values[3]), tonumber(values[4])
end

function G.applyRoll(r, index, value, manual)
    local ok, err = G.record(r, index, value)
    if not ok then return G.notice(err) end
    if G.late and G.late.board==r then G.late=nil end
    r.pendingRoll=nil
    r.bundles[index].manual=manual or nil
    local name = G.short(G.winner(r, index))
    G.audit(r,(manual and "Manual" or (r.id=="demo" and "Practice" or "Draw")).." #"..index.." • "..name.." • ticket "..value)
    if G.runningDraw then G.nextDraw=GetTime()+1.5 end
    G.changed(r, name .. " won " .. r.bundles[index].title .. " with ticket #" .. value .. ".")
end

function G.draw(r, index)
    if r.pendingRoll then return G.notice("Resolve prize #"..r.pendingRoll.." in Draw controls before another roll.") end
    if G.rolling or r.host ~= G.me or r.phase ~= "locked" or r.bundles[index].roll then return end
    local _, total = G.entries(r, index)
    if total == 0 then return G.notice("No entries in this bundle.") end
    if r.id == "demo" then return G.applyRoll(r, index, math.random(1, total)) end
    if not G.guild() or G.db.boards[G.db.hosted] ~= r then return G.notice("Reconnect to your guild first.") end
    if not G.sharedLock[r] then return G.notice("Sharing the locked ledger. Try the draw again after sync.") end
    if total == 1 then return G.applyRoll(r, index, 1) end
    local pending = { board = r, index = index, total = total }
    r.pendingRoll=index
    G.rolling = pending
    G.notice("Waiting for your WoW roll from 1 to " .. total .. "…")
    C_Timer.After(12, function()
        if G.rolling == pending then
            G.rolling,G.runningDraw,G.late = nil,nil,pending
            G.notice("No matching roll. Check chat, then use Results > Draw controls for prize #"..index..".")
            G.render()
        end
    end)
    RandomRoll(1, total)
end

function G.retryRoll(req)
    local r=req.board
    if req~=G.late or G.rolling or r.pendingRoll~=req.index or G.board()~=r or r.phase~="locked" then return end
    if not G.guild() or not G.sharedLock[r] or G.db.boards[G.db.hosted]~=r then return G.notice("Wait for the locked ledger to sync.") end
    G.audit(r,"Retry after missing system roll • prize #"..req.index)
    G.late,r.pendingRoll,G.aux.manual=nil,nil,nil
    G.changed(r)
    G.draw(r,req.index)
end

local function systemRoll(text)
    local request = G.rolling
    if not text or (issecretvalue and issecretvalue(text)) then return end
    if not G.guild() then return end
    local watched=G.board()
    if not request and not (watched and watched.phase=="locked" and watched.host~=G.me and G.visible()) then return end
    local roller,value,low,high=G.parseRoll(RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)",text)
    local name=G.identity(roller)
    if low~=1 or not value or not high or value<1 or value>high then return end
    -- Keep just the numbers, locally, for a visible locked ledger. They are
    -- corroborating information, never an alternate source of official results.
    if watched and watched.phase=="locked" and watched.host==name and name~=G.me and G.visible() then
        local key=G.key(watched)
        local list=G.observed[key] or {}
        G.observed[key]=list
        list[#list+1]={value=value,total=high,time=GetTime()}
        if #list>24 then table.remove(list,1) end
    end
    if request and G.db.boards[G.db.hosted]==request.board and name==G.me and high==request.total then
        G.rolling = nil
        G.applyRoll(request.board, request.index, value)
    end
end

local function command(input)
    local cmd = G.clean(input):lower()
    changeGuild()
    G.show()
    if cmd=="settings" or cmd=="help" then G.go(nil,cmd=="settings" and "Settings" or "Guide")
    elseif cmd=="practice" then G.practice()
    elseif cmd == "demo" then G.demoStart()
    elseif cmd == "new" then G.go(nil, "Create")
    elseif cmd == "list" then G.go(nil)
    elseif not G.current and G.page ~= "Create" then G.go(nil)
    else
        G.render()
        if G.current and G.current ~= "demo" and G.guild() then G.discover() end
    end
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_LOGIN" then
        G.realm = GetNormalizedRealmName() or (GetRealmName() or ""):gsub("%s","")
        local unitName = UnitNameUnmodified or UnitName
        local first, last = unitName("player")
        G.regional = RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() or false
        if not first or (G.regional and not last and not first:find(" ")) then first,last = UnitName("player") end
        if not RegionalUniqueNamesEnabled and last and last ~= "" then G.regional = true end
        if G.regional and last and last~="" and not first:find(" ") then first = first .. " " .. last end
        G.me = G.identity(first)
        if not G.me then
            SlashCmdList.GUILDDRAW = function() print("GuildDraw could not read your full character name. Try /reload.") end
            SLASH_GUILDDRAW1, SLASH_GUILDDRAW2 = "/guilddraw", "/gdraw"
            return
        end
        GuildDrawDB = GuildDrawDB or {}
        GuildDrawDB[1]=GuildDrawDB[1] or {}
        G.prefs=GuildDrawDB[1]
        G.offsets, G.form = {}, {}
        changeGuild()
        G.networkStart()
        self:RegisterEvent("CHAT_MSG_ADDON")
        self:RegisterEvent("CHAT_MSG_SYSTEM")
        self:RegisterEvent("ITEM_DATA_LOAD_RESULT")
        self:RegisterEvent("PLAYER_GUILD_UPDATE")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("INITIAL_CLUBS_LOADED")
        self:RegisterEvent("CLUB_UPDATED")
        self:RegisterEvent("CLUB_ADDED")
        self:RegisterEvent("CLUB_REMOVED")
        SLASH_GUILDDRAW1, SLASH_GUILDDRAW2 = "/guilddraw", "/gdraw"
        SlashCmdList.GUILDDRAW = command
        G.setupMinimap(command)
    elseif event == "CHAT_MSG_ADDON" then G.receive(...)
    elseif event == "CHAT_MSG_SYSTEM" then systemRoll(...)
    elseif event == "ITEM_DATA_LOAD_RESULT" then G.itemLoaded(...)
    else changeGuild() end
end)
