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

-- Only inspect cached members. Never request a roster refresh while typing.
-- Known records can be shown even when the roster is incomplete, but only
-- a complete scan may resolve an unqualified first name automatically.
local function readMembers()
    local id=C_Club.GetGuildClubId()
    local names,seen,complete={},{},true
    local function add(raw)
        if issecretvalue and issecretvalue(raw) then complete=false; return end
        local name=G.identity(raw)
        if not name then complete=false; return end
        if not seen[name] then
            names[#names+1]=name
            seen[name]=true
        end
    end
    if C_Club.GetClubMembers and C_Club.GetMemberInfo and
        (not C_Club.AreMembersReady or C_Club.AreMembersReady(id)) then
        for _,member in ipairs(C_Club.GetClubMembers(id) or {}) do
            local info=C_Club.GetMemberInfo(id,member)
            add(info and info.name)
        end
    end
    if #names==0 and GetNumGuildMembers and GetGuildRosterInfo then
        complete=false
        for i=1,GetNumGuildMembers() do add(GetGuildRosterInfo(i)) end
    end
    return names,complete and #names>0
end

local function cachedMembers()
    local name,id=guildIdentity()
    if not id or id~=G.guildID or name~=G.guildName then return {},false end
    local ok,names,complete=pcall(readMembers)
    if not ok then return {},false end
    return names,complete
end

G.guildRoster=cachedMembers

function G.rosterMatches(first)
    if not G.guild() then return {} end
    local names,complete=cachedMembers()
    local matches={}
    if complete then
        for _,name in ipairs(names) do
            if name:match("^(%S+) ")==first then matches[#matches+1]=name end
        end
    end
    return matches
end

-- Fold accents for searching only. Keep the exact identity for credit and sync.
local accents={}
for letter,chars in pairs({a="ÀÁÂÃÄÅàáâãäå",e="ÈÉÊËèéêë",i="ÌÍÎÏìíîï",
    o="ÒÓÔÕÖØòóôõöø",u="ÙÚÛÜùúûü",n="Ññ",c="Çç",y="Ýýÿ"}) do
    for ch in chars:gmatch("\195[\128-\191]") do accents[ch]=letter end
end
local function searchKey(s)
    return (s:gsub("[A-Z]",string.lower):gsub("\195[\128-\191]",accents))
end

function G.guildSuggestions(raw)
    local query=searchKey(G.clean(raw))
    local hits,keys={},{}
    if query=="" then return hits end
    local names,complete=cachedMembers()
    for _,name in ipairs(names) do
        local key=searchKey(name)
        if key:sub(1,#query)==query or key:find(" "..query,1,true) then
            keys[name]=key
            hits[#hits+1]=name
        end
    end
    table.sort(hits,function(a,b)
        local x,y=keys[a],keys[b]
        if x==y then return a<b end
        return x<y
    end)
    return hits,complete
end

function G.guildMemberPresent(name)
    local names=cachedMembers()
    for _,member in ipairs(names) do if member==name then return true end end
    return false
end

function G.guildUnavailable()
    if G.prefs and G.prefs.offline then return "Guild sync is off. Use Settings to reconnect." end
    if IsInGuild() then return "Waiting for WoW to identify your guild. Live sync is paused." end
    return "Join a guild to use Guild Raffles."
end

function G.key(r)
    return r.host .. ":" .. r.id
end

function G.liveHosted(r)
    return r.host==G.me and (r.phase=="open" or r.phase=="locked")
end

function G.remember(r)
    local db, key = G.db, G.key(r)
    if not db.boards[key] then
        if #db.order >= 30 then
            for i = #db.order, 1, -1 do
                local old = db.order[i]
                local copy=G.inheritedDraft(old)
                local candidate=db.boards[old]
                if old~=G.current and not G.pendingByKey[old] and not db.finals[old]
                    and not G.liveHosted(candidate) and candidate.phase~="draft"
                    and not (copy and copy.phase=="draft") then
                    table.remove(db.order, i)
                    db.boards[old], G.seen[old] = nil, nil
                    if db.latestResult==old then db.latestResult=nil end
                    G.probes[old], G.nextProbe[old], G.peers[old]=nil,nil,nil
                    if db.hidden then db.hidden[old]=nil end
                    if G.plans then G.plans[old]=nil end
                    G.observed[old],G.unverified[old]=nil,nil
                    break
                end
            end
        end
        if #db.order>=30 then
            G.notice("Storage full. Finish a raffle or discard an unused draft to add a board.")
            return false
        end
        table.insert(db.order,1,key)
    end
    db.boards[key] = r
    return true
end

function G.board()
    return G.db.boards[G.current]
end

function G.editPlan()
    if G.planFeedback then G.notice("") end
end

function G.notice(text,ticketSaved,planFeedback)
    G.planFeedback = planFeedback
    G.message = text
    G.ticketSaved = ticketSaved
    if G.feedback then G.showNotice(text) end
end

function G.go(key, page, helpOrigin)
    -- Session-only plans stay local until the player explicitly submits.
    local previous=G.board()
    if previous and G.plans and G.accepting(previous) and not G.pendingByKey[G.current] then
        G.plans[G.current]={window=previous.window or 0,amounts=G.amounts}
    end
    G.returnPage,G.toolOrigin,G.compactList=nil,nil,nil
    G.current, G.page, G.index = key, page or "Bundles", 1
    G.inspect, G.person = nil,nil
    G.amounts, G.proxy, G.offsets, G.form, G.confirm = {}, nil, {}, {}, nil
    G.sub,G.search,G.aux,G.batchReview=nil,{}, {},nil
    if page=="Guide" or page=="Settings" then G.aux.helpOrigin=helpOrigin end
    local board=G.board()
    local cached=board and G.plans and G.plans[key]
    if cached and cached.window==(board.window or 0) and G.accepting(board) then
        G.amounts=cached.amounts
    end
    if key and G.plans then G.plans[key]=nil end
    if board and not page then
        if board.host==G.me then G.page=board.phase=="draft" and not board.inherited and "PrizeSetup" or "Organize"
        elseif board.phase=="done" then G.page="Results"
        elseif G.accepting(board) and G.balance(board,G.me)>0 then G.page="Tickets" end
    elseif not key and not page and G.listView then
        G.search.raffles,G.offsets.boards=G.listView.search,G.listView.page
        G.aux.previewKey=G.listView.key
        G.listView=nil
    end
    if board and board.host==G.me and (board.phase=="open" or board.phase=="draft") then
        G.db.forms=G.db.forms or {}
        G.db.forms[key]=G.db.forms[key] or {}
        G.form=G.db.forms[key]
    end
    G.notice("")
    G.render()
    local list = not key and not page and not (previous and previous.demo)
    local visiting = board and board.host ~= G.me and not board.demo
    if (list or visiting) and G.visible() and G.guild() then G.discover() end
end

function G.changed(r, info)
    r.rev = r.rev + 1
    if G.board() == r and G.confirm then
        G.confirm = nil
        G.notice("The raffle changed. Review the new totals before confirming.")
    end
    if r.test then
        -- No guild copy to wait for: the locked ledger is final locally.
        if r.phase=="locked" then G.sharedLock[r]=true end
    elseif G.host(r) and (r.phase=="done" or r.phase=="cancelled") then
        local key=G.key(r)
        G.db.finals[key]=true
        G.db.latestResult=key
    end
    if r.phase ~= "draft" then
        G.publish(r)
        if G.db.forms and r.phase~="open" then G.db.forms[G.key(r)]=nil end
    end
    if info and (not G.current or G.board()==r) then G.notice(info) end
    if G.current == G.key(r) or not G.current then G.render() end
end

function G.create(title, unit, rate, reagents, test)
    if not G.guild() then return G.notice(G.guildUnavailable()) end
    if #G.db.order>=30 then
        local drafts=0
        for _,key in ipairs(G.db.order) do if G.db.boards[key].phase=="draft" then drafts=drafts+1 end end
        if drafts>=25 then return G.notice("Discard an unused draft before creating another.") end
    end
    local id
    repeat
        id=tostring(GetServerTime())..string.format("%04d",math.random(0,9999))
    until not G.db.boards[G.me..":"..id]
    if reagents then unit,rate=G.reagentUnit,1 end
    local r, err = G.new(title, unit, rate, id)
    if not r then return G.notice(err) end
    if reagents then r.reagents,r.handIn=true,"Mail" end
    -- A test raffle stays on this character. Nothing about it is sent.
    if test then r.test=true end
    G.activeOnly,G.pastOnly=nil,nil
    if not G.remember(r) then return end
    G.go(G.key(r), "PrizeSetup")
    return r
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
        GuildRafflesDB[2] = GuildRafflesDB[2] or {}
        local byID = GuildRafflesDB[2]
        byID[id] = byID[id] or db
        db = byID[id]
    end
    G.plans, G.current = {}, nil
    G.db, G.guildName, G.guildID = db, name, id
    G.listView=nil
    G.resetNetwork()
    -- Older saves tracked just the most recently hosted board and final send.
    db.finals=db.finals or {}
    if db.finalKey and db.boards[db.finalKey] then db.finals[db.finalKey]=true end
    local last=db.boards[db.hosted]
    if last and (last.phase=="done" or last.phase=="cancelled") then db.latestResult=db.hosted end
    db.finalKey,db.hosted=nil,nil
    for _,r in pairs(db.boards) do
        if not G.host(r) then G.restoreReagentPolicy(r) end
        for i,b in ipairs(r.bundles) do
            if b.roll and not b.order then b.order=i; b.winner=G.winner(r,i) end
        end
        if G.host(r) and r.phase=="locked" and r.pendingRoll then
            local i=r.pendingRoll
            if r.bundles[i] and not r.bundles[i].roll then
                G.missedRolls[r]={board=r,index=i,total=select(2,G.entries(r,i))}
            else r.pendingRoll=nil end
        end
    end
    G.seen, G.rolling = {}, nil
    G.go(nil,"Bundles")
    G.publishAll()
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
    G.missedRolls[r]=nil
    r.pendingRoll=nil
    r.bundles[index].manual=manual or nil
    local name = G.short(G.winner(r, index))
    G.audit(r,(manual and "Manual" or "Draw").." #"..index.." • "..name.." • ticket "..value)
    if G.runningDraw==r then
        if r.phase=="done" then G.runningDraw=nil else G.nextDraw=GetTime()+1.5 end
    end
    G.changed(r, name .. " won " .. r.bundles[index].title .. " with ticket #" .. value .. ".")
end

function G.draw(r, index)
    if r.pendingRoll then return G.notice("Resolve prize #"..r.pendingRoll.." in Draw controls before another roll.") end
    if r.host ~= G.me or r.phase ~= "locked" or r.bundles[index].roll then return end
    if G.rolling or (G.runningDraw and G.runningDraw~=r) then
        return G.notice("Wait for the current draw to finish before rolling again.")
    end
    local _, total = G.entries(r, index)
    if total == 0 then return G.notice("No entries in this bundle.") end
    if not G.guild() or G.db.boards[G.key(r)] ~= r then return G.notice("Reconnect to your guild first.") end
    if not G.sharedLock[r] then return G.notice("Sharing the locked ledger. Try the draw again after sync.") end
    if total == 1 then return G.applyRoll(r, index, 1) end
    -- A WoW roll shows in chat nearby. Test raffles roll locally instead.
    if r.test then return G.applyRoll(r, index, math.random(total)) end
    -- A delayed system roll only identifies the roller and range.
    for board,miss in pairs(G.missedRolls) do
        if board~=r and miss.total==total then
            G.runningDraw=nil
            return G.notice("Resolve the missing roll in "..board.title.." before drawing the same range.")
        end
    end
    local pending = { board = r, index = index, total = total }
    r.pendingRoll=index
    G.rolling = pending
    G.notice(r.title..": Waiting for your WoW roll from 1 to " .. total .. "…")
    C_Timer.After(12, function()
        if G.rolling == pending then
            G.rolling,G.runningDraw,G.missedRolls[r] = nil,nil,pending
            G.notice("No matching roll for "..r.title..". Check chat, then use Draw controls for prize #"..index..".")
            G.render()
        end
    end)
    RandomRoll(1, total)
end

function G.retryRoll(req)
    local r=req.board
    if req~=G.missedRolls[r] or G.rolling or G.runningDraw or r.pendingRoll~=req.index or G.board()~=r or r.phase~="locked" then return end
    if not G.guild() or not G.sharedLock[r] or G.db.boards[G.key(r)]~=r then return G.notice("Wait for the locked ledger to sync.") end
    G.audit(r,"Retry after missing system roll • prize #"..req.index)
    G.missedRolls[r],r.pendingRoll,G.aux.manual=nil,nil,nil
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
    if request and G.db.boards[G.key(request.board)]==request.board and name==G.me and high==request.total then
        G.rolling = nil
        G.applyRoll(request.board, request.index, value)
    end
end

local function command(input)
    local cmd = G.clean(input):lower()
    changeGuild()
    G.show()
    if cmd=="settings" or cmd=="help" then G.go(nil,cmd=="settings" and "Settings" or "Guide")
    elseif cmd == "new" then G.go(nil, "Create")
    elseif cmd == "test" then G.go(nil, "Create"); G.form.test=true; G.render()
    elseif cmd == "list" then G.go(nil)
    elseif cmd == "demo" then G.addDemo(); G.go(nil,"Bundles")
    elseif cmd == "demo clear" then
        local n=G.clearDemo(); G.go(nil,"Bundles"); G.notice(n>0 and "Removed the practice raffles." or "No practice raffles to remove.")
    elseif not G.current and G.page ~= "Create" then G.go(nil)
    else
        G.render()
        if G.current and G.guild() and not (G.board() and G.board().demo) then G.discover() end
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
        SLASH_GUILDRAFFLES1, SLASH_GUILDRAFFLES2, SLASH_GUILDRAFFLES3 = "/guildraffles", "/raffle", "/gr"
        SLASH_GUILDRAFFLES4, SLASH_GUILDRAFFLES5 = "/guilddraw", "/gdraw"
        if not G.me then
            SlashCmdList.GUILDRAFFLES = function() print("Guild Raffles could not read your full character name. Try /reload.") end
            return
        end
        -- The optional GuildDraw loader exposes this character's original save.
        -- Copy once so edits never change the old save or overwrite a newer one.
        if GuildRafflesDB == nil and type(GuildDrawDB) == "table" then
            GuildRafflesDB = G.copy(GuildDrawDB)
        end
        GuildRafflesDB = GuildRafflesDB or {}
        GuildRafflesDB[1]=GuildRafflesDB[1] or {}
        G.prefs=GuildRafflesDB[1]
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
        SlashCmdList.GUILDRAFFLES = command
        G.setupMinimap(command)
    elseif event == "CHAT_MSG_ADDON" then G.receive(...)
    elseif event == "CHAT_MSG_SYSTEM" then systemRoll(...)
    elseif event == "ITEM_DATA_LOAD_RESULT" then G.itemLoaded(...)
    else changeGuild() end
end)
