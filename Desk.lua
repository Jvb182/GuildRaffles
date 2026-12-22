local _,G=...
local U=G.ui
local button,label,field,page,rect,confirm,tab=U.button,U.label,U.field,U.page,U.rect,U.confirm,U.tab
local white,gold,mint,lilac,muted,panel="f5f3fc","ffcc74","75e1be","b7a3ff","a6abc6","191b2b"
local function line(x,y,w,s,color) label(x,y,w,27,s,13,color or white) end
local function note(x,y,w,h,s) label(x,y,w,h,s,14,muted,"LEFT",true) end
local function box() rect(26,192,868,386,panel) end
local function head(title,width)
    box()
    label(46,204,width or 630,34,title,21,gold)
    local origin=G.toolOrigin or "Tools"
    if origin=="Organize" and not G.editable(G.board()) then origin="Results" end
    local title=({Tickets="My tickets",Ledger="Entries",Organize="Entries",Results="Results",Bundles="Prizes",PrizeSetup="Prizes"})[origin] or "More"
    button(735,206,138,30,"< "..title,function() tab(origin) end)
end
local function btn(x,y,w,name,fn,style) return button(x,y,w,33,name,fn,style) end
local function input(x,y,w,key,default,len,num)
    local a=G.aux
    if a[key]==nil then a[key]=tostring(default or "") end
    return field(x,y,w,key,default,len,num,a)
end
local function toggle(v) return v and "On" or "Off" end
local function mode(t)
    G.sub,G.page,G.confirm=t,"Tools",nil
    G.notice("")
    G.render()
end
function G.tool(t)
    G.toolOrigin=G.page
    G.aux={}
    mode(t)
end
local function clearMoney()
    local f=G.form
    f.creditRev,f.targetPlaced=nil,nil
    f.player,f.donated,f.extra,f.donor,f.reduceFor="","0","0",nil,nil
