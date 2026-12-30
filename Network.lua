local _, G = ...
local prefix = "GuildDraw4"
local chunkSize, maxChunks = 194, 560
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

-- Older clients round-trip every field exactly. Pin a readable hand-in
-- instruction in one of the 16 shared log slots when the host sets a method.
-- Actual audit records always start with a timestamp.
local handInNotes={Mail="Hand-in by mail",Trade="Hand-in by trade",Either="Hand-in by mail or trade"}
-- Older builds preserve this readable policy as an ordinary log line.
local reagentNote="Guild crafting reagents per item - White 1, Green 2, Blue 5, Scarce 10"
-- 0.4.2 kept the marker as the first history entry on a received
-- raffle. Restore the flag before comparing snapshots, even if the
-- next snapshot skips revisions. Never infer policy from the unit alone.
function G.restoreReagentPolicy(r)
    if r.reagents or not r.history or r.history[1]~=reagentNote then return end
    if r.rate~=1 or r.unit~=G.reagentUnit or #(r.rules or {})~=0 then return end
    r.reagents=true
    table.remove(r.history,1)
    return true
end

function G.pack(r)
    local lines = { table.concat({ r.id, r.rev, r.phase, r.title, r.unit, r.rate }, "^") }
    lines[#lines+1]=table.concat({"M",r.paused and 1 or 0,r.deadline or 0,r.unique and 1 or 0,r.round or 0,r.assistant or "",r.handoff or "",r.reminder or 0,r.startAt or 0,r.window or 0,r.offer or ""},"^")
    for _,rule in ipairs(r.rules or {}) do lines[#lines+1]="T^"..rule.unit.."^"..rule.rate end
    local history=r.history or {}
    local note=handInNotes[r.handIn]
    if note then lines[#lines+1]="L^"..note end
    if r.reagents then lines[#lines+1]="L^"..reagentNote end
    local limit=16-(note and 1 or 0)-(r.reagents and 1 or 0)
    for i=math.max(1,#history-limit+1),#history do lines[#lines+1]="L^"..history[i] end
    for i, b in ipairs(r.bundles) do
        lines[#lines+1] = table.concat({ "B", b.title, b.category, b.contents, itemsText(b), b.roll or 0, b.roll and (b.order or i) or 0, b.attempt or 0, b.delivered and 1 or 0, b.manual and 1 or 0, b.deliveryRev or 0, b.received and 1 or 0 }, "^")
    end
    for _, name in ipairs(G.names(r)) do
        local p = r.people[name]
        local amounts={}
        for i in ipairs(r.rules or {}) do amounts[i]=p.materials and p.materials[i] or 0 end
        local row = { "P", name, p.donated, p.extra, p.seq, table.concat(amounts,",") }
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
    assert(#lines <= 250)
    local h = fields(lines[1], "^")
    assert(#h == 6 and h[1]:match("^%d+$") and #h[1] <= 16)
    local r = assert(G.new(h[4], h[5], h[6], h[1]))
    r.host, r.rev = host, assert(G.number(h[2], 99999999))
    local results = {}
    r.rules,r.history={},{}
    local m=fields(lines[2],"^")
    assert(m[1]=="M" and #m==11)
    r.paused=m[2]=="1" or nil
    if m[3]~="0" then r.deadline=assert(G.number(m[3],9999999999)) end
    r.unique=m[4]=="1" or nil
    r.round=assert(G.number(m[5],99999999))
    if m[6]~="" then r.assistant=assert(G.identity(m[6])) end
    if m[7]~="" then r.handoff=assert(G.identity(m[7])) end
    r.reminder=assert(G.number(m[8],99999999))
    if m[9]~="0" then r.startAt=assert(G.number(m[9],9999999999)) end
    r.window=assert(G.number(m[10],99999999))
    if m[11]~="" then
        r.offer=assert(G.identity(m[11]))
        assert(r.assistant==r.offer and r.paused and h[3]=="open")
    end
    for i = 3, #lines do
        local row = fields(lines[i], "^")
        if row[1]=="T" then
            assert(#r.rules<5 and #row==3 and #row[2]<=32 and row[2]~="" and #r.bundles==0)
            local rate=assert(G.number(row[3]))
            assert(rate>0)
            r.rules[#r.rules+1]={unit=row[2],rate=rate}
        elseif row[1]=="L" then
            assert(#row==2 and #row[2]<=720 and #r.history<16)
            r.history[#r.history+1]=row[2]
        elseif row[1] == "B" then
            assert(#row == 12 and r.phase == "draft")
            local index = #r.bundles + 1
            local items = {}
            for id,qty in row[5]:gmatch("(%d+)x(%d+)") do
                assert(#items < 12)
                items[#items+1] = { id=tonumber(id), qty=tonumber(qty) }
            end
            assert(G.bundle(r, index, row[2], tonumber(row[3]), row[4], items))
            local b=r.bundles[index]
            b.attempt=assert(G.number(row[8]))
            b.delivered=row[9]=="1" or nil
            b.manual=row[10]=="1" or nil
            if row[11]~="0" then b.deliveryRev=assert(G.number(row[11],r.rev)) end
            b.received=row[12]=="1" or nil
            assert(b.delivered or not (b.received or b.deliveryRev))
            local roll=assert(G.number(row[6]))
            if roll>0 then
                results[#results+1]={i=index,roll=roll,order=assert(G.number(row[7],99999999))}
            else assert(not b.delivered and not b.manual) end
        else
            assert(row[1] == "P" and #row >= 6 and #row <= 30)
            if r.phase == "draft" then assert(G.advance(r)) end
            local name = row[2]
            assert(G.ledgerName(name) == name and not r.people[name])
            -- Replicate the host's exact ledger, independent of our local roster.
            assert(G.credit(r, name, row[3], row[4], true))
            local p=r.people[name]
            p.materials={}
            if #r.rules>0 then
                local amounts=fields(row[6],",")
                assert(#amounts==#r.rules)
                for j,value in ipairs(amounts) do p.materials[j]=assert(G.number(value,10000000)) end
            end
            for j = 7, #row do
                local index, mode, amount = row[j]:match("^(%d+)([hx])(%d+)$")
                assert(G.bid(r, name, tonumber(index), amount, j-7, mode == "h"))
            end
            r.people[name].seq = assert(G.number(row[5], 99999999))
        end
    end
    for method,note in pairs(handInNotes) do
        if r.history[1]==note then
            r.handIn=method
            table.remove(r.history,1)
            break
        end
    end
    if r.history[1]==reagentNote then assert(G.restoreReagentPolicy(r)) end
    if r.phase == "draft" then assert(G.advance(r)) end
    local total=0
    for n in pairs(r.people) do local _,earned=G.balance(r,n); total=total+earned end
    assert(total<=100000)
    if h[3] == "locked" or h[3] == "done" then assert(G.advance(r)) end
    if h[3]=="cancelled" then r.phase="cancelled" end
    if r.handoff then assert(r.phase=="cancelled") end
    table.sort(results,function(a,b) return a.order<b.order end)
    for _,result in ipairs(results) do
        assert(G.record(r,result.i,result.roll))
        r.bundles[result.i].order=result.order
    end
    assert(r.phase == h[3] and G.pack(r) == text)
    return r
end

function G.decode(host, text)
    if #text > 106000 or text:find("[|%c]") then return end
    local ok, r = pcall(parse, host, text)
    if ok then return r end
end

local function consistent(old, current)
    if not old then return true end
    if (old.window or 0)>current.window or (old.round or 0)>(current.round or 0) or old.unique~=current.unique or old.rev > current.rev or old.title ~= current.title or old.rate ~= current.rate
        or old.unit ~= current.unit or #old.bundles ~= #current.bundles then return false end
    if old.rev == current.rev then return G.pack(old) == G.pack(current) end
    if old.reagents~=current.reagents or old.handIn~=current.handIn or #(old.rules or {})~=#current.rules then return false end
    for i,rule in ipairs(old.rules or {}) do
        local other=current.rules[i]
        if rule.unit~=other.unit or rule.rate~=other.rate then return false end
    end
    local reopened=current.round>(old.round or 0)
    for i, b in ipairs(old.bundles) do
        local new = current.bundles[i]
        if b.title ~= new.title or b.contents ~= new.contents or itemsText(b) ~= itemsText(new)
            or b.category ~= new.category or new.attempt<(b.attempt or 0) then return false end
        if reopened and (b.attempt or 0)>0 then return false end
        if b.received and (not new.received or new.deliveryRev~=b.deliveryRev or new.attempt~=(b.attempt or 0)) then return false end
        if b.roll and (reopened or (new.attempt==(b.attempt or 0) and
            (new.roll~=b.roll or new.order~=b.order or new.manual~=b.manual))) then return false end
    end
    if old.phase=="cancelled" then return false end
    if (old.phase=="locked" or old.phase=="done") and not reopened then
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
    G.outbox,G.peers,G.probes,G.nextProbe={}, {}, {}, {}
    G.pendingByKey={}
    G.observed,G.unverified={},{}
    G.runningDraw,G.missedRolls=nil,{}
    inbox, lastRequest = {}, -10
end
local function send(message)
    if not G.guild() then return false end
    if #prefix+2+#G.guildID+#message>255 then return false end
    local ok, code = pcall(C_ChatInfo.SendAddonMessage, prefix, G.guildID .. ":" .. message, "GUILD")
    return ok and (code == nil or code == true or code == 0)
end

-- An explicit refresh also asks for this ID in case the player missed
-- its final snapshot and a different raffle has since finished. Older
-- hosts ignore this optional request and still respond to ordinary Q.
function G.refreshBoard(r)
    if not G.guild() or r.demo or G.host(r) or G.db.boards[G.key(r)]~=r then return end
    local key=G.key(r)
    if GetTime()<(G.nextProbe[key] or 0) then return end
    G.nextProbe[key]=GetTime()+3
    G.discover()
    send("Q^"..r.host.."^"..r.id)
end

function G.discover()
    if not G.guild() then return G.notice(G.guildUnavailable()) end
    if GetTime() - lastRequest < 3 then return end
    lastRequest = GetTime()
    if not send("Q") then G.notice("Guild channel unavailable. Try Refresh again.") end
end

function G.publish(r)
    if not r or r.test or r.host~=G.me or r.phase=="draft" or G.db.boards[G.key(r)]~=r then return end
    local key=G.key(r)
    for _,k in ipairs(G.outbox) do if k==key then return end end
    table.insert(G.outbox,key)
    dirty=true
end

-- Send whole snapshots in sequence. Older clients assemble one per sender.
function G.publishAll()
    for _,key in ipairs(G.db.order) do
        local r=G.db.boards[key]
        if G.liveHosted(r) or G.db.finals[key] then G.publish(r) end
    end
    G.publish(G.db.boards[G.db.latestResult])
end

function G.confirmDelivery(r,i)
    local b=r.bundles[i]
    if G.db.boards[G.key(r)]~=r or not b or not b.delivered or b.received or G.winner(r,i)~=G.me then return end
    if r.demo then b.received=true; G.notice("Receipt confirmed (demo, nothing was sent)."); return G.render() end
    if send(table.concat({"D",r.host,r.id,i,b.deliveryRev or 0,b.roll},"^")) then
        G.notice("Receipt sent. Wait for the host to confirm it on the board.")
    else G.notice("Receipt could not be sent. Reconnect and try again.") end
end

local receipt
function G.submitPlan(r,plan)
    if r.demo then return G.demoSave(r,plan) end
    if not G.guild() or G.db.boards[G.key(r)]~=r or not G.accepting(r) then return G.notice("Refresh the current guild board first.") end
    local key=G.key(r)
    if G.pendingByKey[key] then return G.notice("Waiting for the host to confirm your previous entry.") end
    if G.unverified[key] then
        G.refreshBoard(r)
        return G.notice("Waiting for a fresh copy of the entries. Verify confirmed totals before trying again.")
    end
    local p=r.people[G.me]
    if not p then return G.notice("Ask the host to credit your tickets first.") end
    local message=table.concat({"V",r.host,r.id,p.seq,r.window or 0,table.concat(plan,",")},"^")
    if not send(message) then return G.notice("Could not send your entries. Try Refresh.") end
    G.pendingByKey[key]={host=r.host,seq=p.seq,window=r.window or 0,plan=plan,untilTime=GetTime()+18,deadline=GetTime()+240}
    receipt(r)
    G.notice("Waiting for host confirmation…")
end

function G.submit(r,i,n)
    local plan=G.plan(r,G.me)
    if plan and n and r.bundles[i] then plan[i]=n; return G.submitPlan(r,plan) end
end

function G.fetchArchive(n)
    if send("H^"..n) then G.notice("Requested past raffle "..n.." from online hosts.") end
end

function G.assist(r,name,units,extra)
    if G.db.boards[G.key(r)]~=r or r.assistant~=G.me or not G.accepting(r) then return end
    if not G.ledgerName(name) or not G.number(units,10000000) or not G.number(extra) then return G.notice("Check name and quantity.") end
    if send(table.concat({"C",r.host,r.id,r.rev,G.ledgerName(name),units,extra},"^")) then
        G.notice("Sent for host validation. Check History before sending again.")
    end
end

receipt=function(r)
    if r.demo or not r.people[G.me] or r.phase~="open" then return end
    local request=G.pendingByKey[G.key(r)]
    local pending=G.accepting(r) and request and request.window==(r.window or 0) and r.people[G.me].seq<=request.seq
    send(table.concat({"A",r.host,r.id,r.rev,G.protocol,pending and "pending" or "seen",r.window or 0,r.people[G.me].seq},"^"))
end

function G.peersFor(r)
    local key=G.key(r)
    G.peers[key]=G.peers[key] or {}
    return G.peers[key]
end

function G.isPending(r,name)
    local peer,p=G.peersFor(r)[name],r.people[name]
    return peer and p and peer.id==r.id and peer.state=="pending" and
        peer.window==(r.window or 0) and peer.seq==p.seq and G.accepting(r)
end

function G.pendingNames(r)
    local list={}
    for _,name in ipairs(G.names(r)) do
        if G.isPending(r,name) then list[#list+1]=name end
    end
    return list
end

function G.checkSync(r)
    if r.host~=G.me or r.phase~="open" then return end
    if r.test then return G.notice("Test raffle. Nothing is sent to the guild.") end
    local key=G.key(r)
    if GetTime()<(G.nextProbe[key] or 0) then return G.notice("Wait a few seconds before checking again.") end
    if send("K^"..r.id) then
        G.nextProbe[key]=GetTime()+10
        local peers=G.peersFor(r)
        for n in pairs(peers) do if not G.isPending(r,n) then peers[n]=nil end end
        G.notice("Checking which players have the latest board. No reply may just mean they're offline.")
        G.render()
    else G.notice("Sync unavailable. Reconnect and try again.") end
end

function G.retryTransfer(draft)
    local original=G.db.boards[draft.sourceKey]
    if draft.expired or not original or original.offer~=G.me or original.rev~=draft.offerRev then
        return G.notice("This offer is no longer active. Return to the source board.")
    end
    if send(table.concat({"X",original.host,original.id,original.rev},"^")) then
        G.notice("Waiting for "..original.host..". Retry if the host was offline.")
    else G.notice("Could not reach the host. Reconnect and retry.") end
end

local function matchObserved(old,board,key)
    if not old then return end
    local list=G.observed[key]
    if board.phase~="locked" and board.phase~="done" then G.observed[key]=nil; return end
    for i,b in ipairs(board.bundles) do
        local prior=old.bundles[i]
        if b.roll and not b.manual then
            if prior.roll==b.roll and prior.attempt==b.attempt then b.chatMatch=prior.chatMatch
            elseif list and old.phase=="locked" and prior.attempt==b.attempt then
                local _,total=G.entries(board,i)
                for j,roll in ipairs(list) do
                    if GetTime()-roll.time<180 and roll.total==total and roll.value==b.roll then
                        b.chatMatch=true
                        table.remove(list,j)
                        break
                    end
                end
            end
        end
    end
    if board.phase=="done" then G.observed[key]=nil end
end

local function receiveBoard(sender, packed)
    local board = G.decode(sender, packed)
    if not board then return end
    local key = G.key(board)
    local old = G.db.boards[key]
    if not consistent(old, board) then return end
    matchObserved(old,board,key)
    if G.current==key and old and old.rev~=board.rev then G.confirm=nil end
    if G.unverified[key] then
        G.unverified[key]=nil
        if G.current==key then G.notice("Host replied. Check confirmed totals in My tickets before submitting again.") end
    end
    if not G.remember(board) then return end
    G.resolveOffer(board)
    G.seen[key] = GetTime()
    if G.current==key and (not G.accepting(board) or (old and (old.window or 0)~=board.window)) then G.amounts={} end
    if not G.prefs.mute and G.accepting(board) and board.reminder>(old and old.reminder or 0) and G.balance(board,G.me)>0 then
        G.notice("Reminder • You have tickets left on "..board.title..".")
        if not G.visible() then print("Guild Raffles • Tickets remaining on "..board.title..". Use /guildraffles list.") end
    end
    if board.phase=="open" and board.people[G.me] and (not old or not old.people[G.me] or old.phase~="open" or old.reminder~=board.reminder or board.paused~=old.paused or (old.window or 0)~=board.window or G.pendingByKey[key]) then
        receipt(board)
    end
    local pending = G.pendingByKey[key]
    if pending then
        local p = board.people[G.me]
        if p and p.seq > pending.seq then
            G.pendingByKey[key] = nil
            local same=true
            for i,n in ipairs(pending.plan) do if (p.bids[i] or 0)~=n then same=false end end
            if same then
                if G.current==key then G.notice("Entry confirmed by " .. G.short(sender) .. ".",true) end
            elseif G.current==key then G.notice("The host changed your entry. Check Entries.") end
        elseif not p or not G.accepting(board) or board.window~=pending.window then
            G.pendingByKey[key] = nil
            if G.current==key then
                G.amounts={}
                G.notice(board.phase=="open" and "Placement not confirmed. Review your confirmed totals in My tickets." or "Entries closed. Check the final entries.")
            end
        end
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
    if text == "Q" then return G.publishAll() end
    if text:sub(1,2)=="Q^" then
        local host,id=text:match("^Q%^([^%^]+)%^(%d+)$")
        if host==G.me then G.publish(G.db.boards[G.me..":"..id]) end
        return
    end
    if text:sub(1,2)=="D^" then
        local a=fields(text,"^")
        if #a~=6 or a[2]~=G.me then return end
        local r=G.db.boards[G.me..":"..a[3]]
        if r and r.test then return end
        local i=G.number(a[4],24)
        local b=r and r.bundles[i]
        if b and b.delivered and b.roll==G.number(a[6]) and (b.deliveryRev or 0)==G.number(a[5],99999999)
            and G.winner(r,i)==sender then
            if b.received then G.publish(r); return end
            b.received=true
            G.audit(r,"Receipt confirmed • #"..i.." • "..sender)
            G.changed(r)
        end
        return
    end
    if text:sub(1,2)=="X^" then
        local a=fields(text,"^")
        if #a~=4 or a[2]~=G.me then return end
        local r=G.db.boards[G.me..":"..a[3]]
        if not r or r.host~=G.me or r.test then return end
        if r.phase=="open" and r.offer==sender and r.rev==G.number(a[4],99999999) then
            r.handoff,r.offer,r.phase=sender,nil,"cancelled"
            G.audit(r,"Transfer accepted by "..sender)
            if G.board()==r then G.page,G.sub="Results",nil end
            G.changed(r,"Hosting transferred to "..sender..". Watch for their new board.")
        elseif r.phase~="draft" and (r.handoff==sender or r.assistant==sender) then
            G.publish(r)
        end
        return
    end
    if text:sub(1,2)=="K^" then
        local key=sender..":"..text:sub(3)
        local r=G.db.boards[key]
        if r and r.host==sender and GetTime()>=(G.probes[key] or 0) then
            G.probes[key]=GetTime()+8
            receipt(r)
        end
        return
    end
    if text:sub(1,2)=="H^" then
        local n=G.number(text:sub(3),30)
        if not n or n==0 then return end
        for _,key in ipairs(G.db.order) do
            local b=G.db.boards[key]
            if b.host==G.me and not b.test and (b.phase=="done" or b.phase=="cancelled") then
                n=n-1
                if n==0 then G.publish(b); break end
            end
        end
        return
    end
    if text:match("^[AVC]%^") then
        local a=fields(text,"^")
        if a[2]~=G.me or not a[3] then return end
        local hosted=G.db.boards[G.me..":"..a[3]]
        if not hosted or hosted.test or not G.host(hosted) or hosted.phase~="open" then return end
        local peers=G.peersFor(hosted)
        if a[1]=="A" and #a==8 and hosted.people[sender] and a[5]==G.protocol then
            local revision=G.number(a[4],hosted.rev)
            local window,seq=G.number(a[7],99999999),G.number(a[8],99999999)
            if revision and window==(hosted.window or 0) and seq==hosted.people[sender].seq
                and (not peers[sender] or peers[sender].rev<=revision) then
                peers[sender]={id=hosted.id,rev=revision,time=GetTime(),window=window,seq=seq,
                    state=a[6]=="pending" and G.accepting(hosted) and "pending" or "seen"}
                if G.board()==hosted and G.sub=="Review" then
                    if peers[sender].state=="pending" then G.confirm=nil; G.notice("Entry pending for "..sender..". Wait for confirmation.") end
                    G.render()
                end
            end
        elseif a[1]=="V" and #a==6 then
            if G.number(a[5],99999999)~=(hosted.window or 0) then return G.publish(hosted) end
            local values=fields(a[6],",")
            local ok=G.allocate(hosted,sender,values,G.number(a[4],99999999),false)
            if ok then peers[sender]=nil; G.changed(hosted) else G.publish(hosted) end
        elseif a[1]=="C" and #a==7 and hosted.assistant==sender and
            G.number(a[4],99999999)==hosted.rev and G.accepting(hosted) then
            if G.post(hosted,a[5],a[6],a[7],nil,0,nil,sender) then G.changed(hosted) else G.publish(hosted) end
        end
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
        packet = { id = id, parts = {}, left = total, size = total, expires = GetTime()+160 }
        inbox[sender] = packet
    end
    if packet.size ~= total or packet.parts[part] then return end
    packet.parts[part] = chunk
    packet.left = packet.left - 1
    -- A large snapshot can take over a minute, even without retries.
    for _,pending in pairs(G.pendingByKey) do
        if pending.host==sender then
            pending.untilTime=math.min(pending.deadline,GetTime()+18)
        end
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
    G.tickEvent(now)
    for sender, packet in pairs(inbox) do
        if now > packet.expires then inbox[sender] = nil end
    end
    for key,pending in pairs(G.pendingByKey) do
        if now > pending.untilTime then
            local board=G.db.boards[key]
            G.unverified[key]=true
            G.pendingByKey[key]=nil
            if board then receipt(board) end
            if G.current==key then
                G.amounts={}
                G.notice("Entry unconfirmed. Refresh and check Entries before trying again.")
                G.render()
            end
            G.discover()
        end
    end
    if not (dirty or sending) or not G.db or not G.guild() then return end
    if dirty and not sending and now >= nextPublish then
        local r=G.db.boards[table.remove(G.outbox,1)]
        dirty=#G.outbox>0
        if not r or r.phase == "draft" then return end
        local chunks = splitBoard(G.pack(r))
        if not chunks or #chunks>maxChunks then return G.notice("Could not encode this board for guild sync.") end
        serial = (serial+1) % 10000
        sending = { parts = chunks, count = #chunks, i = 1, board = r, phase = r.phase, rev=r.rev,
            id = GetServerTime() .. string.format("%04d", serial), failures = 0, guild = G.db, generation=r.round or 0 }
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
            if (sending.phase=="done" or sending.phase=="cancelled") and sending.board.rev==sending.rev then
                G.db.finals[G.key(sending.board)]=nil
            end
            if sending.phase=="locked" and sending.board.rev==sending.rev and sending.board.phase=="locked" and sending.generation==(sending.board.round or 0) and not G.sharedLock[sending.board] then
                G.sharedLock[sending.board] = true
                if G.board()==sending.board then G.notice("Locked entries sent. Ready to draw.") end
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
