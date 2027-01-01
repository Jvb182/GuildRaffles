local _, G = ...
G.version="0.4.4"
-- Wire compatibility tag. Bump only when Network.lua messages change.
G.protocol="0.3.0"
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
    return not r.awaiting and not r.offer and (r.phase=="draft" or r.phase=="open")
end

function G.accepting(r)
    return r.phase=="open" and not r.offer and not r.paused and (not r.deadline or GetServerTime()<r.deadline)
end

function G.actor(r)
    return G.proxy or G.me
end

function G.host(r)
    return r.host==G.me
end

function G.handInText(r)
    if r.demo then return "Practice only • Do not send items" end
    if r.test then return "Test raffle • Nothing is sent to the guild" end
    if r.handIn=="Mail" then return "Mail materials to the host" end
    if r.handIn=="Trade" then return "Trade materials to the host" end
    if r.handIn=="Either" then return "Mail or trade materials to the host" end
    return "Ask the host before mailing or trading"
end

function G.cutoff(r)
    if not G.accepting(r) then return "" end
    if not r.deadline then return "No timer • Host closes manually" end
    return "Entries pause "..date("%m/%d %H:%M",r.deadline).." local"
end

function G.status(r)
    if r.awaiting then return "Waiting" end
    if r.offer then return "Transfer offer" end
    if r.handoff then return "Transferred" end
    if r.missed and r.phase=="draft" then return "Review time" end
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
        if left<0 then return nil,"Reduce their entries by "..(-left).." before lowering this credit.",-left end
        count,total=count+1,total+earned
    end
    if count>200 or total>100000 then return nil,"Limit of 200 players and 100,000 tickets." end
    return true
end

-- Retain a high water mark even when an identity leaves the ledger.
-- A delayed request must never match a replacement player.
local function changeIdentity(r,name,nextPlayer)
    local old=r.people[name]
    r.retired=r.retired or {}
    local last=math.max(r.retired[name] or -1,old and old.seq or -1)
    if nextPlayer then
        nextPlayer.seq=math.max(nextPlayer.seq,last+1)
        nextPlayer.creditRev=r.rev+1
    end
    r.retired[name]=math.max(last,nextPlayer and nextPlayer.seq or -1)
end

local function creditChange(r,updates,text,mail)
    if not G.editable(r) then return nil,"Entries are locked." end
    local before={}
    for name,p in pairs(updates) do
        before[name]=r.people[name] or false
        if p then p.creditRev=r.rev+1 end
        r.people[name]=p or nil
    end
    local ok,err,excess=checkLedger(r)
    if not ok then
        for name,p in pairs(before) do r.people[name]=p or nil end
        return nil,err,excess
    end
    for name,p in pairs(updates) do
        if not p or not before[name] then
            r.people[name]=before[name] or nil
            changeIdentity(r,name,p)
            r.people[name]=p or nil
        end
    end
    r.undo={before=before,rev=r.rev+1,mail=mail,summary=text}
    G.audit(r,text)
    return true
end

function G.undoCredit(r)
    local u=r.undo
    if not u or u.rev~=r.rev or not G.editable(r) then return G.notice("Only the most recent unchanged credit can be undone.") end
    for name,p in pairs(u.before) do
        changeIdentity(r,name,p)
        r.people[name]=p or nil
    end
    if u.mail then r.imported[u.mail]=nil end
    r.undo=nil
    G.audit(r,"Undo • "..u.summary)
    G.changed(r,"Last credit change undone.")
end

function G.resolveEntry(r,raw,editing)
    local name=G.ledgerName(raw)
    if not name then return nil,"Check the character name." end
    if G.regional and not name:find(" ") then
        local n,err=G.matchDonor(r,name)
        if not n then return nil,err end
        name=n
    end
    local first=G.regional and name:match("^(%S+) ")
    local prior=editing or (first and r.people[first] and first) or name
    if editing and not r.people[prior] then return nil,"This player record changed. Reopen Entries." end
    if prior~=name and r.people[name] then return nil,"That player already has a record. Select the duplicate in Entries > View players and choose Merge records." end
    return name,prior
end

-- Corrections and pre-existing unfinished point entries already have a
-- total. Never reinterpret those totals as item counts after an upgrade.
function G.countingReagents(r,f)
    return r.reagents and not f.donor and not f.byPoints and
        (f.reagentCounts~=nil or G.number(f.donated or "0",10000000)==0)
end

