local _,G=...
local U=G.ui
local button,label,field,page,rect,confirm,tab=U.button,U.label,U.field,U.page,U.rect,U.confirm,U.tab
local theme=U.theme
local white,gold,mint,lilac,muted,panel=theme.white,theme.gold,theme.mint,theme.lilac,theme.muted,theme.panel
local function line(x,y,w,s,color) label(x,y,w,27,s,13,color or white) end
local function note(x,y,w,h,s) label(x,y,w,h,s,14,muted,"LEFT",true) end
local function box() rect(26,192,868,386,panel) end
local tabNames={Tickets="My tickets",Ledger="Entries",Organize="Entries",Results="Results",
    Bundles="Prizes",PrizeSetup="Prizes",Tools="More",Setup="Setup"}
local function head(title,parents,width)
    box()
    local origin=G.toolOrigin or "Tools"
    local phase=G.board().phase
    if (origin=="Organize" or origin=="Setup") and phase~="draft" and phase~="open" then origin="Results" end
    local function back()
        if origin=="Setup" then G.tool("Setup") else tab(origin) end
    end
    local name=origin=="Tickets" and G.proxy and "Their tickets" or tabNames[origin] or "More"
    parents=parents or {}
    table.insert(parents,1,{name,back})
    U.trail(46,205,width or 826,parents,title)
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
    local aux={}
    if t=="History" and G.page=="Tools" and G.sub=="Mail" and G.aux.reviewMail then
        -- Keep the reviewed snapshot in this board session. Confirmation
        -- always validates it against the mailbox again.
        aux.returnMail=G.aux
        aux.mailRev=G.board().rev
    else
        G.toolOrigin=G.page=="Tools" and G.sub=="Setup" and "Setup" or G.page
    end
    G.aux=aux
    mode(t)
end
local function clearMoney()
    local f=G.form
    f.creditRev,f.targetPlaced=nil,nil
    f.reagentCounts,f.byPoints=nil,nil
    f.player,f.donated,f.extra,f.donor,f.reduceFor="","0","0",nil,nil
