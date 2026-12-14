local _, G = ...
G.version="0.2.0"
function G.copy(t)
    if type(t)~="table" then return t end
    local result={}
    for k,v in pairs(t) do result[k]=G.copy(v) end
    return result
end

function G.audit(r,text)
    local lines=r.history or {}
    r.history=lines
    lines[#lines+1]=GetServerTime().." "..G.clean(text)
    if #lines>400 then table.remove(lines,1) end
end

function G.materialBonus(r,p)
    local n=0
    for i,rule in ipairs(r.rules or {}) do
        n=n+math.floor((p and p.materials and p.materials[i] or 0)/rule.rate)
    end
    return n
end

function G.editable(r)
    return r.phase=="draft" or r.phase=="open"
end

function G.accepting(r)
    return r.phase=="open" and not r.paused and (not r.deadline or GetServerTime()<r.deadline)
end

function G.actor(r)
    return G.proxy or (r.id=="demo" and G.guest) or G.me
end

function G.host(r)
    return r.host==G.me and not (r.id=="demo" and G.guest)
end

function G.status(r)
    if r.handoff then return "Transferred" end
    if r.phase=="open" then
        if not G.accepting(r) then return "Paused" end
        if r.deadline then return math.ceil((r.deadline-GetServerTime())/60).." min left" end
    end
    return G.phases[r.phase]
end

local function checkLedger(r)
    local count,total=0,0
    for name in pairs(r.people) do
        local left,earned=G.balance(r,name)
        if left<0 then return nil,"Reduce their entries before lowering this credit." end
        count,total=count+1,total+earned
    end
    if count>200 or total>100000 then return nil,"Limit of 200 players and 100,000 tickets." end
    return true
end

local function creditChange(r,updates,text,mail)
    if not G.editable(r) then return nil,"The ledger is locked." end
    local before={}
    for name,p in pairs(updates) do
        before[name]=r.people[name] or false
        if p then p.creditRev=r.rev+1 end
        r.people[name]=p or nil
    end
    local ok,err=checkLedger(r)
    if not ok then
        for name,p in pairs(before) do r.people[name]=p or nil end
        return nil,err
    end
    r.undo={before=before,rev=r.rev+1,mail=mail,summary=text}
    G.audit(r,text)
    return true
end

function G.undoCredit(r)
    local u=r.undo
    if not u or u.rev~=r.rev or not G.editable(r) then return G.notice("Only the most recent unchanged credit can be undone.") end
    for name,p in pairs(u.before) do r.people[name]=p or nil end
    if u.mail then r.imported[u.mail]=nil end
    r.undo=nil
    G.audit(r,"Undo • "..u.summary)
    G.changed(r,"Last credit change undone.")
end

-- New receipts add to the balance. Only an explicit edit can replace totals.
function G.post(r,raw,units,extra,editing,material,mail,actor)
    if not G.editable(r) then return nil,"The ledger is locked." end
    if mail and r.imported and r.imported[mail] then return nil,"This attachment was already credited." end
    local name=G.ledgerName(raw)
    units,extra=G.number(units,10000000),G.number(extra)
    material=material or 0
    local rule=material>0 and r.rules and r.rules[material]
    if not name or not units or not extra or (material>0 and not rule) then return nil,"Check the name, material and totals." end
    if not editing and units+extra==0 then return nil,"Enter donated units or bonus tickets." end
    if G.regional and not name:find(" ") then
        local n,err=G.matchDonor(r,name)
        if not n then return nil,err end
        name=n
    end
    local first=G.regional and name:match("^(%S+) ")
    local prior=editing or (first and r.people[first] and first) or name
    if editing and not r.people[prior] then return nil,"This donor changed. Reopen Ledger." end
    if prior~=name and r.people[name] then return nil,"Already credited. Use Merge in Donor tools." end
    local p=G.copy(r.people[prior] or {bids={},proxy={},seq=0,donated=0,extra=0})
    p.materials=p.materials or {}
    local old=rule and (p.materials[material] or 0) or p.donated
    local nextUnits=editing and units or old+units
    if nextUnits>10000000 then return nil,"Too many units for this material." end
    if rule then p.materials[material]=nextUnits else p.donated=nextUnits end
    local oldExtra=p.extra
    p.extra=editing and extra or oldExtra+extra
    local updates={[name]=p}
    if prior~=name then updates[prior]=false end
    local text=(actor and actor.." • " or "")..(mail and "Mail • " or "")..(prior~=name and prior.." to " or "")..name.." • "..(rule and rule.unit or r.unit).." "..old.." to "..nextUnits.." • bonus "..oldExtra.." to "..p.extra
    local ok,err=creditChange(r,updates,text,mail)
    if not ok then return nil,err end
    if mail then r.imported=r.imported or {}; r.imported[mail]=true end
    return true,nil,name
end

function G.combine(r,from,into)
    local p=r.people[from]
    if not p then return nil,"Select a donor." end
    local updates={[from]=false}
    local text="Removed "..from
    if into then
        local target=G.ledgerName(into)
        if not target or target==from or not r.people[target] then return nil,"Enter a different existing donor." end
        local q=G.copy(r.people[target])
        q.donated,q.extra=q.donated+p.donated,q.extra+p.extra
        if q.donated>10000000 then return nil,"Too many units." end
        q.materials=q.materials or {}
        for i,n in pairs(p.materials or {}) do
            q.materials[i]=(q.materials[i] or 0)+n
            if q.materials[i]>10000000 then return nil,"Too many units." end
        end
        for i,n in pairs(p.bids) do q.bids[i]=(q.bids[i] or 0)+n; q.proxy[i]=true end
        q.seq=q.seq+1
        updates[target]=q
        text="Merged "..from.." into "..target
    elseif next(p.bids) then return nil,"Withdraw their bids before removing this donor." end
    return creditChange(r,updates,text)
end

function G.settings(r,title,unit,rate,ruleIndex)
    if r.phase~="draft" or r.inherited then return nil,"Rules are fixed after opening." end
    local checked,err=G.new(title,unit,rate,r.id)
    if not checked then return nil,err end
    local trial={people=r.people,rate=r.rate,rules=G.copy(r.rules or {})}
    if ruleIndex>0 then
        if ruleIndex>5 then return nil,"Use up to six materials." end
        trial.rules[ruleIndex]={unit=checked.unit,rate=checked.rate}
    else trial.rate=checked.rate end
    local used={[(ruleIndex==0 and checked.unit or r.unit):lower()]=true}
    for _,rule in ipairs(trial.rules) do
        if used[rule.unit:lower()] then return nil,"Choose a distinct material name." end
        used[rule.unit:lower()]=true
    end
    local ok,problem=checkLedger(trial)
    if not ok then return nil,problem end
    r.title,r.rules,r.rate=checked.title,trial.rules,trial.rate
    if ruleIndex==0 then r.unit=checked.unit end
    return true
end

function G.plan(r,name)
    local p=r.people[name]
    if not p then return nil end
    local seqKey=name..":seq"
    if G.amounts[seqKey]~=p.seq then
        for i in ipairs(r.bundles) do G.amounts[name..":"..i]=nil end
        G.amounts[seqKey]=p.seq
    end
    local a,total,changes={},0,0
    for i in ipairs(r.bundles) do
        local n=G.number(G.amounts[name..":"..i] or p.bids[i] or 0)
        if not n then return nil end
        a[i]=n
        total=total+n
        if n~=(p.bids[i] or 0) then changes=changes+1 end
    end
    local _,earned=G.balance(r,name)
    return a,earned-total,changes
end

-- All bundle totals share a sequence number and commit as one transaction.
function G.allocate(r,name,values,seq,proxy)
    if not G.accepting(r) then return nil,"Entries are paused or closed." end
    local p=r.people[name]
    if not p or p.seq~=seq or #values~=#r.bundles then return nil,"Ledger changed. Review your entries." end
    local bids,flags,total,changes={},{},0,{}
    for i in ipairs(r.bundles) do
        local n=G.number(values[i])
        if not n then return nil,"Enter a whole number for every bundle." end
        total=total+n
        local old=p.bids[i] or 0
        if n~=old then changes[#changes+1]="#"..i.." "..old..">"..n end
        if n>0 then
            bids[i]=n
            if (n==old and p.proxy[i]) or (n~=old and proxy) then flags[i]=true end
        end
    end
    local _,earned=G.balance(r,name)
    if total>earned then return nil,"You need more unspent tickets." end
    p.bids,p.proxy,p.seq=bids,flags,p.seq+1
    if #changes>0 then G.audit(r,(proxy and "Host for " or "")..name.." • "..table.concat(changes,", ")) end
    return true
end

function G.savePlan(r,name,seq)
    if G.board()~=r or not r.people[name] or r.people[name].seq~=seq then return G.notice("Entries changed. Review the ledger.") end
    local plan,left=G.plan(r,name)
    if not plan or left<0 then return G.notice("Use whole numbers within your available tickets.") end
    if not G.host(r) and r.id~="demo" then
        G.submitPlan(r,plan)
        return G.render()
    end
    local ok,err=G.allocate(r,name,plan,seq,name~=G.me and not G.guest)
    if not ok then return G.notice(err) end
    G.changed(r,"Saved all entries for "..G.short(name)..". "..left.." tickets left.")
end

function G.practice()
    G.demo=G.new("Practice raffle","Linen cloth",5,"demo")
    G.go("demo","Organize")
    G.notice("Private practice. Add a prize, credit a player, open entries and choose Play as in Ledger.")
end

function G.canOpen(r)
    if r.id=="demo" then return true end
    if not G.guild() or r.host~=G.me or G.db.boards[G.key(r)]~=r then return false end
    local old=G.db.boards[G.db.hosted]
    return not G.db.finalKey and (not old or r==old or old.phase=="draft" or old.phase=="done" or old.phase=="cancelled")
end

function G.activate(r)
    if not G.canOpen(r) then return nil,"Finish the active raffle and sync its results first." end
    local ok,err=G.advance(r)
    if not ok then return nil,err end
    if r.id~="demo" then G.db.hosted=G.key(r); G.peers={} end
    r.startAt=nil
    if r.minutes then r.deadline=GetServerTime()+60*r.minutes end
    G.audit(r,"Entries opened by "..r.host)
    return true
end

function G.cloneBoard(r,takeover)
    if r.id=="demo" then return G.notice("Use a guild board to make a live draft.") end
    if takeover and (r.handoff~=G.me or (G.db.accepted and G.db.accepted[G.key(r)])) then return end
    local new=G.create(r.title,r.unit,r.rate)
    if not new then return end
    new.rules,new.unique=G.copy(r.rules),r.unique
    for i,b in ipairs(r.bundles) do
        assert(G.bundle(new,i,b.title,b.category,b.contents,G.copy(b.items)))
    end
    if takeover then
        G.db.accepted=G.db.accepted or {}
        G.db.accepted[G.key(r)]=G.key(new)
        new.people,new.history=G.copy(r.people),G.copy(r.history)
        new.inherited=true
        G.audit(new,"Accepted from "..r.host)
    end
    G.changed(new,takeover and "Transfer accepted. Open entries on your new board. Ask everyone to switch." or "Copied prizes and rules to a fresh draft. Credits and results were left behind.")
end

function G.startAll(r)
    if G.runningDraw then return G.notice("A draw is already running.") end
    if G.rolling or r.phase~="locked" or not G.host(r) then return end
    if r.id~="demo" and not G.sharedLock[r] then return G.notice("Wait for the locked ledger to finish sending.") end
    G.runningDraw,G.nextDraw=r,0
    G.notice("Drawing populated bundles in order.")
end

function G.tickEvent(now)
    if not G.db then return end
    local run=G.runningDraw
    if run and not G.rolling and now>=G.nextDraw then
        if run.phase~="locked" or (run.id~="demo" and not G.guild()) then
            G.runningDraw=nil
        else
            G.runningDraw=nil
            for i,b in ipairs(run.bundles) do
                local _,n=G.entries(run,i)
                if not b.roll and n>0 then
                    G.runningDraw,G.nextDraw=run,now+14
                    G.draw(run,i)
                    break
                end
            end
        end
    end
    if now<(G.nextClock or 0) then return end
    G.nextClock=now+1
    local t=GetServerTime()
    for _,key in ipairs(G.db.order) do
        local b=G.db.boards[key]
        if b.host==G.me and b.phase=="draft" and b.startAt and t>=b.startAt and G.canOpen(b) then
            local form=G.db.forms and G.db.forms[key] or {}
            if G.hasWork(b,form) then
                b.startAt=nil
                G.notice("Scheduled opening stopped. Save unfinished edits first.")
            elseif G.activate(b) then G.changed(b,"Scheduled raffle opened.") end
        end
    end
    local r=G.db.boards[G.db.hosted]
    if r and r.phase=="open" and r.deadline and t>=r.deadline and not r.paused and G.guild() then
        r.paused=true
        G.audit(r,"Deadline reached. Entries paused for review.")
        G.changed(r,"Time is up. Review the ledger before locking.")
    end
    local shown=G.board()
    if shown and shown.deadline and shown.phase=="open" and G.visible() and
        G.page~="Organize" and G.page~="Tools" then
        local left=math.ceil((shown.deadline-t)/60)
        if G.lastMinute~=left then G.lastMinute=left; G.render() end
    end
end

function G.reopen(r)
    if r.phase~="locked" or G.rolling or G.runningDraw then return G.notice("Finish the active roll first.") end
    for _,b in ipairs(r.bundles) do if b.roll or (b.attempt or 0)>0 then return G.notice("Recorded winners prevent reopening.") end end
    G.sharedLock[r],G.late=nil,nil
    r.phase,r.round,r.paused,r.deadline="open",(r.round or 0)+1,nil,nil
    G.audit(r,"Ledger reopened before the first result.")
    G.changed(r,"Entries reopened.")
end

function G.redraw(r,i)
    local b=r.bundles[i]
    if not b or not b.roll or b.delivered or G.rolling or G.runningDraw then return G.notice("Choose an undelivered prize with a recorded winner.") end
    for _,other in ipairs(r.bundles) do
        if r.unique and other.roll and other.order>b.order then return G.notice("With one win per player only the most recent draw can be repeated.") end
    end
    if r.id~="demo" and G.db.hosted~=G.key(r) then return G.notice("Archived draws are final.") end
    G.audit(r,"Redraw #"..i.." • prior winner "..G.winner(r,i).." • ticket "..b.roll)
    b.attempt=(b.attempt or 0)+1
    b.roll,b.winner,b.order,b.manual=nil,nil,nil,nil
    r.phase="locked"
    G.sharedLock[r]=nil
    if r.id~="demo" then G.db.finalKey=nil end
    G.changed(r,"Previous result logged. Draw this prize again after sync.")
end

-- Read attachment metadata only while the mailbox is open. No collection,
-- mail body access or outgoing mail. Matching item names must be exact.
function G.mailRows(r)
    if not G.prefs.mail then return {},"Mail preview is off. Enable it in Settings." end
    if r.id=="demo" then return {},"Private practice never reads your mail." end
    if not (MailFrame and MailFrame:IsShown() and GetInboxNumItems and GetInboxHeaderInfo and GetInboxItem) then
        return {},"Open your mailbox first, then click Scan."
    end
    local results,seen={},{}
    for i=1,GetInboxNumItems() do
        local _,_,sender,_,_,cod,_,has,_,returned=GetInboxHeaderInfo(i)
        if has and not returned and (cod or 0)==0 and G.ledgerName(sender) then
            for j=1,16 do
                local name,id,_,count=GetInboxItem(i,j)
                if name and id and count and count>0 then
                    local rule
                    if name:lower()==r.unit:lower() then rule=0 end
                    for k,s in ipairs(r.rules or {}) do if s.unit:lower()==name:lower() then rule=k end end
                    if rule then
                        local base=sender..":"..id..":"..count
                        seen[base]=(seen[base] or 0)+1
                        local token=base..":"..seen[base]
                        results[#results+1]={sender=sender,id=id,unit=name,count=count,rule=rule,key=token}
                    end
                end
            end
        end
    end
    return results,"Match by exact material name. Verify similar deliveries manually."
end

function G.export(r)
    local lines={r.title.." / "..G.status(r).." / host "..r.host.." / rev "..r.rev,
        r.unique and "One win per player" or "Repeat wins allowed",r.rate.." "..r.unit.." per ticket"}
    for _,s in ipairs(r.rules or {}) do lines[#lines+1]=s.rate.." "..s.unit.." per ticket" end
    for i,b in ipairs(r.bundles) do
        local _,n=G.entries(r,i)
        lines[#lines+1]=i..". "..b.title.." — "..(G.winner(r,i) or "No winner").."  "..(b.roll or "-").."/"..n..(b.manual and " manual" or "")..(b.delivered and " delivered" or "")
        for _,item in ipairs(b.items) do lines[#lines+1]="  item "..item.id.." x"..item.qty end
        if b.contents~="" then lines[#lines+1]="  "..b.contents end
    end
    for _,name in ipairs(G.names(r)) do
        local left,earned=G.balance(r,name)
        local p=r.people[name]
        local v={name.."  "..(earned-left).."/"..earned,p.donated.." "..r.unit,"bonus "..p.extra}
        for i,s in ipairs(r.rules or {}) do v[#v+1]=((p.materials or {})[i] or 0).." "..s.unit end
        for i in ipairs(r.bundles) do
            if p.bids[i] then v[#v+1]="#"..i.." x"..p.bids[i]..(p.proxy[i] and "*" or "") end
        end
        lines[#lines+1]=table.concat(v,"  ")
    end
    return table.concat(lines,"\n")
end