function G.reagentAmount(counts)
    local sum,parts=0,{}
    for i,tier in ipairs(G.reagentTiers) do
        local raw=counts and counts["tier"..i]
        local count=G.number((not raw or raw=="") and "0" or raw)
        if not count then return nil,"Enter whole item counts up to 100,000." end
        sum=sum+count*tier[2]
        if count>0 then
            parts[#parts+1]=tier[1]:match("^%S+").." "..count.." x "..tier[2]
        end
    end
    if sum>100000 then return nil,"This delivery exceeds the 100,000 ticket limit." end
    return sum,#parts>0 and table.concat(parts,", ") or nil
end

function G.entryAmount(r,f)
    if G.countingReagents(r,f) then return G.reagentAmount(f.reagentCounts) end
    return G.number(f.donated or "0",10000000)
end

-- New receipts add to the balance. Only an explicit edit can replace totals.
function G.post(r,raw,units,extra,editing,material,mail,actor,detail)
    if mail and not G.features.mailCredits then return nil,"Mail credits are disabled." end
    if not G.editable(r) then return nil,"Entries are locked." end
    if mail and r.imported and r.imported[mail] then return nil,"This letter was already credited." end
    local name=G.ledgerName(raw)
    units,extra=G.number(units,10000000),G.number(extra)
    material=material or 0
    local rule=material>0 and r.rules and r.rules[material]
    if not name or not units or not extra or (material>0 and not rule) then return nil,"Check the name, material and totals." end
    if not editing and units+extra==0 then return nil,"Enter the number of items received or bonus tickets." end
    local resolved,prior=G.resolveEntry(r,raw,editing)
    if not resolved then return nil,prior end
    name=resolved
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
    if detail then text=text.." • "..detail end
    local ok,err,excess=creditChange(r,updates,text,mail)
    if not ok then return nil,err,nil,excess end
    if mail then r.imported=r.imported or {}; r.imported[mail]=true end
    return true,nil,name
end

function G.combine(r,from,into)
    local p=r.people[from]
    if not p then return nil,"Select a player." end
    local updates={[from]=false}
    local text="Removed "..from
    if into then
        local target=G.ledgerName(into)
        if not target or target==from or not r.people[target] then return nil,"Enter a different existing player." end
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
    elseif next(p.bids) then return nil,"Clear their tickets and save before removing this player." end
    return creditChange(r,updates,text)
end

function G.rulePreview(r,a)
    if r.phase~="draft" or r.inherited then return nil,"Rules are fixed." end
    if r.reagents and (a.count~=0 or a.unit~=G.reagentUnit or G.number(a.rate)~=1) then
        return nil,"Reagent raffles use fixed ticket rates."
    end
    local trial={people=r.people,rules={}}
    local used={}
    for i=0,a.count do
        local suffix=i==0 and "" or tostring(i)
        local v,err=G.new(a.title,a["unit"..suffix],a["rate"..suffix],r.id)
        if not v then return nil,err end
        if used[v.unit:lower()] then return nil,"Choose distinct materials." end
        used[v.unit:lower()]=true
        if i==0 then trial.title,trial.unit,trial.rate=v.title,v.unit,v.rate
        else trial.rules[i]={unit=v.unit,rate=v.rate} end
        local old=i==0 and r or (r.rules or {})[i]
        if old and old.unit:lower()~=v.unit:lower() then
            if G.board()==r and (G.form.material or 0)==i and tonumber(G.form.donated or "0")~=0 then
                return nil,"Save or clear the unfinished entry before changing this material."
            end
            for _,p in pairs(r.people) do
                if (i==0 and p.donated or (p.materials or {})[i] or 0)>0 then
                    return nil,"This material already has entries. Add a new rate instead."
                end
            end
        end
    end
    -- A removed rate must not have entries, or later materials would shift.
    for i=a.count+1,#(r.rules or {}) do
        for _,p in pairs(r.people) do
            if ((p.materials or {})[i] or 0)>0 then
                return nil,r.rules[i].unit.." already has entries, so it can't be removed."
            end
        end
    end
    local ok,err=checkLedger(trial)
    if not ok then return nil,err end
    local count,before,after=0,0,0
    for name in pairs(r.people) do
        local _,x=G.balance(r,name)
        local _,y=G.balance(trial,name)
        if x~=y then count=count+1 end
        before,after=before+x,after+y
    end
    return trial,count,before,after
end

function G.settings(r,title,unit,rate,ruleIndex)
    if r.phase~="draft" or r.inherited then return nil,"Rules are fixed after opening." end
    if r.reagents and (ruleIndex~=0 or unit~=G.reagentUnit or G.number(rate)~=1) then
        return nil,"Reagent raffles use fixed ticket rates."
    end
    local checked,err=G.new(title,unit,rate,r.id)
    if not checked then return nil,err end
    local old=ruleIndex==0 and r or (r.rules or {})[ruleIndex]
    if old and old.unit:lower()~=checked.unit:lower() then
        for _,p in pairs(r.people) do
            if (ruleIndex==0 and p.donated or (p.materials or {})[ruleIndex] or 0)>0 then
                return nil,"This material already has entries. Add a new rate instead."
            end
        end
    end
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

-- A bid must belong to the same uninterrupted entry window. This also
-- prevents a delayed pre-pause message being applied after a resume.
function G.nextWindow(r)
    r.window=(r.window or 0)+1
    if G.board()==r then G.amounts={} end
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
function G.allocate(r,name,values,seq,proxy,correction)
    if not G.accepting(r) and not (correction and G.canReduce(r,name)) then return nil,"Entries are paused or closed." end
    local p=r.people[name]
    if not p or p.seq~=seq or #values~=#r.bundles then return nil,"Entries changed. Review your entries." end
    local bids,flags,total,changes={},{},0,{}
    for i in ipairs(r.bundles) do
        local n=G.number(values[i])
        if not n then return nil,"Enter a whole number for every bundle." end
        total=total+n
        local old=p.bids[i] or 0
        if correction and n>old then return nil,"Only withdrawals are allowed during a correction." end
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

function G.canReduce(r,name)
    return G.host(r) and r.phase=="open" and G.editable(r) and r.paused and
        G.form.reduceFor==name and G.form.donor==name and r.people[name] and
        (r.people[name].creditRev or 0)==G.form.creditRev
end

function G.savePlan(r,name,seq)
    if G.board()~=r or not r.people[name] or r.people[name].seq~=seq then return G.notice("Entries changed. Review Entries.") end
    local plan,left=G.plan(r,name)
    if not plan or left<0 then return G.notice("Use whole numbers within your available tickets.",nil,true) end
    if not G.host(r) then
        G.submitPlan(r,plan)
        return G.render()
    end
    local ok,err=G.allocate(r,name,plan,seq,name~=G.me,G.canReduce(r,name))
    if not ok then return G.notice(err) end
    local status="Saved all entries for "..G.short(name)..". "..G.countLabel(left,"ticket").." left."
    if G.form.reduceFor==name then status="Tickets saved. Return to Entries and choose Save correction." end
    G.changed(r)
    G.notice(status,true)
end

function G.countLabel(n,noun)
    return n.." "..noun..(n==1 and "" or "s")
end

function G.canOpen(r)
    return r.phase=="draft" and not r.awaiting and not r.expired and G.guild()
        and G.host(r) and G.db.boards[G.key(r)]==r
end

function G.activate(r)
    if r.awaiting then return nil,"Wait for the original host to confirm the transfer." end
    if not G.canOpen(r) then return nil,"Select a saved draft in your current guild first." end
    local ok,err=G.advance(r)
    if not ok then return nil,err end
    if r.sourceKey then
        G.db.openedTransfers=G.db.openedTransfers or {}
        G.db.openedTransfers[r.sourceKey]=true
    end
    r.startAt,r.missed=nil,nil
    if r.minutes then r.deadline=GetServerTime()+60*r.minutes end
    G.audit(r,"Entries opened by "..r.host)
    return true
end

-- The recipient stores a frozen, private draft before accepting. Only
-- a matching final snapshot from the source host unlocks this draft.
function G.inheritedDraft(key)
    local target=G.db.accepted and G.db.accepted[key]
    return target and G.db.boards[target]
end

function G.resolveOffer(r)
    local draft=G.inheritedDraft(G.key(r))
    if not draft or not draft.awaiting then return end
    if r.handoff==G.me and r.rev==draft.offerRev+1 then
        draft.awaiting=nil
        G.audit(draft,"Transfer confirmed by "..r.host)
        if G.board()==draft then
            G.go(G.key(draft),"Organize")
            G.notice("Confirmed. Check the inherited entries, then Start raffle.")
        end
    elseif r.offer~=G.me or r.rev~=draft.offerRev then
        draft.expired=true
        G.db.accepted[G.key(r)]=nil
        if G.board()==draft then G.render() end
    end
end

function G.cloneBoard(r,takeover)
    if takeover then
        local key=G.key(r)
        if G.db.boards[key]~=r or (r.offer~=G.me and r.handoff~=G.me) then return G.notice("Offer changed. Refresh the board.") end
        local prior=G.inheritedDraft(key)
        if prior then return G.go(G.key(prior),"Organize") end
        if G.db.openedTransfers and G.db.openedTransfers[key] then return G.notice("This transfer was already opened.") end
    end
    local new=G.create(r.title,r.unit,r.rate,r.reagents,r.test)
    if not new then return end
    if takeover then G.page="Organize" end
    new.rules,new.unique,new.handIn=G.copy(r.rules),r.unique,r.handIn
    for i,b in ipairs(r.bundles) do
        assert(G.bundle(new,i,b.title,b.category,b.contents,G.copy(b.items)))
        new.bundles[i].single,new.bundles[i].autoTitle=b.single,b.autoTitle
    end
    if takeover then
        G.db.accepted=G.db.accepted or {}
        G.db.accepted[G.key(r)]=G.key(new)
        new.people,new.history=G.copy(r.people),G.copy(r.history)
        new.inherited,new.sourceKey=true,G.key(r)
        new.awaiting,new.offerRev=r.offer and true or nil,r.rev
        G.audit(new,"Copied frozen entries from "..r.host)
        if new.awaiting then
            G.changed(new)
            return G.retryTransfer(new)
        end
    end
    G.changed(new,takeover and "Transfer accepted. Start raffle on your new board. Ask everyone to switch." or "Copied prizes and rules to a fresh draft. Credits and results were left behind.")
end

function G.startAll(r)
    if r.pendingRoll then return G.notice("Resolve the missed roll first.") end
    if G.runningDraw or G.rolling then return G.notice("Wait for the current draw to finish.") end
    if r.phase~="locked" or not G.host(r) then return end
    if not G.sharedLock[r] then return G.notice("Wait for the locked entries to finish sending.") end
    G.runningDraw,G.nextDraw=r,0
    G.notice("Drawing populated bundles in order.")
end

function G.tickEvent(now)
    if not G.db then return end
    local run=G.runningDraw
    if run and not G.rolling and now>=G.nextDraw then
        if run.phase~="locked" or not G.guild() then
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
        if b.host==G.me and b.phase=="draft" and b.startAt and t>=b.startAt then
            local form=G.db.forms and G.db.forms[key] or {}
            if not G.canOpen(b) or t-b.startAt>5 or #b.bundles==0 or G.hasWork(b,form) then
                b.startAt,b.missed=nil,true
                G.audit(b,"Missed scheduled opening. Draft remains private.")
                G.changed(b,"Missed opening • "..b.title..". Open manually or set a new schedule.")
            elseif G.activate(b) then G.changed(b,"Scheduled raffle opened.") end
        end
        if G.host(b) and b.phase=="open" and b.deadline and t>=b.deadline and not b.paused and G.guild() then
            b.paused=true
            G.nextWindow(b)
            G.audit(b,"Deadline reached. Entries paused for review.")
            G.changed(b,"Time is up for "..b.title..". Review Entries before locking.")
        end
    end
    local shown=G.board()
    if shown and shown.deadline and shown.phase=="open" and G.visible() and
        G.page~="Organize" and G.page~="Tools" then
        local left=math.ceil((shown.deadline-t)/60)
        if G.lastMinute~=left then G.lastMinute=left; G.render() end
    end
end

function G.reopen(r)
    if r.phase~="locked" or r.pendingRoll or G.runningDraw==r then return G.notice("Finish the active roll first.") end
    for _,b in ipairs(r.bundles) do if b.roll or (b.attempt or 0)>0 then return G.notice("Recorded winners prevent reopening.") end end
    G.sharedLock[r]=nil
    r.phase,r.round,r.paused,r.deadline="open",(r.round or 0)+1,nil,nil
    G.nextWindow(r)
    G.db.forms=G.db.forms or {}
    G.db.forms[G.key(r)]={}
    if G.board()==r then G.form=G.db.forms[G.key(r)] end
    G.audit(r,"Entries reopened before the first result.")
    G.changed(r,"Entries reopened.")
end

function G.redraw(r,i)
    if r.pendingRoll then return G.notice("Resolve the missed roll before resetting a result.") end
    local b=r.bundles[i]
    if not b or not b.roll or b.delivered or G.runningDraw==r then return G.notice("Choose an undelivered prize with a recorded winner.") end
    for _,other in ipairs(r.bundles) do
        if r.unique and other.roll and other.order>b.order then return G.notice("With one win per player only the most recent draw can be repeated.") end
    end
    local key=G.key(r)
    if not G.host(r) or G.db.boards[key]~=r or (G.db.hidden and G.db.hidden[key])
        or (r.phase~="locked" and r.phase~="done") then return G.notice("Archived draws are final.") end
    G.audit(r,"Redraw #"..i.." • prior winner "..G.winner(r,i).." • ticket "..b.roll)
    b.attempt=(b.attempt or 0)+1
    b.roll,b.winner,b.order,b.manual=nil,nil,nil,nil
    r.phase="locked"
    G.sharedLock[r]=nil
    G.db.finals[key]=nil
    if G.db.latestResult==key then G.db.latestResult=nil end
    G.changed(r,"Previous result logged. Draw this prize again after sync.")
end

-- Read attachment metadata only while the mailbox is open. No collection,
-- mail body access or outgoing mail. Named rules match exact names.
--
-- Expiry is an estimate, not a unique letter ID. Keep a distinct import
-- receipt for each credit, including identical letters in the same second.
-- Never silently decide a missing neighbour or an old per-stack credit.
local MAIL_SLACK=10 -- seconds a credited letter's expiry may move between scans
local MAIL_JITTER=2 -- seconds of rounding when telling two close letters apart
local MAIL_DRIFT_REVIEW=86400 -- allow up to a day of cache drift for review only
local function mailToken(sender,rule,expires,count)
    return "mail:"..sender..":"..rule..":"..expires..":"..count
end
-- True when every stack in `stacks` can be found in `held`.
local function within(stacks,held)
    if not held then return true end
    local left={}
    for _,n in ipairs(held) do left[n]=(left[n] or 0)+1 end
    for _,n in ipairs(stacks) do
        if (left[n] or 0)==0 then return false end
        left[n]=left[n]-1
    end
    return true
end
local function creditedMails(r)
    local list,legacy={},{}
    for token,value in pairs(r.imported or {}) do
        local base=token:gsub(":copy:%d+$","")
        local sender,rule,expires,count=base:match("^mail:(.+):(%d+):(%d+):(%d+)$")
        if sender then
            local key=sender..":"..rule
            local info=type(value)=="table" and value or {}
            list[key]=list[key] or {}
            table.insert(list[key],{token=token,expires=tonumber(expires),count=tonumber(count),
                stacks=info.stacks,near=info.near or {},seconds=info.seconds})
        else
            -- Old imports: sender:itemID:stackSize:ordinal[:review:n].
            local group=token:match("^(.-:%d+:%d+):%d+")
            if group then legacy[group]=true end
        end
    end
    return list,legacy
end

local function candidate(row,c)
    if row.count>c.count or not within(row.stacks,c.stacks) then return end
    local offset=row.expires-c.expires
    local gap=math.abs(offset)
    if gap>MAIL_SLACK then
        if row.seconds==c.seconds then
            row.review="Time left has not changed since a similar credit."
        elseif gap<=MAIL_DRIFT_REVIEW and c.seconds and row.seconds and row.seconds<=c.seconds+MAIL_JITTER then
            -- Forever can cache the countdown until the mailbox reopens.
            -- Either scan can be stale. A changed expiry alone cannot tell
            -- a fresh delivery from a refresh of the same stacks.
            row.review="The mail timer shifted since a similar credit. This may be the same letter."
        end
        return
    end
    local similar=0
    for _,n in ipairs(c.near) do
        if within(row.stacks,n.stacks) then
            local distance=math.abs(offset-n.offset)
            if distance+MAIL_JITTER<gap then return end
            if distance<=gap+MAIL_JITTER then similar=similar+1 end
        end
    end
    return {credit=c,gap=gap,similar=similar,extra=c.count-row.count}
end

-- Multiple raffles can use the same mailbox. A matching receipt from a
-- different event warrants review, even if this event has no credits yet.
local function otherReagentReceipts(r)
    local receipts={}
    for _,board in pairs(G.db.boards) do
        if board~=r and G.host(board) then
            for token,info in pairs(board.imported or {}) do
                if type(info)=="table" and info.id then
                    local sender,expiry=token:match("^mail:(.+):%d+:(%d+):%d+")
                    if sender then
                        local key=(G.identity(sender) or sender)..":"..info.id
                        receipts[key]=receipts[key] or {}
                        table.insert(receipts[key],{expires=tonumber(expiry),stacks=info.stacks,seconds=info.seconds})
                    end
                end
            end
        end
    end
    return function(row)
        for _,c in ipairs(receipts[row.sender..":"..row.id] or {}) do
            if within(row.stacks,c.stacks) and (math.abs(row.expires-c.expires)<=MAIL_DRIFT_REVIEW
                or row.seconds==c.seconds) then
                return "Similar mail was credited in another raffle. Verify it is a different delivery."
            end
        end
    end
end

-- Prefer whole-stack matches. If a partial letter would consume the only
-- possible receipt for another row, move it to an alternative receipt.
local function assign(row,seen)
    for _,edge in ipairs(row.matches) do
        local c=edge.credit
        if not seen[c] then
            seen[c]=true
            if not c.row or assign(c.row,seen) then
                c.row,row.match=row,edge
                return true
            end
        end
    end
end

-- There is no stable letter ID. Even an exact receipt can be a replacement
-- after collection. Keep it reviewable and out of automatic batch credits.
local function markMatch(row)
    row.matched=true
    row.review="This looks like an earlier credit. Only add it if you verified a different delivery."
end

local function matchGroup(results,credited,legacy)
    for _,row in ipairs(results) do
        row.matched,row.review,row.match,row.matches=nil,nil,nil,{}
        for _,n in ipairs(row.stacks) do
            if legacy[row.sender..":"..row.id..":"..n] then
                row.review="A stack matches a credit from an older version."
            end
        end
        for _,c in ipairs(credited[row.sender..":"..row.rule] or {}) do
            local edge=candidate(row,c)
            if edge then table.insert(row.matches,edge) end
        end
        table.sort(row.matches,function(a,b)
            if a.extra~=b.extra then return a.extra<b.extra end
            if a.gap~=b.gap then return a.gap<b.gap end
            return a.credit.token<b.credit.token
        end)
    end
    -- Give the closest exact rows first choice without changing display order.
    local order={}
    for _,row in ipairs(results) do if #row.matches>0 then table.insert(order,row) end end
    table.sort(order,function(a,b)
        local x,y=a.matches[1],b.matches[1]
        if x.extra~=y.extra then return x.extra<y.extra end
        if x.gap~=y.gap then return x.gap<y.gap end
        return a.inbox<b.inbox
    end)
    -- Hand out the best fits first across all rows: whole letters before
    -- partial ones, then the closest expiry. Taking rows one at a time let
    -- an earlier row take a later row's exact credit as its second choice.
    local edges={}
    for _,row in ipairs(order) do
        for _,edge in ipairs(row.matches) do edges[#edges+1]={row=row,edge=edge} end
    end
    table.sort(edges,function(a,b)
        if a.edge.extra~=b.edge.extra then return a.edge.extra<b.edge.extra end
        if a.edge.gap~=b.edge.gap then return a.edge.gap<b.edge.gap end
        if a.row.inbox~=b.row.inbox then return a.row.inbox<b.row.inbox end
        return a.edge.credit.token<b.edge.credit.token
    end)
    for _,e in ipairs(edges) do
        if not e.row.match and not e.edge.credit.row then
            e.row.match,e.edge.credit.row=e.edge,e.row
        end
    end
    for _,row in ipairs(order) do
        if not row.match then assign(row,{}) end
    end
    -- Two rows are interchangeable when they give the same tickets to the same
    -- player and the scan cannot tell them apart. Which of them a credit is
    -- paired with does not matter. Between any other rows it does: if a credit
    -- could belong to a different letter, the host must decide.
    local function interchangeable(a,b)
        if a.sender~=b.sender or a.rule~=b.rule or a.count~=b.count or #a.stacks~=#b.stacks
            or math.abs(a.expires-b.expires)>MAIL_JITTER then return false end
        for i,n in ipairs(a.stacks) do if b.stacks[i]~=n then return false end end
        return true
    end
    -- Most rows that can be paired at once, leaving out the rows in `skip`.
    local function pairable(skip)
        local owner,size={},0
        local function try(row,seen)
            for _,edge in ipairs(row.matches) do
                local c=edge.credit
                if not seen[c] then
                    seen[c]=true
                    if not owner[c] or try(owner[c],seen) then owner[c]=row; return true end
                end
            end
        end
        for _,row in ipairs(order) do
            if not skip[row] and try(row,{}) then size=size+1 end
        end
        return size
    end
    -- A group of interchangeable rows is settled when every best pairing gives
    -- it as many credits as this one. Otherwise a credit could belong to a
    -- different letter, and the host must decide.
    local best,unsettled,grouped=pairable({}),{},{}
    for _,row in ipairs(order) do
        if not grouped[row] then
            local group,paired={},0
            for _,other in ipairs(order) do
                if not grouped[other] and interchangeable(row,other) then
                    grouped[other]=true
                    group[#group+1]=other
                    if other.match then paired=paired+1 end
                end
            end
            -- Only a letter about as close as the paired one can contest its
            -- credit. A credit saved from a letter a moment ago is that letter's.
            local contested=false
            for _,member in ipairs(group) do
                local m=member.match
                if m then
                    for _,other in ipairs(order) do
                        if not interchangeable(member,other) then
                            for _,e in ipairs(other.matches) do
                                if e.credit==m.credit and e.gap<=m.gap+MAIL_JITTER then
                                    -- A letter recorded beside this one when it was
                                    -- credited is that neighbour, not this letter.
                                    local offset,known=other.expires-m.credit.expires,false
                                    for _,n in ipairs(m.credit.near) do
                                        if within(other.stacks,n.stacks) and math.abs(offset-n.offset)<=MAIL_JITTER then known=true end
                                    end
                                    if not known then contested=true end
                                end
                            end
                        end
                    end
                end
            end
            if paired>0 and contested then
                local skip,kept={},0
                for _,other in ipairs(group) do
                    if kept<paired-1 then kept=kept+1 else skip[other]=true end
                end
                if pairable(skip)==best then
                    for _,other in ipairs(group) do unsettled[other]=true end
                end
            end
        end
    end
    for _,row in ipairs(order) do
        local edge=row.match or row.matches[1]
        if row.match and unsettled[row] then
            row.review="Another letter could match the same credit. Check whether this one was counted."
        elseif row.match then
            local visible=0
            for _,other in ipairs(results) do
                if other.sender==row.sender and other.rule==row.rule and
                    math.abs(other.expires-row.expires)<=2*MAIL_SLACK and within(row.stacks,other.stacks) then
                    visible=visible+1
                end
            end
            if edge.gap>MAIL_JITTER then
                -- The first letter may have been collected before the next one arrived.
                row.review="The expiry differs from a similar credit. Check whether this is a new letter."
            elseif edge.similar>=math.max(visible,#row.matches) then
                row.review="A similar letter is no longer visible. This may be the credited one."
            else markMatch(row) end
        elseif edge.gap==0 or edge.credit.row.match.gap~=0 or edge.similar==0 then
            row.review="Another credit could match this letter."
        else
            -- Its possible credits went to other rows. Leave Credit only when
            -- each went to a row it is interchangeable with.
            for _,e in ipairs(row.matches) do
                if not e.credit.row or not interchangeable(row,e.credit.row) then
                    row.review="Another credit could match this letter."
                end
            end
        end
    end
    for _,row in ipairs(results) do
        row.noCandidates=#row.matches==0
        row.matches,row.match=nil,nil
        if row.reagent then
            row.duplicate=row.review or row.otherRaffle
            row.review=row.duplicate or row.reason
        end
    end
end

-- Receipts can only compete within one sender and material. Keep matching
-- local to those rows, without changing the on-screen order.
function G.matchMail(r,results)
    local credited,legacy=creditedMails(r)
    local groups={}
    for _,row in ipairs(results) do
        local key=row.sender..":"..row.rule
        groups[key]=groups[key] or {}
        table.insert(groups[key],row)
    end
    for _,group in pairs(groups) do matchGroup(group,credited,legacy) end
end

function G.mailRows(r)
    if not G.features.mailCredits then return {},"Mail credits are disabled." end
    if not G.prefs.mail then return {},"Mail preview is off. Turn it on here or in Settings." end
    if not (MailFrame and MailFrame:IsShown() and GetInboxNumItems and GetInboxHeaderInfo and GetInboxItem) then
        return {},"Open your mailbox first, then click Scan."
    end
    local results,now={},GetServerTime()
    local member=r.reagents and G.reagentRoster()
    local outside=r.reagents and otherReagentReceipts(r)
    for i=1,GetInboxNumItems() do
        local _,_,sender,_,_,cod,daysLeft,has,_,returned=GetInboxHeaderInfo(i)
        if has and not returned and (cod or 0)==0 and type(daysLeft)=="number" and G.ledgerName(sender) then
            local expires=math.floor(now+daysLeft*86400+0.5)
            local senderError
            if member then
                local full,reason=member(sender)
                sender,senderError=full or sender,reason
            end
            local byRule,order={},{}
            for j=1,ATTACHMENTS_MAX_RECEIVE or 16 do
                local name,id,_,count=GetInboxItem(i,j)
                if r.reagents and (name or id or (count or 0)>0) and not (id and count and count>0) then
                    return {},"Attachments are still loading. Scan again in a moment."
                end
                if (name or r.reagents) and id and count and count>0 then
                    local rule,info
                    if r.reagents then
                        -- Keep each item separate, even when another attachment
                        -- has the same color, count or ticket value.
                        if not byRule[id] then info=G.reagentInfo(id,i,j) end
                        if info or byRule[id] then rule=id end
                    else
                        if name:lower()==r.unit:lower() then rule=0 end
                        for k,s in ipairs(r.rules or {}) do if s.unit:lower()==name:lower() then rule=k end end
                    end
                    if rule then
                        local row=byRule[rule]
                        if not row then
                            row={sender=sender,id=id,unit=name,count=0,stacks={},rule=rule,inbox=i,expires=expires,seconds=expires-now}
                            if info then
                                row.reagent,row.unit=true,name or ("Item #"..id)
                                row.tier,row.rate,row.quality=info.tier,info.rate,info.quality
                                row.blocked,row.reason=senderError~=nil or info.blocked,senderError or info.reason
                            end
                            byRule[rule]=row
                            order[#order+1]=row
                        end
                        row.count=row.count+count
                        row.stacks[#row.stacks+1]=count
                    end
                end
            end
            for _,row in ipairs(order) do
                table.sort(row.stacks)
                row.key=mailToken(sender,row.rule,expires,row.count)
                if row.reagent then
                    row.tickets=row.rate and row.count*row.rate
                    row.otherRaffle=outside(row)
                end
                results[#results+1]=row
            end
        end
    end
    G.matchMail(r,results)
    if r.reagents then return results,"Guild reagents only. Review uncertain items and senders before crediting." end
    return results,"Exact item names only. Each row covers one material in one letter."
end

-- The same letter in a fresh scan: same place, sender, material and contents.
-- Its expiry may have moved by a rounding second.
function G.sameMailRow(a,b)
    if a.inbox~=b.inbox or a.sender~=b.sender or a.rule~=b.rule or a.count~=b.count
        or a.id~=b.id or a.matched~=b.matched or a.review~=b.review or #a.stacks~=#b.stacks
        or a.reason~=b.reason or a.blocked~=b.blocked or a.rate~=b.rate or a.quality~=b.quality
        or a.reagent~=b.reagent or a.otherRaffle~=b.otherRaffle
        or (a.done and not b.review)
        or (math.abs(a.expires-b.expires)>MAIL_JITTER and a.seconds~=b.seconds) then return false end
    for i,n in ipairs(a.stacks) do if b.stacks[i]~=n then return false end end
    return true
end

-- Credit one scanned letter from a fresh scan. Remember its stacks and the
-- letters from the same sender beside it, for later scans.
function G.creditMail(r,row,list,reviewed,overrideRate)
    if not G.features.mailCredits then return nil,"Mail credits are disabled." end
    if row.done or (row.review and not reviewed) then return nil,"Review this letter first." end
    local units,material,detail,tier,rate=row.count,row.rule
    if r.reagents then
        if not row.reagent or not G.host(r) or not G.prefs.mail then return nil,"Reopen the host mail preview." end
        units,tier,rate=G.reagentAward(row,reviewed,overrideRate)
        if not units then return nil,tier end
        material=0
        detail=row.count.." x "..row.unit.." (#"..row.id..") • "..tier.." x "..rate.." = "..units.." tickets"
    elseif row.reagent then return nil,"Rules changed. Scan again." end
    local token,n=row.key,1
    while r.imported and r.imported[token] do
        n=n+1
        token=row.key..":copy:"..n
    end
    local ok,err,name=G.post(r,row.sender,units,0,nil,material,token,nil,detail)
    if not ok then return nil,err end
    local near,group={},{}
    local competes=not row.noCandidates
    for _,other in ipairs(list) do
        if other.sender==row.sender and other.rule==row.rule then
            group[#group+1]=other
            if other~=row and not competes and within(other.stacks,row.stacks) then competes=true end
            if other~=row and math.abs(other.expires-row.expires)<=2*MAIL_SLACK then
                near[#near+1]={offset=other.expires-row.expires,stacks=other.stacks}
            end
        end
    end
    r.imported[token]={stacks=row.stacks,near=near,seconds=row.seconds,id=row.id,rate=rate,tier=tier}
    -- If the row had no candidate receipt and its new receipt cannot fit
    -- any other row, no existing pairing can change.
    if #group==1 or not competes then markMatch(row) else G.matchMail(r,group) end
    if row.reagent then
        row.duplicate=row.review
        row.creditedRate,row.creditedTier,row.tickets=rate,tier,units
    end
    -- Only the row we actually posted in this snapshot is known to be paid.
    row.done=true
    return true,nil,name
end

function G.export(r)
    local lines={r.title.." / "..G.status(r).." / host "..r.host,
        r.unique and "One win per player" or "Repeat wins allowed",r.rate.." "..r.unit.." per ticket"}
    if r.reagents then lines[3]="Farmable crafting reagents, tickets per item • "..G.reagentRates end
    for _,s in ipairs(r.rules or {}) do lines[#lines+1]=s.rate.." "..s.unit.." per ticket" end
    for i,b in ipairs(r.bundles) do
        local _,n=G.entries(r,i)
        local result
        if b.roll then
            result=(G.winner(r,i) or "No winner").."  "..b.roll.."/"..n..(b.manual and " manual" or "")
                ..(b.received and " receipt confirmed" or b.delivered and " delivered" or "")
        elseif r.phase=="cancelled" then result="Cancelled"
        elseif r.phase=="done" then result="No winner"
        else result=G.countLabel(n,"ticket").." • "..(r.phase=="draft" and "Draft" or "Not drawn yet") end
        lines[#lines+1]=i..". "..b.title.." — "..result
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