end
local function rule(r,i) return i and i>0 and r.rules and r.rules[i] or r end
local function cycle(r,i) return ((i or 0)+1)%(1+#(r.rules or {})) end
function G.cycleFields(fields)
    for i,box in ipairs(fields) do
        local nextBox=fields[i%#fields+1]
        box:SetScript("OnTabPressed",function(self)
            self:ClearFocus()
            nextBox:SetFocus()
            nextBox:HighlightText()
        end)
    end
end

function G.reagentFields(f,x,y,width,fields,changed)
    f.reagentCounts=f.reagentCounts or {}
    local step=math.floor((width+8)/4)
    for i,tier in ipairs(G.reagentTiers) do
        local left=x+(i-1)*step
        label(left,y,step-8,24,tier[1]:match("^%S+").." ×"..tier[2],13,muted)
        local box=field(left,y+26,step-8,"tier"..i,"0",6,true,f.reagentCounts)
        box.afterEdit=changed
        fields[#fields+1]=box
    end
end

function G.donationPanel(r)
    local f=G.form
    local material=rule(r,f.material)
    local rate=r.reagents and G.reagentRates or material.rate.." "..material.unit.." = 1 ticket"
    if r.reagents and not f.donor then
        local counts=G.countingReagents(r,f)
        label(488,240,268,40,counts and "Count Scarce items only once." or "Enter the weighted total.",14,lilac,"LEFT",true)
        button(757,244,133,32,counts and "Use points" or "Use counts",function()
            if G.entryAmount(r,f)~=0 then return G.notice("Clear the quantity before changing entry mode.") end
            f.byPoints,f.reagentCounts,f.donated=counts or nil,nil,"0"
            G.notice("")
            G.render()
        end)
    elseif not r.rules or #r.rules==0 then
        label(488,256,402,43,rate,14,lilac,"LEFT",true)
    else
        button(488,260,402,36,material.unit.."  /  "..material.rate.." per ticket  >",function()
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
    button(G.features.mailCredits and 686 or 791,142,99,32,"History",function() G.tool("History") end)
    if G.features.mailCredits then
        button(792,142,98,32,"Mail",function() G.tool("Mail") end)
    end
end

function G.donateUI(r)
    local f=G.form
    if f.donor and (not r.people[f.donor] or (r.people[f.donor].creditRev or 0)~=f.creditRev) then
        return G.notice("This credit changed. Clear the form and choose Correct totals again.")
    end
    local amount,detail=G.entryAmount(r,f)
    if not amount then return G.notice(detail or "Check the item quantity.") end
    local ok,err,name,excess=G.post(r,f.player,amount,f.extra,f.donor,f.material,nil,nil,detail)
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

-- Return to the board that opened Help or Settings without carrying any
-- pending confirmation or mail preview across the settings change.
function G.openHelp(page)
    local from=G.aux.helpOrigin
    if G.current then
        -- Return to a safe tab. Do not replay a merge, draw or unsaved
        -- confirmation when the player closes the guide.
        local tool=G.page=="Tools" and G.sub or nil
        local origin=tool and G.toolOrigin or G.page
        if origin=="Setup" then origin,tool="Tools","Setup" end
        if tool~="Mail" and tool~="Setup" then tool=nil end
        from={key=G.current,tab=origin,tool=tool,index=G.index,person=G.person}
    end
    G.go(nil,page,from)
end
function G.helpPage()
    U.spread()
    local settings=G.page=="Settings"
    local parents={{"Raffles",function() G.go(nil) end}}
    local from=G.aux.helpOrigin
    if from and G.db.boards[from.key] then
        parents[2]={from.tool=="Mail" and "Mail preview" or (not from.tool and from.tab=="Tools") and "Back to raffle" or tabNames[from.tool or from.tab] or "Raffle",function()
            local r=G.db.boards[from.key]
            if not r then return G.go(nil) end
            if from.tool=="Mail" and not (G.host(r) and G.editable(r)) then return G.go(from.key) end
            if from.tool=="Setup" and not G.editable(r) then return G.go(from.key) end
            if from.tab=="PrizeSetup" and r.phase~="draft" then return G.go(from.key) end
            G.go(from.key,from.tab)
            if from.tool then G.tool(from.tool)
            elseif from.tab=="Bundles" and r.bundles[from.index] then U.showBundle(from.index)
            elseif from.tab=="Ledger" and r.people[from.person] then G.checkLedger(from.person) end
        end}
    end
    label(38,62,276,21,settings and "Guild Raffles / This character" or "Guild Raffles help",14,gold)
    label(318,62,111,21,"v"..G.version,13,muted,"RIGHT")
    label(38,87,391,35,settings and "Character settings" or "Field guide",23,white)
    rect(38,130,391,1,U.theme.border,"BORDER")
    rect(38,526,391,1,U.theme.border,"BORDER")
    btn(38,539,111,"< Raffles",parents[1][2],"crumb")
    if parents[2] then btn(152,539,144,parents[2][1],parents[2][2],"crumb") end
    btn(311,539,118,settings and "Help" or "Settings",function() G.openHelp(settings and "Guide" or "Settings") end)
    if not settings then return G.docs() end

    local options={
        {"offline","Sync","Guild sync","Send and receive raffle updates with your guild.",true,
            "Turning off sync keeps saved raffles on this character. New boards, entry confirmations and updates stop until you turn it back on."},
        {"mute","Reminders","Raffle reminders","Show notices for unused tickets.",true,
            "When a host sends a reminder, you see a notice only if you have unused tickets. It does not post anything in guild chat."},
        {"hide","Gift","Minimap button","Show the gift by your minimap.",true,
            "Click the gift to open or close Guild Raffles. Right-click for raffles or drag the gift to move it. Type /gr to open the book when the gift is hidden."},
        {"guide","Startup","Start with help","Open help on your first minimap click.",false,
            "The field guide opens the first time you launch from the minimap after logging in. Later clicks reopen the usual window."},
    }
    if G.features.mailCredits then
        table.insert(options,2,{"mail","Mail","Mail preview","Scan attachments on request at a mailbox.",false,
            "Open a mailbox and choose Scan in Entries. Check the sender and item totals, then confirm credits. You collect attachments yourself."})
    end
    local index=G.aux.setting or 1
    local function enabled(row)
        local on=not not G.prefs[row[1]]
        if row[5] then on=not on end
        return on
    end
    local function blocked()
        if G.prefs.offline then return end
        for key,board in pairs(G.db.boards) do
            if G.liveHosted(board) or G.db.finals[key] then
                return "Finish or transfer all live raffles and sync results before going offline."
            end
        end
        if next(G.pendingByKey) then return "Wait for your entry confirmations first." end
    end
    local function change(i)
        local k,_,name=unpack(options[i])
        G.aux.setting=i
        if k=="offline" and not G.prefs.offline then
            local reason=blocked()
            if reason then G.render(); return G.notice(reason) end
            G.resetNetwork()
        end
        G.prefs[k]=not G.prefs[k]
        if k=="hide" and G.minimapButton then G.minimapButton:SetShown(not G.prefs.hide) end
        if k=="offline" and not G.prefs.offline then G.publishAll() end
        G.notice(name.." updated for this character.")
        G.render()
    end
    for i,opt in ipairs(options) do
        local y=139+(i-1)*76
        local on=enabled(opt)
        if i==index then rect(33,y+6,3,59,gold,"BORDER") end
        label(44,y+2,220,25,opt[3],16,i==index and gold or white)
        label(44,y+28,220,40,opt[4],13,muted,"LEFT",true)
        button(38,y,227,70,"",function()
            G.aux.setting=i
            G.notice("")
            G.render()
        end,"hit")
        btn(272,y+18,157,opt[2].." • "..toggle(on),function() change(i) end,on and "active" or nil)
        if i<#options then rect(38,y+72,391,1,U.theme.border,"BORDER") end
    end
    local chosen=options[index]
    local on=enabled(chosen)
    local reason=chosen[1]=="offline" and blocked()
    label(491,62,360,21,"Preference details",14,gold)
    label(491,87,389,35,chosen[3],23)
    rect(491,130,389,1,U.theme.border,"BORDER")
    U.seal(504,164,60)
    label(582,168,292,24,"Current setting",14,muted)
    label(582,194,292,30,on and "Enabled" or "Disabled",20,on and mint or muted)
    label(500,254,371,116,chosen[6],15,white,"LEFT",true):SetJustifyV("TOP")
    if reason then
        rect(491,384,389,1,U.theme.border,"BORDER")
        label(500,396,371,80,reason,14,gold,"LEFT",true)
    end
    rect(491,526,389,1,U.theme.border,"BORDER")
    label(491,539,207,33,"Saved per character",13,muted)
    local action
    if not reason then action=function() change(index) end end
    btn(721,539,159,on and "Turn off" or "Turn on",action,"gold")
end

local function tickets(r)
    U.spread()
    local name=G.actor(r)
    local p=r.people[name]
    local _,earned=G.balance(r,name)
    if not p or earned==0 then
        local draft=r.phase=="draft" and G.editable(r)
        local open=G.accepting(r)
        local host=G.host(r) and (draft or open)
        -- Highlight the material closest to a full ticket if several are accepted.
        local material,received,index=r,p and p.donated or 0,0
        for i,m in ipairs(r.rules or {}) do
            local n=p and p.materials and p.materials[i] or 0
            if n/m.rate>received/material.rate then material,received,index=m,n,i end
        end
        local title,help
        if open or draft then
            title=G.proxy and G.short(name).." has no tickets yet" or "You have no tickets yet"
            local amount=(material.rate-received)..(received>0 and " more " or " ")..material.unit
            if r.demo then
                help=G.practiceBoard() and "No items are needed. Try placing tickets in Winter Cloth Drive." or "Practice only. Do not send items. Browse the prizes here."
            elseif r.reagents then
                help=host and "Verify the sender and enter the number of items per tier in Entries." or
                    "Farmable crafting reagents earn tickets. "..G.handInText(r)..". "..G.short(r.host).." confirms each donation. Scarce overrides color."
            elseif host then
                help="Record "..amount.." for "..G.short(name).." to earn one ticket."..
                    (draft and " You can place tickets when the raffle starts." or "")
            else
                help="You need "..amount.." for one ticket. "..G.handInText(r)..". "..G.short(r.host).." records your entry."
                    .." Then choose a prize, enter your ticket total and click Save tickets."
            end
        elseif r.phase=="open" or r.awaiting then
            title="Entries are paused"
            help="Wait for the host to resume entries. Check Entries for items already recorded."
        else
            title="No tickets earned in this raffle"
            help="Entries are closed. You can still check Entries and review the prizes."
        end
        label(46,208,386,50,title,21,white,"LEFT",true)
        if open or draft then
            label(46,264,386,42,r.reagents and G.reagentRates.." tickets per item" or material.rate.." "..material.unit.." = 1 ticket",16,gold,"LEFT",true)
            if received>0 then
                rect(46,315,380,5,theme.border,"BORDER")
                rect(46,315,math.max(1,math.floor(380*received/material.rate)),5,mint,"ARTWORK")
                label(46,323,380,22,received.." / "..material.rate.." recorded",13,mint)
            end
        end
        note(46,received>0 and 350 or 310,380,104,help)
        rect(46,465,382,1,theme.border)
        btn(46,478,186,"Rules & rates",function() G.tool("Rules") end)
        local practice=r.demo and open and G.practiceBoard()
        btn(242,478,186,"Check entries",function() G.checkLedger(name) end,(host or practice) and "active" or "gold")
        if practice then btn(46,524,382,"Open Winter Cloth Drive",function() G.go(practice,"Tickets") end,"gold") end
        if host then
            btn(46,524,382,"Record entries",function()
                if not G.form.donor and not G.hasWork(r) then G.form.material=index end
                tab("Organize")
            end,"gold")
        end
        label(493,214,240,32,"Prizes",20,gold)
        local first=page("ticketPreview",#r.bundles,5,754,218)
        if #r.bundles==0 then
            U.seal(646,296,76)
            label(493,390,380,64,draft and "Add a prize for players to enter." or "No prizes available.",16,muted,"CENTER",true)
            if draft then btn(584,475,198,"Go to prizes",function() tab("PrizeSetup") end) end
        end
        for j=1,5 do
            local i=first+j
            local b=r.bundles[i]
            if b then
                local y=258+(j-1)*61
                rect(493,y,380,1,theme.border)
                U.prizeIcon(496,y+11,38,b)
                label(547,y+5,300,24,b.title,16,white)
                line(547,y+29,300,G.types[b.category],muted)
                label(851,y,22,60,"›",20,gold)
                button(493,y,380,60,"",function() U.showBundle(i) end,"hit")
            end
        end
        return
    end
    local heading=label(46,194,394,43,"",18,gold,"LEFT",true)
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
    line(46,237,394,reducing and "Paused • Reduce placements, then save." or enabled and "Adjust tickets to preview your odds. Save to confirm."
        or "Select a prize to see its items and entries.",muted)
    line(46,264,202,"Prize",muted)
    local over=r.phase=="done" or r.phase=="cancelled"
    if not over then label(249,264,95,27,"Odds",13,muted,"CENTER") end
    label(344,264,94,27,"Confirmed",13,muted,"CENTER")
    if enabled then label(478,264,154,27,"New total",13,muted,"CENTER")
    else line(495,264,234,over and "Result" or "Prize entries",muted) end
    for _,y in ipairs({290,518}) do
        rect(46,y,392,1,theme.border,"BORDER")
        rect(478,y,391,1,theme.border,"BORDER")
    end
    if G.proxy and not reducing and G.form.reduceFor~=name then btn(675,204,194,"Done",function() tab("Ledger") end,"active") end
    local controls,reset,submit={}
    local summary=label(46,523,392,42,"",14,mint,"LEFT",true)
    local function update()
        local _,left,changes=G.plan(r,name)
        -- The ticket count leads the page so nobody has to hunt for it.
        local who=G.proxy and (G.short(name).." has ") or "You have "
        local count=who..G.countLabel(earned,"ticket")
        local color=left and left>0 and gold or left==0 and mint or theme.coral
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
            heading:SetText(changes>0 and (G.countLabel(earned,"ticket").."  •  "..G.countLabel(changes,"edit").." pending") or count.."   •   all placed")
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
            if j%2==1 then
                rect(46,y,392,32,theme.surface)
                rect(478,y,391,32,theme.surface)
            end
            U.prizeIcon(46,y+3,26,b)
            local rows,total=G.entries(r,i)
            local n=p.bids[i] or 0
            local excluded=n>0
            for _,entry in ipairs(rows) do if entry.name==name then excluded=false; break end end
            local chance=label(249,y,95,32,over and "" or excluded and "Already won" or U.odds(n,total),13,mint,"CENTER")
            if not enabled then
                local result=b.winner==name and "You won" or b.winner and "Winner • "..G.short(b.winner) or r.phase=="cancelled" and "Cancelled" or total.." eligible tickets"
                label(495,y,374,32,result,13,b.winner==name and gold or muted)
            end
            label(80,y,169,32,b.title,14,lilac)
            button(46,y,203,32,"",function() U.showBundle(i) end,"hit")
            label(344,y,94,32,n,14,white,"CENTER")
            if enabled then
                local k=name..":"..i
                local f=field(515,y,80,k,n,6,true,G.amounts)
                local deltaLabel=label(633,y,61,32,"",13,gold,"CENTER")
                f.afterEdit=function() G.editPlan(); update() end
                local function step(delta)
                    G.editPlan()
                    local current=tonumber(f:GetText()) or 0
                    G.amounts[k]=tostring(math.min(100000,math.max(0,current+delta)))
                    G.render()
                end
                local minus=button(478,y,32,32,"-",function() step(-1) end)
                local plus=button(600,y,32,32,"+",not reducing and function() step(1) end or nil)
                local rest=button(698,y,78,32,"Use rest",not reducing and function()
                    G.editPlan()
                    local a,left=G.plan(r,name)
                    if a then G.amounts[k]=tostring(math.max(0,left+a[i])); G.render() end
                end or nil)
                local clear=button(781,y,88,32,"Clear",function() G.editPlan(); G.amounts[k]="0"; G.render() end,"quiet")
                controls[#controls+1]=function(left)
                    local new=G.number(f:GetText())
                    deltaLabel:SetText(not new and "?" or new~=n and string.format("%+d",new-n) or "")
                    chance:SetText(new and U.odds(new,total-n+new) or "—")
                    chance:SetTextColor(U.rgb(new~=n and gold or mint))
                    U.styleButton(minus,nil,new~=nil and new>0)
                    U.styleButton(clear,"quiet",new~=0)
                    local canAdd=not reducing and left~=nil and left>0
                    U.styleButton(plus,nil,canAdd)
                    U.styleButton(rest,nil,canAdd)
                end
            end
        end
    end
    if enabled then
        reset=btn(504,526,135,"Reset edits",function()
            G.editPlan()
            for i in ipairs(r.bundles) do G.amounts[name..":"..i]=nil end
            if not G.message or G.message=="" then G.notice("Edits discarded. Confirmed totals restored.",nil,true) end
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
    U.spread()
    local function group(x,title)
        rect(x,193,426,384,panel)
        label(x+18,208,390,29,title,18,gold)
        local y=249
        return function(key,caption,hint)
            btn(x+18,y,166,caption,function()
                if key=="Help" then return G.openHelp("Guide") end
                G.tool(key)
            end,"active")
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
                if G.features.mailCredits then add("Mail","Import mail","Review attachments without collecting mail.") end
                if r.phase=="open" and not r.test then add("Team","Host & assistant","Assign help or transfer hosting.") end
            end
            add("Copy","Copy raffle","Reuse prizes and rates in a new draft.")
            if r.phase=="draft" then
                confirm("discard","Discard draft",44,519,166,function() G.discardDraft(r) end,"quiet")
                label(222,514,215,44,"Permanently remove this draft, its prizes and credits.",13,muted,"LEFT",true)
            end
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
    U.spread(539)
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

    label(46,204,244,32,"Raffle settings",21,gold)
    -- Never reinterpret existing credits or a partially filled entry.
    if not next(r.people) and not next(r.imported or {}) and not r.startAt then
        confirm("changeType",r.reagents and "Switch to specific materials" or "Switch to crafting reagents",307,198,210,function()
            if G.hasWork(r) or next(r.people) or next(r.imported or {}) or r.startAt or r.phase~="draft" then
                return G.notice("Save or clear unfinished edits before changing the entry type.")
            end
            if r.reagents then
                r.reagents,r.unit,r.rate,r.handIn=nil,"Linen cloth",5,nil
            else
                r.reagents,r.unit,r.rate,r.handIn=true,G.reagentUnit,1,"Mail"
            end
            r.rules,f.material,r.undo={},nil,nil
            G.audit(r,"Entry type changed to "..G.rateLabel(r))
            G.changed(r,"Entry type changed. Review the rates and hand-in method.")
        end,"active")
    end
    btn(556,198,134,"Go to prizes",function() tab("PrizeSetup") end,#r.bundles==0 and "gold" or "active")
    if #r.bundles==0 or G.hasWork(r,f) then btn(700,198,172,"Start raffle")
    else G.openEntriesButton(r,700,198,172) end

    -- Left column: name and materials.
    G.linkTargets={}
    line(46,244,100,"Name")
    local title=field(150,242,370,"title",r.title,58,false,d)
    if r.reagents then
        title.afterEdit=function() f.rulesDraft=d end
        line(46,287,470,"Farmable crafting reagents",gold)
        for i,tier in ipairs(G.reagentTiers) do
            local y=322+(i-1)*32
            line(46,y,245,tier[1])
            line(296,y,218,G.countLabel(tier[2],"ticket").." per item",mint)
        end
        note(46,456,470,65,"Check each guild donation. Enter counts in Entries and count Scarce items only in the Scarce tier.")
    else
        line(46,282,100,"Materials")
        local yNext=280+(d.count+1)*36
        local preview=label(d.count<5 and 330 or 150,yNext,190,32,"",13,lilac)
        -- Mail matches exact item names, so flag a name no bag item has.
        local spelling=label(46,316,100,52,"",12,theme.coral,"LEFT",true)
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
    end

    -- Right column: rules everyone sees, then optional timing.
    line(556,234,200,"Winners")
    button(556,262,152,28,"Repeat wins",function() d.unique=false; redraw() end,not d.unique and "current" or "tab")
    button(716,262,156,28,"One win each",function() d.unique=true; redraw() end,d.unique and "current" or "tab")
    line(556,294,200,"Hand-in")
    for i,method in ipairs({"Ask host","Mail","Trade","Either"}) do
        button(556+(i-1)*80,322,76,28,method,function() d.handIn=method; redraw() end,d.handIn==method and "current" or "tab")
    end
    rect(556,360,316,1,theme.border,"BORDER")
    label(556,366,140,26,"Timing (local time)",15,gold)
    label(704,366,168,26,d.openMode=="time" and "Be online at opening" or "Optional",13,d.openMode=="time" and gold or muted,"RIGHT")
    local function opening(now)
        local h,mn=tonumber(d.openHour),tonumber(d.openMin)
        if not h or h<1 or h>12 or not mn or mn<0 or mn>59 then return end
        local t=date("*t",now)
        return time({year=t.year,month=t.month,day=t.day+(d.day or 0),hour=h%12+(d.ampm=="PM" and 12 or 0),min=mn,sec=0})
    end
    local function duration()
        local h,mn=tonumber(d.pauseHours),tonumber(d.pauseMins)
        if h and mn and h>=0 and mn>=0 and mn<=59 and h*60+mn>0 then return h*60+mn end
    end
    local timingPreview
    local function previewTime()
        if not timingPreview then return end
        local now=GetServerTime()
        local at=opening(now)
        local minutes=duration()
        local text="Enter a valid opening time."
        if at and at<=now then text="Choose a future opening time."
        elseif at then
            text="Opens "..date("%a %I:%M %p",at)
            if d.pauseMode=="after" then
                text=text..(minutes and ("  •  Pauses "..date("%a %I:%M %p",at+minutes*60)) or "  •  Check duration")
            end
        end
        timingPreview:SetText(text)
    end
    local function editTime() f.rulesDraft=d; previewTime() end
    label(556,396,58,26,"Opens",13,white)
    button(616,394,126,28,"When I start",function() d.openMode="start"; redraw() end,d.openMode=="start" and "current" or "tab")
    button(748,394,124,28,"At a set time",function() d.openMode="time"; redraw() end,d.openMode=="time" and "current" or "tab")
    local pY=432
    if d.openMode=="time" then
        button(616,428,80,28,"Today",function() d.day=0; redraw() end,d.day==0 and "current" or "tab")
        button(702,428,96,28,"Tomorrow",function() d.day=1; redraw() end,d.day==1 and "current" or "tab")
        field(616,462,46,"openHour","8",2,true,d).afterEdit=editTime
        label(664,462,10,32,":",15,white,"CENTER")
        field(676,462,46,"openMin","00",2,true,d).afterEdit=editTime
        button(728,463,56,30,d.ampm,function() d.ampm=d.ampm=="AM" and "PM" or "AM"; redraw() end,"active")
        pY=499
        timingPreview=label(556,566,316,18,"",13,muted,"RIGHT")
        previewTime()
    end
    label(556,pY+2,58,26,"Pauses",13,white)
    button(616,pY,126,28,"Never",function() d.pauseMode="never"; redraw() end,d.pauseMode=="never" and "current" or "tab")
    button(748,pY,124,28,"After a time",function() d.pauseMode="after"; redraw() end,d.pauseMode=="after" and "current" or "tab")
    if d.pauseMode=="after" then
        local y=pY+34
        field(616,y,46,"pauseHours","2",3,true,d).afterEdit=editTime
        label(665,y,24,32,"h",13,muted)
        field(692,y,46,"pauseMins","0",2,true,d).afterEdit=editTime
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
            startAt=opening(now)
            if not startAt then return G.notice("Enter an opening time such as 7 : 30, then AM or PM.") end
            if startAt<=now then return G.notice("Pick an opening time later than now.") end
            local saved=f.rulesDraft; f.rulesDraft=nil
            local busy=#r.bundles==0 or G.hasWork(r,f)
            f.rulesDraft=saved
            if busy then return G.notice("Add your prizes and finish open edits before setting an opening time.") end
        end
        local minutes
        if d.pauseMode=="after" then
            minutes=duration()
            if not minutes then return G.notice("Enter how long entries stay open, for example 2 h 0 min.") end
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
    U.spread(442)
    label(46,204,374,34,"Raffle setup",21,gold)
    local a=G.aux
    note(46,252,355,70,"Names, rates and repeat-win rules are fixed after opening.")
    line(46,330,378,G.rateLabel(r),gold)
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
    U.spread()
    head("Review entries",nil,397)
    btn(702,205,170,"Check sync",function() G.checkSync(r) end,"active")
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
    line(46,242,391,total.." placed   /   "..unspent.." left   /   "..G.countLabel(empty,"empty prize"),gold)
    line(485,242,261,seen.." of "..#names.." players have the latest board",gold)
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
            rect(46,y-2,391,1,theme.border)
            rect(485,y-2,383,1,theme.border)
            line(46,y,205,n)
            line(256,y,181,used.." placed • "..left.." left",left>0 and gold or mint)
            line(485,y,383,state,muted)
        end
    end
    if G.confirm=="cancelAll" then
        note(46,463,391,59,"Cancel this raffle without drawing winners? Entries will remain available. This cannot be undone.")
    elseif #pending>0 then
        note(46,463,391,59,"Lock blocked • "..#pending.." pending, including "..pending[1]..". Wait for confirmation or check sync. Pausing rejects unconfirmed changes.")
    elseif G.confirm=="lock" then
        local warning=unspent>0 and (" "..G.countLabel(unspent,"unused ticket").." will stay out of the draw.") or ""
        note(46,463,391,59,"Confirm to lock "..G.countLabel(total,"placed ticket").."."..warning.." Next, a Results tab appears where you draw winners.")
    else
        note(46,463,391,59,"Ask players to check their totals. Only confirmed tickets count. Players you haven't heard from may simply be offline or not have the addon.")
    end
    btn(216,524,209,r.paused and "Resume" or "Pause",function() G.togglePause(r) end)
    if G.accepting(r) then
        confirm("remind","Remind players",485,524,173,function()
            if not G.accepting(r) then return G.notice("Resume entries before reminding players.") end
            r.reminder=(r.reminder or 0)+1
            G.audit(r,"Reminder for players with unused tickets")
            G.changed(r,"Reminder included in the next sync.")
        end,"active")
    else btn(485,524,173,"Reminders paused") end
    confirm("cancelAll","Cancel raffle",46,524,156,function()
        r.phase="cancelled"
        G.audit(r,"Cancelled by "..r.host.." with "..total.." tickets placed")
        G.page,G.sub=total==0 and "Organize" or "Results",nil
        G.changed(r,"Cancelled. The final entries are retained.")
    end,"quiet")
    confirm("lock","Close entries",669,524,197,function()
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
    U.spread()
    head(results and "Announce winners" or "Announce raffle",nil,393)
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
        if r.reagents then
            messages[1]=r.title.." is open! Farmable crafting reagents earn tickets per item: white 1, green 2, blue 5, Scarce 10. "..(method or "Ask me how to turn in items.").." Use /gr to place tickets."
        end
    else
        messages[1]="Raffle update - "..r.title..". Entries are paused for review. Check your tickets in /guildraffles."
    end
    if #messages==0 then return note(46,260,393,62,"No winners to announce.") end
    local offset=page("chatLines",#messages,1,743,252)
    -- A test raffle's draft is marked in case it is pasted by mistake.
    local msg=G.clean((r.test and "[TEST] " or "")..messages[offset+1])
    line(46,250,390,"Guild chat draft   •   Message "..(offset+1).." of "..#messages,gold)
    rect(46,286,390,1,theme.border)
    label(46,300,390,203,msg,16,white,"LEFT",true)
    label(488,205,360,30,"Copy to chat",20,gold)
    G.aux.chatLine=msg
    local ed=input(488,307,380,"chatLine",msg,255)
    btn(488,358,196,"Select message",function() ed:SetText(msg); ed:SetFocus(); ed:HighlightText() end,"gold")
    note(488,400,380,66,"Press Ctrl+C, open guild chat with /g and paste with Ctrl+V. Review the text before pressing Enter.")
    note(488,472,380,76,r.test and "Test raffle. Nobody in the guild can see it, so don't paste this into guild chat." or
        "Guild Raffles syncs the board with addon users. It never posts these messages in chat."..(#messages>1 and " Repeat for each page." or ""))
end

local function results(r)
    U.spread(520)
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
        btn(543,202,181,"Draw controls",function() G.tool("Draw") end,"active")
    end
    local offset=page("winners",#r.bundles,6,752,207)
    label(46,236,255,20,"PRIZE",12,lilac)
    label(316,236,183,20,"WINNER",12,lilac)
    label(537,236,146,20,"TICKET / TOTAL",12,lilac)
    label(690,236,179,20,r.phase=="locked" and "DRAW / DELIVERY" or "DELIVERY",12,lilac)
    for j=1,6 do
        local i=offset+j
        local b=r.bundles[i]
        if b then
            local y=259+(j-1)*42
            local winner=G.winner(r,i)
            local _,n=G.entries(r,i)
            rect(46,y-4,453,1,theme.border)
            rect(540,y-4,329,1,theme.border)
            U.prizeIcon(46,y+2,29,b)
            btn(84,y,217,b.title,function() U.showBundle(i) end,winner==G.actor(r) and not G.host(r) and "active" or nil)
            local mine=winner==G.actor(r) and not G.host(r)
            line(316,y,183,mine and "You won!" or winner or (r.phase=="cancelled" and G.status(r) or n==0 and "No eligible tickets" or "Awaiting draw"),mine and mint or winner and gold or muted)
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
                    local key="receipt"..i
                    if G.confirm==key then
                        line(690,y,178,"Review receipt below",gold)
                        label(46,512,452,61,"Received everything in "..b.title.."?",15,gold,"LEFT",true)
                        note(540,509,329,34,r.demo and "Practice only. No receipt will be sent." or
                            "The host will see your receipt. This delivery becomes final.")
                        btn(540,548,201,"Received everything",function()
                            if G.confirm~=key or G.board()~=r then return end
                            G.confirm=nil
                            G.confirmDelivery(r,i)
                            G.render()
                        end,"gold")
                        btn(750,548,119,"Cancel",function() G.confirm=nil; G.render() end)
                    else
                        btn(690,y,178,"Confirm receipt",function()
                            G.confirm=key
                            G.notice("")
                            G.render()
                        end,"gold")
                    end
                else line(690,y,178,b.delivered and "Delivered" or "Awaiting delivery",b.delivered and mint or muted) end
            end
        end
    end
    if G.confirm and G.confirm:match("^receipt%d+$") then return end
    if r.phase=="cancelled" then note(46,512,452,61,"This raffle was cancelled. The recorded entries are still available.")
    elseif r.pendingRoll then note(46,512,452,61,"Waiting for prize #"..r.pendingRoll.."."..(G.host(r) and " Use Draw controls to recover a missing roll." or " The host will record the roll."))
    elseif r.phase=="locked" and not G.host(r) then
        note(46,512,452,61,"The host draws each prize. Select a prize to check your eligible tickets.")
    elseif r.phase=="locked" and #r.bundles==1 then
        note(46,512,452,61,"Select the prize to review tickets before drawing the winner.")
    elseif r.phase=="locked" then note(46,512,452,61,r.unique and "One win each. Previous winners are skipped in later draws." or "Each prize is drawn separately. Repeat wins are allowed.")
    elseif r.phase=="done" and G.host(r) then
        btn(650,524,219,"Announce winners",function() G.offsets.chatLines=1; G.tool("Announce") end,"gold")
        note(46,512,452,61,G.owedFor(r)>0 and "Open a mailbox to see outstanding prizes. Use Fill in to prepare each delivery and check the attachments before sending."
            or "Every prize is marked delivered. Winners can confirm receipt while you're online.")
    elseif not G.host(r) then
        note(46,512,452,61,"Select a prize to check the winning ticket. Confirm receipt only after you receive your prize.")
    else note(46,512,452,61,"Select a prize to check the winning ticket. Deliver items manually, then mark them delivered.") end
end

G.results=results

local function draw(r)
    U.spread()
    head("Draw controls",nil,388)
    note(46,245,388,74,"Draw all selects a winner for each eligible prize in order. You can stop after any roll. History keeps the original result after a redraw.")
    if r.phase=="locked" then
        btn(46,331,190,G.runningDraw==r and "Stop after roll" or "Draw all",function()
            if G.runningDraw==r then G.runningDraw=nil; G.notice("Queue stopped.")
            else G.startAll(r) end
            G.render()
        end,"gold")
        confirm("reopen","Reopen entries",247,331,187,function()
            G.reopen(r)
            if r.phase=="open" then G.tool("Review") end
        end)
    end
    btn(490,331,176,"See winners",function() tab("Results") end)
    local i=G.index
    local b=r.bundles[i]
    if not b then return end
    U.prizeIcon(490,211,48,b)
    label(552,205,317,62,b.title,18,white,"LEFT",true)
    line(490,273,379,"#"..i.."   •   "..(G.winner(r,i) or "No winner"),gold)
    local function browse(delta)
        G.index=(i-1+delta)%#r.bundles+1
        G.confirm=nil
        G.notice("")
        G.render()
    end
    if #r.bundles>1 then
        btn(490,383,176,"Previous prize",function() browse(-1) end)
        btn(678,383,191,"Next prize",function() browse(1) end)
    end
    if b.delivered then btn(678,331,191,"Already delivered")
    elseif b.roll then confirm("redraw"..i,"Reset result",678,331,191,function() G.redraw(r,i) end,"red")
    elseif select(2,G.entries(r,i))==0 then btn(678,331,191,"No eligible tickets")
    else btn(678,331,191,"Draw winner",function() G.draw(r,i) end,"gold") end
    local req=G.missedRolls[r]
    if req and not G.rolling and not G.runningDraw then
        note(46,380,391,92,"Missed roll for prize #"..req.index..". Check your system chat. Enter the witnessed roll (1–"..req.total.."). This result will be labeled Manual.")
        input(46,488,117,"manual","",6,true)
        confirm("recover","Record manual roll",175,488,252,function()
            local value=G.number(G.aux.manual,req.total)
            if req~=G.missedRolls[r] or G.rolling or not value or value<1 then return G.notice("Check the pending roll and number.") end
            G.aux.manual=nil
            G.applyRoll(r,req.index,value,true)
        end)
        confirm("retryRoll","Retry missing roll",509,488,251,function() G.retryRoll(req) end)
    else
        note(46,386,391,135,"Reopen only before the first winner. A delivered prize can’t be redrawn. With one win per player, only the latest draw can be reset. Group with observers to witness the original WoW roll.")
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
    local mail=G.aux.returnMail
    local parents
    if G.features.mailCredits and mail and G.host(r) and G.editable(r) and G.prefs.mail then
        local function resume(review)
            local valid=r.rev==G.aux.mailRev
            G.aux=valid and mail or {}
            if not review then G.aux.reviewMail=nil end
            mode("Mail")
            if not valid then G.notice("Entries changed. Scan again before crediting.") end
        end
        parents={{"Mail preview",function() resume(false) end},{"Check credit",function() resume(true) end}}
    end
    head("History",parents)
    local list=historyLines(r)
    local offset=page("log",#list,5,751,246)
    if #list>0 then line(46,244,660,G.host(r) and "Newest first • up to 400 records" or "Newest first • recent changes shared by the host",muted) end
    for j=1,5 do
        local s=list[#list-offset-j+1]
        if s then
            local stamp,body=s:match("^(%d+) (.*)$")
            local when=stamp and date and date("%m/%d %H:%M",tonumber(stamp)) or stamp or ""
            rect(46,274+(j-1)*46,819,1,theme.border)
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
    U.spread()
    head("Rules & rates",nil,395)
    line(46,250,403,"Ticket rates",lilac)
    local count=r.reagents and 3 or #(r.rules or {})
    for i=0,count do
        local m=rule(r,i)
        local tier=r.reagents and G.reagentTiers[i+1]
        line(46,284+i*40,403,tier and (tier[1].."   /   "..G.countLabel(tier[2],"ticket").." per item")
            or m.rate.." "..m.unit.." = 1 ticket",i==0 and gold or white)
    end
    line(46,300+(count+1)*40,403,"How to hand in",lilac)
    note(46,330+(count+1)*40,403,50,G.handInText(r)..".")
    label(472,250,386,24,"Earning tickets",15,gold)
    note(472,276,386,60,r.reagents and "Farmable crafting reagents only. Scarce overrides item color. The host reviews uncertain items." or "Leftover items count toward your next ticket. Bonus tickets from the host are added on top.")
    label(472,344,386,24,"Winning",15,gold)
    note(472,370,386,60,r.unique and "One win per player. Earlier winners are skipped in later draws." or "Repeat wins allowed. Each prize has its own draw.")
    label(472,438,386,24,"The draw",15,gold)
    note(472,464,386,80,"Each ticket on a prize gets a number. When entries close, a Results tab appears with each winning number, which you can match to the ranges under Prizes.")
end

-- Split long reports at record boundaries so they remain selectable in game.
local function report(r)
    head("Copy report")
    line(46,250,665,"Select all text, then press Ctrl+C to copy this page. Nothing is sent automatically.",muted)
    local a=G.aux
    local raw=G.export(r)
    if a.section=="history" then
        local history=historyLines(r)
        for i,record in ipairs(history) do
            local stamp,body=record:match("^(%d+) (.*)$")
            if stamp and #stamp<=10 then history[i]=date("%Y-%m-%d %H:%M",tonumber(stamp)).."  "..body end
        end
        raw=#history>0 and r.title.." • History • "..r.host.."\n"..table.concat(history,"\n") or ""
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
        if #pages[#pages]>0 and #pages[#pages]+#s+1>7000 then pages[#pages+1]="" end
        pages[#pages]=pages[#pages]..(pages[#pages]~="" and "\n" or "")..s
    end
    local offset=page("report",#pages,1,747,250)
    local content=pages[offset+1]
    a.report=content
    if content=="" then
        note(46,347,818,54,"No history to copy.")
    else
        local ed=U.reportBox(46,331,818,158,content)
        btn(46,508,193,"Select all text",function() ed:SetFocus(); ed:HighlightText() end,"gold")
    end
    local function section(name)
        a.section=name
        G.offsets.report=1
        G.render()
    end
    btn(46,285,189,"Entries & results",function() section(nil) end,not a.section and "current" or "tab")
    btn(241,285,153,"Prize list",function() section("prizes") end,a.section=="prizes" and "current" or "tab")
    btn(400,285,144,"History",function() section("history") end,a.section=="history" and "current" or "tab")
    note(256,499,608,60,"Entries and history include player names. Prize list shows the rewards and host. History includes only events saved on this character.")
end


-- Recheck the full preview: removing a neighbouring identical letter
-- can change which credit applies even if the selected row looks the same.
local function freshMail(r)
    if not G.features.mailCredits then return end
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

local function creditMail(r,index,reviewed,overrideRate)
    local list=freshMail(r)
    if not list or not list[index] then return end
    local row=list[index]
    local saved,err,name=G.creditMail(r,row,list,reviewed,overrideRate)
    if not saved then return G.notice(err) end
    G.aux.mail=list
    if row.reagent then
        G.aux.reviewRate=nil
        return G.changed(r,"Credited "..G.countLabel(row.tickets,"ticket").." to "..name.." for "..row.count.." "..row.unit..".")
    end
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
    local count,err,awarded=0,nil,0
    for _,row in ipairs(pending) do
        if not row.done and not row.review then
            local saved,problem=G.creditMail(r,row,list)
            if not saved then err=problem; break end
            if not letters[row.inbox] then
                letters[row.inbox]=true
                count=count+1
            end
            awarded=awarded+(row.tickets or 0)
            if not r.reagents then units[row.unit]=(units[row.unit] or 0)+row.count end
        end
    end
    G.aux.mail=list
    if count==0 then return G.notice(err or "Nothing left to credit. Review any remaining rows.") end
    local parts={}
    for unit,n in pairs(units) do parts[#parts+1]=n.." "..unit end
    table.sort(parts)
    if r.reagents then parts={G.countLabel(awarded,"ticket")} end
    local left=0
    for _,row in ipairs(list) do
        if row.review and not row.done and not row.matched then left=left+1 end
    end
    G.changed(r,"Credited "..G.countLabel(count,"letter").." ("..table.concat(parts,", ").."). Undo reverses only the last material row."
        ..(err and (" Stopped: "..err) or left>0 and (" "..G.countLabel(left,"row").." left to review.") or ""))
end

G.creditAllMail=creditAll

local function reagentReview(r,a,index,row)
    local rate=a.reviewRate or row.rate
    local detail=row.reason or ""
    if row.duplicate then
        detail=row.duplicate.." Check History. Only credit a separate delivery. "..detail
    end
    note(46,332,458,140,detail)
    if row.blocked then
        btn(46,493,215,"Back to scan",function() a.reviewMail=nil; mode("Mail") end)
        return
    end
    if row.reason then
        for i,tier in ipairs(G.reagentTiers) do
            local value=tier[2]
            btn(554+((i-1)%2)*163,331+math.floor((i-1)/2)*42,157,tier[1].."  "..value,function()
                a.reviewRate=value
                G.confirm=nil
                G.notice("")
                G.render()
            end,a.reviewRate==value and "current" or nil)
        end
    end
    local ready=not row.reason or a.reviewRate
    label(554,419,320,62,rate and ((ready and "Award" or "Suggested").."   "..row.count.." x "..rate.." = "..G.countLabel(row.count*rate,"ticket"))
        or "Choose a rate only after verifying this item is eligible.",15,gold,"LEFT",true)
    btn(46,493,180,"View history",function() G.tool("History") end)
    if ready then
        confirm("separate"..index,row.duplicate and "Add separate delivery" or "Credit reviewed item",590,493,273,
            function() creditMail(r,index,true,a.reviewRate) end)
    else
        line(554,494,320,"Select the verified rate above to continue.",muted)
    end
end

local function mail(r)
    local a=G.aux
    local function backToMail()
        a.reviewMail=nil
        mode("Mail")
    end
    local reviewing=a.reviewMail and G.prefs.mail
    U.spread(reviewing and 530 or 460)
    if reviewing then
        head(r.reagents and "Review reagent" or "Check credit",{{"Mail preview",backToMail,112}},466)
    else head("Mail preview",nil,391) end
    label(reviewing and 554 or 488,205,145,30,"Mail credits",19,gold)
    btn(703,204,161,"Settings",function() G.openHelp("Settings") end)
    if not G.prefs.mail then
        note(46,253,390,78,"Mail preview is off. Turn it on to scan your inbox for entry items. Nothing is collected or credited without your click.")
        U.seal(635,306,78)
        label(490,400,374,90,r.reagents and G.reagentRates or G.rateLabel(r),17,white,"CENTER",true)
        return btn(46,345,230,"Turn on mail preview",function()
            G.prefs.mail=true
            G.notice("Mail preview on. Open your mailbox, then click Scan.")
            G.render()
        end,"active")
    end
    if a.reviewMail then
        local index=a.reviewMail
        local row=a.mail[index]
        label(46,253,455,30,row.sender.."   /   Mail "..row.inbox,16,white)
        label(46,284,455,46,row.count.." x "..row.unit,18,gold,"LEFT",true)
        rect(46,331,455,1,theme.border)
        note(554,248,316,79,row.blocked and "Resolve the hold and scan again. Held items earn no tickets." or "Check the item and sender before crediting this delivery.")
        if row.reagent then return reagentReview(r,a,index,row) end
        note(46,344,455,136,row.review.." Check History before adding all "..row.count.." items. If only some are new, record those manually in Entries.")
        btn(46,493,178,"View history",function() G.tool("History") end)
        confirm("separate"..index,"Add separate delivery",580,493,280,function() creditMail(r,index,true) end)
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
    btn(46,247,130,"Scan",scan,a.mail and "active" or "gold")
    line(189,249,247,a.mail and G.countLabel(#a.mail,"material row") or "Open the mailbox, then scan.")
    local offset=page("attachments",#(a.mail or {}),5,320,301)
    local plain,points=0,0
    for _,row in ipairs(a.mail or {}) do
        if not row.done and not row.review then
            plain=plain+1
            points=points+(row.tickets or 0)
        end
    end
    local guidance="Each row covers one material in one letter. Credit all includes eligible rows on every page. Undo reverses only the last row."
    if r.reagents then
        guidance=plain>0 and (G.countLabel(points,"ticket").." ready across all pages. Held items and possible duplicates are excluded. Undo reverses only the last row.")
            or "Scan guild mail for farmable crafting reagents. Verify unlisted items before choosing a rate. Leave ineligible items uncredited."
    end
    note(488,241,381,60,guidance)
    if not a.mail or #a.mail==0 then
        U.seal(193,341,78)
        label(46,428,390,38,a.mail and "No matching mail" or "Scan your inbox",19,gold,"CENTER")
        label(46,469,390,66,"Scanning leaves letters and attachments in your mailbox.",14,muted,"CENTER",true)
        rect(488,324,381,1,theme.border)
        label(488,341,381,36,"Accepted materials",18,white)
        if r.reagents then
            for i,tier in ipairs(G.reagentTiers) do
                line(488,346+i*37,195,tier[1])
                line(687,346+i*37,180,G.countLabel(tier[2],"ticket").." per item",mint)
            end
        else
            for i=0,#(r.rules or {}) do
                local m=rule(r,i)
                line(488,380+i*35,380,m.rate.." "..m.unit.." = 1 ticket")
            end
        end
        return
    end
    line(46,302,257,"Sender and attachment",lilac)
    line(488,302,187,"Ticket credit",lilac)
    if plain>1 then confirm("creditAll","Credit all "..plain,686,304,177,function() creditAll(r) end) end
    for j=1,5 do
        local index=offset+j
        local row=a.mail and a.mail[index]
        if row then
            local y=348+(j-1)*43
            rect(46,y-5,389,1,theme.border)
            rect(488,y-5,375,1,theme.border)
            label(46,y-4,390,20,row.sender,14,white)
            if row.reagent then
                label(46,y+16,390,20,row.count.." x "..row.unit,14,gold)
                local tier=row.creditedTier or row.tier
                local summary=tier and (tier.."  x "..(row.creditedRate or row.rate).."   /   "..G.countLabel(row.tickets,"ticket")) or "Check item tier"
                if row.duplicate and not row.done then summary="Possible prior credit. Check History." end
                label(488,y-3,188,39,row.blocked and row.reason or summary,12,row.blocked and theme.coral or muted,"LEFT",true)
            else
                label(46,y+16,390,20,row.count.." "..row.unit..(#row.stacks>1 and ("  ("..#row.stacks.." stacks)") or ""),14,gold)
                line(488,y,188,row.review and "Review required" or "Mail "..row.inbox,muted)
            end
            if row.done then
                line(686,y,177,"Credited",mint)
            elseif row.review then
                btn(686,y,177,row.blocked and "Why held?" or row.matched and "Check credit" or "Review",function()
                    a.reviewMail,a.reviewRate=index,nil; G.confirm=nil; G.render()
                end,row.matched and "quiet" or "active")
            else
                confirm("credit"..index,"Credit",686,y,177,function() creditMail(r,index) end)
            end
        end
    end
end

local function team(r)
    if r.offer then return G.transferPanel(r) end
    U.spread()
    head("Host & assistant",nil,393)
    U.seal(644,222,66)
    label(487,300,382,40,"Transfer hosting",21,gold,"CENTER")
    line(46,252,390,"Assistant • "..(r.assistant or "None"),gold)
    note(46,294,390,78,"Choose a trusted guildmate by full character name. They can add entries at the primary rate and extra tickets while both of you are online.")
    input(46,384,390,"assistant",r.assistant,90)
    confirm("assistant","Assign assistant",46,445,182,function()
        local n=G.identity(G.aux.assistant)
        if not n or n==G.me then return G.notice("Enter another player’s full name.") end
        r.assistant=n
        G.audit(r,"Assistant assigned • "..n)
        G.changed(r,"Assistant saved.")
    end)
    if r.assistant then
        btn(236,445,200,"Remove assistant",function()
            G.audit(r,"Assistant removed • "..r.assistant)
            r.assistant=nil
            G.changed(r,"Assistant removed.")
        end)
        note(487,348,382,93,"Offering pauses this board. You can withdraw until your assistant accepts. Acceptance closes this board and moves the entries to their draft.")
        confirm("transfer","Transfer to "..r.assistant,487,446,382,function()
            if not G.guild() or G.hasWork(r,G.form) then return G.notice("Connect and save your changes first.") end
            if #G.pendingNames(r)>0 then return G.notice("Resolve pending entries first.") end
            G.nextWindow(r)
            r.offer,r.paused=r.assistant,true
            G.audit(r,"Hosting offered to "..r.assistant)
            G.page,G.sub="Organize",nil
            G.changed(r,"Paused for acceptance. You can still withdraw the offer.")
        end)
    else
        label(487,346,382,78,"Assign an assistant before offering them the raffle.",15,muted,"CENTER",true)
    end
end

local function assist(r)
    U.spread()
    head("Record an entry",nil,390)
    line(46,256,388,"Host  "..r.host,gold)
    line(46,300,388,"Player")
    local fields={input(46,330,388,"donor","",90)}
    label(492,205,375,30,"Entry rules",20,gold)
    label(492,246,375,66,G.rateLabel(r),15,gold,"LEFT",true)
    note(492,324,375,95,"The host must be online. Verify the credit in History before submitting another entry. A change to the board can invalidate the request.")
    local function amount()
        if r.reagents then return G.reagentAmount(G.aux.reagentCounts) end
        return G.aux.units
    end
    if r.reagents then
        local total=label(492,448,375,58,"",15,mint,"LEFT",true)
        local function update()
            local n,err=amount()
            total:SetText(n and (G.countLabel(n,"ticket").." before bonuses. Count Scarce items only once.") or err)
        end
        G.reagentFields(G.aux,46,373,388,fields,update)
        update()
        line(46,453,190,"Extra tickets")
        fields[#fields+1]=input(248,452,186,"extra","0",6,true)
    else
        line(46,381,190,"Quantity received")
        line(248,381,186,"Extra tickets")
        fields[#fields+1]=input(46,411,190,"units","0",8,true)
        fields[#fields+1]=input(248,411,186,"extra","0",6,true)
    end
    G.cycleFields(fields)
    confirm("assist","Add entry",46,510,254,function()
        local n,err=amount()
        if not n then return G.notice(err) end
        G.assist(r,G.aux.donor,n,G.aux.extra)
    end)
end

-- Scan once on opening. Filtering and item-cache refreshes use the same snapshot.
local function scanBags(a)
    local C=C_Container
    local ids,counts,bound={},{},{}
    a.bagIDs,a.counts,a.bound=ids,counts,0
    if not C or not C.GetContainerNumSlots or not (C.GetContainerItemInfo or C.GetContainerItemID) then return end
    for bag=0,(NUM_BAG_SLOTS or 4) do
        for slot=1,C.GetContainerNumSlots(bag) do
            local info=C.GetContainerItemInfo and C.GetContainerItemInfo(bag,slot)
            local id=info and info.itemID or (not info and C.GetContainerItemID and C.GetContainerItemID(bag,slot))
            if id and info and info.isBound then
                bound[id]=true
            elseif id then
                if not counts[id] then ids[#ids+1]=id end
                counts[id]=(counts[id] or 0)+(info and info.stackCount or 0)
            end
        end
    end
    for id in pairs(bound) do
        if not counts[id] then a.bound=a.bound+1 end
    end
end

local function searchItems(y)
    local a=G.aux
    if not a.bagIDs then
        G.offsets.matches=1
        scanBags(a)
    end
    local edit=input(196,y,504,"query","",65)
    local function filter()
        G.offsets.matches=1
        G.render()
    end
    local function refresh()
        scanBags(a)
        filter()
    end
    edit.afterEdit,edit.chooseName=filter,refresh
    btn(712,y,160,"Find item",refresh,"active")
    local query=G.clean(a.query):lower()
    local exact=G.number(query,9999999)
    if exact and exact>0 then return {exact} end
    local matches={}
    for _,id in ipairs(a.bagIDs) do
        if query=="" or U.itemInfo(id):lower():find(query,1,true) then matches[#matches+1]=id end
    end
    return matches
end

local function prizes(r)
    box()
    U.spread(491)
    U.trail(46,205,420,{{"Prizes",function() tab("PrizeSetup") end}},"Reorder or duplicate prizes")
    if r.phase~="draft" or r.inherited then return note(46,254,420,75,"Prizes are fixed after opening. Copy this raffle to build your next prize list.") end
    local function ready()
        if G.form.editing or U.prizeChanged(r) then G.notice("Save or cancel the prize in Prizes first."); return false end
        return true
    end
    local function swap(i,k)
        if not ready() then return end
        r.bundles[i],r.bundles[k]=r.bundles[k],r.bundles[i]
        G.index,G.offsets.bundles=k,math.ceil(k/(G.expanded and 8 or 6))
        G.offsets.organize,G.offsets.prizes=math.ceil(k/5),math.ceil(k/5)
        G.changed(r,"Prize order saved.")
    end
    local offset=page("prizes",#r.bundles,5,758,249)
    line(46,247,420,#r.bundles==24 and "All 24 prize slots are in use." or "Draw all follows this order. Each copy gets a separate draw.",muted)
    for j=1,5 do
        local i=offset+j
        local b=r.bundles[i]
        if b then
            local y=281+(j-1)*56
            rect(46,y,420,1,U.theme.border,"BORDER")
            rect(512,y,360,1,U.theme.border,"BORDER")
            label(46,y,32,56,i,14,muted,"CENTER")
            U.prizeIcon(86,y+11,34,b)
            label(135,y,331,56,b.title,15,white)
            if i>1 then btn(512,y+12,87,"Up",function() swap(i,i-1) end) end
            if i<#r.bundles then btn(608,y+12,96,"Down",function() swap(i,i+1) end) end
            btn(716,y+12,156,"Duplicate",#r.bundles<24 and function()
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
                G.index,G.offsets.bundles=n,math.ceil(n/(G.expanded and 8 or 6))
                G.offsets.organize,G.offsets.prizes=math.ceil(n/5),math.ceil(n/5)
                G.changed(r,"Copy saved. Choose Edit in Prizes to rename it.")
            end or nil)
        end
    end
end
local function items(r)
    box()
    U.trail(46,205,490,{{"Editor",function() tab("PrizeSetup") end}},"Search bags")
    label(548,205,324,30,"Items stay in your bags.",13,muted,"RIGHT")
    label(46,250,142,32,"Item name or ID",14,white)
    local matches=searchItems(250)
    local hidden=G.aux.bound or 0
    if #matches==0 then
        label(46,368,826,37,"No matching items",19,white,"CENTER")
        return label(46,411,826,26,"Try a shorter name or enter an item ID."..(hidden>0 and ("  "..hidden.." soulbound hidden.") or ""),14,muted,"CENTER")
    end
    line(46,294,672,"Choose an item, then check the quantity in Prizes."..(hidden>0 and ("  "..hidden.." soulbound hidden.") or ""),muted)
    local offset=page("matches",#matches,5,758,295)
    for j=1,5 do
        local id=matches[offset+j]
        if id then
            local have=G.aux.counts and G.aux.counts[id] or 0
            local y=331+(j-1)*47
            U.icon(47,y+2,34,C_Item.GetItemIconByID(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local name,_,color=U.itemInfo(id)
            local row=button(46,y,826,38,name..(have>0 and ("  •  "..have.." in bags") or "").."  •  #"..id,function()
                if not G.form.single and (G.form.itemID or "")~="" then
                    tab("PrizeSetup")
                    return G.notice("Add or clear the current item ID before choosing another item.")
                end
                G.form.picking,G.form.itemID=true,tostring(id)
                tab("PrizeSetup")
                U.addItem(id)
            end,"nav")
            row.caption:ClearAllPoints()
            row.caption:SetPoint("LEFT",row,"LEFT",48,0)
            row.caption:SetPoint("RIGHT",row,"RIGHT",-12,0)
            row.caption:SetTextColor(U.rgb(color))
            row:SetScript("OnEnter",function(self)
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:"..id)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave",function() GameTooltip:Hide() end)
        end
    end
end
-- A handoff carries the ledger, a copy starts empty. Preview the actual
-- board on the facing page before the host confirms either operation.
local function draftPreview(r,carry)
    U.spread()
    U.seal(645,218,68)
    label(490,301,382,53,r.title,19,white,"CENTER",true)
    rect(490,370,382,1,theme.border)
    label(490,385,382,36,G.countLabel(#r.bundles,"prize"),17,gold,"CENTER")
    label(490,427,382,53,r.reagents and G.reagentRates or G.rateLabel(r),15,muted,"CENTER",true)
    label(490,498,382,43,carry and G.hostSummary(r) or "No players or credits",14,muted,"CENTER",true)
end

local function copy(r)
    draftPreview(r,false)
    head("Copy raffle",nil,390)
    note(46,260,389,100,"Start a private draft with the same prizes, material rates and winner rules. Players, credits, entries and delivery status start empty.")
    btn(46,374,254,"Create copy",function() G.cloneBoard(r,false) end,"gold")
end
function G.transferPanel(r)
    draftPreview(r,true)
    label(46,209,389,76,r.offer and "Hosting offered to "..r.offer or r.expired and "Offer withdrawn" or "Waiting for the original host",21,gold)
    if r.offer then
        note(46,294,389,119,"Entries are frozen. Your assistant can accept in More. After acceptance, this board closes and they open the new one. Withdraw to keep hosting. Ticket placement stays paused until you resume.")
        btn(46,442,181,"Resend offer",function() G.publish(r); G.notice("Offer queued.") end)
        confirm("withdraw","Withdraw offer",239,442,196,function()
            G.audit(r,"Offer withdrawn for "..r.offer)
            r.offer=nil
            G.changed(r,"Offer withdrawn. Review entries to resume entries.")
            G.tool("Review")
        end)
    else
        note(46,292,389,132,r.expired and "This copy cannot open. Discard it and return to the original board." or "Your copy is protected until the original host confirms the handoff. Retry if the host disconnected. If you discard this copy, return to the original board to recover it.")
        if not r.expired then btn(46,442,181,"Retry acceptance",function() G.retryTransfer(r) end,"gold") end
        confirm("discard","Discard draft",239,442,196,function() G.discardDraft(r) end)
    end
end

local function transfer(r)
    draftPreview(r,true)
    head("Accept hosting",nil,390)
    note(46,260,389,100,"Take over the raffle as a new draft with the same prize list, rates, players and placements. Open your board for everyone to join.")
    local current=G.inheritedDraft(G.key(r))
    if current then
        btn(46,374,254,"Open my board",function() G.go(G.key(current),"Organize") end,"gold")
    elseif G.db.openedTransfers and G.db.openedTransfers[G.key(r)] then
        line(46,378,389,"Transfer completed. This board is archived.",mint)
    else confirm("accept","Accept hosting",46,374,254,function() G.cloneBoard(r,true) end) end
end

local function breakdown(r)
    U.spread()
    head("Entry breakdown",nil,392)
    local p=r.people[G.person]
    if not p then return tab("Ledger") end
    local left,total,spent=G.balance(r,G.person)
    line(46,242,390,G.person,gold)
    label(488,205,380,30,"Ticket balance",20,gold)
    line(488,242,380,total.." earned   /   "..spent.." placed   /   "..left.." left",gold)
    for i=0,#(r.rules or {}) do
        local m=rule(r,i)
        local qty=i==0 and p.donated or (p.materials or {})[i] or 0
        local y=278+i*38
        line(46,y,382,qty.." "..m.unit)
        rect(46,y-3,382,1,theme.border)
        rect(488,y-3,380,1,theme.border)
        line(488,y,123,G.countLabel(math.floor(qty/m.rate),"ticket"),mint)
        if not r.reagents then label(615,y,253,36,qty%m.rate.." "..m.unit.." left over",13,muted,"RIGHT",true) end
    end
    line(46,512,371,p.extra.." extra tickets",lilac)
end
local public={Breakdown=breakdown,Rules=rules,History=history,Export=report}
local admin={Announce=announce,Setup=setup,Mail=mail,Review=review,Team=team,Draw=draw,Copy=copy,Prizes=prizes,BagSearch=items}
function G.desk(r)
    if G.page=="Tickets" then return tickets(r) end
    if G.page=="Results" then return results(r) end
    local s=G.sub
    if s=="Assist" and r.assistant==G.me and G.accepting(r) then return assist(r) end
    if s=="Transfer" and (r.handoff==G.me or r.offer==G.me) then return transfer(r) end
    if public[s] then return public[s](r) end
    if G.host(r) and (r.awaiting or r.offer) and s then return G.transferPanel(r) end
    if G.host(r) and admin[s] then
        if (s=="BagSearch" or s=="Prizes") and (r.phase~="draft" or r.inherited) then return tools(r) end
        if (s=="Review" or s=="Team") and r.phase~="open" then return tools(r) end
        if s=="Draw" and G.editable(r) then return tools(r) end
        if s=="Mail" and (not G.features.mailCredits or not G.editable(r)) then return tools(r) end
        return admin[s](r)
    end
    return tools(r)
end
