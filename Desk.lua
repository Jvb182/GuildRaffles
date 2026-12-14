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
    button(735,206,138,30,"Back to tools",function() tab("Tools") end)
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
    G.aux={}
    mode(t)
end
local function clearMoney()
    local f=G.form
    f.player,f.donated,f.extra,f.donor="","0","0",nil
end
local function rule(r,i) return i and i>0 and r.rules and r.rules[i] or r end
local function cycle(r,i) return ((i or 0)+1)%(1+#(r.rules or {})) end
function G.donationPanel(r)
    local f=G.form
    local material=rule(r,f.material)
    button(478,245,227,33,material.unit.."  /  "..material.rate.." per ticket",function()
        if not r.rules or #r.rules==0 then return G.tool("Setup") end
        f.material=cycle(r,f.material)
        if f.donor then
            local p=r.people[f.donor]
            if not p then clearMoney(); G.render(); return G.notice("Donor changed. Open Ledger again.") end
            f.donated=tostring(f.material==0 and p.donated or (p.materials or {})[f.material] or 0)
        end
        G.notice("Material changed. Check the units before saving.")
        G.render()
    end,"active")
    button(716,245,74,33,"History",function() G.tool("History") end)
    button(798,245,73,33,"Mail",function() G.tool("Mail") end)
end

function G.donateUI(r)
    local f=G.form
    if f.donor and (not r.people[f.donor] or (r.people[f.donor].creditRev or 0)~=f.creditRev) then
        return G.notice("This credit changed. Clear the form and choose Edit credit again.")
    end
    local ok,err,name=G.post(r,f.player,f.donated,f.extra,f.donor,f.material)
    if not ok then return G.notice(err) end
    local _,earned=G.balance(r,name)
    G.person=name
    clearMoney()
    local suffix=G.regional and not name:find(" ") and " • Host-managed until linked in Edit credit." or " • Undo in History."
    G.changed(r,G.short(name).." now has "..earned.." tickets"..suffix)
end

function G.helpPage()
    local settings=G.page=="Settings"
    button(26,83,116,32,"<  Raffles",function() G.go(nil) end)
    label(164,80,550,40,settings and "Character settings" or "Your first guild raffle",23,gold)
    btn(722,84,172,settings and "Guide" or "Settings",function() G.go(nil,settings and "Guide" or "Settings") end)
    if settings then
        local opts={
            {"mail","Mail preview","Allow manual scans of visible mail attachments. Nothing is collected or credited automatically."},
            {"mute","Raffle reminders","Show local notices when a host sends a last call for unused tickets.",true},
            {"hide","Minimap gift","Use /guilddraw settings to bring back the button.",true},
            {"offline","Guild sync","Turn off to stop sending and receiving boards. Private practice still works.",true},
            {"guide","Show guide on startup","Open these instructions when you launch GuildDraw from the minimap."}
        }
        for i,row in ipairs(opts) do
            local k,name,desc,inverse=unpack(row)
            local y=140+(i-1)*86
            rect(26,y,868,79,panel)
            label(44,y+5,625,25,name,16)
            note(44,y+31,648,45,desc)
            local on=not not G.prefs[k]
            if inverse then on=not on end
            btn(704,y+22,164,(k=="mail" and "Mail" or k=="mute" and "Reminders" or k=="hide" and "Gift" or k=="offline" and "Sync" or "Guide").." • "..toggle(on),function()
                if k=="offline" and not G.prefs.offline then
                    local hosted=G.db.boards[G.db.hosted]
                    if hosted and (hosted.phase=="open" or hosted.phase=="locked" or G.db.finalKey) then
                        return G.notice("Finish the current raffle or transfer hosting before going offline.")
                    end
                    if G.pending then return G.notice("Wait for your entry confirmation first.") end
                    G.resetNetwork()
                end
                G.prefs[k]=not G.prefs[k]
                if k=="hide" and G.minimapButton then G.minimapButton:SetShown(not G.prefs.hide) end
                if k=="offline" and not G.prefs.offline then G.publish() end
                G.notice(name.." updated for this character.")
                G.render()
            end,on and "gold" or "active")
        end
    else
        rect(26,144,425,422,panel); rect(466,144,428,422,panel)
        for i,s in ipairs({
            {"Place your tickets","Open your host’s raffle and check tickets left. If your name is missing from Ledger, ask the host to credit your full character name.",
             "Browse Bundles. Click an item to inspect it. Open Tickets to split your entries, then confirm them together.",
             "Wait for Entry confirmed. Check Ledger before the deadline. Results shows every winner and ticket.",
             "Try 42 tickets",G.demoStart},
            {"Run a raffle","Start with a private draft. Use Raffle settings for rates, then add prizes and record each donation once.",
             "Open entries. For a guest without GuildDraw, select their name in Ledger and choose Place entries.",
             "Review outstanding tickets before locking. Draw winners and mark deliveries in Results. Reuse prizes with Copy raffle.",
             "Practice from scratch",G.practice}
        }) do
            local x=i==1 and 46 or 486
            label(x,158,380,35,s[1],19,mint)
            for j=1,3 do
                label(x,202+(j-1)*93,25,78,j,18,gold)
                note(x+32,202+(j-1)*93,345,78,s[j+1])
            end
            btn(x,506,376,s[5],s[6],"active")
        end
    end
end

local function tickets(r)
    box()
    local name=G.actor(r)
    local p=r.people[name]
    label(46,205,456,30,G.proxy and "Placing for "..G.short(name) or "My tickets",20,gold)
    if G.proxy then btn(663,204,206,"Back to my entries",function() G.proxy=nil; G.render() end) end
    if not p or select(2,G.balance(r,name))==0 then
        note(66,296,750,90,"You have no tickets yet. Ask the host to check your donation and link the credit to "..G.short(name)..".")
        btn(68,412,180,"Check ledger",function() tab("Ledger") end)
        return
    end
    local seq=p.seq
    local enabled=G.accepting(r) and not G.pending
    local first=page("plan",#r.bundles,6,755,245)
    line(46,243,295,"BUNDLE",lilac)
    line(359,243,110,"CONFIRMED",lilac)
    line(502,243,160,"NEW TOTAL",lilac)
    local summary=label(46,526,434,34,"",15,mint)
    local function update()
        local _,left=G.plan(r,name)
        summary:SetText(not enabled and (G.pending and "Waiting for host approval…" or "Entries are closed or paused.") or
            (not left and "Enter whole numbers." or left<0 and ("Remove "..(-left).." tickets to continue.") or (left.." tickets left after changes")))
    end
    update()
    for j=1,6 do
        local i=first+j
        local b=r.bundles[i]
        if b then
            local y=276+(j-1)*40
            button(46,y,290,32,b.title,function() U.showBundle(i) end)
            line(363,y,112,p.bids[i] or 0)
            if enabled then
                local k=name..":"..i
                local f=field(505,y,105,k,p.bids[i] or 0,6,true,G.amounts)
                f.afterEdit=update
                button(626,y,90,32,"Rest",function()
                    local a,left=G.plan(r,name)
                    if a then G.amounts[k]=tostring(math.max(0,left+a[i])); G.render() end
                end)
                button(728,y,74,32,"Clear",function() G.amounts[k]="0"; G.render() end)
            else line(509,y,150,p.bids[i] or 0,muted) end
        end
    end
    if enabled then
        btn(504,526,135,"Reset edits",function() G.amounts={}; G.render() end)
        btn(651,526,218,"Confirm all entries",function() G.savePlan(r,name,seq) end,"gold")
    end
end

local function tools(r)
    local list={}
    local function add(k,t) list[#list+1]={k,t} end
    if G.host(r) then
        add("Setup","Raffle settings")
        if G.editable(r) then
            add("Donors","Donor tools")
            add("Mail","Import mail")
            if r.phase=="draft" and not r.inherited then add("Prizes","Manage prizes") end
        end
        if r.phase=="open" then add("Review","Review entries"); if r.id~="demo" then add("Team","Host & assistant") end end
        if r.phase=="locked" or r.phase=="done" then add("Draw","Draw controls") end
        if r.id~="demo" then add("Copy","Copy raffle") end
    elseif r.assistant==G.me and r.phase=="open" then add("Assist","Credit a donor") end
    if r.handoff==G.me then add("Transfer","Accept hosting") end
    add("History","History & undo")
    add("Export","Copy report")
    add("Rules","Rules & rates")
    add("Help","Guide & settings")
    label(28,198,836,38,"Raffle tools",22,gold)
    for i,v in ipairs(list) do
        btn(29+((i-1)%3)*293,248+math.floor((i-1)/3)*65,276,v[2],function() G.tool(v[1]) end,"active")
    end
    note(30,508,825,52,"Follow the raffle from draft to delivery. Host actions are recorded in History. Use Copy report for a shareable text summary.")
end

local function setup(r)
    head("Raffle settings")
    local a=G.aux
    local editable=r.phase=="draft" and not r.inherited
    local i=a.material or 0
    local src=rule(r,i)
    local function pick(n)
        a.material=n; a.unit=nil; a.rate=nil
        G.render()
    end
    if editable then
        line(46,248,365,"Raffle name")
        input(46,278,360,"title",r.title,58)
        line(46,315,205,"Material "..(i+1))
        line(300,315,106,"Per ticket")
        input(46,345,243,"unit",i>#(r.rules or {}) and "" or src.unit,32)
        input(300,345,106,"rate",src.rate,6,true)
        btn(46,390,170,"Next material",function() pick(cycle(r,i)) end)
        btn(226,390,180,"Add rate",function() pick(#(r.rules or {})+1) end)
        note(46,431,368,56,"Save each rate before switching materials. Changing a rate recalculates everyone’s tickets.")
        btn(46,514,170,"Save settings",function()
            local ok,err=G.settings(r,a.title,a.unit,a.rate,i)
            if not ok then return G.notice(err) end
            G.audit(r,"Rules saved • "..a.unit.." / "..a.rate)
            G.changed(r,"Saved settings and recalculated ticket balances.")
        end,"gold")
        btn(226,514,180,r.unique and "One win each" or "Repeat wins",function()
            r.unique=not r.unique or nil
            G.changed(r,r.unique and "Prior winners will be excluded." or "Repeat winners allowed.")
        end,"active")
    else
        note(46,252,355,70,"Names, rates and repeat-win rules are fixed after opening.")
        btn(46,345,288,"See rules and rates",function() G.tool("Rules") end)
    end
    label(461,248,390,30,"Schedule",18,mint)
    note(461,284,398,60,"Times are in minutes from now. Stay online. The cutoff pauses bidding for review.")
    if editable then
        line(461,350,230,"Open in (0 for manual)")
        input(754,348,104,"start","0",5,true)
    end
    if G.editable(r) and r.id~="demo" then
        line(461,392,280,"Duration (0 for no deadline)")
        input(754,390,104,"minutes",r.minutes or 0,5,true)
        local text=r.startAt and ("Opens in "..math.max(0,math.ceil((r.startAt-GetServerTime())/60)).." min") or G.status(r)
        line(461,435,398,text.."  •  "..(r.minutes or 0).." min duration",gold)
        confirm("timer","Set schedule",460,512,180,function()
            local start,duration=G.number(a.start or "0"),G.number(a.minutes)
            if not start or not duration then return G.notice("Enter minutes or zero.") end
            if start>0 and (#r.bundles==0 or G.hasWork(r,G.form)) then return G.notice("Finish your prizes and credits before scheduling.") end
            r.startAt=start>0 and GetServerTime()+start*60 or nil
            r.minutes=duration>0 and duration or nil
            if not editable then r.deadline=r.minutes and GetServerTime()+duration*60 or nil end
            G.audit(r,"Schedule updated • duration "..duration.." min")
            G.changed(r,"Schedule saved. The host must be online.")
        end)
    end
end

local function review(r)
    head("Review before locking",450)
    if r.id~="demo" then btn(545,205,170,"Check sync",function() G.checkSync(r) end,"active") end
    local names=G.names(r)
    local unspent,total,empty=0,0,0
    for _,n in ipairs(names) do
        local left,_,used=G.balance(r,n)
        unspent,total=unspent+left,total+used
    end
    for i in ipairs(r.bundles) do if select(2,G.entries(r,i))==0 then empty=empty+1 end end
    table.sort(names,function(a,b)
        local x,y=G.balance(r,a),G.balance(r,b)
        if x==y then return a<b end
        return x>y
    end)
    line(46,242,664,total.." placed   /   "..unspent.." left   /   "..empty.." empty prizes   /   rev "..r.rev,gold)
    local offset=page("review",#names,6,752,241)
    for j=1,6 do
        local n=names[offset+j]
        if n then
            local y=274+(j-1)*32
            local left,_,used=G.balance(r,n)
            local peer=G.peers[n]
            local state=n==G.me and "Host" or "No receipt"
            if peer and peer.id==r.id and r.id~="demo" then
                state="v"..G.version.."  /  "..peer.state.." rev "..peer.rev.."  /  "..math.floor(GetTime()-peer.time).."s ago"
            end
            line(46,y,216,n)
            line(272,y,183,used.." placed • "..left.." left",left>0 and gold or mint)
            line(468,y,393,state,muted)
        end
    end
    note(46,470,816,43,"Receipts show the last check-in. Pause first and let players verify their bids. Only confirmed tickets count when you lock.")
    btn(46,524,156,r.paused and "Resume" or "Pause",function()
        r.paused=not r.paused or nil
        if not r.paused and r.deadline and r.deadline<=GetServerTime() then r.deadline=nil end
        G.audit(r,r.paused and "Entries paused" or "Entries resumed")
        G.changed(r,"Bidding "..(r.paused and "paused." or "resumed."))
    end)
    confirm("remind","Remind players",216,524,187,function()
        r.reminder=(r.reminder or 0)+1
        G.audit(r,"Reminder for players with unused tickets")
        G.changed(r,r.id=="demo" and "Practice only. No reminder sent." or "Reminder included in the next sync.")
    end)
    confirm("cancelAll","Cancel raffle",418,524,177,function()
        r.phase="cancelled"
        G.audit(r,"Cancelled by "..r.host.." with "..total.." tickets placed")
        G.page,G.sub="Results",nil
        G.changed(r,"Cancelled. The final ledger is retained.")
    end)
    confirm("lock","Lock entries",611,524,255,function()
        if G.hasWork(r,G.form) then return G.notice("Finish saving in Organize first.") end
        if r.id~="demo" and not G.guild() then return G.notice(G.guildUnavailable()) end
        local ok,err=G.advance(r)
        if not ok then return G.notice(err) end
        G.page,G.index,G.sub,G.form,G.offsets="Bundles",1,nil,{},{}
        G.audit(r,"Locked • "..total.." placed • "..unspent.." unused")
        G.changed(r,"Entries locked. Draw individually or use Tools > Draw controls.")
    end)
end

local function results(r)
    box()
    label(46,202,432,33,"Winners & delivery",21,gold)
    if G.host(r) and (r.phase=="locked" or r.phase=="done") then
        btn(506,202,218,"Draw controls",function() G.tool("Draw") end,"active")
    end
    local offset=page("winners",#r.bundles,6,752,207)
    for j=1,6 do
        local i=offset+j
        local b=r.bundles[i]
        if b then
            local y=250+(j-1)*44
            local winner=G.winner(r,i)
            local _,n=G.entries(r,i)
            btn(46,y,255,b.title,function() U.showBundle(i) end)
            line(316,y,212,winner or (r.phase=="cancelled" and G.status(r) or n==0 and "No eligible tickets" or "Awaiting draw"),winner and gold or muted)
            if winner then
                line(537,y,146,(b.manual and "Manual " or "#")..b.roll.."/"..n)
                if G.host(r) then
                    btn(690,y,178,b.delivered and "Delivered • undo" or "Mark delivered",function()
                        b.delivered=not b.delivered or nil
                        G.audit(r,"#"..i.." • "..winner..(b.delivered and " received prize" or " delivery reopened"))
                        G.changed(r,"Delivery status updated.")
                    end,b.delivered and "active" or nil)
                else line(690,y,178,b.delivered and "Delivered" or "To deliver",mint) end
            end
        end
    end
    note(46,517,818,48,"Click a prize to check the public ticket ranges. Delivery is tracked here. Trade or mail the items yourself.")
end

local function draw(r)
    head("Draw controls")
    note(46,245,820,49,"Draw all rolls each eligible prize in order. Stop after the current roll at any time. A redraw records the original result in History.")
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
    btn(523,357,154,"Next prize",function() G.index=i%#r.bundles+1; G.confirm=nil; G.render() end)
    if b.roll then confirm("redraw"..i,"Reset result",691,357,178,function() G.redraw(r,i) end)
    else btn(691,357,178,"Draw winner",function() G.draw(r,i) end) end
    local req=G.late
    if req and req.board==r and not G.rolling then
        note(46,413,765,53,"Missed roll for prize #"..req.index..". Check your system chat. Enter the witnessed roll (1–"..req.total.."). This result will be labeled Manual.")
        input(46,488,180,"manual","",6,true)
        confirm("recover","Record manual roll",244,488,248,function()
            local value=G.number(G.aux.manual,req.total)
            if req~=G.late or G.rolling or not value or value<1 then return G.notice("Check the pending roll and number.") end
            G.applyRoll(r,req.index,value,true)
        end)
    else
        note(46,427,751,92,"Reopen only before the first winner. A delivered prize can’t be redrawn. With one win per player, only the latest draw can be reset. Group with observers to witness the original WoW roll.")
    end
end

local function history(r)
    head("History")
    local list=r.history or {}
    local offset=page("log",#list,5,751,246)
    line(46,244,660,G.host(r) and "Newest first • up to 400 records" or "Newest first • latest 16 shared records",muted)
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
        confirm("undo","Undo credit",46,524,197,function() clearMoney(); G.undoCredit(r) end)
    elseif #list==0 then line(46,312,700,"No changes recorded yet.",muted) end
end
local function rules(r)
    head("Rules & rates")
    for i=0,#(r.rules or {}) do
        local m=rule(r,i)
        line(46,258+i*43,403,m.rate.." "..m.unit.." per ticket",i==0 and gold or white)
    end
    note(472,256,386,100,"Leftover units carry over within each material. Extra tickets are added separately. An asterisk marks bids the host placed on someone’s behalf.")
    note(472,366,386,87,r.unique and "One win per player. Earlier winners drop out of later draws. Remaining tickets are renumbered." or "Repeat winners allowed. Each prize has its own independent draw.")
    note(472,456,386,92,"Each eligible ticket gets one number. Check the winning number in Results against the ranges under Bundles.")
end

local function report(r)
    head("Copy report")
    note(46,250,782,62,"Select the report below and press Ctrl+C. Paste it into a document to share with people who don’t use GuildDraw. Nothing is sent automatically.")
    local content=G.export(r):gsub("\n","   /   ")
    G.aux.report=content
    local ed=input(46,335,818,"report",content,#content+1)
    btn(46,393,193,"Select report",function() ed:SetText(content); ed:SetFocus(); ed:HighlightText() end,"gold")
    note(46,458,795,76,"The report includes names, credits, entries and results. Check the audience before sharing.")
end


local function donors(r)
    head("Donor tools")
    local name=G.person
    btn(46,259,215,"Choose in Ledger",function() tab("Ledger") end)
    if not name or not r.people[name] then return note(46,324,730,65,"Search in Ledger and click the donor you want to correct. Come back here to merge or remove the selected donor.") end
    line(280,261,580,"Selected donor • "..name,gold)
    note(46,310,793,61,"To correct a name use Edit credit in Ledger. To combine two records, enter the existing donor who should receive all units, extra tickets and bids.")
    input(46,394,366,"target","",90)
    local function change(target)
        local ok,err=G.combine(r,name,target)
        if not ok then return G.notice(err) end
        G.person=G.ledgerName(target)
        clearMoney()
        G.changed(r,"Donor updated. See History to undo.")
    end
    confirm("merge","Merge into donor",428,394,235,function() change(G.aux.target) end)
    confirm("removeCredit","Remove donor",46,488,206,function() change() end)
    note(270,479,542,55,"Withdraw their tickets first. Removal deletes all credits for this player in this raffle.")
end

local function mail(r)
    head("Mail preview")
    local a=G.aux
    btn(703,247,161,"Settings",function() G.go(nil,"Settings") end)
    if not G.prefs.mail or r.id=="demo" then
        return note(46,253,635,78,r.id=="demo" and "Private practice never accesses mail." or "Mail preview is off. Turn it on in character settings to scan manually. Nothing is collected or credited automatically.")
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
    line(189,249,370,a.mail and (#a.mail.." matching attachments") or "Open the mailbox, then scan.")
    local offset=page("attachments",#(a.mail or {}),5,570,250)
    note(46,286,817,55,"Match by exact item name. Similar stacks can look alike after mail changes. Check History first. This credits tickets only and leaves mail untouched.")
    for j=1,5 do
        local row=a.mail and a.mail[offset+j]
        if row then
            local y=348+(j-1)*43
            line(46,y,233,row.sender)
            line(290,y,375,row.unit.." × "..row.count,gold)
            if r.imported and r.imported[row.key] then line(688,y,171,"Credited",mint)
            else
                confirm("credit"..row.key,"Credit",686,y,177,function()
                    for _,fresh in ipairs(scan()) do
                        if fresh.key==row.key and fresh.rule==row.rule then
                            local ok,err,name=G.post(r,row.sender,row.count,0,nil,row.rule,row.key)
                            if not ok then return G.notice(err) end
                            return G.changed(r,"Credited "..name..". Attachment left in the mailbox.")
                        end
                    end
                    G.notice("Mail changed. Review the preview again.")
                end)
            end
        end
    end
end

local function team(r)
    head("Host & assistant")
    if r.id=="demo" then return note(46,250,758,74,"Practice is private. Use Ledger > Play as to rehearse both sides.") end
    line(46,252,784,"Assistant • "..(r.assistant or "None"),gold)
    note(46,294,783,67,"Choose a trusted guildmate by full character name. They can add donations at the primary rate and extra tickets while both of you are online.")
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
        note(46,432,778,59,"Transfer closes this board permanently. Your assistant must accept in Tools and open a new board with the same prizes, credits and bids. Everyone switches to that board.")
        confirm("transfer","Transfer to "..r.assistant,46,511,485,function()
            if not G.guild() or G.hasWork(r,G.form) then return G.notice("Connect and save your changes first.") end
            r.handoff,r.phase=r.assistant,"cancelled"
            G.page,G.sub="Results",nil
            G.audit(r,"Transferred to "..r.handoff)
            G.changed(r,"Transfer sent. Check the new board before placing tickets.")
        end)
    end
end

local function assist(r)
    head("Credit a donor")
    line(46,256,785,"Host "..r.host.." • "..r.rate.." "..r.unit.." per ticket",gold)
    line(46,319,303,"Donor")
    line(380,319,191,"Units to add")
    line(594,319,217,"Extra tickets")
    input(46,350,313,"donor","",90)
    input(380,350,191,"units","0",8,true)
    input(594,350,217,"extra","0",6,true)
    note(46,397,754,67,"The host must be online. Verify the credit in History before submitting another donation. A change to the board can invalidate the request.")
    confirm("assist","Add donation",46,494,254,function()
        G.assist(r,G.aux.donor,G.aux.units,G.aux.extra)
    end)
end

local function prizes(r)
    head("Manage prizes")
    if r.phase~="draft" or r.inherited then return note(46,254,718,75,"Prizes are fixed after opening. Copy this raffle to build your next prize list.") end
    local a=G.aux
    local function ready()
        if G.form.editing or U.prizeChanged(r) then G.notice("Save or cancel the bundle in Organize first."); return false end
        return true
    end
    local function swap(i,k)
        if not ready() then return end
        r.bundles[i],r.bundles[k]=r.bundles[k],r.bundles[i]
        G.index,G.offsets.bundles=k,math.ceil(k/6)
        G.changed(r,"Bundle order saved.")
    end
    local offset=page("prizes",#r.bundles,5,752,247)
    line(46,244,674,"Reorder or duplicate saved bundles. Edit their names under Bundles.",muted)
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
                local title=b.title.." ("..n..")"
                if #title>45 then title="Copy of prize "..i.." ("..n..")" end
                local ok,err=G.bundle(r,n,title,b.category,b.contents,G.copy(b.items))
                if not ok then return G.notice(err) end
                G.index,G.offsets.bundles=n,math.ceil(n/6)
                G.changed(r,"Copy saved. Open Bundles > Edit to rename.")
            end)
        end
    end
    line(46,482,797,"Find items by name in your bags, or look up a known item ID.",muted)
    input(46,516,402,"query","",65)
    btn(469,516,189,"Find item",function()
        local ids,seen={},{}
        local query=G.clean(a.query):lower()
        local id=G.number(query,9999999)
        if id and id>0 then ids[1]=id
        elseif C_Container and C_Container.GetContainerNumSlots and C_Container.GetContainerItemID then
            for bag=0,(NUM_BAG_SLOTS or 4) do
                for slot=1,C_Container.GetContainerNumSlots(bag) do
                    local v=C_Container.GetContainerItemID(bag,slot)
                    if v and not seen[v] and U.itemInfo(v):lower():find(query,1,true) then ids[#ids+1]=v; seen[v]=true end
                end
            end
        end
        if #ids==0 then return G.notice("No cached match. Try an item ID or drag the item into Add items.") end
        a.matches=ids; G.offsets.matches=1; mode("Items")
    end,"active")
end
local function items(r)
    head("Add to current bundle")
    btn(46,242,171,"Search again",function() mode("Prizes") end)
    line(231,246,456,"Choose an item, then set the total in Organize.",muted)
    local offset=page("matches",#G.aux.matches,6,750,246)
    for j=1,6 do
        local id=G.aux.matches[offset+j]
        if id then
            btn(46,287+(j-1)*45,810,U.itemInfo(id).."  •  #"..id,function()
                G.form.picking,G.form.itemID=true,tostring(id)
                tab("Organize")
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
local function transfer(r)
    head("Accept hosting")
    note(46,260,746,90,"Take over the raffle as a new draft with the same prize list, rates, players and bids. Open your board for everyone to join.")
    if G.db.accepted and G.db.accepted[G.key(r)] then
        line(46,378,760,"Already accepted. Open your board from Raffles.",mint)
    else confirm("accept","Accept hosting",46,374,254,function() G.cloneBoard(r,true) end) end
end

local function breakdown(r)
    head("Donation breakdown")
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
        line(699,y,169,qty%m.rate.." carried",muted)
    end
    line(46,512,371,p.extra.." extra tickets",lilac)
    btn(678,513,184,"Back to ledger",function() tab("Ledger") end)
end
local public={Breakdown=breakdown,Rules=rules,History=history,Export=report}
local admin={Setup=setup,Donors=donors,Mail=mail,Review=review,Team=team,Draw=draw,Copy=copy,Prizes=prizes,Items=items}
function G.desk(r)
    if G.page=="Tickets" then return tickets(r) end
    if G.page=="Results" then return results(r) end
    local s=G.sub
    if s=="Help" then
        head("Guide & settings")
        btn(46,271,243,"Guide",function() G.go(nil,"Guide") end)
        btn(309,271,243,"Settings",function() G.go(nil,"Settings") end)
        return
    end
    if s=="Assist" and r.assistant==G.me and r.phase=="open" then return assist(r) end
    if s=="Transfer" and r.handoff==G.me then return transfer(r) end
    if public[s] then return public[s](r) end
    if G.host(r) and admin[s] then
        if (s=="Review" or s=="Team") and r.phase~="open" then return tools(r) end
        if s=="Draw" and G.editable(r) then return tools(r) end
        if (s=="Mail" or s=="Donors") and not G.editable(r) then return tools(r) end
        return admin[s](r)
    end
    return tools(r)
end