end
local function rule(r,i) return i and i>0 and r.rules and r.rules[i] or r end
local function cycle(r,i) return ((i or 0)+1)%(1+#(r.rules or {})) end
function G.donationPanel(r)
    local f=G.form
    local material=rule(r,f.material)
    local rate=material.unit.."  /  "..material.rate.." per ticket"
    if not r.rules or #r.rules==0 then
        label(210,238,300,26,rate,13,lilac)
    else
        button(210,236,300,26,rate.."  >",function()
            local p=r.people[f.donor]
            local old=p and ((f.material or 0)==0 and p.donated or (p.materials or {})[f.material] or 0) or 0
            if tonumber(f.donated)~=old then return G.notice("Save or clear the quantity before changing materials.") end
            f.material=cycle(r,f.material)
            if f.donor then
                local p=r.people[f.donor]
                if not p then clearMoney(); G.render(); return G.notice("Player changed. Reopen Entries.") end
                f.donated=tostring(f.material==0 and p.donated or (p.materials or {})[f.material] or 0)
            end
            G.notice("Material changed. Check the units before saving.")
            G.render()
        end,"active")
    end
    button(700,234,84,28,"History",function() G.tool("History") end)
    button(790,234,82,28,"Mail",function() G.tool("Mail") end)
end

function G.donateUI(r)
    local f=G.form
    if f.donor and (not r.people[f.donor] or (r.people[f.donor].creditRev or 0)~=f.creditRev) then
        return G.notice("This credit changed. Clear the form and choose Correct totals again.")
    end
    local ok,err,name,excess=G.post(r,f.player,f.donated,f.extra,f.donor,f.material)
    if not ok then
        if excess and f.donor and r.phase=="open" then
            f.reduceFor=f.donor
            local _,_,placed=G.balance(r,f.donor)
            f.targetPlaced=placed-excess
            G.render()
            return G.notice("Use Adjust entries to free "..excess.." tickets, then return to Save correction.")
        end
        return G.notice(err)
    end
    local _,earned=G.balance(r,name)
    G.person=name
    G.search.term,G.search.exact="",nil
    clearMoney()
    local suffix=G.regional and not name:find(" ") and " • Not found in the guild list, so saved as typed. Correct totals can rename it." or " • Undo in History."
    G.changed(r,G.short(name).." now has "..G.countLabel(earned,"ticket")..suffix)
end

function G.helpPage()
    local settings=G.page=="Settings"
    button(26,83,116,32,"< Raffles",function() G.go(nil) end)
    label(164,80,345,40,settings and "Character settings" or "Guild Raffles help",23,gold)
    btn(722,84,172,settings and "Help" or "Settings",function() G.go(nil,settings and "Guide" or "Settings") end)
    if not settings then return G.docs() end
    if settings then
        local opts={
            {"mail","Mail preview","Allow manual scans of visible mail attachments. Nothing is collected or credited automatically."},
            {"mute","Raffle reminders","Show local notices when a host sends a last call for unused tickets.",true},
            {"hide","Minimap gift","Show the purple gift button by the minimap. Left click opens Guild Raffles.",true},
            {"offline","Guild sync","Turn off to stop sending and receiving boards.",true},
            {"guide","Show help on startup","Open the help pages the first time you open Guild Raffles from the minimap each session."}
        }
        for i,row in ipairs(opts) do
            local k,name,desc,inverse=unpack(row)
            local y=140+(i-1)*86
            rect(26,y,868,79,panel)
            label(44,y+5,625,25,name,16)
            note(44,y+31,648,45,desc)
            local on=not not G.prefs[k]
            if inverse then on=not on end
            btn(704,y+22,164,(k=="mail" and "Mail" or k=="mute" and "Reminders" or k=="hide" and "Gift" or k=="offline" and "Sync" or "Startup").." • "..toggle(on),function()
                if k=="offline" and not G.prefs.offline then
                    for key,board in pairs(G.db.boards) do
                        if G.liveHosted(board) or G.db.finals[key] then
                            return G.notice("Finish or transfer all live raffles and sync results before going offline.")
                        end
                    end
                    if next(G.pendingByKey) then return G.notice("Wait for your entry confirmations first.") end
                    G.resetNetwork()
                end
                G.prefs[k]=not G.prefs[k]
                if k=="hide" and G.minimapButton then G.minimapButton:SetShown(not G.prefs.hide) end
                if k=="offline" and not G.prefs.offline then G.publishAll() end
                G.notice(name.." updated for this character.")
                G.render()
            end,on and "gold" or "active")
        end
    else
        rect(26,144,425,422,panel); rect(466,144,428,422,panel)
        for i,s in ipairs({
            {"Enter a raffle","Open your host’s raffle. Check Entries for recorded items. If any are missing, give the host your full character name.",
             "Browse Prizes. Use My tickets to split your tickets between bundles. Choose Save tickets to submit.",
             "Wait for host confirmation. Check your totals in Entries and see the winners in Results."},
            {"Host a raffle","Choose New raffle, set the ticket rate and add prizes. Choose Start raffle and confirm.",
             "Use Announce for a guild chat invitation. Record items in Entries. Players place tickets in My tickets.",
             "Choose Close entries, review and confirm. In Results, draw winners, choose Announce winners and mark deliveries."},
        }) do
            local x=i==1 and 46 or 486
            label(x,158,380,35,s[1],19,mint)
            for j=1,3 do
                label(x,202+(j-1)*114,25,78,j,18,gold)
                note(x+32,202+(j-1)*114,345,78,s[j+1])
            end
        end
    end
end

local function tickets(r)
    box()
    local name=G.actor(r)
    local p=r.people[name]
    local _,earned=G.balance(r,name)
    local heading=label(46,205,(G.host(r) and G.form.reduceFor==name) and 450 or 610,30,G.proxy and "Placing for "..G.short(name) or "My tickets",20,gold)
    if not p or earned==0 then
        local draft=r.phase=="draft" and G.editable(r)
        local open=G.accepting(r)
        local paused=r.phase=="open" and not open
        local title,help
        if open or draft then
            title="You have no tickets yet"
            local received=p and p.donated or 0
            local amount=(r.rate-received)..(received>0 and " more " or " ")..r.unit
            if r.demo then
                help="This is a practice raffle. Do not send items. Open Winter Cloth Drive to try placing tickets."
            elseif G.host(r) then
                help="In Entries, record "..amount.." for "..G.short(name).." to earn one ticket."
            else
                help="You need "..amount.." for one ticket. "..G.handInText(r)..". "..G.short(r.host).." records your entry."
            end
            if not r.demo then
                help=help..(draft and " You can place tickets once entries open." or
                    " Then choose a prize, enter your ticket total and click Save tickets.")
            end
        elseif paused or r.awaiting then
            title="Entries are paused"
            help="Wait for the host to resume entries. Check Entries for items already recorded."
        else
            title="No tickets earned in this raffle"
            help="Entries are closed. You can still check Entries and review the prizes."
        end
        label(46,254,800,38,title,19,mint)
        line(46,304,800,r.rate.." "..r.unit.." = 1 ticket",lilac)
        note(46,342,780,82,help)
        if open and not G.host(r) and not r.demo then
            line(46,429,800,"Already turned in items? Check Entries or ask the host to verify your character name.",muted)
        end
        btn(46,482,180,"Check entries",function() G.checkLedger(name) end,"active")
        btn(241,482,180,"Rules & rates",function() G.tool("Rules") end)
        if G.host(r) and (draft or open) then
            btn(436,482,180,"Record entries",function() tab("Organize") end,"gold")
        end
        return
    end
    if G.host(r) and G.form.reduceFor==name then btn(506,204,143,"Correct totals",function() tab("Organize") end,"active")
    elseif not G.proxy then btn(666,204,205,"How I earned tickets",function() G.person=name; G.tool("Breakdown") end) end
    local seq=p.seq
    -- Drop edits made against an older ledger before any field reads them.
    G.plan(r,name)
    local stalled=G.unverified[G.key(r)]
    local reducing=G.canReduce(r,name)
    local pending=G.pendingByKey[G.key(r)]
    local enabled=(G.accepting(r) or reducing) and not pending and not stalled
    local first=page("plan",#r.bundles,6,755,264)
    line(46,237,815,reducing and "Paused • Reduce placements only. Save, then return to the correction." or enabled and "Type a total for each prize. Odds update as you type. Nothing counts until you save."
        or "These are confirmed totals. Choose a prize to see its items and entries.",muted)
    line(46,264,190,"PRIZE",lilac)
    local over=r.phase=="done" or r.phase=="cancelled"
    if not over then line(248,264,100,"ODDS",lilac) end
    line(354,264,122,"CONFIRMED",lilac)
    if enabled then line(500,264,160,"NEW TOTAL",lilac) end
    if G.proxy and not reducing and G.form.reduceFor~=name then btn(675,204,194,"Done",function() tab("Ledger") end,"active") end
    local controls,reset,submit={}
    local summary=label(46,526,434,34,"",15,mint)
    local function update()
        local _,left,changes=G.plan(r,name)
        -- The ticket count leads the page so nobody has to hunt for it.
        local who=G.proxy and (G.short(name).." has ") or "You have "
        local count=who..G.countLabel(earned,"ticket")
        local color=left and left>0 and gold or left==0 and mint or "ff968e"
        if r.phase=="done" or r.phase=="locked" or r.phase=="cancelled" then
            -- Once entries close, what matters is the outcome, not ticket counts.
            local wins=0
            for _,b in ipairs(r.bundles) do if b.winner==name then wins=wins+1 end end
            if wins>0 then heading:SetText((G.proxy and G.short(name).." won " or "You won ")..G.countLabel(wins,"prize")); color=gold
            elseif r.phase=="locked" then heading:SetText("Entries closed   •   drawing in progress"); color=muted
            else heading:SetText(r.phase=="cancelled" and "This raffle was cancelled" or "No wins this time"); color=muted end
        elseif r.phase=="draft" then heading:SetText(count.."   •   raffle not started yet"); color=muted
        elseif not G.accepting(r) and not reducing then heading:SetText(count.."   •   entries paused"); color=muted
        elseif not left then heading:SetText(count)
        elseif left>0 then heading:SetText(count.."   •   "..left.." to place")
        elseif left==0 then
            heading:SetText(count.."   •   "..(changes>0 and "all placed, not saved" or "all placed"))
            if changes>0 then color=gold end
        else heading:SetText(count.."   •   "..(-left).." too many") end
        heading:SetTextColor(U.rgb(color))
        if enabled then
            G.previewBalance(r,name,left,changes)
            for _,refresh in ipairs(controls) do refresh(left) end
            U.styleButton(reset,nil,changes~=0)
            U.styleButton(submit,left and left>=0 and "gold" or nil,changes~=0)
        end
        if enabled and left and G.host(r) and G.form.reduceFor==name and G.form.targetPlaced then
            local need=earned-left-G.form.targetPlaced
            if need>0 then
                summary:SetText("Free "..need.." more • Target "..G.form.targetPlaced.." placed or fewer")
            else
                summary:SetText(changes>0 and "Ready • Save tickets, then finish the correction." or "Ready • Choose Correct totals to finish.")
            end
            return
        end
        summary:SetText(stalled and "Unconfirmed. Refresh while the host is online." or not enabled and (pending and "Waiting for host confirmation…" or r.phase=="done" and ""
            or r.phase=="locked" and "Entries are closed. The host is drawing winners." or r.phase=="cancelled" and "The host cancelled this raffle."
            or r.phase=="draft" and "Tickets can be placed once the raffle starts."
            or "Entries are paused. Tickets can't change right now.") or
            (not left and "Enter whole numbers." or left<0 and ("Remove "..(-left).." tickets to continue.") or
            (changes==0 and (left==earned and "Nothing placed yet" or "Saved") or
            (changes..(changes==1 and " unsaved change" or " unsaved changes")..(#r.bundles>6 and " in total" or "").."  •  choose Save tickets"))))
    end
    for j=1,6 do
        local i=first+j
        local b=r.bundles[i]
        if b then
            local y=294+(j-1)*37
            U.prizeIcon(46,y+3,26,b)
            local rows,total=G.entries(r,i)
            local n=p.bids[i] or 0
            local excluded=n>0
            for _,entry in ipairs(rows) do if entry.name==name then excluded=false; break end end
            local chance=label(247,y,enabled and 54 or 98,32,over and "" or excluded and "Already won" or U.odds(n,total),13,mint)
            if not enabled then line(505,y,350,(b.winner==name and "You won" or b.winner and "Winner • "..G.short(b.winner) or total.." eligible tickets"),muted) end
            button(79,y,161,32,b.title,function() U.showBundle(i) end)
            label(354,y,105,32,p.bids[i] or 0,14,white,"CENTER")
            if enabled then
                local k=name..":"..i
                local f=field(503,y,100,k,p.bids[i] or 0,6,true,G.amounts)
                f.afterEdit=update
                local function step(delta)
                    local current=tonumber(f:GetText()) or 0
                    G.amounts[k]=tostring(math.min(100000,math.max(0,current+delta)))
                    G.render()
                end
                local minus=button(465,y,32,32,"-",function() step(-1) end)
                local plus=button(609,y,32,32,"+",not reducing and function() step(1) end or nil)
                local rest=button(660,y,111,32,"Use rest",not reducing and function()
                    local a,left=G.plan(r,name)
                    if a then G.amounts[k]=tostring(math.max(0,left+a[i])); G.render() end
                end or nil)
                local clear=button(781,y,88,32,"Clear",function() G.amounts[k]="0"; G.render() end)
                controls[#controls+1]=function(left)
                    local new=G.number(f:GetText())
                    -- Changed rows show their preview odds in gold until saved.
                    chance:SetText(new and U.odds(new,total-n+new) or "—")
                    chance:SetTextColor(U.rgb(new~=n and gold or mint))
                    U.styleButton(minus,nil,new~=nil and new>0)
                    U.styleButton(clear,nil,new~=0)
                    local canAdd=not reducing and left~=nil and left>0
                    U.styleButton(plus,nil,canAdd)
                    U.styleButton(rest,nil,canAdd)
                end
            end
        end
    end
    if enabled then
        reset=btn(504,526,135,"Reset edits",function()
            for i in ipairs(r.bundles) do G.amounts[name..":"..i]=nil end
            G.render()
        end)
        submit=btn(651,526,218,"Save tickets",function() G.savePlan(r,name,seq) end,"gold")
    elseif stalled then
        btn(651,526,218,"Refresh entries",function()
            G.discover()
            G.notice("Waiting for a fresh copy of the entries from the host.")
        end,"active")
    end
    update()
end

local function tools(r)
    local function group(x,title)
        rect(x,193,426,384,panel)
        label(x+18,208,390,29,title,18,gold)
        local y=249
        return function(key,caption,hint)
            btn(x+18,y,166,caption,function() G.tool(key) end,"active")
            label(x+196,y-5,215,44,hint,13,muted,"LEFT",true)
            y=y+53
        end
    end
    local host=G.host(r)
    local add=group(26,host and "Host controls" or "How this raffle works")
    if host then
        if r.awaiting or r.offer then
            add("Handoff","Transfer status","Check who has control of this raffle.")
        else
            if r.phase=="open" then
                add("Review","Review entries","Pause, remind players or lock entries.")
            elseif r.phase=="locked" or r.phase=="done" then
                add("Draw","Draw controls",r.phase=="locked" and "Draw all prizes or check a roll." or "Check or correct a result.")
            end
            if G.editable(r) then
                add("Mail","Import mail","Review attachments without collecting mail.")
                if r.phase=="open" then add("Team","Host & assistant","Assign help or transfer hosting.") end
            end
            add("Copy","Copy raffle","Reuse prizes and rates in a new draft.")
        end
    else
        local rows=1
        if r.offer==G.me or r.handoff==G.me then rows=rows+1; add("Transfer","Accept hosting","Review the handoff from the host.") end
        if r.assistant==G.me and G.accepting(r) then rows=rows+1; add("Assist","Record an entry","Submit an entry to the host.") end
        add("Rules","Rules & rates","See all materials and how tickets are earned.")
        local top=249+53*rows+10
        note(44,top,390,60,r.unique and "You can win once. Winners are skipped in later draws." or "You can win more than once. Each prize has its own draw.")
    end
    local info=group(468,host and "Rules and records" or "Records and help")
    if host then info("Rules","Rules & rates","See what players can earn and win.") end
    info("History",host and "History & undo" or "History",host and "Review changes and undo eligible credits." or "Review recent changes from the host.")
    info("Export","Copy report","Copy the prize list, results or history.")
    info("Help","Help & settings","Read how raffles work or change character settings.")
end

-- Materials are matched to mail by exact item name. Taking the name from a
-- real item, by drag or Shift-click, avoids a typo that would match nothing.
local function itemID(value)
    if type(value)=="number" then return value end
    if type(value)=="string" then
        return tonumber(value:match("|Hitem:(%d+)") or value:match("^item:(%d+)") or "")
    end
end
local function linkedName(id,link)
    local n=itemID(id) or itemID(link)
    if not n or n<=0 then return end
    local name=C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(n)
    -- The item can still be uncached. Only trust the label of that item link.
    if not name then
        local source=type(id)=="string" and id or link
        if type(source)=="string" and itemID(source)==n then
            name=source:match("|Hitem:[^|]+|h%[(.-)%]|h")
        end
    end
    name=name and G.clean(name)
    if name and name~="" and #name<=32 then return name end
end
-- False only when the bags can be read and hold nothing by this name, and
-- the client does not know the name either.
local function knownItem(name)
    name=G.clean(name):lower()
    if name=="" then return true end
    if C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(name) then return true end
    local C=C_Container
    if not (C and C.GetContainerNumSlots and (C.GetContainerItemInfo or C.GetContainerItemID)) then return true end
    for bag=0,(NUM_BAG_SLOTS or 4) do
        for slot=1,C.GetContainerNumSlots(bag) do
            local info=C.GetContainerItemInfo and C.GetContainerItemInfo(bag,slot)
            local id=info and info.itemID or (not info and C.GetContainerItemID and C.GetContainerItemID(bag,slot))
            local n=id and C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
            if n and G.clean(n):lower()==name then return true end
        end
    end
    return false
end

-- Draft settings: one panel, one Save settings button.
-- Left: name and materials. Right: winners, hand-in and optional timing.
local function draftSetup(r)
    local f=G.form
    local d=f.rulesDraft or {title=r.title,count=#(r.rules or {})}
    for i=0,d.count do
        local k=i==0 and "" or tostring(i)
        local m=i==0 and r or (r.rules or {})[i]
        d["unit"..k]=d["unit"..k] or (m and m.unit or "")
        d["rate"..k]=d["rate"..k] or tostring(m and m.rate or 1)
    end
    if d.unique==nil then d.unique=r.unique and true or false end
    d.handIn=d.handIn or r.handIn or "Ask host"
    if d.openMode==nil then
        local now=GetServerTime()
        if r.startAt then
            local t,today=date("*t",r.startAt),date("*t",now)
            local h=t.hour%12
            d.openMode,d.day="time",t.day==today.day and 0 or 1
            d.openHour,d.openMin,d.ampm=tostring(h==0 and 12 or h),string.format("%02d",t.min),t.hour>=12 and "PM" or "AM"
        else
            d.openMode,d.day,d.openHour,d.openMin,d.ampm="start",0,"8","00","PM"
        end
        d.pauseMode=r.minutes and "after" or "never"
        d.pauseHours=tostring(r.minutes and math.floor(r.minutes/60) or 2)
        d.pauseMins=tostring(r.minutes and r.minutes%60 or 0)
    end
    local function redraw() f.rulesDraft=d; G.confirm=nil; G.render() end

    label(46,204,300,32,"Raffle settings",21,gold)
    btn(530,198,160,"Go to prizes",function() tab("PrizeSetup") end,#r.bundles==0 and "gold" or "active")
    if #r.bundles==0 or G.hasWork(r,f) then btn(700,198,172,"Start raffle")
    else G.openEntriesButton(r,700,198,172) end

    -- Left column: name and materials.
    G.linkTargets={}
    line(46,244,100,"Name")
    local title=field(150,242,370,"title",r.title,58,false,d)
    line(46,282,100,"Materials")
    local yNext=280+(d.count+1)*36
    local preview=label(d.count<5 and 330 or 150,yNext,190,32,"",13,lilac)
    -- Mail matches exact item names, so flag a name no bag item has.
    local spelling=label(46,316,100,52,"",12,"ff968e","LEFT",true)
    local function unknownMaterial()
        for i=0,d.count do
            local name=G.clean(d["unit"..(i==0 and "" or tostring(i))])
            if not knownItem(name) then return name end
        end
    end
    local function update()
        f.rulesDraft=d
        local trial,n,x,y=G.rulePreview(r,d)
        spelling:SetText(unknownMaterial() and "Not in bags: check spelling" or "")
        if trial and n>0 then preview:SetText(n.." affected • "..x.." to "..y.." tickets")
        elseif trial then preview:SetText(d.rate.." "..d.unit.." = 1 ticket"..(d.count>0 and ("  +"..d.count.." more") or ""))
        elseif d.count>0 and G.clean(d["unit"..d.count])=="" then preview:SetText("Enter a material or remove it")
        else preview:SetText("Check materials and rates") end
    end
    title.afterEdit=update
    preview:SetText(d.rate.." "..d.unit.." = 1 ticket"..(d.count>0 and ("  +"..d.count.." more") or ""))
    spelling:SetText(unknownMaterial() and "Not in bags: check spelling" or "")
    if f.rulesDraft then update() end
    for i=0,d.count do
        local k=i==0 and "" or tostring(i)
        local y=280+i*36
        local box=field(150,y,180,"unit"..k,"",32,false,d)
        box.afterEdit=update
        local function take(name)
            if not name then return G.notice("Couldn't read that item. Try again in a moment.") end
            d["unit"..k]=name
            box:SetText(name)
            update()
            if G.confirm then redraw() end
            G.notice("Material set to "..name..". Choose Save settings to keep it.")
        end
        local function drop()
            if not GetCursorInfo then return end
            local kind,id,link=GetCursorInfo()
            if kind~="item" then return end
            if issecretvalue and (issecretvalue(id) or issecretvalue(link)) then
                return G.notice("WoW is hiding this item. Try again outside combat.")
            end
            local name=linkedName(id,link)
            if name and ClearCursor then ClearCursor() end
            take(name)
        end
        box:SetScript("OnReceiveDrag",drop)
        box:SetScript("OnMouseDown",function(_,mouse) if mouse=="LeftButton" then drop() end end)
        box.onLink=function(link)
            if issecretvalue and issecretvalue(link) then return end
            if itemID(link) then take(linkedName(nil,link)) end
        end
        G.linkTargets[#G.linkTargets+1]=box
        field(338,y,60,"rate"..k,1,6,true,d).afterEdit=update
        label(404,y,72,32,"per ticket",12,muted)
        if i>0 then
            button(482,y,30,32,"X",function()
                for j=i,d.count-1 do
                    d["unit"..j],d["rate"..j]=d["unit"..(j+1)],d["rate"..(j+1)]
                end
                d["unit"..d.count],d["rate"..d.count]=nil,nil
                d.count=d.count-1
                G.notice("Material removed. Choose Save settings to keep this change.")
                redraw()
            end,"red")
        end
    end
    if d.count<5 then btn(150,yNext,170,"+ Add material",function() d.count=d.count+1; redraw() end) end

    -- Right column: rules everyone sees, then optional timing.
    rect(540,240,1,330,"353850","BORDER")
    line(556,234,200,"Winners")
    button(556,262,152,28,"Repeat wins",function() d.unique=false; redraw() end,not d.unique and "active" or "quiet")
    button(716,262,156,28,"One win each",function() d.unique=true; redraw() end,d.unique and "active" or "quiet")
    line(556,294,200,"Hand-in")
    for i,method in ipairs({"Ask host","Mail","Trade","Either"}) do
        button(556+(i-1)*80,322,76,28,method,function() d.handIn=method; redraw() end,d.handIn==method and "active" or "quiet")
    end
    rect(556,360,316,1,"353850","BORDER")
    label(556,366,140,26,"Timing (optional)",15,gold)
    label(704,366,168,26,d.openMode=="time" and "Be online at that time" or "Uses your local time",12,d.openMode=="time" and gold or muted,"RIGHT")
    label(556,396,58,26,"Opens",13,white)
    button(616,394,126,28,"When I start",function() d.openMode="start"; redraw() end,d.openMode=="start" and "active" or "quiet")
    button(748,394,124,28,"At a set time",function() d.openMode="time"; redraw() end,d.openMode=="time" and "active" or "quiet")
    local pY=432
    if d.openMode=="time" then
        button(616,428,80,28,"Today",function() d.day=0; redraw() end,d.day==0 and "active" or "quiet")
        button(702,428,96,28,"Tomorrow",function() d.day=1; redraw() end,d.day==1 and "active" or "quiet")
        field(616,462,46,"openHour","8",2,true,d).afterEdit=function() f.rulesDraft=d end
        label(664,462,10,32,":",15,white,"CENTER")
        field(676,462,46,"openMin","00",2,true,d).afterEdit=function() f.rulesDraft=d end
        button(728,463,56,30,d.ampm,function() d.ampm=d.ampm=="AM" and "PM" or "AM"; redraw() end,"active")
        pY=502
    end
    label(556,pY+2,58,26,"Pauses",13,white)
    button(616,pY,126,28,"Never",function() d.pauseMode="never"; redraw() end,d.pauseMode=="never" and "active" or "quiet")
    button(748,pY,124,28,"After a time",function() d.pauseMode="after"; redraw() end,d.pauseMode=="after" and "active" or "quiet")
    if d.pauseMode=="after" then
        local y=pY+34
        field(616,y,46,"pauseHours","2",3,true,d).afterEdit=function() f.rulesDraft=d end
        label(665,y,24,32,"h",13,muted)
        field(692,y,46,"pauseMins","0",2,true,d).afterEdit=function() f.rulesDraft=d end
        label(744,y,80,32,"min",13,muted)
    end

    -- One save for the whole page.
    btn(46,534,120,"Undo edits",function() G.confirm,f.rulesDraft=nil,nil; G.notice(""); G.render() end)
    btn(174,534,180,G.confirm=="rates" and "Confirm" or "Save settings",function()
        local v,count,old,new=G.rulePreview(r,d)
        if not v then return G.notice(count) end
        local now=GetServerTime()
        local startAt
        if d.openMode=="time" then
            local h,mn=tonumber(d.openHour or ""),tonumber(d.openMin or "")
            if not h or h<1 or h>12 or not mn or mn<0 or mn>59 then return G.notice("Enter an opening time such as 7 : 30, then AM or PM.") end
            local t=date("*t",now)
            startAt=time({year=t.year,month=t.month,day=t.day+(d.day or 0),hour=h%12+(d.ampm=="PM" and 12 or 0),min=mn,sec=0})
            if startAt<=now then return G.notice("Pick an opening time later than now.") end
            local saved=f.rulesDraft; f.rulesDraft=nil
            local busy=#r.bundles==0 or G.hasWork(r,f)
            f.rulesDraft=saved
            if busy then return G.notice("Add your prizes and finish open edits before setting an opening time.") end
        end
        local minutes
        if d.pauseMode=="after" then
            local h,mn=tonumber(d.pauseHours or ""),tonumber(d.pauseMins or "")
            if not h or not mn or h<0 or mn<0 or mn>59 or h*60+mn==0 then return G.notice("Enter how long entries stay open, for example 2 h 0 min.") end
            minutes=h*60+mn
        end
        if count>0 and G.confirm~="rates" then
            G.confirm="rates"; G.render()
            return G.notice("Recalculate "..count.." players? "..old.." to "..new.." tickets in total.")
        end
        G.confirm,f.rulesDraft=nil,nil
        r.title,r.unit,r.rate,r.rules=v.title,v.unit,v.rate,v.rules
        r.unique=d.unique or nil
        r.handIn=d.handIn~="Ask host" and d.handIn or nil
        if startAt~=r.startAt then r.startAt,r.missed=startAt,nil end
        r.minutes=minutes
        G.audit(r,"Settings saved • "..v.rate.." "..v.unit.." • "..old.." to "..new.." tickets")
        local timing=r.startAt and (" Opens "..date("%a %I:%M %p",r.startAt).." your time. Stay online then.") or ""
        G.changed(r,"Settings saved."..(new>0 and (" Players now have "..G.countLabel(new,"ticket").." in total.") or "")..timing)
    end,f.rulesDraft and "gold" or "active")
    if f.rulesDraft then label(362,538,170,26,"Unsaved changes",13,gold) end
end

local function setup(r)
    box()
    if r.phase=="draft" and not r.inherited then return draftSetup(r) end
    label(46,204,374,34,"Raffle setup",21,gold)
    local a=G.aux
    note(46,252,355,70,"Names, rates and repeat-win rules are fixed after opening.")
    line(46,330,378,r.rate.." "..r.unit.." per ticket",gold)
    line(46,366,378,r.unique and "One prize per player" or "Repeat wins allowed",mint)
    btn(46,416,288,"See rules and rates",function() G.tool("Rules") end)
    if not G.editable(r) then return end
    local now=GetServerTime()
    local function remaining(t) return math.max(0,math.ceil((t-now)/60)) end
    local paused=r.paused or false
    local state=paused and "paused" or "open"
    if a.timerState~=state then
        a.timerState,a.minutes=state,nil
        if G.confirm=="timer" or G.confirm=="untimed" then G.confirm=nil end
    end
    if r.phase~="open" then return end
    local timed=r.deadline and r.deadline>now
    label(461,248,398,30,paused and "Entries are paused" or "Entries are open",18,paused and gold or mint)
    local status=timed and ("Current timer • "..remaining(r.deadline).." min left") or r.deadline and "Time is up" or "No timer set"
    line(461,281,398,status,lilac)
    note(461,312,398,50,paused and "Resume to let players change tickets again. To finish now, choose Review entries." or "Set a timer to pause entries automatically. When it ends, entries pause so you can review them, then you choose Close entries.")
    line(461,370,282,paused and "Minutes to stay open" or "Minutes from now")
    local minutes=input(754,368,104,"minutes",r.minutes or 5,5,true)
    local function apply(key)
        if not G.host(r) or not G.editable(r) or r.phase~="open" or (r.paused or false)~=paused then return G.render() end
        local n=key=="untimed" and 0 or G.number(a.minutes)
        if not n or (key=="timer" and n==0) then return G.notice("Enter at least 1 minute.") end
        if G.confirm~=key then G.confirm=key; return G.render() end
        G.confirm=nil
        r.minutes=n>0 and n or nil
        r.deadline=r.minutes and GetServerTime()+n*60 or nil
        if paused then G.nextWindow(r); r.paused=nil end
        local msg=(paused and "Entries resumed" or "Entries open")..(n>0 and " • Pause in "..n.." min." or " • No timer.")
        G.audit(r,msg)
        G.changed(r,msg)
    end
    local pending=G.confirm=="timer" or G.confirm=="untimed"
    local hint=label(461,408,398,49,"",14,lilac,"LEFT",true)
    if pending then
        local action=paused and "Resume entries now" or "Keep entries open"
        hint:SetText(action..(G.confirm=="timer" and " and pause in "..a.minutes.." min?" or " without a timer?"))
        btn(461,466,197,"Confirm",function() apply(G.confirm) end,"gold")
        btn(667,466,192,"Cancel",function() G.confirm=nil; G.render() end)
    else
        local timer=btn(461,466,197,"",function() apply("timer") end,"gold")
        local function update()
            local n=G.number(a.minutes)
            timer.caption:SetText((paused and "Resume for " or "Set timer for ")..(n or 0).." min")
            hint:SetText(n and n>0 and (paused and "The timer starts when you resume. Entries pause again when it ends." or "Choose Review entries to finish early.") or "Enter at least 1 minute for a timed opening.")
        end
        minutes.afterEdit=update
        update()
        if paused or r.deadline then
            btn(667,466,192,paused and "Resume without timer" or "Remove timer",function() apply("untimed") end,"active")
        end
    end
    btn(461,518,398,"Review entries",function() G.tool("Review") end,"active")

end

function G.togglePause(r)
    if not G.host(r) or not G.editable(r) or r.phase~="open" then return end
    if not r.paused and #G.pendingNames(r)>0 and G.confirm~="pause" then
        G.confirm="pause"
        G.render()
        return G.notice("Pending requests will be rejected. Click Pause again to confirm.")
    end
    G.confirm=nil
    G.nextWindow(r)
    r.paused=not r.paused or nil
    if not r.paused and r.deadline and r.deadline<=GetServerTime() then r.deadline=nil end
    G.audit(r,r.paused and "Entries paused" or "Entries resumed")
    G.changed(r,r.paused and "Ticket placement paused." or "Ticket placement resumed.")
end

local function review(r)
    head("Review before closing entries",450)
    btn(545,205,170,"Check sync",function() G.checkSync(r) end,"active")
    local names=G.names(r)
    local pending=G.pendingNames(r)
    local unspent,total,empty,seen=0,0,0,0
    for _,n in ipairs(names) do
        local left,_,used=G.balance(r,n)
        unspent,total=unspent+left,total+used
        local peer=G.peersFor(r)[n]
        if n==G.me or (peer and peer.id==r.id and peer.rev==r.rev and peer.state=="seen") then seen=seen+1 end
    end
    for i in ipairs(r.bundles) do if select(2,G.entries(r,i))==0 then empty=empty+1 end end
    table.sort(names,function(a,b)
        if (not not G.isPending(r,a))~=(not not G.isPending(r,b)) then return G.isPending(r,a) end
        local x,y=G.balance(r,a),G.balance(r,b)
        if x==y then return a<b end
        return x>y
    end)
    line(46,242,664,total.." placed   /   "..unspent.." left   /   "..G.countLabel(empty,"empty prize").."   /   "..seen.." of "..#names.." players have the latest board",gold)
    local offset=page("review",#names,6,752,241)
    for j=1,6 do
        local n=names[offset+j]
        if n then
            local y=274+(j-1)*32
            local left,_,used=G.balance(r,n)
            local peer=G.peersFor(r)[n]
            local state=n==G.me and "You" or (G.regional and not n:find(" ") and "Saved as typed" or "Not heard from yet")
            if peer and peer.id==r.id and peer.window==(r.window or 0) then
                state=(peer.state=="pending" and "Saving tickets" or peer.rev==r.rev and "Up to date" or "Has an older copy").."  •  "..math.floor(GetTime()-peer.time).."s ago"
            end
            line(46,y,216,n)
            line(272,y,183,used.." placed • "..left.." left",left>0 and gold or mint)
            line(468,y,393,state,muted)
        end
    end
    if G.confirm=="cancelAll" then
        note(46,470,816,43,"Cancel this raffle without drawing winners? Entries will remain available. This cannot be undone.")
    elseif #pending>0 then
        note(46,470,816,43,"Lock blocked • "..#pending.." pending, including "..pending[1]..". Wait for confirmation or check sync. Pausing rejects unconfirmed changes.")
    elseif G.confirm=="lock" then
        local warning=unspent>0 and (" "..G.countLabel(unspent,"unused ticket").." will stay out of the draw.") or ""
        note(46,470,816,43,"Confirm to lock "..G.countLabel(total,"placed ticket").."."..warning.." Next, a Results tab appears where you draw winners.")
    else
        note(46,470,816,43,"Ask players to check their totals. Only confirmed tickets count. Players you haven't heard from may simply be offline or not have the addon.")
    end
    btn(216,524,156,r.paused and "Resume" or "Pause",function() G.togglePause(r) end)
    if G.accepting(r) then
        confirm("remind","Remind players",386,524,187,function()
            if not G.accepting(r) then return G.notice("Resume entries before reminding players.") end
            r.reminder=(r.reminder or 0)+1
            G.audit(r,"Reminder for players with unused tickets")
            G.changed(r,"Reminder included in the next sync.")
        end,"active")
    else btn(386,524,187,"Reminders paused") end
    confirm("cancelAll","Cancel raffle",46,524,156,function()
        r.phase="cancelled"
        G.audit(r,"Cancelled by "..r.host.." with "..total.." tickets placed")
        G.page,G.sub=total==0 and "Organize" or "Results",nil
        G.changed(r,"Cancelled. The final entries is retained.")
    end,"quiet")
    confirm("lock","Close entries",611,524,255,function()
        local waiting=G.pendingNames(r)
        if #waiting>0 then return G.notice("Cannot lock. Waiting for "..waiting[1]..".") end
        if G.hasWork(r,G.form) then return G.notice("Finish saving in Entries first.") end
        if not G.guild() then return G.notice(G.guildUnavailable()) end
        local ok,err=G.advance(r)
        if not ok then return G.notice(err) end
        G.page,G.index,G.sub,G.form,G.offsets="Organize",1,nil,{},{}
        G.audit(r,"Locked • "..total.." placed • "..unspent.." unused")
        G.changed(r,"Entries locked. Draw winners in Results, then choose Announce winners.")
    end)
end

-- Build copyable chat lines only. Never open chat or send messages.
local function announce(r)
    local results=r.phase=="done"
    box()
    label(46,204,630,34,results and "Announce winners" or "Announce raffle",21,gold)
    local messages={}
    if results then
        local prefix="Winners of "..r.title.."! "
        local msg=prefix
        for i,b in ipairs(r.bundles) do
            local name=G.winner(r,i)
            if name then
                local win=name.." won "..b.title.." (#"..b.roll..")"
                if #msg+#win+2>240 and msg~=prefix then
                    messages[#messages+1]=msg
                    msg=prefix
                end
                msg=msg..(msg==prefix and "" or ", ")..win
            end
        end
        if msg~=prefix then messages[#messages+1]=msg end
    elseif G.accepting(r) then
        local method=({Mail="Mail items to me.",Trade="Trade items to me.",Either="Mail or trade items to me."})[r.handIn]
        messages[1]="Raffle open! "..r.title.." - "..G.countLabel(#r.bundles,"prize")..". "..r.rate.." "..r.unit.." per ticket. "..(method or "Ask me how to turn in items.").." Use /guildraffles to place tickets or ask me to enter for you."
    else
        messages[1]="Raffle update - "..r.title..". Entries are paused for review. Check your tickets in /guildraffles."
    end
    if #messages==0 then return note(46,260,816,62,"No winners to announce.") end
    local offset=page("chatLines",#messages,1,743,252)
    local msg=G.clean(messages[offset+1])
    line(46,250,670,"Guild chat draft   •   Message "..(offset+1).." of "..#messages,gold)
    label(46,290,817,84,msg,16,white,"LEFT",true)
    G.aux.chatLine=msg
    local ed=input(46,388,818,"chatLine",msg,255)
    btn(46,438,196,"Select message",function() ed:SetText(msg); ed:SetFocus(); ed:HighlightText() end,"gold")
    note(256,431,606,52,"Press Ctrl+C, open guild chat with /g and paste with Ctrl+V. Review the text before pressing Enter.")
    note(46,490,577,65,"Guild Raffles syncs the board with addon users. It never posts these messages in chat."..(#messages>1 and " Repeat for each page." or ""))
    btn(639,506,225,results and "< Results" or "< Entries",function() tab(results and "Results" or "Organize") end,"active")
end

local function results(r)
    box()
    label(46,202,286,33,r.phase=="locked" and (G.host(r) and (#r.bundles==1 and "Draw a winner" or "Draw winners") or "Draw in progress") or r.phase=="cancelled" and "Raffle cancelled" or "Winners & delivery",21,gold)
    if r.phase=="done" then
        local count,done,mine=0,0,0
        for i,b in ipairs(r.bundles) do
            if b.roll then
                count=count+1
                if b.delivered then done=done+1 end
                if G.winner(r,i)==G.actor(r) then mine=mine+1 end
            end
        end
        local owe=count-done
        line(340,205,164,G.host(r) and (owe>0 and (G.countLabel(owe,"prize").." to send") or "All prizes sent") or mine==0 and "No prizes won" or "You won "..mine..(mine==1 and " prize" or " prizes"),G.host(r) and owe>0 and gold or mint)
    elseif G.host(r) and r.phase=="locked" and #r.bundles>1 then
        btn(340,202,155,G.runningDraw==r and "Stop after roll" or "Draw all",function()
            if G.runningDraw==r then G.runningDraw=nil else G.startAll(r) end
            G.render()
        end,"active")
    end
    if G.host(r) and (r.phase=="locked" or r.phase=="done") then
        btn(506,202,218,"Draw controls",function() G.tool("Draw") end,"active")
    end
    local offset=page("winners",#r.bundles,6,752,207)
    label(46,236,255,20,"PRIZE",12,lilac)
    label(316,236,212,20,"WINNER",12,lilac)
    label(537,236,146,20,"TICKET / TOTAL",12,lilac)
    label(690,236,179,20,r.phase=="locked" and "DRAW / DELIVERY" or "DELIVERY",12,lilac)
    for j=1,6 do
        local i=offset+j
        local b=r.bundles[i]
        if b then
            local y=259+(j-1)*42
            local winner=G.winner(r,i)
            local _,n=G.entries(r,i)
            btn(46,y,255,b.title,function() U.showBundle(i) end,winner==G.actor(r) and not G.host(r) and "active" or nil)
            local mine=winner==G.actor(r) and not G.host(r)
            line(316,y,212,mine and "You won!" or winner or (r.phase=="cancelled" and G.status(r) or n==0 and "No eligible tickets" or "Awaiting draw"),mine and mint or winner and gold or muted)
            if not winner and r.phase=="locked" and n>0 then
                line(537,y,146,G.countLabel(n,"ticket"),lilac)
                if G.host(r) then
                    btn(690,y,178,"Draw winner",not r.pendingRoll and G.runningDraw~=r and function() G.index=i; G.draw(r,i) end or nil,"gold")
                end
            end
            if winner then
                line(537,y,146,(b.manual and "Manual " or "#")..b.roll.."/"..n)
                if b.received then
                    line(690,y,179,"Receipt confirmed",mint)
                elseif G.host(r) then
                    btn(690,y,178,b.delivered and "Delivered • undo" or "Mark delivered",function()
                        if not b.delivered then return G.markDelivered(r,i) end
                        b.delivered,b.deliveryRev=nil,nil
                        G.audit(r,"#"..i.." • "..winner.." delivery reopened")
                        G.changed(r,"Reopened delivery for "..winner..".")
                    end,b.delivered and "active" or nil)
                elseif b.delivered and mine then
                    confirm("receipt"..i,"Confirm receipt",690,y,178,function()
                        G.confirmDelivery(r,i)
                    end)
                else line(690,y,178,b.delivered and "Delivered" or "Awaiting delivery",b.delivered and mint or muted) end
            end
        end
    end
    if G.confirm and G.confirm:match("^receipt%d+$") then
        note(46,517,818,48,"Confirm only after receiving the entire prize. The host will see your receipt and cannot undo the delivery.")
    elseif r.phase=="cancelled" then note(46,517,818,48,"This raffle was cancelled. The recorded entries are still available.")
    elseif r.pendingRoll then note(46,517,818,48,"Waiting for prize #"..r.pendingRoll.."."..(G.host(r) and " Use Draw controls to recover a missing roll." or " The host will record the roll."))
    elseif r.phase=="locked" and not G.host(r) then
        note(46,517,818,48,"The host draws each prize. Select a prize to check your eligible tickets.")
    elseif r.phase=="locked" and #r.bundles==1 then
        note(46,517,818,48,"Select the prize to review tickets before drawing the winner.")
    elseif r.phase=="locked" then note(46,517,818,48,r.unique and "One win each. Previous winners are skipped in later draws." or "Each prize is drawn separately. Repeat wins are allowed.")
    elseif r.phase=="done" and G.host(r) then
        btn(650,524,219,"Announce winners",function() G.offsets.chatLines=1; G.tool("Announce") end,"gold")
        note(46,516,590,54,G.owedFor(r)>0 and "Open any mailbox: Guild Raffles lists what you still owe, fills in each mail and marks prizes delivered once sent."
            or "Every prize is marked delivered. Winners can confirm receipt while you're online.")
    elseif not G.host(r) then
        note(46,517,818,48,"Select a prize to check the winning ticket. Confirm receipt only after you receive your prize.")
    else note(46,517,818,48,"Select a prize to check the winning ticket. Deliver items manually, then mark them delivered.") end
end

G.results=results

local function draw(r)
    head("Draw controls")
    note(46,245,820,49,"Draw all selects a winner for each eligible prize in order. You can stop after any roll. History keeps the original result after a redraw.")
    if r.phase=="locked" then
        btn(46,307,197,G.runningDraw==r and "Stop after roll" or "Draw all",function()
            if G.runningDraw==r then G.runningDraw=nil; G.notice("Queue stopped.")
            else G.startAll(r) end
            G.render()
        end,"gold")
        confirm("reopen","Reopen entries",256,307,187,function()
            G.reopen(r)
            if r.phase=="open" then G.tool("Review") end
        end)
    end
    btn(460,307,191,"See winners",function() tab("Results") end)
    local i=G.index
    local b=r.bundles[i]
    if not b then return end
    line(46,358,462,"#"..i.."   "..b.title.."   •   "..(G.winner(r,i) or "No winner"),gold)
    local function browse(delta)
        G.index=(i-1+delta)%#r.bundles+1
        G.confirm=nil
        G.notice("")
        G.render()
    end
    if #r.bundles>1 then
        btn(523,357,154,"Previous prize",function() browse(-1) end)
        btn(691,357,178,"Next prize",function() browse(1) end)
    end
    if b.delivered then btn(670,307,199,"Already delivered")
    elseif b.roll then confirm("redraw"..i,"Reset result",670,307,199,function() G.redraw(r,i) end,"red")
    elseif select(2,G.entries(r,i))==0 then btn(670,307,199,"No eligible tickets")
    else btn(670,307,199,"Draw winner",function() G.draw(r,i) end,"gold") end
    local req=G.missedRolls[r]
    if req and not G.rolling and not G.runningDraw then
        note(46,413,765,53,"Missed roll for prize #"..req.index..". Check your system chat. Enter the witnessed roll (1–"..req.total.."). This result will be labeled Manual.")
        input(46,488,180,"manual","",6,true)
        confirm("recover","Record manual roll",244,488,248,function()
            local value=G.number(G.aux.manual,req.total)
            if req~=G.missedRolls[r] or G.rolling or not value or value<1 then return G.notice("Check the pending roll and number.") end
            G.aux.manual=nil
            G.applyRoll(r,req.index,value,true)
        end)
        confirm("retryRoll","Retry missing roll",509,488,251,function() G.retryRoll(req) end)
    else
        note(46,427,751,92,"Reopen only before the first winner. A delivered prize can’t be redrawn. With one win per player, only the latest draw can be reset. Group with observers to witness the original WoW roll.")
    end
end

-- Keep compact records on the wire. Split multi-prize edits for display so
-- the names fit, including for entries saved by earlier versions.
local function historyLines(r)
    local lines={}
    for _,record in ipairs(r.history or {}) do
        local prefix,changes=record:match("^(.- • )(#%d+ %d+>%d+.*)$")
        if prefix then
            for index,old,new in changes:gmatch("#(%d+) (%d+)>(%d+)") do
                local prize=r.bundles[tonumber(index)]
                local title=prize and prize.title or "Prize "..index
                lines[#lines+1]=prefix..title.." • "..old.." → "..G.countLabel(tonumber(new),"ticket")
            end
        else
            lines[#lines+1]=record
        end
    end
    return lines
end
local function history(r)
    head("History")
    local list=historyLines(r)
    local offset=page("log",#list,5,751,246)
    if #list>0 then line(46,244,660,G.host(r) and "Newest first • up to 400 records" or "Newest first • recent changes shared by the host",muted) end
    for j=1,5 do
        local s=list[#list-offset-j+1]
        if s then
            local stamp,body=s:match("^(%d+) (.*)$")
            local when=stamp and date and date("%m/%d %H:%M",tonumber(stamp)) or stamp or ""
            line(46,279+(j-1)*46,118,when,lilac)
            note(173,275+(j-1)*46,692,44,body or s)
        end
    end
    if G.host(r) and r.undo and r.undo.rev==r.rev and G.editable(r) then
        confirm("undo","Undo last credit",46,524,197,function() G.undoCredit(r) end)
        line(256,530,610,"Reverses: "..(r.undo.summary or "the last credit change"),muted)
    elseif #list==0 then line(46,312,700,"No changes recorded yet.",muted)
    elseif G.host(r) and G.editable(r) then
        line(46,530,820,"Undo works for the most recent credit only, until anything else changes. Use Correct totals for older mistakes.",muted)
    end
end
local function rules(r)
    head("Rules & rates")
    line(46,250,403,"Ticket rates",lilac)
    local count=#(r.rules or {})
    for i=0,count do
        local m=rule(r,i)
        line(46,284+i*40,403,m.rate.." "..m.unit.." = 1 ticket",i==0 and gold or white)
    end
    line(46,300+(count+1)*40,403,"How to hand in",lilac)
    note(46,330+(count+1)*40,403,50,G.handInText(r)..".")
    label(472,250,386,24,"Earning tickets",15,gold)
    note(472,276,386,60,"Leftover items count toward your next ticket. Bonus tickets from the host are added on top.")
    label(472,344,386,24,"Winning",15,gold)
    note(472,370,386,60,r.unique and "One win per player. Earlier winners are skipped in later draws." or "Repeat wins allowed. Each prize has its own draw.")
    label(472,438,386,24,"The draw",15,gold)
    note(472,464,386,80,"Each ticket on a prize gets a number. When entries close, a Results tab appears with each winning number, which you can match to the ranges under Prizes.")
end

-- Split long reports at record boundaries so they remain selectable in game.
local function report(r)
    head("Copy report")
    note(46,250,782,62,"Select the report below and press Ctrl+C. Paste it into a document to share with people who don’t use Guild Raffles. Nothing is sent automatically.")
    local a=G.aux
    local raw=G.export(r)
    if a.section=="history" then
        raw=r.title.." • History • "..r.host.."\n"..table.concat(historyLines(r),"\n")
    elseif a.section=="prizes" then
        local lines={r.title.." • "..r.host.." • "..G.status(r)}
        for i,b in ipairs(r.bundles) do
            local text={i..". "..b.title}
            for _,item in ipairs(b.items) do text[#text+1]=U.itemInfo(item.id).." × "..item.qty end
            if b.contents~="" then text[#text+1]=b.contents end
            lines[#lines+1]=table.concat(text,"   ")
        end
        raw=table.concat(lines,"\n")
    end
    local pages={""}
    for s in raw:gmatch("[^\n]+") do
        if #pages[#pages]+#s>7000 then pages[#pages+1]="" end
        pages[#pages]=pages[#pages]..(pages[#pages]~="" and "   /   " or "")..s
    end
    local offset=page("report",#pages,1,747,399)
    local content=pages[offset+1]
    G.aux.report=content
    local ed=input(46,335,818,"report",content,#content+1)
    btn(46,393,193,"Select report",function() ed:SetText(content); ed:SetFocus(); ed:HighlightText() end,"gold")
    local function section(name)
        a.section=name
        G.offsets.report=1
        G.render()
    end
    btn(252,393,152,"Entries & results",function() section(nil) end,not a.section and "active" or nil)
    btn(420,393,152,"Prize list",function() section("prizes") end,a.section=="prizes" and "active" or nil)
    btn(587,393,144,"History",function() section("history") end,a.section=="history" and "active" or nil)
    note(46,451,795,77,"Copy one page at a time. Entries and history include player names. Prize list is for sharing the rewards alone. History covers the events retained on this character.")
end


-- Recheck the full preview: removing a neighbouring identical letter
-- can change which credit applies even if the selected row looks the same.
local function freshMail(r)
    local previous=G.aux.mail
    local ok,list=pcall(G.mailRows,r)
    local valid=ok and previous and #list==#previous
    if valid then
        for i,row in ipairs(list) do
            if not G.sameMailRow(previous[i],row) then valid=false; break end
        end
    end
    G.aux.reviewMail=nil
    if valid then return list end
    G.aux.mail=nil
    G.render()
    G.notice("Mail changed or unavailable. Scan again before crediting.")
end

local function creditMail(r,index,reviewed)
    local list=freshMail(r)
    if not list or not list[index] then return end
    local row=list[index]
    local saved,err,name=G.creditMail(r,row,list,reviewed)
    if not saved then return G.notice(err) end
    G.aux.mail=list
    G.changed(r,"Credited "..row.count.." "..row.unit.." to "..name..". Check all materials before taking items.")
end

-- Freeze the confirmed set. Rematching may remove a candidate, never add one.
local function creditAll(r)
    local list=freshMail(r)
    if not list then return end
    local pending,letters,units={},{},{}
    for _,row in ipairs(list) do
        if not row.done and not row.review then pending[#pending+1]=row end
    end
    local count,err=0,nil
    for _,row in ipairs(pending) do
        if not row.done and not row.review then
            local saved,problem=G.creditMail(r,row,list)
            if not saved then err=problem; break end
            if not letters[row.inbox] then
                letters[row.inbox]=true
                count=count+1
            end
            units[row.unit]=(units[row.unit] or 0)+row.count
        end
    end
    G.aux.mail=list
    if count==0 then return G.notice(err or "Nothing left to credit. Review any remaining rows.") end
    local parts={}
    for unit,n in pairs(units) do parts[#parts+1]=n.." "..unit end
    table.sort(parts)
    local left=0
    for _,row in ipairs(list) do
        if row.review and not row.done and not row.matched then left=left+1 end
    end
    G.changed(r,"Credited "..G.countLabel(count,"letter").." ("..table.concat(parts,", ").."). Undo reverses only the last material row."
        ..(err and (" Stopped: "..err) or left>0 and (" "..G.countLabel(left,"row").." left to review.") or ""))
end

G.creditAllMail=creditAll

local function mail(r)
    head("Mail preview")
    local a=G.aux
    btn(703,247,161,"Settings",function() G.go(nil,"Settings") end)
    if not G.prefs.mail then
        note(46,253,635,78,"Mail preview is off. Turn it on to scan your inbox for entry items. Nothing is collected or credited without your click.")
        return btn(46,345,230,"Turn on mail preview",function()
            G.prefs.mail=true
            G.notice("Mail preview on. Open your mailbox, then click Scan.")
            G.render()
        end,"active")
    end
    if a.reviewMail then
        local index=a.reviewMail
        local row=a.mail[index]
        line(46,251,610,"Check a possible duplicate",gold)
        line(46,297,783,row.sender.."   /   "..row.count.." "..row.unit.."   /   Mail "..row.inbox)
        note(46,344,789,111,row.review.." Check History before adding all "..row.count.." items. If only some are new, record those manually in Entries.")
        btn(46,493,175,"< Mail",function() a.reviewMail=nil; G.confirm=nil; G.render() end)
        btn(237,493,178,"View history",function() G.tool("History") end)
        confirm("separate"..index,"Add separate delivery",435,493,273,function() creditMail(r,index,true) end)
        return
    end
    local function scan()
        local ok,rows,msg=pcall(G.mailRows,r)
        a.mail=ok and rows or {}
        G.notice(ok and msg or "Mailbox data unavailable. Check your inbox and try again.")
        G.confirm=nil
        G.render()
        return a.mail
    end
    btn(46,247,130,"Scan",scan,"active")
    line(189,249,370,a.mail and G.countLabel(#a.mail,"material row") or "Open the mailbox, then scan.")
    local offset=page("attachments",#(a.mail or {}),5,570,250)
    local plain=0
    for _,row in ipairs(a.mail or {}) do if not row.done and not row.review then plain=plain+1 end end
    note(46,286,plain>1 and 620 or 817,55,"Each row covers one material in one letter. Credit all includes eligible rows on every page. Undo reverses only the last row.")
    if plain>1 then confirm("creditAll","Credit all "..plain,686,297,177,function() creditAll(r) end) end
    for j=1,5 do
        local index=offset+j
        local row=a.mail and a.mail[index]
        if row then
            local y=348+(j-1)*43
            line(46,y,233,row.sender)
            line(290,y,375,row.count.." "..row.unit..(#row.stacks>1 and ("  ("..#row.stacks.." stacks)") or ""),gold)
            if row.done then
                line(686,y,177,"Credited",mint)
            elseif row.review then
                btn(686,y,177,row.matched and "Check credit" or "Review",function()
                    a.reviewMail=index; G.confirm=nil; G.render()
                end,row.matched and "quiet" or "active")
            else
                confirm("credit"..index,"Credit",686,y,177,function() creditMail(r,index) end)
            end
        end
    end
end

local function team(r)
    head("Host & assistant")
    if r.offer then return G.transferPanel(r) end
    line(46,252,784,"Assistant • "..(r.assistant or "None"),gold)
    note(46,294,783,67,"Choose a trusted guildmate by full character name. They can add entries at the primary rate and extra tickets while both of you are online.")
    input(46,376,313,"assistant",r.assistant,90)
    confirm("assistant","Assign assistant",377,376,204,function()
        local n=G.identity(G.aux.assistant)
        if not n or n==G.me then return G.notice("Enter another player’s full name.") end
        r.assistant=n
        G.audit(r,"Assistant assigned • "..n)
        G.changed(r,"Assistant saved.")
    end)
    if r.assistant then
        btn(600,376,231,"Remove assistant",function()
            G.audit(r,"Assistant removed • "..r.assistant)
            r.assistant=nil
            G.changed(r,"Assistant removed.")
        end)
        note(46,432,778,59,"Offering pauses this board. You can withdraw until your assistant accepts. Acceptance closes this board and moves the entries to their draft.")
        confirm("transfer","Transfer to "..r.assistant,46,511,485,function()
            if not G.guild() or G.hasWork(r,G.form) then return G.notice("Connect and save your changes first.") end
            if #G.pendingNames(r)>0 then return G.notice("Resolve pending entries first.") end
            G.nextWindow(r)
            r.offer,r.paused=r.assistant,true
            G.audit(r,"Hosting offered to "..r.assistant)
            G.page,G.sub="Organize",nil
            G.changed(r,"Paused for acceptance. You can still withdraw the offer.")
        end)
    end
end

local function assist(r)
    head("Record an entry")
    line(46,256,785,"Host "..r.host.." • "..r.rate.." "..r.unit.." per ticket",gold)
    line(46,319,303,"Player")
    line(380,319,191,"Quantity received")
    line(594,319,217,"Extra tickets")
    input(46,350,313,"donor","",90)
    input(380,350,191,"units","0",8,true)
    input(594,350,217,"extra","0",6,true)
    note(46,397,754,67,"The host must be online. Verify the credit in History before submitting another entry. A change to the board can invalidate the request.")
    confirm("assist","Add entry",46,494,254,function()
        G.assist(r,G.aux.donor,G.aux.units,G.aux.extra)
    end)
end

local function searchItems(y)
    local a=G.aux
    input(46,y,402,"query","",65)
    btn(469,y,189,"Find item",function()
        local query=G.clean(a.query):lower()
        local ids,seen,counts,bound={},{},{},0
        local id=G.number(query,9999999)
        local C=C_Container
        if id and id>0 then ids[1]=id
        elseif C and C.GetContainerNumSlots and (C.GetContainerItemInfo or C.GetContainerItemID) then
            for bag=0,(NUM_BAG_SLOTS or 4) do
                for slot=1,C.GetContainerNumSlots(bag) do
                    -- Soulbound items can't be mailed or traded, so they can't be prizes.
                    local info=C.GetContainerItemInfo and C.GetContainerItemInfo(bag,slot)
                    local v=info and info.itemID or (not info and C.GetContainerItemID and C.GetContainerItemID(bag,slot))
                    if v and info and info.isBound then
                        if not seen[v] then seen[v]="bound"; bound=bound+1 end
                    elseif v then
                        counts[v]=(counts[v] or 0)+(info and info.stackCount or 0)
                        if not seen[v] or seen[v]=="bound" then
                            if seen[v]=="bound" then bound=bound-1 end
                            seen[v]=true
                            if U.itemInfo(v):lower():find(query,1,true) then ids[#ids+1]=v end
                        end
                    end
                end
            end
        end
        a.matches,a.counts,a.bound=ids,counts,bound
        G.offsets.matches=1
        mode("BagSearch")
    end,"active")
end

local function prizes(r)
    box()
    label(46,204,600,34,"Reorder or duplicate prizes",20,gold)
    btn(700,204,171,"< Prizes",function() tab("PrizeSetup") end)
    if r.phase~="draft" or r.inherited then return note(46,254,718,75,"Prizes are fixed after opening. Copy this raffle to build your next prize list.") end
    local function ready()
        if G.form.editing or U.prizeChanged(r) then G.notice("Save or cancel the prize in Prizes first."); return false end
        return true
    end
    local function swap(i,k)
        if not ready() then return end
        r.bundles[i],r.bundles[k]=r.bundles[k],r.bundles[i]
        G.index,G.offsets.bundles=k,math.ceil(k/6)
        G.changed(r,"Prize order saved.")
    end
    local offset=page("prizes",#r.bundles,5,752,247)
    line(46,244,674,"Move a prize up or down, or make a copy for a separate draw.",muted)
    for j=1,5 do
        local i=offset+j
        local b=r.bundles[i]
        if b then
            local y=280+(j-1)*39
            line(46,y,396,i..". "..b.title)
            if i>1 then btn(452,y,86,"Up",function() swap(i,i-1) end) end
            if i<#r.bundles then btn(548,y,98,"Down",function() swap(i,i+1) end) end
            btn(658,y,203,"Duplicate",function()
                if not ready() then return end
                local n=#r.bundles+1
                -- Name copies "(copy)", "(copy 2)" and so on, never by list position.
                local used={}
                for _,other in ipairs(r.bundles) do used[other.title:lower()]=true end
                local base=b.title:gsub(" %(copy%s*%d*%)$","")
                local k,title=1,nil
                repeat
                    title=base..(k==1 and " (copy)" or " (copy "..k..")")
                    if #title>45 then title="Prize "..i..(k==1 and " (copy)" or " (copy "..k..")") end
                    k=k+1
                until not used[title:lower()]
                local ok,err=G.bundle(r,n,title,b.category,b.contents,G.copy(b.items))
                if not ok then return G.notice(err) end
                r.bundles[n].single=b.single
                G.index,G.offsets.bundles=n,math.ceil(n/6)
                G.changed(r,"Copy saved. Choose Edit in Prizes to rename it.")
            end)
        end
    end
    note(46,484,805,62,"Each copy gets its own draw. Return to Prizes to change an item or edit a bundle.")
end
local function items(r)
    box()
    label(46,204,630,34,"Search bags",21,gold)
    btn(688,205,181,"< Editor",function()
        tab("PrizeSetup")
    end)
    line(46,244,795,"Type part of an item name or an item ID. Leave it blank to list your bag items.",muted)
    searchItems(278)
    local matches=G.aux.matches
    if not matches then
        return note(46,335,784,54,"Choose an item for your prize. Items stay in your bags.")
    end
    if #matches==0 then
        return note(46,335,784,54,"No matching items. Try a shorter name, enter an item ID or drag the item into the bundle editor.")
    end
    local hidden=G.aux.bound or 0
    line(46,324,672,"Choose an item, then check the quantity in Prizes."..(hidden>0 and ("  "..hidden.." soulbound hidden.") or ""),lilac)
    local offset=page("matches",#matches,5,750,325)
    for j=1,5 do
        local id=matches[offset+j]
        if id then
            local have=G.aux.counts and G.aux.counts[id] or 0
            btn(46,358+(j-1)*42,822,U.itemInfo(id)..(have>0 and ("  •  "..have.." in bags") or "").."  •  #"..id,function()
                if not G.form.single and (G.form.itemID or "")~="" then
                    tab("PrizeSetup")
                    return G.notice("Add or clear the current item ID before choosing another item.")
                end
                G.form.picking,G.form.itemID=true,tostring(id)
                tab("PrizeSetup")
                U.addItem(id)
            end)
        end
    end
end
local function copy(r)
    head("Copy raffle")
    note(46,260,746,90,"Start a private draft with the same prizes, material rates and winner rules. Players, credits, entries and delivery status start empty.")
    btn(46,374,254,"Create copy",function() G.cloneBoard(r,false) end,"gold")
end
function G.transferPanel(r)
    box()
    label(46,229,792,40,r.offer and "Hosting offered to "..r.offer or r.expired and "Offer withdrawn" or "Waiting for the original host",21,gold)
    if r.offer then
        note(46,294,772,85,"Entries are frozen. Your assistant can accept in More. After acceptance, this board closes and they open the new one. Withdraw to keep hosting. Ticket placement stays paused until you resume.")
        btn(46,410,215,"Resend offer",function() G.publish(r); G.notice("Offer queued.") end)
        confirm("withdraw","Withdraw offer",280,410,210,function()
            G.audit(r,"Offer withdrawn for "..r.offer)
            r.offer=nil
            G.changed(r,"Offer withdrawn. Review entries to resume entries.")
            G.tool("Review")
        end)
    else
        note(46,292,766,90,r.expired and "This copy cannot open. Discard it and return to the original board." or "Your copy is protected until the original host confirms the handoff. Retry if the host disconnected. If you discard this copy, return to the original board to recover it.")
        if not r.expired then btn(46,410,222,"Retry acceptance",function() G.retryTransfer(r) end,"gold") end
        confirm("discard","Discard draft",291,410,210,function() G.discardDraft(r) end)
    end
end

local function transfer(r)
    head("Accept hosting")
    note(46,260,746,90,"Take over the raffle as a new draft with the same prize list, rates, players and placements. Open your board for everyone to join.")
    local current=G.inheritedDraft(G.key(r))
    if current then
        btn(46,374,254,"Open my board",function() G.go(G.key(current),"Organize") end,"gold")
    elseif G.db.openedTransfers and G.db.openedTransfers[G.key(r)] then
        line(46,378,760,"Transfer completed. This board is archived.",mint)
    else confirm("accept","Accept hosting",46,374,254,function() G.cloneBoard(r,true) end) end
end

local function breakdown(r)
    box()
    label(46,204,630,34,"Entry breakdown",21,gold)
    btn(705,205,164,G.toolOrigin=="Tickets" and "< My tickets" or "< Entries",function() tab(G.toolOrigin=="Tickets" and "Tickets" or "Ledger") end)
    local p=r.people[G.person]
    if not p then return tab("Ledger") end
    local left,total,spent=G.balance(r,G.person)
    line(46,242,788,G.person.."  •  "..total.." earned   /   "..spent.." placed   /   "..left.." left",gold)
    for i=0,#(r.rules or {}) do
        local m=rule(r,i)
        local qty=i==0 and p.donated or (p.materials or {})[i] or 0
        local y=278+i*38
        line(46,y,382,qty.." "..m.unit)
        line(449,y,240,math.floor(qty/m.rate).." tickets",mint)
        line(699,y,169,qty%m.rate.." left over",muted)
    end
    line(46,512,371,p.extra.." extra tickets",lilac)
end
local public={Breakdown=breakdown,Rules=rules,History=history,Export=report}
local admin={Announce=announce,Setup=setup,Mail=mail,Review=review,Team=team,Draw=draw,Copy=copy,Prizes=prizes,BagSearch=items}
function G.desk(r)
    if G.page=="Tickets" then return tickets(r) end
    if G.page=="Results" then return results(r) end
    local s=G.sub
    if s=="Help" then
        head("Help & settings")
        btn(46,271,243,"Help",function() G.go(nil,"Guide") end)
        btn(309,271,243,"Settings",function() G.go(nil,"Settings") end)
        return
    end
    if s=="Assist" and r.assistant==G.me and G.accepting(r) then return assist(r) end
    if s=="Transfer" and (r.handoff==G.me or r.offer==G.me) then return transfer(r) end
    if public[s] then return public[s](r) end
    if G.host(r) and (r.awaiting or r.offer) and s then return G.transferPanel(r) end
    if G.host(r) and admin[s] then
        if (s=="BagSearch" or s=="Prizes") and (r.phase~="draft" or r.inherited) then return tools(r) end
        if (s=="Review" or s=="Team") and r.phase~="open" then return tools(r) end
        if s=="Draw" and G.editable(r) then return tools(r) end
        if s=="Mail" and not G.editable(r) then return tools(r) end
        return admin[s](r)
    end
    return tools(r)
end
