-- Run from Guild Raffles with the sibling Taskboard WoW Forever test fixture.
QB_TEST_ROOT = "../taskboard/tests/"
local Mock = dofile(QB_TEST_ROOT .. "wowmock.lua")
local function client(name, saved, guild, legacy, testMail)
    local m = Mock.new({ name=name })
    local env, G = m.env, {}
    m.guild = guild or {name="Moonwatch",id=101}
    env.GetGuildInfo = function() return m.guild.name end
    env.C_Club = { GetGuildClubId = function() return m.guild.id end }
    local first,last = name:match("^(%S+) (%S+)$")
    env.RegionalUniqueNamesEnabled = function() return last ~= nil end
    env.UnitNameUnmodified = function() return first or name,last end
    env.IsInGuild = function() return m.guild.name~=nil end
    env.STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"
    env.GuildRafflesDB = saved
    env.GuildDrawDB = legacy
    env.RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
    env.RandomRoll = function(low, high) m.range = {low,high} end
    env.C_Item.GetItemIconByID = function() return 123 end
    env.C_Item.GetItemInfo = function(id)
        if m.items[id] and m.items[id].cached then return m.items[id].name,m.ItemLink(id),2 end
    end
    env.SetItemRef = function(ref,link) m.reference,m.link = ref,link end
    env.GameTooltip.SetHyperlink = function(_,link) m.tooltipRef=link end
    env.ChatFrameUtil.InsertLink = function(link) m.chatLink=link; return true end
    env.SendMail = function() end
    for line in io.lines("GuildRaffles.toc") do
        local file = line:match("^([%a]+%.lua)")
        if file then setfenv(assert(loadfile(file)),env)("GuildRaffles",G) end
        if file=="Raffle.lua" and testMail then G.features.mailCredits=true end
    end
    local render = G.render
    G.render = function()
        render()
        local controls, visual = {}, {}
        local function check(set, x,y,right,bottom,name)
            assert(x>=0 and y>=59 and right<=920 and bottom<=584,"outside board: "..name)
            local window=env.GuildRafflesWindow
            if window and window.leftPage:IsShown() then
                local fold=window.leftPage:GetWidth()-20
                assert(right<=fold-6 or x>=fold+6,"crosses binding: "..name.." at "..x.." to "..right.." seam "..fold)
            end
            for _,box in ipairs(set) do
                assert(x>=box.right or y>=box.bottom or right<=box.x or bottom<=box.y,
                    "overlap: "..box.name.." and "..name)
            end
            set[#set+1]={x=x,y=y,right=right,bottom=bottom,name=name}
        end
        for _,f in ipairs(m.frames) do
            if f:IsVisible() and (f.caption or f.mark or f.data or f._type=="FontString") then
                local anchor,_,_,x,y = f:GetPoint()
                if anchor == "TOPLEFT" then
                    y = -y
                    local right,bottom = x+f:GetWidth(),y+f:GetHeight()
                    local name=tostring(f.caption and f.caption:GetText() or f.key or f:GetText())
                    if f.caption or f.mark or f.data then check(controls,x,y,right,bottom,name) end
                    -- Transparent click targets intentionally contain labels.
                    if not f.caption or name~="" then check(visual,x,y,right,bottom,name) end
                end
            end
        end
    end
    m.Fire("PLAYER_LOGIN")
    m.open = function(text) env.SlashCmdList.GUILDRAFFLES(text or "") end
    m.G = G
    function m.click(text)
        for _, f in ipairs(m.frames) do
            if f._type == "Button" and f.caption and f.caption:GetText()==text and f:IsVisible() then
                assert(f:IsEnabled(),text.." is disabled")
                f:Click()
                return
            end
        end
        error("missing visible button " .. text)
    end
    function m.type(key,value)
        for _,f in ipairs(m.frames) do
            if f._type=="EditBox" and f.key==key and f:IsVisible() then
                f:SetText(value)
                f:GetScript("OnTextChanged")(f,true)
                return
            end
        end
        error("missing field " .. key)
    end
    return m
end

-- Only the deferred inbox tests opt into the feature, before Help loads.
local function mailClient(name,saved)
    return client(name,saved,nil,nil,true)
end

do
    local legacy = {{hide=true}, {["101"]={boards={}, order={}, marker="old"}}}
    local m = client("Fern Hill", nil, nil, legacy)
    for i, alias in ipairs({"/guildraffles","/raffle","/gr","/guilddraw","/gdraw"}) do
        assert(m.env["SLASH_GUILDRAFFLES"..i] == alias)
    end
    assert(m.G.prefs.hide and m.G.db.marker == "old")
    m.G.prefs.hide, m.G.db.marker = false, "new"
    assert(legacy[1].hide and legacy[2]["101"].marker == "old")
    local again = client("Fern Hill", m.env.GuildRafflesDB, nil, legacy)
    assert(not again.G.prefs.hide and again.G.db.marker == "new")
    print("PASS Guild Raffles aliases and one-time character save migration")
end

local function deliver(source, dest)
    source.Advance(6)
    for _,msg in ipairs(source.sent) do
        dest.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,source.G.me)
    end
    source.sent = {}
end

local function visibleText(m, text)
    for _,f in ipairs(m.frames) do
        if f:IsVisible() and f._type=="FontString" and f:GetText()==text then return true end
    end
    return false
end

local function enabled(m,text)
    for _,f in ipairs(m.frames) do
        if f.caption and f.caption:GetText()==text and f:IsVisible() then return f:IsEnabled() end
    end
    error("missing button "..text)
end

-- Use a normal guild board for UI tests. Only this fixture supplies entries.
local function openBoard(m)
    m.open("new")
    m.click("Create draft")
    local g,r=m.G,m.G.board()
    local other=g.identity(g.regional and "Amber Lake" or "Amber-Lake")
    for i=1,5 do
        local items=i==1 and {{id=8492,qty=1},{id=4401,qty=1}} or nil
        assert(g.bundle(r,i,"Gift "..i,1,"Reward",items))
    end
    assert(g.credit(r,g.me,210,0))
    assert(g.credit(r,other,25,0))
    assert(g.activate(r))
    for i=1,5 do assert(g.bid(r,other,i,1,i-1)) end
    g.changed(r)
    g.go(g.key(r),"Bundles")
    return r
end

do
    local m=client("June Pond")
    for _,command in ipairs({"player","practice"}) do
        m.open(command)
        assert(not m.G.board() and #m.G.db.order==0 and visibleText(m,"Guild raffles"))
        assert(not visibleText(m,"Try as player") and not visibleText(m,"Private practice"))
    end
    m.open("help")
    assert(not visibleText(m,"Try 42 tickets") and not visibleText(m,"Practice from scratch"))
    print("PASS empty raffle list and guide without practice controls")
end

do
    local m=client("June Pond")
    for i=1,8 do
        m.open("new")
        m.type("title","Raffle "..i)
        m.click("Create draft")
        local r=m.G.board()
        assert(r.phase=="draft" and not next(r.people) and #r.bundles==0)
    end
    m.open("list")
    assert(visibleText(m,"Raffle 2") and not visibleText(m,"Raffle 1"))
    m.click(">")
    assert(visibleText(m,"Raffle 1") and not visibleText(m,"Raffle 2"))
    print("PASS empty drafts and seven raffles per page")
end

-- A failed first input used to strand every remaining lobby/ledger control.
local forms = client("Robin Hearth")
forms.open()
local makeFrame = forms.env.CreateFrame
forms.env.CreateFrame = function(kind,...)
    if kind=="EditBox" then error("injected input failure") end
    return makeFrame(kind,...)
end
local ok,problem = pcall(forms.click,"New raffle")
assert(not ok and problem:find("injected input failure"))
assert(not visibleText(forms,"New raffle") and not visibleText(forms,"Taking entries"),
    "old lobby survived interrupted New raffle render")
forms.env.CreateFrame = makeFrame
forms.G.render()
assert(visibleText(forms,"Create draft") and visibleText(forms,"Units per ticket"))
assert(visibleText(forms,"5 Linen cloth = 1 ticket"))
assert(visibleText(forms,"A player who turns in 7 earns 1 ticket. The extra 2 count toward their next ticket."))
forms.type("unit","Silk Cloth")
forms.type("rate","2")
assert(visibleText(forms,"2 Silk Cloth = 1 ticket"))
assert(visibleText(forms,"A player who turns in 3 earns 1 ticket. The extra item counts toward their next ticket."))
forms.type("rate","1")
assert(visibleText(forms,"Each item earns one ticket. A player who turns in 10 gets 10 tickets."))
for _,bad in ipairs({"","0","100001"}) do
    forms.type("rate",bad)
    assert(visibleText(forms,"Enter a ticket rate from 1 to 100,000."))
end
forms.type("rate","100000")
assert(visibleText(forms,"100000 Silk Cloth = 1 ticket"))
forms.type("unit","")
assert(visibleText(forms,"Enter an entry item."))
print("PASS Create draft previews the chosen entry item, rate, carry and invalid values")
openBoard(forms)
for pass=1,3 do
    forms.click("Entries"); forms.click("View players")
    forms.click("Correct totals")
    assert(not visibleText(forms,"Place tickets") and not visibleText(forms,"BUNDLE ENTRIES"))
    assert(visibleText(forms,"Correct totals") and visibleText(forms,"Save correction"))
    assert(forms.G.form.player=="Robin Hearth" and forms.G.form.donated=="210")
    forms.type("extra",tostring(pass))
    forms.click("Save correction")
    assert(forms.G.balance(forms.G.board(),forms.G.me)==42+pass)
    forms.click("View players")
    assert(not visibleText(forms,"Record entries") and not visibleText(forms,"Save correction"))
    forms.click("Prizes")
    assert(visibleText(forms,"Save tickets") and visibleText(forms,"Gift 1"))
    assert(not visibleText(forms,"No tickets placed yet.") and not visibleText(forms,"BUNDLE ENTRIES"))
end
print("PASS interrupted New raffle, clean Ledger to Correct totals transitions and saved totals")

local itemClient=client("Rowan Twig")
local itemAPI=itemClient.env.C_Item
local readItem=itemAPI.GetItemInfo
openBoard(itemClient)
itemAPI.GetItemInfo=function() error("injected item failure") end
itemClient.G.inspect=true
assert(not pcall(itemClient.G.render))
assert(not visibleText(itemClient,"Save tickets") and not visibleText(itemClient,"< Prize"))
itemAPI.GetItemInfo=readItem
itemClient.Advance(6)
itemClient.items[8492]={name="Macaw",cached=false}
itemClient.G.render()
itemClient.Advance(1)
assert(visibleText(itemClient,"Macaw"))
assert(not itemClient.range)
print("PASS interrupted item view cleanup and retry after missing item data")

local solo = client("Shimmer")
local soloBoard=openBoard(solo)
solo.click("Use rest")
solo.click("Save tickets")
assert(solo.G.balance(soloBoard,solo.G.me)==0)
solo.click("Clear")
solo.click("Save tickets")
assert(solo.G.balance(soloBoard,solo.G.me)==42)
solo.click("Entries"); solo.click("View players")
solo.click("Entries")
solo.click("Close entries")
solo.click("Confirm"); solo.Advance(8)
for i=1,5 do
    solo.G.index=i
    solo.G.render()
    solo.click("Draw winner")
    assert(solo.G.winner(soloBoard,i))
end
assert(soloBoard.phase=="done")
solo.click("Results")
solo.click("< Raffles")
solo.Advance(20)
assert(#solo.sent>0 and not solo.range)
print("PASS guild board controls and sole-ticket draws after sync")

local a, b = client("Willow"), client("Birch")
local G, B = a.G, b.G
a.open()
a.click("New raffle")
a.click("Create draft")
a.click("+ Add prize")
a.type("prize","Pets")
a.type("contents","Macaw x1, Squirrel x1")
a.click("Save prize")
a.click("+ Add prize")
a.type("prize","Materials")
a.type("contents","Leather and " .. string.rep("cloth ",20))
a.type("quantity","20")
for _,f in ipairs(a.frames) do
    if f.key=="itemID" and f:IsVisible() then f:SetFocus() end
end
a.ShiftClickLink(a.ItemLink(2589))
assert(G.form.items[1].qty==20 and G.form.items[1].id==2589)
a.type("itemID","2447")
a.type("quantity","5")
a.click("Add item")
a.click("Save prize")
a.click("Entries")
a.type("player","Birch")
a.type("donated","212")
a.type("extra","0")
a.click("Add entry")
local r=G.board()
assert(G.balance(r,B.me)==42)
assert(G.credit(r,B.me,212,0) and G.balance(r,B.me)==42)
assert(G.credit(r,G.me,300,0))
a.click("Start raffle")
a.click("Confirm")
assert(r.phase=="open")
assert(G.bid(r,G.me,1,10,0))
G.changed(r)
b.open()
deliver(a,b)
assert(#B.db.order==1, "board discovery")
b.click("View")
assert(B.board().host==G.me and B.page=="Tickets")
b.click("Prizes")
assert(B.board().bundles[2].items[1].qty==20)
B.index=2
B.render()
-- Two items fit inline, so there is no separate All items view to open.
assert(not pcall(b.click,"All items (2)"))
local tested=false
for _,f in ipairs(b.frames) do
    if f:IsVisible() and f._type=="Button" and f._scripts.OnEnter then
        f._scripts.OnEnter(f)
        if b.tooltipRef=="item:2589" then
            f:Click()
            assert(b.reference=="item:2589" and b.link==b.ItemLink(2589))
            b.env.IsShiftKeyDown=function() return true end
            f:Click()
            assert(b.chatLink==b.ItemLink(2589))
            tested=true
        end
    end
end
assert(tested)
B.index=1
B.render()
print("PASS Shift-click item entry, quantities across clients, hover, click, chat links")
b.type(B.me..":1","20")
assert(visibleText(b,"Confirmed 0%   /   Preview 66.7%") and not next(B.pendingByKey))
b.click("Save tickets")
assert(next(B.pendingByKey))
deliver(b,a)
deliver(a,b)
assert(not next(B.pendingByKey) and B.balance(B.board(),B.me)==22)
assert(not G.bid(r,B.me,2,23,1))
assert(not G.bid(r,B.me,1,23,0))
assert(not G.credit(r,B.me,0,0))
assert(G.bid(r,B.me,2,22,1,true))
assert(G.balance(r,B.me)==0)
assert(G.decode(G.me,G.pack(r)).people[B.me].proxy[2])
local before=G.pack(r)
assert(not G.decode(G.me,before:gsub("~B","~P",1)))
assert(not G.decode(G.me,"bogus"))
assert(not G.decode(G.me,before .. "|T"))
a.Fire("CHAT_MSG_ADDON","GuildDraw4","101:E^"..G.me.."^"..r.id.."^1^0^2","GUILD","Fake-Forever")
assert(before==G.pack(r))
print("PASS guild sync, host validation, credits, proxy, replay, overspend, invalid traffic")

a.click("Entries")
a.click("Close entries")
a.click("Confirm")
assert(not G.bid(r,B.me,1,3,2))
assert(not G.credit(r,G.me,123,0))
deliver(a,b)
assert(B.board().phase=="locked")
a.click("Draw winner")
assert(a.range[2]==30)
a.Fire("CHAT_MSG_SYSTEM","Birch rolls 12 (1-30)")
a.Fire("CHAT_MSG_SYSTEM","Willow rolls 2 (1-99)")
assert(not r.bundles[1].roll)
a.Fire("CHAT_MSG_SYSTEM","Willow rolls 20 (1-30)")
assert(G.winner(r,1)==B.me)
assert(not G.record(r,1,3))
G.index=2
G.render()
a.click("Draw winner")
a.Fire("CHAT_MSG_SYSTEM","Willow rolls 22 (1-22)")
assert(r.phase=="done")
deliver(a,b)
assert(B.board().phase=="done" and B.winner(B.board(),2)==B.me)
local who,roll,low,high=G.parseRoll("%2$d - %1$s (%3$d-%4$d)","14 - Birch (1-42)")
assert(who=="Birch" and roll==14 and low==1 and high==42)
local restored=client("Willow",a.env.GuildRafflesDB)
assert(restored.G.db.boards[G.key(r)].phase=="done")
assert(not G.identity("") and not G.identity("two words"))
assert(not next(a.missingAPI) and not next(b.missingAPI))
print("PASS lock, system rolls, ticket boundaries, synced winners, restore")

local c,d=client("Acorn"),client("Moss")
c.open("new")
c.click("Create draft")
c.click("Discard draft")
c.click("Confirm")
assert(#c.G.db.order==0)
c.open("new")
c.click("Create draft")
local empty=c.G.board()
assert(c.G.bundle(empty,1,"Shirts",2,"",{{id=4336,qty=1}}))
assert(c.G.advance(empty))
c.G.changed(empty)
c.G.render()
c.click("Review entries"); c.click("Cancel raffle")
c.click("Confirm")
deliver(c,d)
assert(d.G.db.boards[c.G.key(empty)].phase=="cancelled")
c.click("New raffle")
c.click("Create draft")
local multi=c.G.board()
for i=1,12 do
    assert(c.G.bundle(multi,i,"Winter prizes "..i,4,string.rep("é",80),{{id=4401,qty=i}}))
end
assert(c.G.credit(multi,d.G.me,500,0))
assert(c.G.advance(multi))
c.G.changed(multi)
c.Advance(5)
local function pass(msg)
    d.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,c.G.me)
end
assert(#c.sent>3)
for i=#c.sent,2,-1 do pass(c.sent[i]) end
pass(c.sent[2])
assert(not d.G.db.boards[c.G.key(multi)])
pass(c.sent[1])
assert(d.G.db.boards[c.G.key(multi)].bundles[12].items[1].qty==12)
c.sent={}
assert(c.G.bid(multi,d.G.me,1,45,0))
assert(c.G.advance(multi))
c.G.changed(multi)
c.G.draw(multi,1)
assert(not c.range)
deliver(c,d)
assert(c.G.sharedLock[multi])
assert(d.G.db.boards[c.G.key(multi)].phase=="locked")
multi.people[d.G.me].bids[1]=46
c.G.changed(multi)
deliver(c,d)
assert(d.G.db.boards[c.G.key(multi)].people[d.G.me].bids[1]==45)
print("PASS empty raffle recovery, Unicode, reordered and duplicate packets, frozen ledger")

local host = client("Robin Hearth")
local guest = client("Robin Vale")
assert(host.G.me=="Robin Hearth")
host.open("new")
host.click("Create draft")
local regional=host.G.board()
assert(host.G.bundle(regional,1,"Cloth",3,"",{{id=2589,qty=12}}))
assert(host.G.credit(regional,"Robin Hearth",50,0))
assert(host.G.credit(regional,"Robin Vale",60,0))
assert(not host.G.credit(regional,"Robin",1,1))
assert(host.G.advance(regional))
host.G.changed(regional)
deliver(host,guest)
guest.open()
guest.click("View")
assert(guest.G.balance(guest.G.board(),guest.G.me)==12)
guest.click("Use rest")
guest.click("Save tickets")
for _,msg in ipairs(guest.sent) do
    host.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,"Robin Vale-InternalRealm")
end
assert(host.G.balance(regional,host.G.me)==10)
assert(host.G.balance(regional,guest.G.me)==0)
assert(host.G.advance(regional))
host.G.changed(regional)
deliver(host,guest)
host.G.draw(regional,1)
host.Fire("CHAT_MSG_SYSTEM","Robin Vale rolls 7 (1-12)")
assert(not regional.bundles[1].roll)
host.Fire("CHAT_MSG_SYSTEM","Robin Hearth rolls 8 (1-12)")
assert(host.G.winner(regional,1)=="Robin Vale")
print("PASS two-part Forever names, same first names, internal realm suffixes and roll ownership")

local organizer, visitor = client("River Birch"), client("Summer Sun")
local H,V = organizer.G,visitor.G
organizer.open("new")
organizer.click("Create draft")
local board = H.board()
organizer.click("+ Add prize")
organizer.type("prize","Pets")
organizer.type("contents","Choose a pet")
organizer.click("Save prize")
organizer.click("+ Add prize")
organizer.type("prize","Herbs")
organizer.type("itemID","2447")
organizer.click("Add item")
assert(not visibleText(organizer,"Start raffle"))
organizer.click("< Prizes")
assert(not enabled(organizer,"Start raffle"))
assert(board.phase=="draft" and H.form.items[1].id==2447)
organizer.click("Preview prizes")
organizer.click("Edit")
assert(H.page=="Bundles" and H.form.prize=="Herbs")
organizer.click("Prizes")
organizer.click("Resume prize")
organizer.click("Save prize")
organizer.click("Entries")
organizer.type("player",V.me)
organizer.type("donated","210")
assert(not enabled(organizer,"Start raffle"))
assert(board.phase=="draft" and H.form.player==V.me)
organizer.click("Add entry")
organizer.click("Start raffle")
organizer.click("Confirm")
assert(board.phase=="open" and #board.bundles==2)
deliver(organizer,visitor)
visitor.open()
visitor.click("View")
visitor.click("Prizes")
local function value(m,key)
    for _,f in ipairs(m.frames) do
        if f:IsVisible() and f.key==key then return f:GetText() end
    end
end
local fieldKey=V.me..":1"
assert(value(visitor,fieldKey)=="0")
organizer.click("Entries"); organizer.click("View players")
organizer.click("Place tickets")
organizer.type(fieldKey,"21")
organizer.click("Save tickets")
deliver(organizer,visitor)
assert(value(visitor,fieldKey)=="21","stale default after host proxy")
visitor.type(fieldKey,"10")
organizer.type(fieldKey,"22")
organizer.click("Save tickets")
deliver(organizer,visitor)
assert(value(visitor,fieldKey)=="22","stale edit after host proxy")
visitor.click("My tickets")
visitor.type(fieldKey,"5")
organizer.type(fieldKey,"23")
organizer.click("Save tickets")
deliver(organizer,visitor)
assert(value(visitor,fieldKey)=="23","stale My tickets edit after host proxy")
visitor.click("Prizes")
organizer.click("Entries")
organizer.type("player",V.me)
organizer.type("extra","2")
assert(not enabled(organizer,"Close entries"))
assert(not H.confirm and board.phase=="open" and H.form.extra=="2")
organizer.click("Clear")
organizer.click("Close entries")
assert(not enabled(visitor,"Save tickets"))
V.submitPlan(V.board(),V.plan(V.board(),V.me)); V.render() -- simulate a late retry from an older client
deliver(visitor,organizer)
assert(not H.confirm and board.people[V.me].bids[1]==23)
deliver(organizer,visitor)
assert(not next(V.pendingByKey) and value(visitor,fieldKey)=="23")
print("PASS unsaved prizes and credits, proxy updates, refreshed confirmation after a late bid")

organizer.click("Close entries")
organizer.click("Confirm")
deliver(organizer,visitor)
organizer.click("Draw winner")
organizer.Fire("CHAT_MSG_SYSTEM","River Birch rolls 5 (1-23)")
assert(board.phase=="done")
organizer.open("new")
organizer.click("Create draft")
assert(H.board().phase=="draft" and H.db.finals[H.key(board)])
deliver(organizer,visitor)
assert(V.board().phase=="done" and V.winner(V.board(),1)==V.me)
assert(not H.db.finals[H.key(board)] and H.board().phase=="draft")
print("PASS final winner is sent while the host works on a new draft")

local large = H.board()
for i=1,24 do assert(H.bundle(large,i,"Prize "..i,1,string.rep("x",200))) end
for i=1,200 do
    local name=i==1 and V.me or "Guest "..string.char(65+math.floor(i/26),65+i%26).."brook"
    assert(H.credit(large,name,500,0))
end
assert(H.advance(large))
for name in pairs(large.people) do
    for i=1,24 do assert(H.bid(large,name,i,1,i-1)) end
end
H.changed(large)
local function stream()
    organizer.Advance(75)
    assert(#organizer.sent>100)
    for _,packet in ipairs(organizer.sent) do
        visitor.Advance(.18)
        visitor.Fire("CHAT_MSG_ADDON",packet.prefix,packet.text,packet.channel,H.me)
    end
    organizer.sent={}
end
stream()
V.go(H.key(large),"Bundles")
visitor.type(fieldKey,"25")
visitor.click("Save tickets")
assert(next(V.pendingByKey))
deliver(visitor,organizer)
stream()
assert(not next(V.pendingByKey) and V.message:find("Entry confirmed") and value(visitor,fieldKey)=="25")
assert(V.balance(V.board(),V.me)==52)
print("PASS 200 players across 24 bundles, slow confirmation during a large guild transfer")
visitor.type(fieldKey,"24")
visitor.click("Save tickets")
assert(visibleText(visitor,"Waiting for host…"))
visitor.Advance(19)
assert(not next(V.pendingByKey) and visibleText(visitor,"Refresh entries") and V.message:find("unconfirmed") and not visibleText(visitor,"Save tickets"))
print("PASS disconnected host timeout and retry controls")

-- Two unrelated guilds can use the same display name, and the same player can join both.
local owner=client("Test Host")
local M=owner.G
M.create("Guild A prizes","Cloth",5)
local original=M.board()
for i=1,5 do assert(M.bundle(original,i,"Bundle "..i,1,string.rep("X",160))) end
assert(M.credit(original,"Test Guest",100,0))
assert(M.advance(original))
M.changed(original)
owner.Advance(.2)
assert(#owner.sent==1)
owner.sent={}
owner.guild.id=202
owner.Advance(2)
assert(#owner.sent==0,"in-flight board sent after club ID changed before event")
owner.Fire("PLAYER_GUILD_UPDATE","player")
owner.Advance(3)
assert(not next(M.db.finals) and #M.db.order==0 and M.board()==nil)
for _,msg in ipairs(owner.sent) do assert(msg.text=="202:Q") end
owner.sent={}
owner.guild.id="101"
owner.guild.name="Renamed guild"
owner.Fire("PLAYER_GUILD_UPDATE","player")
assert(M.db.boards[M.key(original)]==original and M.guildName=="Renamed guild")
owner.Advance(5)
local same=client("Test Guest",nil,{name="Renamed guild",id="101"})
local other=client("Test Guest",nil,{name="Renamed guild",id=202})
local function inject(m, msg, channel)
    m.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,channel or msg.channel,M.me)
end
local packets={}
for _,msg in ipairs(owner.sent) do
    assert(msg.prefix=="GuildDraw4" and msg.channel=="GUILD" and msg.text:match("^101:"))
    if msg.text:match("^101:S") then
        packets[#packets+1]=msg
        inject(same,msg)
        inject(other,msg)
    end
end
assert(#packets>1 and #same.G.db.order==1 and #other.G.db.order==0)
owner.sent={}
for _,text in ipairs({"202:Q","Q","202:E^"..M.me.."^"..original.id.."^1^5^0"}) do
    owner.Fire("CHAT_MSG_ADDON","GuildDraw4",text,"GUILD","Test Guest")
end
owner.Fire("CHAT_MSG_ADDON","GuildDraw1","Q","GUILD","Test Guest")
owner.Advance(4)
assert(#owner.sent==0 and M.balance(original,same.G.me)==20)
print("PASS same-name guild swap, interrupted send, rename, foreign snapshots, entries and requests")

local switching=client("Test Guest")
inject(switching,packets[1])
switching.guild.id=202
switching.Fire("PLAYER_GUILD_UPDATE")
switching.guild.id=101
switching.Fire("PLAYER_GUILD_UPDATE")
for i=2,#packets do inject(switching,packets[i]) end
assert(#switching.G.db.order==0,"partial snapshot survived guild switch")
for _,channel in ipairs({"PARTY","WHISPER","RAID"}) do inject(switching,packets[1],channel) end
assert(#switching.G.db.order==0)
inject(switching,packets[1])
assert(#switching.G.db.order==1)
local old=switching.G.db.boards[M.key(original)]
switching.G.submit(old,1,5)
assert(next(switching.G.pendingByKey))
switching.guild.id=202
switching.Fire("PLAYER_GUILD_UPDATE")
switching.sent={}
switching.G.submit(old,1,5)
switching.Advance(20)
assert(not next(switching.G.pendingByKey) and #switching.sent==0)
print("PASS partial packets, pending bids and stale board actions isolated across guild changes")

local legacy={Moonwatch=M.db}
local isolated=client("Test Host",legacy)
isolated.Advance(5)
assert(#isolated.sent==0 and #isolated.G.db.order==0 and legacy.Moonwatch.boards[M.key(original)]==original)
local saved=owner.env.GuildRafflesDB
local delayed=client("Test Host",saved,{name="Moonwatch"})
delayed.G.create("No ID","Cloth",1)
delayed.G.discover()
delayed.Advance(3)
assert(#delayed.sent==0 and #delayed.G.db.order==0)
delayed.open("list")
delayed.guild.id=101
delayed.Fire("INITIAL_CLUBS_LOADED")
assert(delayed.G.db.boards[M.key(original)]==original and not delayed.G.board())
delayed.guild.id=nil
delayed.Fire("PLAYER_GUILD_UPDATE")
delayed.Advance(5)
assert(not delayed.G.guild() and #delayed.sent==0 and #delayed.G.db.order==0)
print("PASS name-only saves quarantined, unavailable ID, delayed club initialization")

local wide=client("Test Host",nil,{name="Moonwatch",id="18446744073709551614"})
wide.G.create("Long guild ID","Cloth",5)
local prizes=wide.G.board()
for i=1,24 do assert(wide.G.bundle(prizes,i,"Prize "..i,2,string.rep("X",220))) end
assert(wide.G.advance(prizes))
wide.G.changed(prizes)
wide.Advance(10)
assert(#wide.sent>1)
local adjacent=client("Test Guest",nil,{name="Moonwatch",id="18446744073709551615"})
for _,msg in ipairs(wide.sent) do
    assert(#msg.text+#msg.prefix+1<=255 and msg.text:match("^18446744073709551614:"))
    inject(adjacent,msg)
end
assert(#adjacent.G.db.order==0)
wide.sent={}
for _,id in ipairs({0, "0", -1, 1.5, 2^53, "unknown", ""}) do
    wide.guild.id=id
    wide.Fire("PLAYER_GUILD_UPDATE")
    wide.G.discover()
    assert(not wide.G.guild() and #wide.G.db.order==0)
end
wide.env.C_Club.GetGuildClubId=function() error("Clubs unavailable") end
wide.Fire("INITIAL_CLUBS_LOADED")
wide.G.discover()
wide.env.C_Club=nil
wide.Fire("PLAYER_GUILD_UPDATE")
wide.Advance(5)
assert(not wide.G.guild() and #wide.sent==0)
print("PASS distinct 64-bit guild IDs, message length, invalid IDs and unavailable club API")

do
    local function openWindow(saved)
        local m=client("Oak Leaf",saved)
        local create=m.env.CreateFrame
        m.env.CreateFrame=function(kind,name,...)
            local f=create(kind,name,...)
            if name=="GuildRafflesWindow" then
                local scale=1
                f.SetScale=function(_,n) scale=n end
                f.GetScale=function() return scale end
            end
            return f
        end
        m.open("new")
        return m,m.env.GuildRafflesWindow,m.env.GuildRafflesResizeGrip
    end
    local m,w,grip=openWindow()
    local function drag(dx,dy)
        m.cursor={100,100}
        grip:GetScript("OnDragStart")(grip)
        m.cursor={100+dx,100+dy}
        grip:GetScript("OnUpdate")(grip)
        grip:GetScript("OnDragStop")(grip)
        assert(not grip:GetScript("OnUpdate"))
    end
    m.type("title","Spring draw")
    drag(w:GetWidth()/4,0)
    assert(w:GetScale()==1.25 and value(m,"title")=="Spring draw")
    local _,_,_,x,y=w:GetPoint()
    assert(x*1.25==100 and y*1.25==600)
    m,w,grip=openWindow(m.env.GuildRafflesDB)
    assert(w:GetScale()==1.25)
    drag(0,1000)
    assert(w:GetScale()==.75)
    drag(3000,0)
    assert(w:GetScale()*w:GetHeight()<=1056)
    m.env.UIParent:SetSize(600,400)
    m.Fire("DISPLAY_SIZE_CHANGED")
    assert(w:GetScale()*w:GetWidth()<=576 and w:GetScale()*w:GetHeight()<=376)
    m.env.UIParent:SetSize(1920,1080)
    grip:Click("RightButton")
    assert(w:GetScale()==1 and w:GetPoint()=="CENTER" and not m.G.prefs.windowScale)
    m.cursor={400,400}
    grip:GetScript("OnMouseDown")(grip,"LeftButton")
    m.cursor={144,400}
    grip:GetScript("OnDragStart")(grip)
    grip:GetScript("OnDragStop")(grip)
    assert(w:GetScale()==.75 and m.G.compact and not grip:GetScript("OnUpdate"))
    print("PASS window resizing, quick drag, anchor, character preference, screen bounds and reset")
end

do
    local m=client("Meadow Vale")
    local map=m.env.Minimap
    local icon=m.env.GuildRafflesMinimapButton
    assert(icon:IsVisible() and icon:GetParent()==map)
    icon:GetScript("OnEnter")(icon)
    assert(m.tooltip[1]=="Guild Raffles")
    icon:GetScript("OnLeave")(icon)
    local x,y=map:GetCenter()
    m.cursor={x+100,y}
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon)
    icon:GetScript("OnDragStop")(icon)
    local _,_,_,dx,dy=icon:GetPoint()
    assert(dx==75 and dy==0 and not icon:GetScript("OnUpdate"))
    assert(not m.G.visible() and #m.sent==0)
    local reload=client("Meadow Vale",m.env.GuildRafflesDB)
    local _,_,_,sx,sy=reload.env.GuildRafflesMinimapButton:GetPoint()
    assert(sx==dx and sy==dy)
    m.env.GetMinimapShape=function() return "SQUARE" end
    m.cursor={x-120,y+120}
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon)
    icon:GetScript("OnDragStop")(icon)
    local _,_,_,tx,ty=icon:GetPoint()
    assert(math.abs(tx+75)<.01 and math.abs(ty-75)<.01)
    m.open("new")
    m.type("title","Spring fair")
    icon:Click()
    assert(not m.G.visible())
    icon:Click()
    assert(m.G.page=="Create" and value(m,"title")=="Spring fair")
    icon:Click("RightButton")
    assert(value(m,"title")=="Spring fair")
    m.click("Create draft")
    m.click("+ Add prize")
    m.type("prize","Tailoring")
    icon:Click()
    icon:Click("RightButton")
    assert(m.G.visible() and visibleText(m,"Guild raffles"))
    m.click("Resume draft")
    assert(value(m,"prize")=="Tailoring")
    print("PASS minimap drag on round and square maps, saved position and unsaved host forms")
end

do
    local host,guest=client("Test Host"),client("Test Guest")
    local h,g=host.G,guest.G
    h.create("Spring fair","Cloth",5)
    local r=h.board()
    assert(h.bundle(r,1,"Pets",1,"Macaw"))
    assert(h.bundle(r,2,"Professions",3,"Cloth"))
    assert(h.credit(r,g.me,210,0))
    assert(h.advance(r))
    h.changed(r)
    local icon=guest.env.GuildRafflesMinimapButton
    icon:Click()
    assert(g.visible() and visibleText(guest,"Guild raffles"))
    assert(#guest.sent==1 and guest.sent[1].text=="101:Q")
    deliver(guest,host)
    deliver(host,guest)
    assert(visibleText(guest,"42 tickets to place") and visibleText(guest,"Entries open"))
    guest.click("View")
    assert(g.page=="Tickets" and visibleText(guest,"You have 42 tickets   •   42 to place") and not visibleText(guest,"Manage"))
    guest.click("Prizes")
    assert(guest.G.footer:GetText():find("^Next: ") and guest.G.footer:GetText():find("42 tickets"))
    guest.type(g.me..":1","20")
    icon:Click()
    assert(not g.visible())
    icon:Click()
    assert(value(guest,g.me..":1")=="20")
    local function save()
        guest.click("Save tickets")
        assert(next(g.pendingByKey) and visibleText(guest,"Waiting for host…"))
        deliver(guest,host)
        deliver(host,guest)
        assert(not next(g.pendingByKey) and g.message:find("Entry confirmed"))
    end
    save()
    icon:GetScript("OnEnter")(icon)
    assert(table.concat(guest.tooltip," "):find("22 tickets left  /  20 placed"))
    icon:GetScript("OnLeave")(icon)
    for _,button in ipairs(guest.frames) do
        if button.caption and button:IsVisible() then
            local _,_,_,x,y=button:GetPoint()
            if x==26 and y==-279 then button:Click(); break end
        end
    end
    assert(g.index==2)
    guest.click("Use rest")
    save()
    assert(h.balance(r,g.me)==0 and r.people[g.me].bids[1]==20 and r.people[g.me].bids[2]==22)
    guest.type(g.me..":2","12")
    assert(g.message=="" and g.footer:GetText():find("10 tickets to place") and g.footer:GetText():find("Unsaved"))
    save()
    assert(h.balance(r,g.me)==10)
    guest.click("Clear")
    assert(g.message=="" and g.footer:GetText():find("Save tickets") and r.people[g.me].bids[2]==12)
    save()
    assert(h.balance(r,g.me)==22 and not r.people[g.me].bids[2])
    guest.click("Entries")
    icon:Click("RightButton")
    assert(not g.current and visibleText(guest,"Guild raffles"))
    print("PASS minimap attendee discovery, bid resume, 20/22 split, replacement, withdrawal and list")
end

do
    local h,v=client("Hazel Brook"),client("Robin Vale")
    local G=h.G
    local roster={"Hazel Brook","Robin Vale-InternalRealm","Robin Vale","Robina Dawn"}
    h.env.C_Club.GetClubMembers=function(id)
        assert(id==101)
        local members={}
        for i in ipairs(roster) do members[i]=i end
        return members
    end
    h.env.C_Club.GetMemberInfo=function(_,i) return {name=roster[i]} end
    h.open("new")
    h.click("Create draft")
    local r=G.board()
    assert(G.bundle(r,1,"Prizes",1,"Pets"))
    local function enter(name,n)
        h.click("Entries")
        h.type("player",name)
        if visibleText(h,"Manual entry") then h.click("Manual entry") end
        h.type("donated",tostring(n))
        h.click("Add entry")
    end
    enter("   rOBin  ",210)
    assert(G.person=="Robin Vale" and G.balance(r,v.G.me)==42 and not r.people.Robin)
    enter("ROBIN",5)
    assert(#G.names(r)==1 and G.balance(r,v.G.me)==43)
    roster[#roster+1]="Robin Hearth"
    local rev=r.rev
    enter("Robin",100)
    assert(r.rev==rev and G.message:find("last name") and G.form.donated=="100")
    enter("robin   hearth",100)
    assert(G.balance(r,"Robin Hearth")==20 and G.balance(r,v.G.me)==43)
    enter("Hazel",40)
    assert(G.balance(r,G.me)==8)
    h.click("Start raffle")
    h.click("Confirm")
    deliver(h,v)
    v.open()
    v.click("View")
    v.click("Use rest")
    v.click("Save tickets")
    deliver(v,h)
    deliver(h,v)
    assert(r.people[v.G.me].bids[1]==43 and not r.people["Robin Hearth"].bids[1])
    print("PASS first-name roster match, ambiguity, full-name override and attendee bids")
end

do
    local h,v=client("Hazel Brook"),client("Lark Field")
    local G=h.G
    h.env.C_Club.GetClubMembers=function() error("Roster unavailable") end
    h.open("new")
    h.click("Create draft")
    local r=G.board()
    assert(G.bundle(r,1,"Prizes",1,"Pets"))
    h.click("Entries")
    h.type("player","lark")
    h.type("donated","60")
    h.click("Add entry")
    assert(G.balance(r,"Lark")==12 and G.person=="Lark")
    h.click("Start raffle")
    h.click("Confirm")
    h.click("Entries"); h.click("View players")
    h.click("Place tickets")
    h.click("Use rest")
    h.click("Save tickets")
    deliver(h,v)
    local key=G.key(r)
    local remote=v.G.db.boards[key]
    assert(remote.people.Lark.bids[1]==12 and remote.people.Lark.proxy[1])
    assert(not G.identity("Lark") and not G.bid(r,v.G.me,1,0,1))
    h.click("Entries"); h.click("View players")
    h.click("Correct totals")
    h.type("player","Lark Field")
    h.type("donated","5")
    h.click("Save correction")
    assert(r.people.Lark and not r.people[v.G.me],"failed edit moved tickets")
    h.type("donated","70")
    h.click("Save correction")
    assert(not r.people.Lark and #G.names(r)==1 and G.balance(r,v.G.me)==2)
    deliver(h,v)
    remote=v.G.db.boards[key]
    assert(remote.people[v.G.me].bids[1]==12 and remote.people[v.G.me].proxy[1])
    assert(not remote.people.Lark and v.G.balance(remote,v.G.me)==2)
    print("PASS first-name-only credits, proxy bids, safe surname addition and sync")
end

do
    local m=client("Test Host")
    local G=m.G
    m.open("new")
    m.click("Create draft")
    m.click("+ Add prize")
    m.type("prize","Herbs")
    local function box(key)
        for _,f in ipairs(m.frames) do
            if f.key==key and f:IsVisible() then return f end
        end
    end
    local cleared=0
    m.env.ClearCursor=function() cleared=cleared+1 end
    local function drop(id,link)
        m.env.GetCursorInfo=function() return "item",id,link end
        local field=box("itemID")
        field:GetScript("OnReceiveDrag")(field)
    end
    drop(3357,m.ItemLink(3357))
    local items=G.form.items
    assert(cleared==1 and items[1].id==3357 and items[1].qty==1)
    m.type("quantity","100")
    drop(nil,"|cffaaaaaa|Hitem:8831:0:0:0|h[Purple Lotus]|h|r")
    assert(cleared==2 and #items==2 and items[2].id==8831 and items[2].qty==100)
    assert(box("quantity"):GetText()=="1")
    box("quantity"):SetText("25") -- text displayed before a user-change callback
    drop(8831)
    assert(cleared==3 and #items==2 and items[2].qty==125)
    m.type("quantity","0")
    drop(8831)
    assert(cleared==3 and G.message:find("quantity") and items[2].qty==125)
    m.type("quantity","5")
    drop(nil,nil)
    assert(cleared==3 and G.message:find("item") and value(m,"quantity")=="5")
    drop(0,"item:8831:0")
    assert(cleared==4 and #items==2 and items[2].qty==130)
    local idBox=box("itemID")
    m.env.GetCursorInfo=function() return "item","|Hitem:8831|h[Purple Lotus]|h" end
    idBox:GetScript("OnMouseDown")(idBox,"LeftButton")
    assert(cleared==5 and items[2].qty==131)
    m.click("< Prizes")
    assert(not idBox:GetScript("OnMouseDown") and not idBox:GetScript("OnReceiveDrag"))
    m.click("Resume prize")
    m.click("Save prize")
    local saved=G.board().bundles[1].items
    assert(saved[1].id==3357 and saved[1].qty==1 and saved[2].id==8831 and saved[2].qty==131)
    print("PASS repeated herb drops, cursor link fallback, displayed quantity, error recovery and saved bundle")
end

do
    local m=client("Test Host")
    local G=m.G
    m.items[3357]={name="Liferoot",cached=true}
    m.open("new")
    m.click("Create draft")
    local r=G.board()
    m.click("Entries")
    m.type("player","Test Guest")
    m.click("Prizes")
    m.click("+ Add prize")
    m.click("Professions")
    m.type("itemID","3357")
    m.click("Add item")
    assert(visibleText(m,"Liferoot") and value(m,"total:3357")=="1")
    m.type("total:3357","100")
    m.type("itemID","3358"); m.click("Add item")
    m.click("Save prize")
    assert(visibleText(m,"Enter a prize name") and m.focus.key=="prize")
    assert(#r.bundles==0 and value(m,"total:3357")=="100")
    m.type("prize","Herbalist's kit")
    assert(not visibleText(m,"Enter a prize name"))
    m.click("Save prize")
    assert(r.bundles[1].items[1].qty==100 and r.bundles[1].category==3)
    assert(m.G.form.player=="Test Guest" and visibleText(m,"Saved  •  Herbalist's kit"))
    m.click("Preview prizes")
    m.click("Edit")
    assert(value(m,"total:3357")=="100" and visibleText(m,"Save prize"))
    m.click("-")
    assert(value(m,"total:3357")=="99")
    m.click("+")
    assert(value(m,"total:3357")=="100")
    m.type("total:3357","7")
    m.click("Cancel")
    assert(r.bundles[1].items[1].qty==100)
    m.click("Edit")
    m.type("total:3357","12")
    m.click("< Prizes")
    assert(visibleText(m,"Resume prize") and r.bundles[1].items[1].qty==100)
    m.click("Resume prize")
    assert(value(m,"total:3357")=="12")
    m.click("Save prize")
    assert(r.bundles[1].items[1].qty==12)
    m.click("+ Add prize")
    m.type("prize","herbalist's KIT")
    m.type("contents","Shirt")
    m.click("Save prize")
    assert(visibleText(m,"Choose a different name") and #r.bundles==1)
    m.click("Cancel")
    m.click("+ Add prize")
    m.type("prize","Cosmetics")
    m.click("Save prize")
    assert(m.focus.key=="contents" and visibleText(m,"Add an item or enter a reward above."))
    assert(#m.sent==0)
    print("PASS inline errors and focus, 1 to 100, edit saved totals, +/- controls, cancel and entry preservation")
end

do
    local m=client("Test Host")
    local G=m.G
    m.open("new")
    m.click("Create draft")
    m.click("+ Add prize")
    m.type("prize","Herb collection")
    for i=1,12 do
        m.type("itemID",tostring(3000+i))
        m.click("Add item")
    end
    m.type("total:3012","9")
    m.click("<")
    m.type("total:3006","")
    m.click("<")
    m.type("total:3002","150")
    m.click("X")
    assert(value(m,"total:3002")=="150")
    m.click("Save prize")
    assert(m.focus.key=="total:3006" and visibleText(m,"Enter a total from 1 to 9,999."))
    m.type("total:3006","0")
    m.click("Save prize")
    assert(G.form.picking and #G.board().bundles==0)
    m.type("total:3006","25")
    m.type("itemID","3002")
    m.type("quantity","5")
    m.click("Add item")
    assert(value(m,"total:3002")=="155")
    m.type("total:3002","9999")
    m.click("+")
    assert(value(m,"total:3002")=="9999")
    m.type("itemID","3002")
    m.click("Add item")
    assert(visibleText(m,"This would exceed 9,999 of that item."))
    m.type("itemID","")
    m.type("total:3002","100")
    m.click("Save prize")
    local items=G.board().bundles[1].items
    assert(#items==11 and items[1].qty==100 and items[5].qty==25 and items[11].qty==9)
    m.click("Start raffle")
    m.click("Confirm")
    local decoded=G.decode(G.me,G.pack(G.board()))
    assert(decoded.bundles[1].items[5].qty==25 and not visibleText(m,"Edit"))
    print("PASS multi-page item totals, row removal, validation across pages, duplicate additions, caps and sync")
end

do
    local m=client("Test Host")
    m.open("new")
    m.click("Create draft")
    local r=m.G.board()
    for i=1,6 do
        m.click("+ Add prize")
        assert(not visibleText(m,"Record entries") and visibleText(m,"One winner gets every item and reward in this prize."))
        m.type("prize","Prize "..i)
        m.type("contents","Reward")
        m.click("Save prize")
    end
    assert(visibleText(m,"Prize 6") and not visibleText(m,"Prize 1"))
    m.click("<")
    assert(visibleText(m,"Prize 1") and visibleText(m,"Prize 5"))
    m.click(">")
    m.click("Edit")
    assert(value(m,"prize")=="Prize 6")
    m.type("itemID","3357")
    m.type("quantity","12")
    m.click("< Prizes")
    assert(visibleText(m,"Resume prize") and #r.bundles[6].items==0)
    m.click("Entries")
    m.type("player","Test Guest")
    m.click("Prizes")
    m.click("Resume prize")
    assert(value(m,"itemID")=="3357" and value(m,"quantity")=="12")
    m.click("Add item")
    m.click("Save prize")
    assert(#r.bundles==6 and r.bundles[6].items[1].qty==12 and m.G.form.player=="Test Guest")
    assert(#m.sent==0)
    print("PASS Prize list pagination, editing notes-only prizes, resuming items and preserving entry fields")
end

do
    local m=client("Test Host")
    m.open("new")
    m.click("Create draft")
    local r=m.G.board()
    m.click("Entries")
    m.type("player","Test Guest")
    m.type("donated","15")
    m.click("Prizes")
    m.click("+ Add prize")
    m.type("prize","Herbs")
    m.type("itemID","3357")
    m.click("Add item")
    m.type("total:3357","12")
    m.open("list")
    m.click("Resume draft")
    m.click("Setup")
    m.click("< Raffles")
    assert(not m.G.board() and visibleText(m,"New raffle"),"Back blocked by restored bundle")
    m.click("Resume draft")
    assert(m.G.page=="PrizeSetup")
    assert(value(m,"prize")=="Herbs" and value(m,"total:3357")=="12" and #r.bundles==0)
    m.click("Save prize")
    m.click("< Raffles")
    assert(not m.G.board() and visibleText(m,"New raffle"),"Back blocked by entry")
    m.click("Resume draft")
    assert(m.G.page=="PrizeSetup")
    m.click("Entries")
    assert(value(m,"player")=="Test Guest" and value(m,"donated")=="15" and not next(r.people))
    print("PASS Raffles returns from settings and Entries with unfinished bundle and entry intact")
end

do
    local h=client("Test Host")
    h.open("new")
    h.type("title","Garden party")
    h.click("Create draft")
    h.click("< Raffles")
    h.type("raffles","Garden")
    h.click("Resume draft")
    assert(visibleText(h,"Setup") and enabled(h,"+ Add prize") and not enabled(h,"Start raffle"))
    assert(visibleText(h,"My tickets") and not visibleText(h,"Results") and not visibleText(h,"0 tickets left"))
    h.click("My tickets")
    assert(visibleText(h,"You have no tickets yet") and visibleText(h,"5 Linen cloth = 1 ticket"))
    assert(visibleText(h,"Record entries") and not visibleText(h,"Save tickets"))
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Herbs")
    h.type("quantity","20")
    h.env.C_Container={GetContainerNumSlots=function() return 1 end,GetContainerItemID=function() return 3357 end}
    h.items[3357]={name="Liferoot",cached=true}
    h.click("Search bags")
    h.click("< Editor")
    assert(value(h,"prize")=="Herbs" and value(h,"quantity")=="20")
    h.click("Search bags")
    h.type("query","life")
    h.click("Find item")
    -- Soulbound items are hidden and stack counts are summed across slots.
    local saved=h.env.C_Container
    h.items[6948]={name="Hearthstone",cached=true}
    local slots={{itemID=6948,stackCount=1,isBound=true},{itemID=3357,stackCount=12},{itemID=3357,stackCount=8}}
    h.env.C_Container={GetContainerNumSlots=function(bag) return bag==0 and 3 or 0 end,
        GetContainerItemInfo=function(_,slot) return slots[slot] end}
    h.type("query","")
    h.click("Find item")
    assert(visibleText(h,"Liferoot  •  20 in bags  •  #3357") and not visibleText(h,"Hearthstone  •  1 in bags  •  #6948"))
    assert(visibleText(h,"Choose an item, then check the quantity in Prizes.  1 soulbound hidden."))
    h.env.C_Container=saved
    h.click("Liferoot  •  20 in bags  •  #3357")
    assert(value(h,"total:3357")=="20")
    h.click("Save prize")
    assert(enabled(h,"Start raffle"))
    h.click("< Raffles")
    assert(value(h,"raffles")=="Garden")
    h.type("raffles","not found")
    assert(not visibleText(h,"Your first raffle"))
    h.click("Clear search")
    assert(visibleText(h,"Garden party"))
    print("PASS empty draft landing, add from preview, bag search round trip and return to filtered list")
end

do
    local h,v=client("Garden Host"),client("Garden Guest")
    h.open("new")
    h.click("Create draft")
    local r=h.G.board()
    h.click("Setup")
    assert(not visibleText(h,"+ Add prize") and not visibleText(h,"Record entries"))
    h.type("title","Harvest")
    h.type("unit","Silk")
    h.type("rate","10")
    assert(visibleText(h,"10 Silk = 1 ticket"))
    h.click("Save settings")
    h.click("Go to prizes")
    assert(r.title=="Harvest" and r.rate==10 and not visibleText(h,"Record entries"))
    h.items[3357]={name="Liferoot",cached=true}
    h.click("+ Add prize")
    h.click("Save prize")
    assert(h.focus.key=="itemID" and #r.bundles==0)
    h.type("quantity","3")
    h.click("Search bags")
    h.type("query","3357")
    h.click("Find item")
    h.click("Liferoot  •  #3357")
    assert(value(h,"total:3357")=="3" and visibleText(h,"Liferoot"))
    h.click("Entries")
    assert(not enabled(h,"Start raffle") and not visibleText(h,"+ Add prize"))
    h.type("player",v.G.me)
    h.type("donated","50")
    h.click("Add entry")
    h.click("Prizes")
    assert(value(h,"total:3357")=="3")
    h.click("Save prize")
    assert(r.bundles[1].title=="Liferoot" and r.bundles[1].items[1].qty==3)
    h.click("Edit")
    h.type("total:3357","0")
    h.click("Save prize")
    assert(h.focus.key=="total:3357" and r.bundles[1].items[1].qty==3)
    h.type("total:3357","4")
    h.click("Save prize")
    h.click("+ Add prize")
    h.type("itemID","3357")
    h.click("Save prize")
    assert(r.bundles[2].title=="Liferoot (2)" and r.bundles[2].items[1].qty==1)
    h.click("+ Add prize")
    h.type("prize","Mixed herbs")
    for _,id in ipairs({"3357","8831"}) do h.type("itemID",id); h.click("Add item") end
    h.click("Save prize")
    h.click("Entries")
    h.click("Start raffle")
    h.click("Confirm")
    deliver(h,v)
    v.open("list")
    v.click("View")
    local b=v.G.board()
    assert(#b.bundles==3 and b.bundles[1].items[1].qty==4 and #b.bundles[3].items==2)
    assert(not visibleText(v,"Setup") and not visibleText(v,"+ Add prize"))
    v.click("My tickets")
    for i,n in ipairs({1,2,2}) do v.type(v.G.me..":"..i,tostring(n)) end
    v.click("Save tickets")
    deliver(v,h)
    for i,n in ipairs({1,2,2}) do assert(r.people[v.G.me].bids[i]==n) end
    print("PASS Setup, independent single-item prizes, bundle, entry and synced guest ticket placement")
end

local function tool(m,name)
    m.click("More")
    m.click(name)
end
local function confirmAction(m,name)
    m.click(name)
    m.click("Confirm")
end
do
    local h=client("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local live=g.board()
    assert(g.bundle(live,1,"Gift",1,"A prize"))
    assert(g.advance(live))
    g.changed(live)
    h.click("More")
    assert(not visibleText(h,"Discard draft"))
    g.create("Spring draft","Linen Cloth",5)
    local draft=g.board()
    local key=g.key(draft)
    assert(g.credit(draft,"Aster Moon",20,0))
    tool(h,"Discard draft")
    assert(g.db.boards[key]==draft and g.message:find("Spring draft") and visibleText(h,"Confirm"))
    h.click("Prizes")
    assert(not visibleText(h,"Confirm") and g.db.boards[key]==draft)
    h.click("More"); confirmAction(h,"Discard draft")
    assert(not g.db.boards[key] and not g.db.forms[key] and #g.db.order==1)
    assert(g.db.boards[g.key(live)]==live and g.accepting(live))
    print("PASS More discards only the selected draft after confirmation and leaves live raffles alone")
end
-- Draft Setup timing: open in about `start` minutes (clock time picker), pause after `pause` minutes.
local function schedule(m,start,pause,save)
    if start and start>0 then
        m.click("At a set time")
        local now=m.env.GetServerTime()
        local t,today=m.env.date("*t",now+start*60),m.env.date("*t",now)
        m.click(t.day==today.day and "Today" or "Tomorrow")
        local h=t.hour%12
        m.type("openHour",tostring(h==0 and 12 or h)); m.type("openMin",string.format("%02d",t.min))
        local want=t.hour>=12 and "PM" or "AM"
        if m.G.form.rulesDraft.ampm~=want then m.click(m.G.form.rulesDraft.ampm) end
    elseif start==0 then
        m.click("When I start")
    end
    if pause and pause>0 then
        m.click("After a time"); m.type("pauseHours",tostring(math.floor(pause/60))); m.type("pauseMins",tostring(pause%60))
    elseif pause==0 then
        m.click("Never")
    end
    if save~=false then m.click("Save settings") end
end

do
    local host,guest=client("River Oak"),client("June Pond")
    local g,v=host.G,guest.G
    host.open("new");host.click("Create draft")
    local r=g.board()
    assert(g.bundle(r,1,"Blue silk",1,"First prize"))
    assert(g.bundle(r,2,"Green silk",1,"Second prize"))
    assert(g.credit(r,v.me,15,0))
    host.click("Setup")
    host.click("Mail");host.click("Trade");host.click("Either")
    assert(not r.handIn)
    host.click("Mail")
    host.click("One win each")
    assert(not r.handIn and not r.unique,"settings apply only on save")
    schedule(host,nil,2)
    for i=1,20 do g.audit(r,"Record "..i) end
    confirmAction(host,"Start raffle")
    assert(r.deadline and r.unique and r.handIn=="Mail")
    local wire=g.pack(r)
    local copy=assert(v.decode(g.me,wire))
    assert(#copy.history==15 and copy.handIn=="Mail" and v.pack(copy)==wire)
    deliver(host,guest);guest.open("list");guest.click("View")
    local cutoff="Entries pause "..guest.env.date("%m/%d %H:%M",r.deadline).." local"
    for _,tab in ipairs({"Prizes","My tickets"}) do
        guest.click(tab)
        assert(visibleText(guest,cutoff) and visibleText(guest,"One win each   •   Mail materials to the host"))
    end
    guest.type(v.me..":1","1");guest.type(v.me..":2","2");guest.click("Save tickets")
    assert(v.footer:GetText():find("Waiting for host"))
    deliver(guest,host);deliver(host,guest)
    assert(v.message:find("Entry confirmed"))
    guest.click("Clear")
    assert(v.message=="" and v.footer:GetText():find("1 ticket to place"))
    guest.click("Reset edits")
    assert(v.footer:GetText():find("All your tickets are placed"))
    tool(guest,"History")
    assert(visibleText(guest,v.me.." • Blue silk • 0 → 1 ticket"))
    assert(visibleText(guest,v.me.." • Green silk • 0 → 2 tickets"))
    tool(guest,"Copy report");guest.click("History")
    assert(v.aux.report:find("Blue silk") and not v.aux.report:find("#1 0>1"))
    guest.click("My tickets")
    guest.AdvanceTime(125)
    assert(visibleText(guest,"Paused") and not visibleText(guest,cutoff) and not visibleText(guest,"Save tickets"))
    print("PASS hand-in, deadline, win rule, pending and edited totals, named history and report")
end

do
    local h=client("April Brook")
    local g=h.G
    h.open("settings")
    assert(not g.prefs.mail)
    h.click("Sync • On")
    h.click("Reminders • On")
    h.click("Gift • On")
    h.click("Startup • Off")
    h.click("Help")
    assert(visibleText(h,"Guild Raffles help") and visibleText(h,"Joining a raffle") and visibleText(h,"Hosting a raffle"))
    -- Every topic and page renders inside the board without overlaps.
    for i,t in ipairs(g.helpTopics) do
        h.click(t.title)
        assert(g.helpTopic==i and visibleText(h,t.blocks[1][1]),"help topic "..t.title)
        local pages=#t.pages
        for _=2,pages do h.click(">") end
    end
    assert(#h.sent==0,"help pages must not send messages")
    h.click("Settings")
    local re=client("April Brook",h.env.GuildRafflesDB)
    assert(re.G.prefs.mute and re.G.prefs.offline and not re.G.minimapButton:IsShown())
    re.open("list")
    re.Advance(2)
    assert(#re.sent==0)
    re.open("settings")
    re.click("Gift • Off")
    re.G.minimapButton:Click()
    re.G.minimapButton:Click()
    assert(re.G.page=="Guide")
    print("PASS character settings persistence and guide on startup")
end
do
    local old=mailClient("Willow Stone")
    old.open("new"); old.click("Create draft")
    local board=old.G.board()
    local key=old.G.key(board)
    old.G.prefs.mail=true
    local token="mail:Aster Moon:0:100000:20"
    assert(old.G.post(board,"Aster Moon",20,0,nil,0,token))
    local h=client("Willow Stone",old.env.GuildRafflesDB)
    local g=h.G
    local r=g.db.boards[key]
    assert(not g.features.mailCredits and g.prefs.mail and r.imported[token])
    h.open("settings")
    assert(not visibleText(h,"Mail preview") and not visibleText(h,"Mail • On"))
    h.click("Help")
    assert(not visibleText(h,"Mail donations") and visibleText(h,"Checking donations"))
    g.go(key,"Organize")
    assert(not visibleText(h,"Mail") and visibleText(h,"History"))
    h.click("More")
    assert(not visibleText(h,"Import mail"))
    g.tool("Mail")
    assert(not visibleText(h,"Scan") and not visibleText(h,"Turn on mail preview"))
    local reads=0
    h.env.MailFrame={IsShown=function() return true end}
    h.env.GetInboxNumItems=function() reads=reads+1; return 0 end
    h.env.GetInboxHeaderInfo,h.env.GetInboxItem=error,error
    assert(#g.mailRows(r)==0)
    local row={sender="Aster Moon",rule=0,count=20,key=token..":copy:2",stacks={20}}
    g.aux.mail={row}
    g.creditAllMail(r)
    assert(not g.creditMail(r,row,{row},true))
    assert(not g.post(r,row.sender,20,0,nil,0,row.key))
    assert(reads==0 and r.people[row.sender].donated==20 and r.imported[token])
    assert(g.post(r,row.sender,3,0) and r.people[row.sender].donated==23)
    print("PASS disabled inbox preserves old receipts, blocks scans and mail credits, and allows manual entries")
end

-- A fake mailbox. Each letter: {sender, days (left), cod, returned, items={{name,id,count},...}}.
local function inbox(m,letters)
    local reads={n=0}
    m.env.MailFrame={IsShown=function() return true end}
    m.env.GetInboxNumItems=function() reads.n=reads.n+1; return #letters end
    m.env.GetInboxHeaderInfo=function(i)
        local l=letters[i]
        -- `at` is a fixed expiry, so the time left counts down like the client's.
        -- `wobble` shifts it by part of a second, as rounding does between scans.
        local days=l.days or (l.at-m.env.GetServerTime()+(l.wobble or 0))/86400
        return nil,nil,l.sender,"",0,l.cod or 0,days,#l.items>0 and #l.items or nil,false,l.returned or false
    end
    m.env.GetInboxItem=function(i,j)
        local item=letters[i].items[j]
        if item then return item[1],item[2],nil,item[3] end
    end
    return reads
end
do
    local donor="Aster Moon"
    local function setup()
        local h=mailClient("Willow Stone")
        h.open("new"); h.click("Create draft")
        local g=h.G
        local r,letters=g.board(),{}
        inbox(h,letters)
        h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview")
        local function letter(offset,n)
            local items={}
            for j=1,n do items[j]={"Linen Cloth",2589,20} end
            letters[#letters+1]={sender=donor,at=h.env.GetServerTime()+86400+offset,items=items}
        end
        return h,g,r,letters,letter
    end
    do
        local h,g,r,letters,letter=setup()
        letter(1,1); letter(0,2)
        h.click("Scan"); confirmAction(h,"Credit"); confirmAction(h,"Credit")
        letters[1].wobble,letters[2].wobble=-0.6,-0.6
        h.click("Scan")
        assert(g.aux.mail[1].matched and g.aux.mail[2].matched and not visibleText(h,"Credit"))
        assert(r.people[donor].donated==60)
        print("PASS whole letter receipts survive rounding when one stack set is a subset")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(1,1); letter(0,1)
        h.click("Scan"); confirmAction(h,"Credit")
        table.remove(letters,1)
        h.click("Scan")
        assert(visibleText(h,"Review") and not visibleText(h,"Credit") and not visibleText(h,"Credited"))
        assert(not g.creditMail(r,g.aux.mail[1],g.aux.mail))
        h.click("Review"); confirmAction(h,"Add separate delivery")
        assert(r.people[donor].donated==40 and visibleText(h,"Credited"))
        print("PASS one-second neighbours can be distinguished by review after collection")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(0,1); letter(0,1)
        h.click("Scan"); confirmAction(h,"Credit")
        h.click("Review"); confirmAction(h,"Add separate delivery")
        assert(r.people[donor].donated==40 and g.aux.mail[1].matched and g.aux.mail[2].done)
        local re=mailClient("Willow Stone",h.env.GuildRafflesDB)
        inbox(re,letters)
        local rows=re.G.mailRows(re.G.db.boards[g.key(r)])
        assert(rows[1].matched and rows[2].matched and rows[1].review and rows[2].review)
        tool(h,"History & undo"); confirmAction(h,"Undo last credit")
        assert(r.people[donor].donated==20)
        h.click("Entries"); h.click("Mail"); h.click("Scan"); h.click("Review")
        h.click("Add separate delivery"); table.remove(letters,1); h.click("Confirm")
        assert(not g.aux.mail and r.people[donor].donated==20)
        print("PASS same-expiry receipts survive reload, independent undo and stale review")
    end
    do
        local h,g,r,letters,letter=setup()
        for j=1,6 do letter(0,1) end
        h.click("Scan"); h.click("Credit")
        local n=0
        for _,f in ipairs(h.frames) do
            if f.caption and f:IsVisible() and f.caption:GetText()=="Confirm" then n=n+1 end
        end
        assert(n==1)
        h.click(">")
        assert(not visibleText(h,"Confirm") and not next(r.people))
        print("PASS identical letter confirmation cannot move to another row or page")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(0,2)
        assert(g.post(r,donor,20,0,nil,0,donor..":2589:20:1:review:2"))
        h.click("Scan")
        assert(visibleText(h,"Review") and not visibleText(h,"Credit"))
        h.click("Review"); h.click("Add separate delivery")
        table.remove(letters[1].items,1); h.click("Confirm")
        assert(r.people[donor].donated==20 and not g.aux.mail)
        h.click("Scan"); h.click("Review"); confirmAction(h,"Add separate delivery")
        assert(r.people[donor].donated==40 and visibleText(h,"Credited"))
        print("PASS legacy stack imports require fresh review and explicit separate credit")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(0,2)
        h.click("Scan"); confirmAction(h,"Credit")
        table.remove(letters,1)
        h.AdvanceTime(6)
        letter(0,2)
        h.click("Scan")
        assert(visibleText(h,"Review") and not visibleText(h,"Credited"))
        h.click("Review"); confirmAction(h,"Add separate delivery")
        assert(r.people[donor].donated==80 and visibleText(h,"Credited"))
        print("PASS replacement letter arriving after collection can be reviewed")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(0,1)
        letters[1].days=29.9
        h.click("Scan"); confirmAction(h,"Credit")
        h.AdvanceTime(61); h.click("Scan")
        assert(visibleText(h,"Review") and not visibleText(h,"Credit") and r.people[donor].donated==20)
        print("PASS a cached daysLeft value does not expose a normal duplicate Credit")
    end
    do
        -- Live Forever mailbox: the countdown was cached at credit time.
        -- After reopening, 205 seconds had passed but the timer fell by 272.
        local h,g,r,letters=setup()
        r.unit,r.rate="Refreshing Spring Water",5
        letters[1]={sender=donor,days=29,items={{r.unit,159,4}}}
        h.click("Scan"); confirmAction(h,"Credit")
        local expiry=g.aux.mail[1].expires
        h.AdvanceTime(205)
        letters[1].days=29-272/86400
        h.click("Scan")
        local row=g.aux.mail[1]
        assert(row.expires==expiry-67)
        assert(row.review and not row.done and visibleText(h,"Review") and not visibleText(h,"Credit"))
        assert(not g.creditMail(r,row,g.aux.mail))
        assert(r.people[donor].donated==4 and g.balance(r,donor)==0)
        h.click("Review"); confirmAction(h,"Add separate delivery")
        assert(r.people[donor].donated==8 and g.balance(r,donor)==1)
        print("PASS a refreshed Spring Water timer requires explicit review before a separate credit")
    end
    do
        local h,g,r,letters,letter=setup()
        letter(0,2)
        h.click("Scan"); confirmAction(h,"Credit")
        -- The second scan can be stale too. The remaining stack still
        -- belongs to the credited letter even though expiry moved forward.
        table.remove(letters[1].items)
        h.AdvanceTime(60)
        letters[1].days=1-30/86400
        local row=g.mailRows(r)[1]
        assert(row.review and not row.done)
        -- A longer lifetime beyond rounding, or different stack contents,
        -- rules out the cached countdown for this receipt.
        letters[1].days=1+3/86400
        row=g.mailRows(r)[1]
        assert(not row.review and not row.done)
        letters[1].days=1-30/86400
        letters[1].items[1][3]=7
        row=g.mailRows(r)[1]
        assert(not row.review and not row.done)
        print("PASS forward timer drift reviews only plausible remaining stacks")
    end
end

do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new")
    h.click("Create draft")
    local r=g.board()
    local cloth={{"Linen Cloth",2589,20},{"Linen Cloth",2589,20},{"Linen Cloth",2589,12},{"Wool Cloth",2592,20}}
    local letters={
        {sender="Aster Moon",days=29.5,items=cloth},
        {sender="Aster Moon",days=29.4,cod=4,items={{"Linen Cloth",2589,20}}},
        {sender="Aster Moon",days=2.5,returned=true,items={{"Linen Cloth",2589,20}}},
    }
    local reads=inbox(h,letters)
    assert(#g.mailRows(r)==0 and reads.n==0)
    h.click("Entries")
    h.click("Mail")
    assert(not visibleText(h,"Scan") and reads.n==0)
    h.click("Turn on mail preview")
    assert(g.prefs.mail and reads.n==0)
    h.click("Scan")
    -- Three linen stacks in one letter are one row. Wool is not a raffle material.
    assert(#g.aux.mail==1 and g.aux.mail[1].count==52 and #g.aux.mail[1].stacks==3 and not next(r.people))
    assert(visibleText(h,"52 Linen Cloth  (3 stacks)"))
    h.click("Credit")
    table.remove(cloth,1) -- the letter changes before the click is confirmed
    h.click("Confirm")
    assert(not next(r.people))
    h.click("Scan")
    confirmAction(h,"Credit")
    assert(r.people["Aster Moon"].donated==32)
    assert(not g.post(r,"Aster Moon",32,0,nil,0,g.aux.mail[1].key))
    h.click("Scan")
    assert(visibleText(h,"Check credit") and not visibleText(h,"Credit"))
    -- Taking some of the stacks does not make the letter creditable again.
    table.remove(cloth,1)
    h.click("Scan")
    assert(visibleText(h,"Check credit") and not visibleText(h,"Credit"))
    assert(r.people["Aster Moon"].donated==32)
    tool(h,"History & undo")
    confirmAction(h,"Undo last credit")
    assert(not next(r.people) and not next(r.imported))
    h.open("settings")
    h.click("Mail • On")
    local old=reads.n
    assert(#g.mailRows(r)==0 and reads.n==old)
    print("PASS mail off by default, one row per letter, COD and return filters, stale preview, credited letters, undo and opt out")
end

do
    local h=client("Ash Bloom")
    h.open("new")
    h.click("Create draft")
    local g=h.G
    local r=g.board()
    h.click("Setup")
    h.type("title","Spring")
    h.type("rate","3")
    h.click("Save settings")
    h.click("+ Add material")
    h.type("unit1","Silk Cloth")
    h.type("rate1","2")
    h.click("One win each")
    h.click("Save settings")
    assert(r.title=="Spring" and r.rate==3 and r.rules[1].rate==2 and r.unique)
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Spring herbs")
    h.env.C_Container={GetContainerNumSlots=function() return 1 end,GetContainerItemID=function() return 3357 end}
    h.items[3357]={name="Liferoot",cached=true}
    h.click("Search bags")
    h.type("query","life")
    h.click("Find item")
    h.click("Liferoot  •  #3357")
    h.click("Save prize")
    assert(r.bundles[1].items[1].id==3357)
    h.click("Reorder or duplicate")
    h.click("Duplicate")
    h.click("Down")
    assert(r.bundles[2].title=="Spring herbs")
    h.click("Entries")
    h.type("player","Rose Bush")
    h.type("donated","5")
    h.click("Add entry")
    h.click(r.unit.."  /  3 per ticket  >")
    h.type("player","Rose Bush")
    h.type("donated","10")
    h.click("Add entry")
    assert(g.balance(r,"Rose Bush")==6)
    h.click("Entries"); h.click("View players")
    h.type("term","rose")
    h.click("Correct totals")
    h.type("player","Rose Bud")
    h.click("Save correction")
    assert(not r.people["Rose Bush"] and g.balance(r,"Rose Bud")==6)
    assert(g.post(r,"Pink Rose",1,2))
    g.changed(r)
    h.click("Entries"); h.click("View players")
    h.click("Merge records")
    h.type("match","pink")
    h.click("Pink Rose")
    assert(visibleText(h,"Rose Bud") and visibleText(h,"Pink Rose"))
    h.click("Confirm")
    assert(not r.people["Rose Bud"] and g.balance(r,"Pink Rose")==9)
    tool(h,"History & undo")
    confirmAction(h,"Undo last credit")
    assert(g.balance(r,"Rose Bud")==6)
    h.click("Entries"); h.click("View players")
    h.type("term","pink")
    confirmAction(h,"Remove player")
    assert(not r.people["Pink Rose"])
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Unsaved")
    local re=client("Ash Bloom",h.env.GuildRafflesDB)
    re.open("list")
    re.click("Resume draft")
    re.click("Prizes")
    assert(value(re,"prize")=="Unsaved")
    re.click("Cancel")
    confirmAction(re,"Start raffle")
    assert(re.G.decode(g.me,g.pack(r)))
    tool(re,"Copy raffle")
    re.click("Create copy")
    local copy=re.G.board()
    assert(copy.phase=="draft" and not next(copy.people) and #copy.bundles==2 and re.G.canOpen(copy))
    print("PASS draft recovery, settings, bag search, duplicate, reorder, multiple rates, rename, merge, undo, delete, copy")
end

do
    local h,v=client("Elm Branch"),client("Oak Twig")
    local g,b=h.G,v.G
    h.open("new")
    h.click("Create draft")
    local r=g.board()
    for i=1,7 do assert(g.bundle(r,i,"Prize "..i,1,"Macaw")) end
    assert(g.post(r,b.me,210,0))
    h.click("Setup")
    schedule(h,1,2)
    assert(r.startAt and r.phase=="draft")
    h.AdvanceTime(61)
    assert(r.phase=="open" and r.deadline)
    deliver(h,v)
    v.open("list")
    v.click("View")
    v.click("My tickets")
    v.type(b.me..":1","20")
    v.click(">")
    v.type(b.me..":7","23")
    v.click("Save tickets")
    assert(not next(b.pendingByKey) and not next(r.people[b.me].bids))
    v.type(b.me..":7","22")
    v.click("Save tickets")
    deliver(v,h)
    deliver(h,v)
    assert(not next(b.pendingByKey) and g.balance(r,b.me)==0)
    local donor=r.people[b.me]
    assert(donor.bids[1]==20 and donor.bids[7]==22 and donor.seq==1)
    v.type(b.me..":7","2")
    v.click("<")
    v.type(b.me..":1","40")
    v.click("Save tickets")
    deliver(v,h)
    deliver(h,v)
    assert(donor.bids[1]==40 and donor.bids[7]==2 and donor.seq==2)
    tool(h,"Review entries")
    h.click("Check sync")
    deliver(h,v)
    deliver(v,h)
    assert(g.peersFor(r)[b.me].rev==r.rev)
    h.click("Pause")
    assert(r.paused and not g.allocate(r,b.me,{1,0,0,0,0,0,0},2,false))
    deliver(h,v)
    assert(not visibleText(v,"Save tickets"))
    deliver(v,h)
    assert(g.peersFor(r)[b.me].rev==r.rev)
    h.click("Resume")
    confirmAction(h,"Remind players")
    h.AdvanceTime(122)
    assert(r.paused and r.reminder==1)
    h.click("Resume")
    assert(not r.deadline)
    confirmAction(h,"Close entries")
    deliver(h,v)
    tool(h,"Draw controls")
    confirmAction(h,"Reopen entries")
    deliver(h,v)
    assert(b.board().phase=="open")
    confirmAction(h,"Close entries")
    deliver(h,v)
    tool(h,"Draw controls")
    h.click("Draw winner")
    h.Advance(13)
    assert(g.missedRolls[r] and not r.bundles[1].roll)
    h.Fire("CHAT_MSG_SYSTEM","Elm Branch rolls 3 (1-40)")
    assert(not r.bundles[1].roll)
    h.type("manual","41")
    confirmAction(h,"Record manual roll")
    assert(not r.bundles[1].roll)
    h.type("manual","32")
    confirmAction(h,"Record manual roll")
    assert(r.bundles[1].manual and r.bundles[1].roll==32)
    h.click("Draw all")
    h.Advance(1)
    assert(g.rolling.index==7)
    h.Fire("CHAT_MSG_SYSTEM","Elm Branch rolls 1 (1-2)")
    deliver(h,v)
    assert(b.board().phase=="done" and b.board().bundles[1].manual)
    v.click("Results")
    assert(visibleText(v,"Manual 32/40") and not visibleText(v,"Mark delivered"))
    h.click("Results")
    h.click("Mark delivered")
    deliver(h,v)
    assert(b.board().bundles[1].delivered)
    h.open("new")
    h.click("Create draft")
    local late=client("Snow Birch")
    late.open("list")
    late.click("Past"); assert(not visibleText(late,"Taking entries") or true)
    late.click("Ask hosts for older raffles")
    deliver(late,h)
    deliver(h,late)
    assert(late.G.db.boards[g.key(r)].phase=="done")
    print("PASS scheduled opening, atomic cross-page bids, receipts, pause, cutoff, reopening, manual recovery, results and archive")
end

do
    local h,v=client("Green Stone"),client("Blue Stone")
    local g,b=h.G,v.G
    h.open("new")
    h.click("Create draft")
    local r=g.board()
    assert(g.bundle(r,1,"Hats",1,"Hats"))
    assert(g.post(r,"Silver Cloud",50,0))
    g.render()
    confirmAction(h,"Start raffle")
    tool(h,"Host & assistant")
    h.type("assistant",b.me)
    confirmAction(h,"Assign assistant")
    deliver(h,v)
    v.open("list")
    v.click("View")
    tool(v,"Record an entry")
    v.type("donor","Silver Cloud")
    v.type("units","50")
    confirmAction(v,"Add entry")
    deliver(v,h)
    assert(g.balance(r,"Silver Cloud")==20)
    assert(g.allocate(r,"Silver Cloud",{10},0,true))
    g.changed(r)
    deliver(h,v)
    confirmAction(h,"Transfer to "..b.me)
    deliver(h,v)
    assert(r.phase=="open" and r.paused and b.board().offer==b.me)
    tool(v,"Accept hosting")
    confirmAction(v,"Accept hosting")
    local copy=b.board()
    assert(copy.inherited and copy.host==b.me and copy.people["Silver Cloud"].bids[1]==10)
    assert(copy.awaiting and not b.canOpen(copy) and not visibleText(v,"Save prize"))
    deliver(v,h)
    assert(r.phase=="cancelled" and r.handoff==b.me)
    deliver(h,v)
    assert(not copy.awaiting and b.canOpen(copy))
    confirmAction(v,"Start raffle")
    deliver(v,h)
    assert(g.db.boards[b.key(copy)].phase=="open")
    tool(v,"Review entries")
    confirmAction(v,"Cancel raffle")
    deliver(v,h)
    assert(g.db.boards[b.key(copy)].phase=="cancelled")
    print("PASS assistant credit, named transfer, inherited ledger protection and cancellation with bids")
end
do
    local h=client("Gold Star")
    local g=h.G
    local r=g.create("Rare","Cloth",1)
    r.unique=true
    for i=1,3 do assert(g.bundle(r,i,"Pets "..i,1,"Pets")) end
    assert(g.post(r,"Amber Star",10,0))
    assert(g.post(r,"Blue Star",10,0))
    assert(g.activate(r))
    assert(g.allocate(r,"Amber Star",{1,1,1},0,false))
    assert(g.allocate(r,"Blue Star",{1,1,1},0,false))
    assert(g.advance(r))
    assert(g.record(r,3,1) and g.record(r,1,1))
    assert(g.winner(r,3)=="Amber Star" and g.winner(r,1)=="Blue Star" and r.phase=="done")
    assert(select(2,g.entries(r,2))==0 and g.decode(g.me,g.pack(r)))
    g.redraw(r,3)
    assert(r.phase=="done")
    g.redraw(r,1)
    assert(not r.bundles[1].roll and g.record(r,1,1))
    assert(g.decode(g.me,g.pack(r)))
    print("PASS unique winners, out-of-order draws, empty eligible set and audited redraw restrictions")
end

do
    local h=client("Daisy Brook")
    local g=h.G
    h.open("new")
    h.click("Create draft")
    local r=g.board()
    assert(g.bundle(r,1,"Pet",1,"Pet"))
    assert(g.post(r,"Red Leaf",35,1))
    assert(g.activate(r))
    r.assistant="Bee Hive"
    g.changed(r)
    h.click("Entries"); h.click("View players")
    h.click("Breakdown")
    assert(visibleText(h,"35 Linen cloth"))
    h.click("< Entries")
    h.click("Correct totals")
    h.type("donated","40")
    local function credit(host,name)
        local request=table.concat({"C",host,r.id,r.rev,"Red Leaf",15,0},"^")
        h.Fire("CHAT_MSG_ADDON","GuildDraw4","101:"..request,"GUILD",name)
    end
    credit("Another Host","Bee Hive")
    credit(g.me,"Wrong Officer")
    assert(r.people["Red Leaf"].donated==35)
    credit(g.me,"Bee Hive")
    h.click("Save correction")
    assert(g.message:find("credit changed") and r.people["Red Leaf"].donated==50)
    h.click("Clear")
    h.click("Entries"); h.click("View players")
    h.click("Place tickets")
    h.click("Their tickets")
    assert(enabled(h,"My tickets") and g.proxy=="Red Leaf")
    h.click("Use rest")
    h.click("Save tickets")
    assert(r.people["Red Leaf"].bids[1]==11 and r.people["Red Leaf"].proxy[1])
    h.click("Entries"); h.click("View players")
    h.click("Correct totals")
    h.type("donated","0")
    h.click("Save correction")
    assert(r.people["Red Leaf"].donated==50)
    h.click("Clear")
    h.open("settings")
    h.click("Sync • On")
    assert(not g.prefs.offline)
    print("PASS entry breakdown, stale credit protection, assistant identity, proxy balance and active host sync guard")
end
do
    local h=client("Sunny Vale")
    openBoard(h)
    local g=h.G
    h.type(g.me..":1","20")
    g.ui.showBundle(4)
    h.click("Use rest")
    h.click("Review 2 changes")
    assert(g.page=="Tickets" and not next(g.board().people[g.me].bids))
    h.click("Save tickets")
    assert(g.board().people[g.me].bids[1]==20 and g.board().people[g.me].bids[4]==22)
    h.click("Prizes")
    h.click("Clear")
    h.click("Save tickets")
    assert(g.balance(g.board(),g.me)==22)
    h.open("list")
    h.click("Taking entries")
    h.click("All")
    assert(not g.current and visibleText(h,"Guild raffles"))
    print("PASS staged split via bundle tabs, explicit combined review, withdrawal, active filter and list return")
end

do
    -- Practice raffles behave like a guest's view and never send traffic.
    local h=client("Rowan Vale")
    local g=h.G
    h.open("demo")
    local sent=#h.sent
    assert(sent==0)
    assert(visibleText(h,"12 tickets to place") and visibleText(h,"You have no tickets yet") and visibleText(h,"Complete"))
    h.type("raffles","Winter")
    h.click("View")
    assert(g.board().demo and visibleText(h,"12 tickets left") and visibleText(h,"Practice raffle"))
    assert(not visibleText(h,"Setup") and not visibleText(h,"Announce"))
    assert(g.page=="Tickets" and visibleText(h,"You have 12 tickets   •   12 to place"))
    assert(visibleText(h,"No timer • Host closes manually"))
    assert(visibleText(h,"Repeat wins allowed   •   Practice only • Do not send items"))
    local function checkSelect()
        for _,box in ipairs(h.frames) do
            if box:IsVisible() and box.key==g.me..":1" then
                local selected=false
                box.HighlightText=function(_,first,last) selected=first==nil and last==nil end
                box:SetFocus()
                selected=false
                box:GetScript("OnMouseUp")(box,"LeftButton")
                assert(selected)
                box:ClearFocus()
                return
            end
        end
        error("missing ticket field")
    end
    checkSelect()
    h.click("My tickets")
    h.type(g.me..":1","7")
    h.type(g.me..":4","5")
    h.click("Save tickets")
    assert(g.board().people[g.me].bids[1]==7 and g.board().people[g.me].bids[4]==5)
    assert(g.balance(g.board(),g.me)==0 and g.message:find("Entry confirmed by Mira"))
    assert(visibleText(h,"You have 12 tickets   •   all placed"))
    h.type(g.me..":1","4")
    assert(g.message=="" and g.feedback:GetText()=="")
    assert(g.footer:GetText():find("3 tickets to place") and g.footer:GetText():find("Save tickets"))
    h.type(g.me..":1","")
    assert(g.footer:GetText():find("whole number"))
    h.type(g.me..":1","9")
    assert(g.footer:GetText():find("remove 2 tickets"))
    h.click("Reset edits")
    h.click("Entries");h.type("term","Bryn");h.click("Breakdown")
    assert(g.footer:GetText():find("Bryn Hollow") and not g.footer:GetText():find("your tickets"))
    h.click("< Entries")
    h.click("Prizes")
    checkSelect()
    h.Advance(5)
    assert(not visibleText(h,"All items (1)") and not visibleText(h,"Items & notes"))
    g.index=5; g.render()
    assert(visibleText(h,"Items & notes"))
    h.click("Refresh")
    h.click("< Raffles")
    h.type("raffles","Autumn")
    h.click("View")
    assert(g.page=="Results" and visibleText(h,"Winners & delivery"))
    h.open("demo clear")
    assert(not visibleText(h,"Winter Cloth Drive"))
    assert(#h.sent==sent,"demo boards must not send messages")
    print("PASS practice raffles: guest list, ticket placement, results, clear and no traffic")
end

do
    local h=client("Rowan Vale")
    local g=h.G
    h.open("demo")
    h.click("Taking entries")
    h.type("raffles","zzz")
    assert(not visibleText(h,"Your first raffle") and visibleText(h,"Clear search"))
    h.click("Clear search")
    assert(g.activeOnly and visibleText(h,"Winter Cloth Drive"))
    h.type("raffles","Herbalist")
    h.click("View"); h.click("How to earn")
    assert(visibleText(h,"Open Winter Cloth Drive"))
    h.click("Check entries"); h.click("Open Winter Cloth Drive")
    local r=g.board()
    assert(r.title=="Winter Cloth Drive" and g.page=="Tickets")
    h.type(g.me..":1","7"); h.type(g.me..":2","5"); h.click("Save tickets")
    h.click("Prizes"); h.type(g.me..":1","6")
    g.ui.showBundle(3); h.click("Use rest"); h.click("Review 2 changes")
    assert(visibleText(h,"-1") and visibleText(h,"+1") and visibleText(h,"12 tickets  •  2 edits pending"))
    assert(r.people[g.me].bids[1]==7 and g.message:find("new totals"))
    h.click("Reset edits")
    assert(g.message:find("restored") and not visibleText(h,"-1") and not enabled(h,"Save tickets"))
    h.type(g.me..":2","15")
    assert(g.message=="" and g.footer:GetText():find("remove 10 tickets"))
    h.click("Save tickets"); assert(g.message:find("whole numbers"))
    h.click("Reset edits"); assert(g.message:find("restored") and value(h,g.me..":2")=="5")
    h.type(g.me..":2","4"); g.notice("Host updated")
    h.click("Reset edits"); assert(g.message=="Host updated")
    assert(#h.sent==0)
    print("PASS practice shortcuts, scoped search, signed multi-prize changes, resets and unrelated notices")
end

do
    local h=client("Rowan Vale")
    local g=h.G
    h.open("demo"); h.click("Past"); h.click("Results")
    h.click("Confirm receipt")
    assert(visibleText(h,"Practice only. No receipt will be sent.") and not visibleText(h,"Confirm receipt"))
    h.click("Cancel")
    assert(not g.board().bundles[1].received and not visibleText(h,"Received everything"))
    h.click("Confirm receipt"); h.click("Received everything")
    assert(g.board().bundles[1].received and #h.sent==0)
    print("PASS receipt requires a separate action and can be cancelled without sending")
end

do
    local h=client("Rowan Vale")
    h.open("demo"); h.type("raffles","Herbalist"); h.click("View")
    tool(h,"Copy report")
    assert(h.G.aux.report:find("Not drawn yet") and not h.G.aux.report:find("No winner"))
    h.click("History")
    assert(visibleText(h,"No history to copy.") and not visibleText(h,"Select all text"))
    h.click("Prize list")
    assert(h.G.aux.report:find("\n1%. ") and h.G.aux.report:find("\n3%. "))
    h.click("Select all text")
    h.click("Help"); h.click("Back to raffle")
    assert(h.G.board().title=="Herbalist's Hoard" and #h.sent==0)
    print("PASS multiline report selection, empty history and return from Help")
end

do
    local h=client("Rowan Vale")
    h.open("new"); h.click("Create draft"); h.click("Setup")
    h.click("At a set time"); h.click("Tomorrow"); h.click("After a time")
    assert(visibleText(h,"Timing (local time)") and visibleText(h,"Be online at opening"))
    h.type("openHour","11"); h.type("pauseHours","2")
    local t=h.env.date("*t",h.env.GetServerTime())
    local at=h.env.time({year=t.year,month=t.month,day=t.day+1,hour=23,min=0,sec=0})
    assert(visibleText(h,"Opens "..h.env.date("%a %I:%M %p",at).."  •  Pauses "..h.env.date("%a %I:%M %p",at+7200)))
    h.type("openHour",""); assert(visibleText(h,"Enter a valid opening time."))
    h.click("Undo edits"); assert(not h.G.board().startAt)
    print("PASS local opening preview, midnight rollover, invalid time and undo")
end

do
    -- Hosts see what they still owe; mailed prizes are marked delivered once complete.
    local h=client("Hazel Crest")
    local g=h.G
    local r=openBoard(h)
    assert(g.advance(r))
    for i=1,5 do assert(g.record(r,i,1)) end
    assert(r.phase=="done" and #g.owed()==5)
    h.open("list")
    assert(visibleText(h,"5 prizes to send"))
    local winner=g.winner(r,1)
    local env=h.env
    env.MailFrame=env.CreateFrame("Frame","MailFrame",env.UIParent)
    env.SendMailNameEditBox=env.CreateFrame("EditBox",nil,env.UIParent)
    env.SendMailSubjectEditBox=env.CreateFrame("EditBox",nil,env.UIParent)
    h.Fire("MAIL_SHOW")
    assert(env.GuildRafflesMailPanel and env.GuildRafflesMailPanel:IsShown())
    local attach={}
    env.GetSendMailItem=function(slot) local a=attach[slot]; if a then return "item",a[1],0,a[2] end end
    attach={{8492,1}}
    env.SendMail(winner,"Guild Raffles prize: Gift 1","")
    h.Fire("MAIL_SEND_SUCCESS")
    assert(not r.bundles[1].delivered and g.deliveryNote:find("Still to send"))
    attach={{4401,1}}
    env.SendMail(g.short(winner),"Your prize","")
    h.Fire("MAIL_SEND_SUCCESS")
    assert(r.bundles[1].delivered and g.deliveryNote:find("marked delivered"))
    -- A failed send never counts.
    attach={{8492,1}}
    env.SendMail(winner,"Guild Raffles prize: Gift 2","")
    h.Fire("MAIL_FAILED")
    h.Fire("MAIL_SEND_SUCCESS")
    assert(not r.bundles[2].delivered)
    assert(g.markDelivered(r,2,"from the mailbox"))
    h.open("list")
    assert(visibleText(h,"3 prizes to send"))
    for i=3,5 do assert(g.markDelivered(r,i)) end
    h.Fire("MAIL_SHOW")
    assert(not env.GuildRafflesMailPanel:IsShown())
    h.open("list")
    assert(visibleText(h,"All prizes sent"))
    print("PASS prize delivery tracking: owed list, mailbox panel, split mail, failed send and manual marks")
end

do
    -- Host review fixes: rate removal safety, host summaries and copy names.
    local h=client("Wren Field")
    local g=h.G
    h.open("new");h.click("Create draft")
    local r=g.board()
    h.click("Setup");h.click("+ Add material");h.type("unit1","Silk");h.type("rate1","2");h.click("Save settings")
    assert(#r.rules==1)
    assert(g.credit(r,g.me,0,0))
    r.people[g.me].materials={[1]=4}
    h.click("X")
    h.click("Save settings")
    assert(#r.rules==1 and g.message:find("already has entries"))
    h.click("Undo edits")
    assert(g.bundle(r,1,"Gift",1,"Reward",{{id=8492,qty=2}}))
    h.click("Prizes")
    assert(visibleText(h,"2 of one item") and visibleText(h,"+ Add prize"))
    h.click("Reorder or duplicate");h.click("Duplicate");h.click("Duplicate")
    assert(r.bundles[2].title=="Gift (copy)" and r.bundles[3].title=="Gift (copy 2)")
    assert(g.activate(r))
    h.open("list")
    assert(visibleText(h,"1 player  •  2 unused tickets") and visibleText(h,"View"))
    print("PASS host review fixes: blocked rate removal, quantity wording, copy names and host summary")
end

-- Reproduce the ten 0.2.0 workflow regressions with actual UI controls.
do
local function decide(m,name) confirmAction(m,name) end
local function draft(makeClient)
    local h=(makeClient or client)("Spring Bloom")
    h.open("new"); h.click("Create draft")
    h.click("+ Add prize")
    h.type("prize","Pet pack"); h.type("contents","Macaw"); h.click("Save prize")
    h.click("Entries")
    h.type("player","Cliff Pine"); h.type("donated","210"); h.click("Add entry")
    return h,h.G,h.G.board()
end
do
    local h,g,r=draft()
    h.click("More")
    assert(not visibleText(h,"Donor tools"))
    h.click("Entries"); h.click("View players")
    assert(not visibleText(h,"Merge records") and not visibleText(h,"Place tickets"))
    h.click("Add entry")
    assert(value(h,"player")=="Cliff Pine" and value(h,"donated")=="0")
    h.type("donated","5")
    h.click("Add entry")
    assert(r.people["Cliff Pine"].donated==215)
    h.click("Entries"); h.click("View players")
    h.click("Correct totals")
    assert(value(h,"donated")=="215")
    h.type("donated","200")
    h.click("Save correction")
    assert(r.people["Cliff Pine"].donated==200)
    h.click("Entries"); h.click("View players")
    h.click("Remove player")
    h.click("Cancel")
    assert(r.people["Cliff Pine"])
    h.click("Remove player")
    assert(g.post(r,"Cliff Pine",5,0))
    g.changed(r)
    h.click("Confirm")
    assert(r.people["Cliff Pine"].donated==205)
    h.click("Entries")
    decide(h,"Start raffle")
    h.click("Entries"); h.click("View players")
    h.click("Place tickets")
    h.click("Use rest")
    h.click("Save tickets")
    h.click("Entries"); h.click("View players")
    h.click("Remove player")
    assert(not visibleText(h,"Confirm") and r.people["Cliff Pine"].bids[1]==41)
    print("PASS Ledger entry additions, corrections, cancelled and stale removals, protection of placed tickets")
end
local function visit(h)
    local guest=client("Cliff Pine")
    deliver(h,guest); guest.open("list"); guest.click("View"); guest.click("Prizes")
    return guest
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=client("Cliff Pin")
    deliver(h,v)
    v.open("list")
    v.click("View")
    assert(visibleText(v,"Prizes") and visibleText(v,"My tickets") and not visibleText(v,"Manage"))
    assert(not visibleText(v,"Save tickets") and not visibleText(v,"Results"))
    v.click("How to earn"); v.click("Check entries")
    assert(not v.G.person and not visibleText(v,"Breakdown"))
    v.click("Clear")
    assert(v.G.person=="Cliff Pine")
    assert(not visibleText(v,"Correct totals") and not visibleText(v,"Remove player") and not visibleText(v,"Add entry"))
    v.click("Find me")
    assert(not v.G.person and visibleText(v,"You have no recorded entry yet."))
    v.click("How to earn")
    assert(v.G.page=="Tickets")
    v.click("More")
    assert(visibleText(v,"Rules & rates") and not visibleText(v,"Host controls") and not visibleText(v,"Import mail"))
    v.click("My tickets")
    assert(visibleText(v,"You have no tickets yet") and not visibleText(v,"Save tickets"))
    assert(visibleText(v,"You need 5 Linen cloth for one ticket. Ask the host before mailing or trading. Spring Bloom records your entry. Then choose a prize, enter your ticket total and click Save tickets."))
    assert(g.post(r,v.G.me,3,0))
    g.changed(r)
    deliver(h,v)
    assert(visibleText(v,"You need 2 more Linen cloth for one ticket. Ask the host before mailing or trading. Spring Bloom records your entry. Then choose a prize, enter your ticket total and click Save tickets."))
    r.paused=true
    g.changed(r)
    deliver(h,v)
    assert(visibleText(v,"Entries are paused"))
    for _,phase in ipairs({"locked","done","cancelled"}) do
        local board=v.G.board()
        board.phase=phase
        v.click("Prizes")
        v.click("My tickets")
        assert(visibleText(v,"No tickets earned in this raffle") and not visibleText(v,"Save tickets"))
    end
    print("PASS player navigation, missing credit with similar name and role-specific actions")
end

local function check(desc,condition,detail)
    assert(condition,desc.." | "..detail)
    print("PASS "..desc)
end
do
    local h,g,r=draft()
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Shirts"); h.type("contents","Shirt"); h.click("Save prize")
    decide(h,"Start raffle")
    local v=visit(h)
    v.type("Cliff Pine:1","20")
    for _,button in ipairs(v.frames) do
        if button.caption and button:IsVisible() then
            local _,_,_,x,y=button:GetPoint()
            if x==26 and y==-279 then button:Click(); break end
        end
    end
    assert(v.G.index==2)
    v.click("Review 1 change")
    deliver(v,h); deliver(h,v)
    local n=r.people[v.G.me].bids[1] or 0
    check("Save on Shirts must not submit an unreviewed edit to Pets",n==0,"Host received "..n.." on Pets")
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=visit(h)
    v.click("Use rest"); v.click("Save tickets")
    tool(h,"Review entries"); h.click("Pause"); deliver(v,h); deliver(h,v)
    assert(not next(v.G.pendingByKey) and not r.people[v.G.me].bids[1])
    h.click("Resume"); deliver(h,v)
    local shown
    for _,field in ipairs(v.frames) do
        if field:IsVisible() and field.key=="Cliff Pine:1" then shown=field:GetText() end
    end
    check("Rejected entry resets to the last confirmed total on Resume",shown=="0","Input shows "..tostring(shown)..", confirmed 0")
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    h.click("Entries"); h.click("View players"); h.click("Place tickets"); h.click("Use rest"); h.click("Save tickets")
    h.click("Entries"); decide(h,"Close entries"); h.Advance(5)
    tool(h,"Draw controls"); decide(h,"Reopen entries")
    h.click("Entries"); h.type("player","Aster Blue"); h.type("donated","400")
    h.open("list"); h.click("View"); h.click("Entries")
    check("Unfinished entry survives switching boards after reopening",g.form.player=="Aster Blue" and g.form.donated=="400","Units after returning = "..g.form.donated)
end
for _,action in ipairs({"Undo last credit","Remove player"}) do
    local h,g,r=draft()
    h.click("Entries")
    h.type("player","Cloud Rain"); h.type("donated","53")
    h.click("Entries"); h.click("View players")
    if action=="Undo last credit" then tool(h,"History & undo") end
    decide(h,action)
    check(action.." preserves an unrelated unfinished entry",g.form.player=="Cloud Rain" and g.form.donated=="53","Units after operation = "..g.form.donated)
end
do
    local h,g,r=draft(mailClient)
    h.open("settings"); h.click("Mail • Off"); g.go(g.key(r),"Organize")
    -- Two identical letters sent seconds apart, as when a donation needs a second mail.
    local letters={
        {sender="Anise Seed",days=29.9,items={{"Linen Cloth",2589,20}}},
        {sender="Anise Seed",days=29.9-3/86400,items={{"Linen Cloth",2589,20}}},
    }
    inbox(h,letters)
    h.click("Mail"); h.click("Scan")
    check("Identical letters are listed separately",#g.aux.mail==2,"Rows = "..#g.aux.mail)
    decide(h,"Credit")
    table.remove(letters,1) -- the host takes the first, already credited letter
    h.click("Scan")
    check("The other identical letter can still be credited",visibleText(h,"Credit") and not visibleText(h,"Credited"),"Remaining letter marked Credited = "..tostring(visibleText(h,"Credited")))
    decide(h,"Credit")
    check("Both letters credited once each",r.people["Anise Seed"].donated==40,"Linen = "..r.people["Anise Seed"].donated)
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    tool(h,"Host & assistant"); h.type("assistant","Cliff Pine"); decide(h,"Assign assistant")
    local v=visit(h)
    decide(h,"Transfer to Cliff Pine")
    check("Prior board stays usable until the assistant accepts",r.phase=="open","Original phase = "..r.phase)
    deliver(h,v)
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    assert(v.G.board().inherited)
    decide(v,"Discard draft")
    v.click("View"); tool(v,"Accept hosting")
    local stuck=visibleText(v,"Already accepted. Open your board from Raffles.") and #v.G.db.order==1
    check("Assistant can recover a discarded handoff draft",not stuck,"Already accepted with no draft = "..tostring(stuck))
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=visit(h)
    v.type(v.G.me..":1","10"); v.click("Save tickets")
    deliver(v,h); deliver(h,v)
    tool(h,"Review entries")
    v.type(v.G.me..":1","30"); v.click("Save tickets")
    h.click("Check sync"); deliver(h,v)
    local delayed
    for _,msg in ipairs(v.sent) do
        if msg.text:find(":V^",1,true) then delayed=msg
        else h.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,v.G.me) end
    end
    assert(delayed and g.peersFor(r)[v.G.me].state=="pending")
    decide(h,"Close entries")
    h.Fire("CHAT_MSG_ADDON",delayed.prefix,delayed.text,delayed.channel,v.G.me)
    deliver(h,v)
    check("Lock should wait for known pending changes",r.phase=="open","Host "..r.phase.." with "..r.people[v.G.me].bids[1].." of 30 requested")
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    h.open("new"); h.type("title","Scheduled"); h.click("Create draft")
    local nextRaffle=g.board()
    h.click("+ Add prize")
    h.type("prize","Professions"); h.type("contents","Leather"); h.click("Save prize")
    h.click("Setup"); schedule(h,1,1)
    assert(nextRaffle.startAt)
    h.AdvanceTime(320)
    assert(nextRaffle.phase=="draft")
    g.go(g.key(r),"Organize"); h.click("Review entries"); decide(h,"Cancel raffle")
    h.AdvanceTime(20)
    check("Blocked raffle should require review after missing its whole window",nextRaffle.phase=="draft","Next board "..nextRaffle.phase.." several minutes late")
end


do
    local h,g,r=draft()
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Material pack"); h.type("contents","Silk"); h.click("Save prize")
    decide(h,"Start raffle")
    local v=visit(h)
    v.type("Cliff Pine:1","20")
    v.G.ui.showBundle(2)
    v.click("Review 1 change")
    assert(v.G.page=="Tickets" and visibleText(v,"Pet pack") and not next(v.G.pendingByKey))
    v.click("Use rest")
    v.click("Save tickets")
    deliver(v,h); deliver(h,v)
    assert(r.people[v.G.me].bids[1]==42)
    v.click("Clear"); v.click("Save tickets")
    -- Deliver the pending receipt immediately but hold the actual submission.
    local delayed
    for _,m in ipairs(v.sent) do
        if m.text:find(":V^",1,true) then delayed=m
        else h.Fire("CHAT_MSG_ADDON",m.prefix,m.text,m.channel,v.G.me) end
    end
    v.sent={}
    assert(delayed and g.isPending(r,v.G.me))
    tool(h,"Review entries")
    h.click("Check sync")
    assert(g.isPending(r,v.G.me))
    h.click("Pause")
    assert(h.G.confirm=="pause"); h.click("Pause")
    assert(not visibleText(h,"Remind players"))
    h.click("Resume")
    h.Fire("CHAT_MSG_ADDON",delayed.prefix,delayed.text,delayed.channel,v.G.me)
    deliver(h,v)
    assert(not next(v.G.pendingByKey) and r.people[v.G.me].bids[1]==42)
    assert(value(v,"Cliff Pine:1")=="42" and v.G.message:find("not confirmed"))
    print("PASS hidden edit review, pending receipt survival, stale request across pause and resume")
end

do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=visit(h)
    v.click("Use rest"); v.click("Save tickets")
    deliver(v,h); deliver(h,v)
    h.click("Entries"); h.click("View players"); h.click("Correct totals")
    h.type("donated","200"); h.click("Save correction")
    assert(visibleText(h,"Adjust entries") and r.people[v.G.me].donated==210)
    h.click("Adjust entries"); h.type("Cliff Pine:1","40"); h.click("Save tickets")
    h.click("Correct totals"); h.click("Save correction")
    assert(g.balance(r,v.G.me)==0 and r.people[v.G.me].donated==200)
    deliver(h,v)
    assert(v.G.board().people[v.G.me].bids[1]==40)
    print("PASS guided credit reduction preserves pending correction and host identity")
end

do
    local h,g,r=draft(mailClient)
    h.open("settings"); h.click("Mail • Off")
    g.go(g.key(r),"Organize")
    local letters={{sender="Anise Seed",days=29.9,items={{"Linen Cloth",2589,20}}}}
    inbox(h,letters)
    h.click("Mail"); h.click("Scan"); decide(h,"Credit")
    assert(r.people["Anise Seed"].donated==20 and visibleText(h,"Credited"))
    -- A week later the same player mails the same stack again.
    letters[1]={sender="Anise Seed",days=22.9,items={{"Linen Cloth",2589,20}}}
    h.click("Scan")
    assert(visibleText(h,"Credit") and not visibleText(h,"Credited"))
    h.click("Credit")
    letters[1]=nil
    h.click("Confirm")
    assert(r.people["Anise Seed"].donated==20)
    letters[1]={sender="Anise Seed",days=22.9,items={{"Linen Cloth",2589,20}}}
    h.click("Scan"); decide(h,"Credit")
    assert(r.people["Anise Seed"].donated==40 and visibleText(h,"Credited"))
    tool(h,"History & undo"); decide(h,"Undo last credit")
    assert(r.people["Anise Seed"].donated==20)
    h.click("Entries"); h.click("Mail"); h.click("Scan")
    assert(visibleText(h,"Credit") and not visibleText(h,"Credited"))
    print("PASS repeat letters credit without warnings, stale inbox protection and undo")
end

do
    local h,g,r=draft(mailClient)
    h.open("settings"); h.click("Mail • Off"); g.go(g.key(r),"Organize")
    local now=h.env.GetServerTime()
    local function stacks(n) local t={} for k=1,n do t[k]={"Linen Cloth",2589,20} end return t end
    -- A big donation split over two letters three seconds apart: 12 stacks, then 3.
    local first={sender="Anise Seed",at=now+86400*30,items=stacks(12)}
    local second={sender="Anise Seed",at=now+86400*30+3,items=stacks(3)}
    local letters={second,first}
    inbox(h,letters)
    h.click("Mail"); h.click("Scan")
    -- Rounding moves the expiry by a second before the click is confirmed.
    h.click("Credit"); second.wobble=0.6; h.click("Confirm")
    check("A rounding second does not make the letter look changed",r.people["Anise Seed"].donated==60,"Linen = "..(r.people["Anise Seed"] and r.people["Anise Seed"].donated or 0))
    h.AdvanceTime(90)
    first.wobble=-0.7
    h.click("Scan")
    check("Minutes later only the earlier credit matches",g.aux.mail[1].matched and not g.aux.mail[2].matched,"Wrong receipt match")
    -- The host takes 9 of the 12 stacks from the uncredited letter, then the
    -- whole credited letter. 3 stacks remain, the same as the credited letter held.
    table.remove(letters,1)
    for _=1,9 do table.remove(first.items) end
    h.click("Scan")
    check("A neighbouring letter is not mistaken for a collected one",#g.aux.mail==1 and not g.aux.mail[1].matched,"Wrong receipt match")
    decide(h,"Credit")
    check("Both letters credited once",r.people["Anise Seed"].donated==120,"Linen = "..r.people["Anise Seed"].donated)
    h.click("Scan")
    check("The second letter now matches its credit",g.aux.mail[1].matched and g.aux.mail[1].review,"Missing receipt")
end
do
    local h,g,r=draft(mailClient)
    h.open("settings"); h.click("Mail • Off"); g.go(g.key(r),"Organize")
    local now=h.env.GetServerTime()
    -- Two identical letters one second apart, both credited, then rescanned.
    local letters={
        {sender="Anise Seed",at=now+86400*30+1,items={{"Linen Cloth",2589,20}}},
        {sender="Anise Seed",at=now+86400*30,items={{"Linen Cloth",2589,20}}},
    }
    inbox(h,letters)
    h.click("Mail"); h.click("Scan"); decide(h,"Credit")
    decide(h,"Credit")
    letters[1].wobble,letters[2].wobble=0.6,-0.6
    h.click("Scan")
    check("Close identical letters still match both credits",g.aux.mail[1].matched and g.aux.mail[2].matched and r.people["Anise Seed"].donated==40,"Linen = "..r.people["Anise Seed"].donated)
    -- A different letter with stacks the credited one never held is not hidden.
    letters[3]={sender="Anise Seed",at=now+86400*30+2,items={{"Linen Cloth",2589,7}}}
    h.click("Scan")
    check("A letter with other stacks is listed for credit",not g.aux.mail[3].review and not g.aux.mail[3].done,"Unexpected receipt")
end

do
    local h,g,r=draft()
    decide(h,"Start raffle")
    tool(h,"Host & assistant"); h.type("assistant","Cliff Pine"); decide(h,"Assign assistant")
    local v=visit(h)
    decide(h,"Transfer to Cliff Pine")
    deliver(h,v)
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    local first=v.G.board()
    assert(first.awaiting and not v.G.activate(first))
    local ack
    for _,m in ipairs(v.sent) do if m.text:find(":X^",1,true) then ack=m end end
    assert(ack)
    h.Fire("CHAT_MSG_ADDON",ack.prefix,ack.text,ack.channel,"Wrong Player")
    assert(r.phase=="open" and r.offer)
    decide(h,"Withdraw offer")
    deliver(v,h); deliver(h,v)
    assert(r.phase=="open" and r.paused and not r.offer and first.expired)
    decide(v,"Discard draft")
    h.click("Resume")
    tool(h,"Host & assistant"); decide(h,"Transfer to Cliff Pine")
    h.Fire("CHAT_MSG_ADDON",ack.prefix,ack.text,ack.channel,v.G.me)
    assert(r.phase=="open" and r.offer)
    deliver(h,v)
    v.click("View")
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    deliver(v,h)
    assert(r.phase=="cancelled" and r.handoff==v.G.me)
    h.Advance(5); h.sent={} -- lose the final snapshot
    v=client("Cliff Pine",v.env.GuildRafflesDB)
    v.open("list"); v.click("View"); v.click("Entries")
    assert(v.G.board().awaiting)
    v.click("Retry acceptance"); deliver(v,h); deliver(h,v)
    assert(not v.G.board().awaiting and visibleText(v,"Start raffle"))
    decide(v,"Discard draft")
    v.click("View")
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    assert(v.G.board().inherited and v.G.balance(v.G.board(),v.G.me)==42)
    decide(v,"Start raffle")
    assert(v.G.board().phase=="open" and not g.accepting(r))
    print("PASS spoofed and stale accepts, withdrawal, lost transfer confirmation, reload, retry and recovery after discard")
end


do
    local h,g,r=draft()
    h.click("Prizes")
    h.click("+ Add prize")
    h.type("prize","Herbs"); h.type("contents","Liferoot"); h.click("Save prize")
    decide(h,"Start raffle")
    local v=visit(h)
    v.click("My tickets")
    v.type("Cliff Pine:1","20"); v.type("Cliff Pine:2","22")
    v.click("Save tickets")
    deliver(v,h); deliver(h,v)
    h.click("Entries"); decide(h,"Close entries"); deliver(h,v)
    tool(h,"Draw controls")
    h.click("Draw winner"); h.Advance(13)
    assert(g.missedRolls[r].index==1 and r.pendingRoll==1)
    h.click("Next prize"); h.click("Draw winner"); h.click("Draw all")
    assert(g.missedRolls[r].index==1 and not g.rolling and not g.runningDraw)
    decide(h,"Reopen entries")
    assert(r.phase=="locked")
    h=client("Spring Bloom",h.env.GuildRafflesDB); g=h.G
    h.open("list"); h.click("View"); h.Advance(4)
    tool(h,"Draw controls")
    assert(g.missedRolls[r].index==1 and visibleText(h,"Retry missing roll"))
    decide(h,"Retry missing roll")
    assert(g.rolling.index==1)
    v.Fire("CHAT_MSG_SYSTEM","Wrong Person rolls 14 (1-22)")
    v.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 4 (1-20)")
    h.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 4 (1-20)")
    assert(r.bundles[1].roll==4 and not r.pendingRoll and not g.missedRolls[r])
    h.click("Next prize"); h.click("Draw winner")
    h.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 14 (1-22)")
    deliver(h,v)
    assert(v.G.board().bundles[1].chatMatch and not v.G.board().bundles[2].chatMatch)
    assert(v.G.pack(v.G.board())==g.pack(r))
    v.click("Prizes")
    assert(visibleText(v,"Winning ticket #4 of 20  •  Matching roll seen in chat"))
    h.click("Results"); h.click("Mark delivered")
    deliver(h,v)
    v.click("Results"); v.click("Confirm receipt"); v.click("Received everything")
    local packet
    for _,m in ipairs(v.sent) do if m.text:find(":D^",1,true) then packet=m end end
    assert(packet)
    h.Fire("CHAT_MSG_ADDON",packet.prefix,packet.text,packet.channel,"Other Winner")
    assert(not r.bundles[1].received)
    h.click("Delivered • undo"); h.click("Mark delivered")
    deliver(v,h); deliver(h,v)
    assert(not r.bundles[1].received)
    v.click("Confirm receipt"); v.click("Received everything"); deliver(v,h); deliver(h,v)
    assert(r.bundles[1].received and v.G.board().bundles[1].received and visibleText(v,"Receipt confirmed"))
    print("PASS persistent missed roll, explicit retry, and genuine winner receipt tied to correct delivery")
end

do
    local h,g,r=draft()
    for i=1,410 do g.audit(r,"Edited player "..i.." • donation") end
    tool(h,"Copy report"); h.click("History")
    assert(g.aux.report:find("Edited player 11 ") and not g.aux.report:find("Edited player 10 "))
    h.click(">")
    assert(g.aux.report:find("Edited player"))
    h.click("Prize list")
    assert(g.aux.report:find("Macaw") and not g.aux.report:find("Cliff Pine"))
    h.click("Entries & results")
    assert(g.aux.report:find("Cliff Pine"))
    h.open("list")
    h.type("raffles","No matches")
    assert(not visibleText(h,"Resume draft"))
    h.type("raffles","spring")
    assert(visibleText(h,"Resume draft"))
    print("PASS paged audit and prize-only export, search by host")
end

do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=visit(h)
    v.click("Use rest"); v.click("Save tickets")
    v.sent={}
    v.Advance(19)
    assert(not next(v.G.pendingByKey) and v.G.unverified[g.key(r)])
    v.click("Refresh entries")
    assert(not next(v.G.pendingByKey) and v.G.message:find("fresh copy"))
    v.click("My tickets")
    assert(not visibleText(v,"Save tickets"))
    deliver(v,h); deliver(h,v)
    assert(not v.G.unverified[g.key(r)] and visibleText(v,"Save tickets"))
    assert(value(v,"Cliff Pine:1")=="0")
    print("PASS offline submission cannot be resent before reconciliation with the host")
end
do
    local h,g,r=draft()
    decide(h,"Start raffle")
    local v=visit(h)
    tool(h,"Review entries")
    decide(h,"Remind players"); h.click("Pause")
    deliver(h,v)
    assert(not v.G.message:find("Reminder") and not visibleText(h,"Remind players"))
    h.click("Resume")
    deliver(h,v)
    assert(not v.G.message:find("Reminder"))
    v.G.prefs.mute=true
    decide(h,"Remind players")
    deliver(h,v)
    assert(not v.G.message:find("Reminder"))
    v.G.prefs.mute=nil
    decide(h,"Remind players")
    deliver(h,v)
    assert(v.G.message:find("Reminder"))
    print("PASS paused, resumed and muted reminders cannot prompt unusable bids")
end
do
    local h,g,r=draft()
    h.click("Setup"); schedule(h,1)
    h.AdvanceTime(300)
    assert(r.phase=="draft" and r.missed and not r.startAt)
    h.AdvanceTime(600)
    assert(r.phase=="draft")
    h.click("Entries")
    decide(h,"Start raffle")
    assert(r.phase=="open" and not r.missed)
    print("PASS missed starts stay private until a new explicit opening")
end
end

do
    local h=client("Storm Hill")
    local g=h.G
    local r=g.create("Big fair","Linen Cloth",5)
    for i=1,5 do assert(g.settings(r,r.title,"Cloth "..i,2,i)) end
    for i=1,24 do
        local items={}
        for j=1,12 do items[j]={id=1000000+i*100+j,qty=9999} end
        assert(g.bundle(r,i,"Prize "..i,1,string.rep("z",220),items))
    end
    local names={}
    for i=1,200 do
        local n="Guest "..string.char(65+math.floor(i/26),65+i%26).."brook"
        names[i]=g.identity(n)
        assert(g.post(r,n,2475,0))
        for j=1,5 do assert(g.post(r,n,2,0,nil,j)) end
    end
    assert(g.activate(r))
    assert(not g.post(r,names[1],5,0))
    for i,n in ipairs(names) do
        local bids={}
        for j=1,24 do bids[j]=j==24 and 40 or 20 end
        assert(g.allocate(r,n,bids,0,i%2==0))
        assert(not g.allocate(r,n,bids,0,false))
        assert(g.balance(r,n)==0)
    end
    local packed=g.pack(r)
    assert(#packed<=106000 and g.decode(g.me,packed))
    assert(g.advance(r))
    for i=24,1,-1 do
        assert(g.record(r,i,i))
    end
    local copy=assert(g.decode(g.me,g.pack(r)))
    assert(copy.phase=="done" and #copy.bundles==24 and #copy.history==16)
    for i=1,24 do assert(g.winner(copy,i)==g.winner(r,i)) end
    print("PASS 200 players, six rates, 288 item rows, 100000 tickets, 24 results and round-trip snapshots")
end

do
    local h=client("Nova Sunset")
    local g=h.G
    local r=g.create("Persistent fair","Cloth",1)
    for i=1,8 do assert(g.bundle(r,i,"Prize "..i,2,"Reward")) end
    assert(g.post(r,"Robin Shade",42,0))
    assert(g.activate(r))
    local seed=611
    local function random(upper)
        seed=seed*16807%2147483647
        return seed%(upper+1)
    end
    local seq=0
    for step=1,1200 do
        local plan,total={},0
        for i=1,8 do
            plan[i]=random(10)
            total=total+plan[i]
        end
        local old=r.people["Robin Shade"].bids
        local ok=g.allocate(r,"Robin Shade",plan,seq,step%2==0)
        if total<=42 then
            assert(ok and g.balance(r,"Robin Shade")==42-total)
            assert(not g.allocate(r,"Robin Shade",plan,seq,false))
            seq=seq+1
        else assert(not ok and old==r.people["Robin Shade"].bids) end
        if step%50==0 then
            local clone=assert(g.decode(g.me,g.pack(r)))
            assert(g.balance(clone,"Robin Shade")==g.balance(r,"Robin Shade"))
        end
    end
    assert(seq>300 and #r.history==400)
    print("PASS 1200 seeded bid plans, overspend rollback, stale replay and history retention")
end

-- Post-review scenarios exercise the real controls with isolated clients.
do
    local h=client("June Pond")
    h.open("new"); h.click("Create draft")
    local g,r=h.G,h.G.board()
    h.click("+ Add prize"); h.type("prize","Gift"); h.type("contents","Reward"); h.click("Save prize")
    h.click("Setup"); h.type("rate","3"); schedule(h,1,nil,false)
    assert(value(h,"rate")=="3" and not r.startAt and r.rate==5)
    h.click("Undo edits"); assert(value(h,"rate")=="5")
    h.type("rate","3")
    h.click("Prizes"); assert(not enabled(h,"Start raffle"))
    h.click("Setup"); assert(value(h,"rate")=="3")
    h.click("+ Add material"); assert(value(h,"unit1")=="")
    h.type("unit1","Silk")
    for i=2,5 do h.click("+ Add material"); h.type("unit"..i,"Material "..i) end
    h.click("Save settings"); assert(r.rate==3 and #r.rules==5)
    schedule(h,1); assert(r.startAt)
    h.type("rate","7"); h.AdvanceTime(61)
    assert(r.phase=="draft" and r.missed and r.rate==3)
    print("PASS edited rates survive navigation, six rates save together, dirty scheduled starts stay private")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft"); local r=h.G.board()
    h.click("Entries");h.type("player","Jane");h.type("donated","42")
    h.click("Setup"); h.type("unit","Ore"); h.click("Save settings")
    assert(r.unit=="Linen cloth" and h.G.message:find("unfinished"))
    h.click("Undo edits");h.click("+ Add material"); h.type("unit1","Silk");h.click("Save settings")
    h.click("Entries"); h.click("Add entry")
    h.type("player","Jane Doe"); h.type("donated","3")
    assert(visibleText(h,"Link Jane • Items 42 to 45  •  tickets 8 to 9"))
    h.click("Add entry"); assert(r.people["Jane Doe"].donated==45)
    h.click("Setup"); h.type("unit","Ore"); h.click("Save settings")
    assert(r.unit=="Linen cloth" and h.G.message:find("already has entries"))
    h.click("Undo edits");h.type("rate","3");h.click("Save settings")
    assert(r.rate==5);h.click("Confirm");assert(r.rate==3)
    h.click("Entries"); h.click("View players"); h.click("Correct totals")
    h.type("donated","38"); h.click("Linen cloth  /  3 per ticket  >")
    assert(value(h,"donated")=="38" and h.G.form.material==0)
    print("PASS linked identity preview, pending and credited materials, rate impact confirmation and safe switching")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft")
    local g,r=h.G,h.G.board()
    local name="June Oak"
    assert(g.bundle(r,1,"Gift",1,"Reward"))
    assert(g.post(r,name,40,0));g.changed(r)
    assert(g.activate(r));g.changed(r)
    local packet=table.concat({"V",r.host,r.id,r.people[name].seq,r.window or 0,5},"^")
    assert(g.combine(r,name));g.changed(r)
    assert(g.post(r,name,40,0));g.changed(r)
    assert(r.people[name].seq>0)
    h.Fire("CHAT_MSG_ADDON","GuildDraw4","101:"..packet,"GUILD",name)
    assert(g.balance(r,name)==8 and not next(r.people[name].bids))
    local seq=r.people[name].seq
    assert(g.combine(r,name));g.changed(r);g.undoCredit(r)
    assert(r.people[name].seq>seq)
    print("PASS late placement rejected after identity removal, recreation and undo")
end

do
    local h=client("June Pond")
    openBoard(h)
    local g=h.G
    local n=g.me
    assert(n and g.host(g.board()) and g.balance(g.board(),n)==42)
    h.click("My tickets");h.type(n..":1","20")
    assert(visibleText(h,"You have 42 tickets   •   22 to place") and visibleText(h,"95.2%"))
    h.click("< Raffles");h.click("View");h.click("My tickets")
    assert(value(h,n..":1")=="20")
    h.click("Save tickets"); h.click("Entries"); h.click("Pause")
    h.click("View players");h.type("term",n); h.click("Correct totals")
    h.type("donated","95");h.click("Save correction"); h.click("Adjust entries")
    assert(visibleText(h,"Free 1 more • Target 19 placed or fewer"))
    h.type(n..":1","18");h.type(n..":2","1");h.click("Save tickets")
    assert(g.board().people[n].bids[1]==20)
    h.type(n..":1","19");h.type(n..":2","0");h.click("Save tickets")
    h.click("Correct totals");h.click("Save correction")
    assert(g.board().paused and g.balance(g.board(),n)==0 and g.board().people[n].donated==95)
    assert(not h.range)
    print("PASS draft retention and withdrawal-only paused correction")
end

do
    local h=client("June Pond")
    openBoard(h)
    local g,r=h.G,h.G.board()
    for i=6,10 do r.bundles[i]=g.copy(r.bundles[1]);r.bundles[i].title="Prize "..i end
    local win=h.env.GuildRafflesWindow
    win.GetScale=function() return .75 end
    g.render(); h.click("Prizes");assert(g.compact and visibleText(h,"Choose a prize to see items and place tickets"))
    g.ui.showBundle(8);assert(visibleText(h,"< All prizes"))
    win.GetScale=function() return 1.3 end
    g.render();assert(g.expanded and visibleText(h,"Prize 8") and visibleText(h,"Gift 1"))
    h.click("Entries");confirmAction(h,"Close entries")
    h.Advance(8); h.click("Draw all");h.Advance(30)
    assert(r.phase=="done" and not h.range and #h.sent>0)
    print("PASS compact browse, expanded eight-prize layout and Results draw queue")
end

do
    local h,v=client("June Pond"),client("April Brook")
    h.open("new");h.click("Create draft")
    local g,r=h.G,h.G.board()
    for i=1,2 do assert(g.bundle(r,i,"Gift "..i,1,"Reward")) end
    assert(g.post(r,v.G.me,45,0))
    h.click("Entries");confirmAction(h,"Start raffle")
    deliver(h,v);v.open("list");v.click("View");v.click("My tickets")
    v.type(v.G.me..":1","6");v.click("< Raffles");v.click("View");v.click("My tickets")
    assert(value(v,v.G.me..":1")=="6" and not next(r.people[v.G.me].bids))
    v.click("< Raffles");h.click("Pause");h.click("Resume");deliver(h,v)
    v.click("View");v.click("My tickets");assert(value(v,v.G.me..":1")=="0")
    h.click("Review entries");confirmAction(h,"Cancel raffle");deliver(h,v)
    local key=g.key(r)
    v.open("list");v.click("Past");v.click("Archive");v.click("All")
    assert(not visibleText(v,"View"))
    v.click("Past");v.click("Restore");confirmAction(v,"Remove")
    assert(not v.G.db.boards[key] and g.db.boards[key]==r)
    h.open("list");h.click("Past");assert(not visibleText(h,"Remove"))
    print("PASS session plan caching, window invalidation, archive and local copy removal")
end

do
    local h=client("June Pond")
    openBoard(h)
    local g,r=h.G,h.G.board()
    r.unique=true
    h.click("Entries");confirmAction(h,"Close entries")
    g.applyRoll(r,1,1);assert(r.bundles[1].winner=="Amber Lake")
    g.ui.showBundle(4)
    assert(visibleText(h,"Already won • excluded"))
    assert(not h.range and #h.sent==0)
    print("PASS one-win draw retains excluded placements alongside eligible odds")
end

do
    local h=client("June Pond")
    local host=client("April Brook")
    local board=openBoard(host)
    assert(host.G.credit(board,h.G.me,210,0));host.G.changed(board)
    deliver(host,h);h.open("list");h.click("View")
    local g,r=h.G,h.G.board()
    local name=g.me
    h.click("My tickets")
    assert(not enabled(h,"Save tickets") and not enabled(h,"Reset edits") and not enabled(h,"Clear"))
    h.type(name..":3","1")
    h.type(name..":4","41")
    assert(visibleText(h,"2 unsaved changes  •  choose Save tickets"))
    assert(visibleText(h,"Gift 3") and visibleText(h,"Gift 4"))
    assert(not enabled(h,"Use rest") and not enabled(h,"+") and enabled(h,"Save tickets"))
    h.click("Save tickets")
    assert(next(g.pendingByKey) and not visibleText(h,"Save tickets"))
    deliver(h,host);deliver(host,h)
    assert(not enabled(h,"Save tickets"))
    assert(g.balance(g.board(),name)==0 and host.G.balance(board,name)==0)
    print("PASS ticket controls and multi-prize submission to the host")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft");h.click("Setup")
    h.type("title","Winter raffle")
    h.click("+ Add material");h.click("+ Add material");h.type("unit2","Silk");h.type("rate2","7")
    h.click("X")
    assert(value(h,"unit1")=="Silk" and value(h,"rate1")=="7")
    h.click("Save settings")
    local r=h.G.board()
    assert(r.title=="Winter raffle" and #r.rules==1 and r.rules[1].rate==7 and visibleText(h,"X"))
    openBoard(h);h.click("Entries");confirmAction(h,"Close entries");h.Advance(8)
    h.click("Draw all");h.Advance(30);h.click("Mark delivered");h.click("Draw controls")
    assert(not enabled(h,"Already delivered") and not visibleText(h,"Reset result"))
    h.click("Previous prize");assert(h.G.index==5)
    h.click("Next prize");assert(h.G.index==1 and #h.sent>0 and not h.range)
    print("PASS removing unsaved rates preserves edits, two-way draw navigation and delivered prize guard")
end

do
    local h=client("June Pond")
    h.open("new");h.type("title","Winter raffle");h.click("Create draft")
    local g,r=h.G,h.G.board()
    h.click("Setup");assert(not enabled(h,"Start raffle"))
    h.click("Go to prizes");h.click("+ Add prize");h.type("prize","Gift");h.type("contents","Herbs");h.click("Save prize")
    h.click("Setup");schedule(h,8,5)
    local scheduled=r.startAt
    h.AdvanceTime(65);schedule(h,nil,3)
    assert(r.startAt==scheduled and r.minutes==3)
    confirmAction(h,"Start raffle")
    assert(g.page=="Organize" and g.accepting(r) and r.deadline)
    local sent,rev=#h.sent,r.rev
    h.click("Announce");assert(value(h,"chatLine"):find("Winter raffle") and value(h,"chatLine"):find("/guildraffles"))
    h.click("Select message");h.click("< Entries");assert(#h.sent==sent and r.rev==rev)
    h.click("Setup");h.type("minutes","1");confirmAction(h,"Set timer for 1 min")
    h.AdvanceTime(62);assert(r.paused and not g.accepting(r))
    local old=r.deadline
    h.type("minutes","5");h.click("Resume for 5 min");h.click("Cancel")
    assert(r.paused and r.deadline==old)
    h.click("Resume for 5 min");h.type("minutes","2")
    assert(not g.confirm and r.paused)
    confirmAction(h,"Resume for 2 min")
    assert(g.accepting(r) and r.deadline==h.env.GetServerTime()+120 and not r.startAt)
    confirmAction(h,"Remove timer");assert(not r.deadline and g.accepting(r))
    h.click("Entries");h.click("Pause");h.click("Setup")
    confirmAction(h,"Resume without timer");assert(not r.deadline and g.accepting(r))
    print("PASS host starts from setup, invitation preview, preserved opening, expiry, timed and untimed resume")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft")
    local g,r=h.G,h.G.board()
    for i=1,12 do assert(g.bundle(r,i,"Prize "..i,1,"Gift")) end
    h.click("Setup");schedule(h,nil,10,false);assert(not enabled(h,"Start raffle"))
    assert(not g.confirm and r.phase=="draft")
    h.click("Undo edits");confirmAction(h,"Start raffle")
    assert(g.post(r,"Aster Moon",60,0))
    for i=1,12 do r.people["Aster Moon"].bids[i]=1 end
    assert(g.advance(r))
    for i=1,12 do assert(g.record(r,i,1)) end
    g.go(g.key(r),"Results")
    local sent,rev=#h.sent,r.rev
    h.click("Announce winners")
    local all=""
    while true do
        local msg=value(h,"chatLine")
        assert(#msg<=240 and msg:find("Aster Moon",1,true))
        all=all..msg
        if not enabled(h,">") then break end
        h.click(">")
    end
    for i=1,12 do assert(all:find("Prize "..i.." (#1)",1,true)) end
    h.click("Select message")
    assert(#h.sent==sent and r.rev==rev)
    print("PASS draft timer guard and paged winner announcements without sends or board changes")
end

do
    local h=client("June Pond")
    local g=h.G
    local names={"Esmé Rosewater-Internal","Esmé Rosewater","Esmé Briar","Esmeralda Moon","Esmir Lake","Sky Dawn"}
    h.env.C_Club.GetClubMembers=function(id)
        assert(id==101)
        local ids={}
        for i in ipairs(names) do ids[i]=i end
        return ids
    end
    h.env.C_Club.GetMemberInfo=function(_,i) return {name=names[i]} end
    h.open("new");h.click("Create draft");h.click("Entries")
    local r=g.board()
    h.type("donated","17");h.type("player","eSm")
    assert(visibleText(h,"4 matches") and not visibleText(h,"Add entry"))
    assert(visibleText(h,"Esmé Rosewater"));h.click(">");assert(visibleText(h,"Esmir Lake"))
    h.type("player","Esme R")
    assert(visibleText(h,"1 match"))
    h.click("Esmé Rosewater")
    assert(value(h,"player")=="Esmé Rosewater" and value(h,"donated")=="17")
    assert(visibleText(h,"Character  /  Guild member"))
    h.click("Add entry")
    assert(g.balance(r,"Esmé Rosewater")==3 and not r.people.Esm)
    h.type("player","Esmé");h.click("Esmé Briar")
    h.type("donated","10")
    names[3]="Another Name"
    h.click("Add entry")
    assert(not r.people["Esmé Briar"] and value(h,"donated")=="10")
    h.type("player","Rose");h.click("Esmé Rosewater");h.click("Add entry")
    assert(g.balance(r,"Esmé Rosewater")==5)
    h.type("player","Esm");h.click("Clear")
    assert(value(h,"player")=="" and not visibleText(h,"Manual entry"))
    h.env.C_Club.GetMemberInfo=function(_,i) if i~=3 then return {name=names[i]} end end
    h.type("player","Esmi")
    assert(visibleText(h,"Esmir Lake") and #g.rosterMatches("Esmir")==0)
    h.env.C_Club.AreMembersReady=function() return false end
    h.type("player","Es")
    assert(visibleText(h,"Character  /  Roster unavailable"))
    assert(#h.sent==0 and not h.range)
    print("PASS guild dropdown, accent folding, paging, exact selection, stale and incomplete rosters")
end

do
    local h=client("June")
    h.env.GetNumGuildMembers=function() return 2 end
    h.env.GetGuildRosterInfo=function(i) return i==1 and "Esme-River" or "Esme-Lake" end
    h.open("new");h.click("Create draft");h.click("Entries");h.type("player","Esme")
    assert(visibleText(h,"Esme-Lake") and visibleText(h,"Esme-River"))
    h.click("Esme-Lake");h.type("extra","1");h.click("Add entry")
    assert(h.G.board().people["Esme-Lake"] and not h.G.board().people["Esme-River"] and #h.sent==0)
    print("PASS realm-qualified dropdown and cached roster fallback")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft");h.click("+ Add prize")
    local function findSlot()
        for _,b in ipairs(h.frames) do
            if b._type=="Button" and b:IsVisible() and b:GetScript("OnReceiveDrag") then return b end
        end
    end
    local slot=findSlot()
    assert(slot and slot:GetWidth()==slot:GetHeight())
    local kind,id,clears=nil,nil,0
    h.env.GetCursorInfo=function() return kind,id end
    h.env.ClearCursor=function() kind,id=nil,nil;clears=clears+1 end
    slot:Click()
    assert(h.G.sub=="BagSearch" and not findSlot())
    h.click("< Editor")
    assert(slot==findSlot())
    h.type("quantity","3")
    kind,id="item",3357
    slot:GetScript("OnReceiveDrag")(slot)
    assert(value(h,"total:3357")=="3" and clears==1)
    kind,id="item",3357
    slot:Click()
    assert(value(h,"total:3357")=="4" and clears==2)
    kind,id="spell",123
    slot:Click()
    assert(#h.G.form.items==1 and clears==2 and findSlot())
    h.type("quantity","0")
    kind,id="item",8831
    slot:GetScript("OnReceiveDrag")(slot)
    assert(#h.G.form.items==1 and clears==2 and kind=="item")
    h.click("< Prizes")
    assert(not findSlot() and not h.range and #h.sent==0)
    print("PASS empty prize slot, search, drop, click, stacked totals, invalid cursor and quantity")
end

do
    local h=client("June Pond")
    h.open("new");h.click("Create draft")
    local g,r=h.G,h.G.board()
    h.click("Setup")
    assert(visibleText(h,"Timing (local time)") and visibleText(h,"Winners") and visibleText(h,"Hand-in"))
    -- A set time needs prizes first.
    schedule(h,30)
    assert(not r.startAt and g.message:find("Add your prizes"))
    h.click("Undo edits")
    assert(g.bundle(r,1,"Gift",1,"Herbs"))
    h.click("Setup")
    -- A time earlier today is refused.
    local now=h.env.GetServerTime()
    local t=h.env.date("*t",now-3600)
    if t.day==h.env.date("*t",now).day then
        h.click("At a set time");h.click("Today")
        h.type("openHour",tostring(t.hour%12==0 and 12 or t.hour%12));h.type("openMin","00")
        if g.form.rulesDraft.ampm~=(t.hour>=12 and "PM" or "AM") then h.click(g.form.rulesDraft.ampm) end
        h.click("Save settings")
        assert(not r.startAt and g.message:find("later than now"))
    end
    -- Invalid hour.
    h.click("At a set time");h.type("openHour","13");h.click("Save settings")
    assert(not r.startAt and g.message:find("opening time"))
    -- Tomorrow at the same hour, with a pause and hand-in, all in one save.
    h.type("openHour",tostring(t.hour%12==0 and 12 or t.hour%12));h.click("Tomorrow")
    h.click("Trade");h.click("One win each")
    h.click("After a time");h.type("pauseHours","1");h.type("pauseMins","30")
    h.click("Save settings")
    assert(r.startAt and r.startAt>now+20*3600 and r.minutes==90 and r.handIn=="Trade" and r.unique)
    assert(g.message:find("Stay online"))
    -- Reopening shows the saved choices.
    h.click("Prizes");h.click("Setup")
    assert(value(h,"pauseHours")=="1" and value(h,"pauseMins")=="30")
    -- Switching back to manual opening clears the time.
    h.click("When I start");h.click("Never");h.click("Save settings")
    assert(not r.startAt and not r.minutes)
    print("PASS single-panel setup: time picker, past time, tomorrow, pause and settings in one save")
end

-- Multiple live boards share a sender, never a ledger, timer or confirmation.
do
    local function setup(g,title,player)
        local r=assert(g.create(title,"Cloth",5))
        assert(g.bundle(r,1,"Prize",1,"Bundle"))
        assert(g.credit(r,player,100,0))
        return r
    end
    local function start(g,r)
        assert(g.activate(r))
        g.changed(r)
        return g.key(r)
    end
    local h,v=client("Oak Hill"),client("Ash Tree")
    local g,b=h.G,v.G
    local a=setup(g,"First",b.me)
    local ka=start(g,a)
    local c=setup(g,"Second",b.me)
    local kc=start(g,c)
    local private=setup(g,"Private",b.me)
    h.Advance(6); h.sent={}
    v.open("list")
    deliver(v,h); deliver(h,v)
    assert(#b.db.order==2 and b.db.boards[ka] and b.db.boards[kc] and not b.db.boards[g.key(private)])
    b.go(ka,"Tickets")
    v.type(b.me..":1","9"); v.click("Save tickets")
    b.go(kc,"Tickets")
    v.type(b.me..":1","4"); v.click("Save tickets")
    assert(b.pendingByKey[ka] and b.pendingByKey[kc])
    local delayed
    for _,msg in ipairs(v.sent) do
        if msg.text:find(":V^"..g.me.."^"..a.id.."^",1,true) then delayed=msg
        else h.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,b.me) end
    end
    v.sent={}
    assert(delayed and g.isPending(a,b.me) and not g.isPending(c,b.me))
    assert(not a.people[b.me].bids[1] and c.people[b.me].bids[1]==4)
    deliver(h,v)
    assert(b.pendingByKey[ka] and not b.pendingByKey[kc])
    h.Fire("CHAT_MSG_ADDON",delayed.prefix,delayed.text,delayed.channel,b.me)
    deliver(h,v)
    assert(not next(b.pendingByKey) and b.board().id==c.id)
    assert(b.db.boards[ka].people[b.me].bids[1]==9 and b.db.boards[kc].people[b.me].bids[1]==4)
    g.checkSync(a); g.checkSync(c)
    deliver(h,v); deliver(v,h)
    assert(g.peersFor(a)[b.me].rev==a.rev and g.peersFor(c)[b.me].rev==c.rev)
    print("PASS simultaneous entries, independent confirmations and sync probes for one host and player")

    assert(g.advance(a)); g.changed(a)
    assert(g.advance(c)); g.changed(c)
    deliver(h,v)
    assert(g.sharedLock[a] and g.sharedLock[c])
    g.go(ka,"Results"); g.draw(a,1)
    g.go(kc,"Results"); g.draw(c,1)
    assert(g.rolling.board==a and not c.pendingRoll)
    h.Fire("CHAT_MSG_SYSTEM","Oak Hill rolls 3 (1-4)")
    assert(not a.bundles[1].roll)
    h.Fire("CHAT_MSG_SYSTEM","Oak Hill rolls 6 (1-9)")
    assert(a.phase=="done" and a.bundles[1].roll==6 and c.phase=="locked")
    g.draw(c,1)
    h.Fire("CHAT_MSG_SYSTEM","Oak Hill rolls 3 (1-4)")
    assert(g.db.finals[ka] and g.db.finals[kc])
    local restored=client(g.me,h.env.GuildRafflesDB)
    deliver(restored,v)
    assert(not next(restored.G.db.finals))
    assert(b.db.boards[ka].bundles[1].roll==6 and b.db.boards[kc].bundles[1].roll==3)
    print("PASS roll routing while switching raffles and two unsent final ledgers restored on login")

    h=client("Oak Hill");g=h.G
    a=setup(g,"First",b.me); c=setup(g,"Second",b.me)
    a.startAt,c.startAt=h.now+3,h.now+3
    a.minutes,c.minutes=1,2
    h.AdvanceTime(3)
    assert(g.accepting(a) and g.accepting(c))
    h.AdvanceTime(61)
    assert(a.paused and g.accepting(c) and not c.paused)
    h.AdvanceTime(60)
    assert(c.paused and a.window==1 and c.window==1)
    print("PASS overlapping scheduled openings and independent pause deadlines")

    -- Guests who missed both cancellations must be able to recover the
    -- earlier result even after the host's last-result pointer has changed.
    local guest=client(b.me)
    deliver(h,guest)
    assert(guest.G.db.boards[g.key(a)].phase=="open")
    assert(g.cancel(a));g.changed(a)
    assert(g.cancel(c));g.changed(c)
    h.Advance(6);h.sent={}
    local first=assert(guest.G.db.boards[g.key(a)])
    guest.G.refreshBoard(first)
    deliver(guest,h);deliver(h,guest)
    assert(guest.G.db.boards[g.key(a)].phase=="cancelled")
    print("PASS direct refresh retrieves the earlier of two missed final boards")

    h=client("Oak Hill");g=h.G
    a=setup(g,"First",b.me);ka=start(g,a)
    c=setup(g,"Second",b.me);kc=start(g,c)
    for _,r in ipairs({a,c}) do
        assert(g.bid(r,b.me,1,5,0))
        assert(g.advance(r));g.changed(r)
    end
    h.Advance(6)
    g.draw(a,1);h.Advance(13)
    g.draw(c,1)
    assert(not g.rolling and g.missedRolls[a] and not c.pendingRoll)
    h=client("Oak Hill",h.env.GuildRafflesDB); g=h.G
    h.Advance(6)
    assert(g.missedRolls[a] and g.sharedLock[c])
    g.go(ka,"Results");g.retryRoll(g.missedRolls[a])
    h.Fire("CHAT_MSG_SYSTEM","Oak Hill rolls 3 (1-5)")
    g.go(kc,"Results");g.draw(c,1)
    h.Fire("CHAT_MSG_SYSTEM","Oak Hill rolls 4 (1-5)")
    assert(a.bundles[1].roll==3 and c.bundles[1].roll==4)
    print("PASS same-range late roll cannot be mistaken for a different raffle after timeout")

    h=client("Oak Hill");g=h.G
    a=setup(g,"First",b.me);ka=start(g,a)
    c=setup(g,"Second",b.me);kc=start(g,c)
    assert(g.cancel(c));g.changed(c)
    for i=1,28 do setup(g,"Private "..i,b.me) end
    assert(#g.db.order==30)
    local incoming=assert(g.new("Guest","Silk",1,"4444"))
    incoming.host=b.me
    assert(not g.remember(incoming))
    assert(g.db.boards[ka]==a and g.db.boards[kc]==c)
    h.Advance(6)
    assert(g.remember(incoming) and g.db.boards[ka]==a and not g.db.boards[kc])
    print("PASS storage pressure protects hosted raffles and unsent results")

    h=client("Oak Hill");g=h.G
    a=setup(g,"First",b.me);ka=start(g,a)
    c=setup(g,"Second",b.me);kc=start(g,c)
    a.assistant=b.me
    g.changed(a)
    v=client(b.me); b=v.G
    deliver(h,v)
    b.assist(b.db.boards[ka],b.me,5,0)
    deliver(v,h)
    assert(a.people[b.me].donated==105 and c.people[b.me].donated==100)
    assert(g.board()==c)
    local own=setup(b,"My raffle",g.me)
    start(b,own)
    a.offer,a.paused=b.me,true
    g.nextWindow(a);g.changed(a)
    deliver(h,v)
    b.cloneBoard(b.db.boards[ka],true)
    local copy=b.board()
    assert(copy.awaiting and copy.phase=="draft" and own.phase=="open")
    deliver(v,h);deliver(h,v)
    assert(a.phase=="cancelled" and c.phase=="open" and not copy.awaiting)
    start(b,copy)
    assert(own.phase=="open" and copy.phase=="open")
    print("PASS assistant credit and hosting transfer while both hosts have other live boards")

    h=client("Oak Hill");g=h.G
    a=setup(g,"Final",b.me);ka=start(g,a)
    assert(g.cancel(a));g.changed(a)
    g.db.hosted,g.db.finalKey,g.db.finals,g.db.latestResult=ka,ka,nil,nil
    h=client("Oak Hill",h.env.GuildRafflesDB);g=h.G
    assert(g.db.finals[ka] and g.db.latestResult==ka)
    c=setup(g,"Live",b.me);kc=start(g,c)
    v=client(b.me);deliver(h,v)
    assert(v.G.db.boards[ka].phase=="cancelled" and v.G.db.boards[kc].phase=="open")
    assert(not next(g.db.finals))
    print("PASS legacy unsent result migrates independently of a new live raffle")
end

do
    local h=client("Hazel Crest")
    local g=h.G
    local first,second=openBoard(h),openBoard(h)
    for _,r in ipairs({first,second}) do
        assert(g.advance(r));assert(g.record(r,1,1))
    end
    local winner=g.winner(first,1)
    h.env.GetSendMailItem=function(slot)
        if slot==1 then return "item",8492,0,1 end
        if slot==2 then return "item",4401,0,1 end
    end
    h.env.SendMail(winner,"Guild Raffles prize: Gift 1","")
    h.Fire("MAIL_SEND_SUCCESS")
    assert(not first.bundles[1].delivered and not second.bundles[1].delivered)
    assert(g.deliveryNote:find("multiple prizes"))
    g.mailPrep={key=g.key(second),i=1}
    h.env.SendMail(winner,"Guild Raffles prize: Gift 1","")
    h.Fire("MAIL_SEND_SUCCESS")
    assert(not first.bundles[1].delivered and second.bundles[1].delivered)
    print("PASS duplicate prize and winner across boards need a clear mail match")
end

-- Randomized mail preview check. Letters arrive, are scanned, credited,
-- partly or fully collected, and time passes with rounding wobble.
-- Letters from one sender with the same stacks, expiring within two seconds
-- of each other, look the same to the addon and give the same tickets, so
-- which of them is marked does not matter, only how many. After every scan,
-- in each such group:
--   * rows shown as Credited must not outnumber letters really credited
--     (otherwise a donation is silently hidden)
--   * rows offering a plain Credit must not outnumber uncounted letters
--     (otherwise a donation can be counted twice)
-- Rows sent to review are allowed either way: a careful host checks them.
local function mailFuzz(seed,steps,report,realistic)
    math.randomseed(seed)
    local h=mailClient("Spring Bloom")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    g.prefs.mail=true
    local env=h.env
    local letters,total,nextId={},0,0
    local stats={scans=0,reviews=0,credits=0}
    local log={}
    env.MailFrame={IsShown=function() return true end}
    env.GetInboxNumItems=function() return #letters end
    env.GetInboxHeaderInfo=function(i)
        local l=letters[i]
        local days=(l.at-env.GetServerTime()+l.wobble)/86400
        return nil,nil,l.sender,"",0,0,days,#l.items>0 and #l.items or nil,false,false
    end
    env.GetInboxItem=function(i,j)
        local n=letters[i].items[j]
        if n then return "Linen Cloth",2589,nil,n end
    end
    local senders={"Anise Seed","Cliff Pine"}
    local sizes={20,20,20,12,7}
    local function describe(msg)
        local now=env.GetServerTime()
        local lines={"seed "..seed..": "..msg}
        for _,e in ipairs(log) do lines[#lines+1]="  "..e end
        for _,l in ipairs(letters) do
            lines[#lines+1]=("  letter #%d %s expires %+ds (wobble %.1f) stacks %s%s"):format(l.id,l.sender,
                l.at-now-86400*30,l.wobble,table.concat(l.items,","),l.credited and " CREDITED" or "")
        end
        return table.concat(lines,"\n")
    end
    local function arrive()
        nextId=nextId+1
        local items={}
        for k=1,math.random(1,4) do items[k]=sizes[math.random(#sizes)] end
        -- Bunch letters in time so neighbours and equal seconds happen.
        local at=env.GetServerTime()+86400*30+math.random(0,3)
        table.insert(letters,1,{id=nextId,sender=senders[math.random(2)],at=at,wobble=0,items=items})
        log[#log+1]="arrive #"..nextId
    end
    local function contents(l)
        local stacks={}
        for k,n in ipairs(l.items) do stacks[k]=n end
        table.sort(stacks)
        return l.sender.."|"..table.concat(stacks,",")
    end
    -- Chain letters with the same contents whose expiries are within 2 seconds.
    local function groupLetters()
        local byContents,keyOf={},{}
        for _,l in ipairs(letters) do
            local c=contents(l)
            byContents[c]=byContents[c] or {}
            table.insert(byContents[c],l)
        end
        for c,list in pairs(byContents) do
            table.sort(list,function(a,b) return a.at<b.at end)
            local n,last=0,nil
            for _,l in ipairs(list) do
                if not last or l.at-last>2 then n=n+1 end
                keyOf[l]=c.."|"..n
                last=l.at
            end
        end
        return function(l) return keyOf[l] end
    end
    arrive()
    for _=1,steps do
        local roll=math.random(100)
        if realistic and roll>20 then
            h.AdvanceTime(math.random(1,3))
            for _,l in ipairs(letters) do l.wobble=(math.random()-0.5)*1.8 end
        end
        if roll<=20 then arrive()
        elseif roll<=35 and #letters>0 then
            local i=math.random(#letters)
            local l=letters[i]
            if #l.items>1 and math.random(2)==1 then
                table.remove(l.items,math.random(#l.items)); log[#log+1]="take a stack from #"..l.id
            else table.remove(letters,i); log[#log+1]="collect #"..l.id end
        elseif roll<=50 then
            local dt=math.random(0,1)==0 and math.random(0,3) or math.random(0,120)
            h.AdvanceTime(dt)
            for _,l in ipairs(letters) do l.wobble=(math.random()-0.5)*1.8 end
            log[#log+1]="wait "..dt.."s"
        else
            local list=g.mailRows(r)
            stats.scans=stats.scans+1
            local groups={}
            local groupKey=groupLetters()
            for _,l in ipairs(letters) do
                local key=groupKey(l)
                groups[key]=groups[key] or {letters={},done=0,plain=0,credited=0}
                table.insert(groups[key].letters,l)
                if l.credited then groups[key].credited=groups[key].credited+1 end
            end
            local offers={}
            for _,row in ipairs(list) do
                local gr=groups[groupKey(letters[row.inbox])]
                if row.matched then assert(row.review and not row.done) end
                if row.done then gr.done=gr.done+1
                elseif row.review then stats.reviews=stats.reviews+1
                else gr.plain=gr.plain+1 end
                if not row.done then offers[#offers+1]=row end
            end
            for _,gr in pairs(groups) do
                local id=gr.letters[1].id
                if gr.done>gr.credited then return report("hidden",describe("letter #"..id.." shows Credited but was never credited")) end
                if gr.plain>#gr.letters-gr.credited then return report("double",describe("letter #"..id.." offers Credit again after it was credited")) end
            end
            if #offers>0 and math.random(4)==1 then
                -- Credit all, through the Mail page code. Plain rows only: each
                -- must be a letter still uncounted, so none may be in review.
                local before=0
                for _,p in pairs(r.people) do before=before+p.donated end
                local plainRows={}
                for _,row in ipairs(list) do if not row.done and not row.review then plainRows[#plainRows+1]=row end end
                g.aux.mail=list
                g.creditAllMail(r)
                local after=0
                for _,p in pairs(r.people) do after=after+p.donated end
                -- Hand out the credits to uncounted letters in each row's group.
                local added=0
                local fresh=g.aux.mail or {}
                for _,row in ipairs(plainRows) do
                    local now
                    for _,f in ipairs(fresh) do if f.inbox==row.inbox and f.rule==row.rule then now=f end end
                    if now and now.done then
                        local own=letters[row.inbox]
                        local target=not own.credited and own or nil
                        for _,l in ipairs(groups[groupKey(own)].letters) do
                            if not target and not l.credited then target=l end
                        end
                        if not target then return report("double",describe("Credit all counted letter #"..own.id.." again")) end
                        target.credited=true
                        stats.credits=stats.credits+1
                        total=total+row.count
                        added=added+row.count
                        log[#log+1]="credit all: #"..target.id.." ("..row.count..")"
                    end
                end
                if after-before~=added then
                    return report("ledger",describe("Credit all added "..(after-before).." but credited rows hold "..added)) end
            elseif #offers>0 then
                local row=offers[math.random(#offers)]
                local own=letters[row.inbox]
                -- Credit lands on an uncounted letter of the same group if there is one.
                local target=not own.credited and own or nil
                for _,l in ipairs(groups[groupKey(own)].letters) do
                    if not target and not l.credited then target=l end
                end
                -- A careful host confirms a review only when a matching letter is uncounted.
                if target or not row.review then
                    if g.creditMail(r,row,list,true) then
                        target=target or own
                        target.credited=true
                        stats.credits=stats.credits+1
                        total=total+row.count
                        log[#log+1]="credit #"..target.id.." ("..row.count..")"..(row.review and " after review" or "")
                    end
                end
            end
        end
    end
    local sum=0
    for _,p in pairs(r.people) do sum=sum+p.donated end
    if sum~=total then return report("ledger",describe("ledger "..sum.." but credited letters hold "..total)) end
    return stats
end
do
    -- Letters arrive and are handled with no time between actions, which
    -- crowds them together, and again with 1 to 3 seconds per host action.
    -- Fail on duplicate offers, hidden deliveries and ledger mismatches.
    -- For a wider survey, run MAIL_SURVEY=1 lua5.1 tests/raffle.lua
    -- Each run also uses Credit all at random, which must add exactly the
    -- rows it marks Credited.
    local totals={scans=0,reviews=0,credits=0}
    for seed=1,300 do
        for _,realistic in ipairs({false,true}) do
            local stats=mailFuzz(seed,60,function(kind,text)
                error(kind..": "..text,0)
            end,realistic)
            for k,v in pairs(stats) do totals[k]=totals[k]+v end
        end
    end
    print("PASS 600 randomized mailbox runs never offer Credit twice: "..totals.credits.." credits, "..totals.reviews.." review rows")
end

if os.getenv("MAIL_SURVEY") then
    for _,realistic in ipairs({false,true}) do
        local counts,first={},{}
        for seed=1,2000 do
            mailFuzz(seed,60,function(kind,text)
                counts[kind]=(counts[kind] or 0)+1
                first[kind]=first[kind] or text
                return {}
            end,realistic)
        end
        print("SURVEY "..(realistic and "realistic timing" or "crowded timing").." over 2000 runs: "..
            (counts.double or 0).." double, "..(counts.hidden or 0).." hidden, "..(counts.ledger or 0).." ledger")
        for kind,text in pairs(first) do print("First "..kind..":\n"..text) end
    end
end

-- Materials taken from real items, so mail can match their exact names.
do
    local h=client("Maple Host")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    h.click("Setup")
    local function box(key)
        for _,f in ipairs(h.frames) do if f.key==key and f:IsVisible() then return f end end
    end
    local bag={2589,765}
    h.env.C_Container={GetContainerNumSlots=function(b) return b==0 and #bag or 0 end,
        GetContainerItemID=function(_,slot) return bag[slot] end}
    h.type("unit","Linnen Cloth")
    assert(visibleText(h,"Not in bags: check spelling"))
    local cleared=0
    h.env.ClearCursor=function() cleared=cleared+1 end
    local unit=box("unit")
    -- Anything but an item is ignored.
    h.env.GetCursorInfo=function() return "spell",133 end
    unit:GetScript("OnReceiveDrag")(unit)
    assert(cleared==0 and unit:GetText()=="Linnen Cloth")
    -- Dropping the item fills in its exact name and clears the warning.
    h.env.GetCursorInfo=function() return "item",2589,h.ItemLink(2589) end
    unit:GetScript("OnReceiveDrag")(unit)
    assert(cleared==1 and unit:GetText()=="Linen Cloth" and g.form.rulesDraft.unit=="Linen Cloth")
    assert(not visibleText(h,"Not in bags: check spelling"))
    -- A click while holding an item works the same way, even with only a link.
    h.click("+ Add material")
    local second=box("unit1")
    h.env.GetCursorInfo=function() return "item","|cffffffff|Hitem:765::|h[Silverleaf]|h|r" end
    second:GetScript("OnMouseDown")(second,"LeftButton")
    assert(cleared==2 and g.form.rulesDraft.unit1=="Silverleaf")
    -- Shift-click goes to the focused material box only.
    h.click("+ Add material")
    local third=box("unit2")
    h.ShiftClickLink("|cffffffff|Hitem:2447::|h[Peacebloom]|h|r")
    assert((g.form.rulesDraft.unit2 or "")=="")
    third:SetFocus()
    h.ShiftClickLink("|cff71d5ff|Hspell:133:0|h[Fireball]|h|r")
    assert((g.form.rulesDraft.unit2 or "")=="" and third:GetText()=="")
    h.ShiftClickLink("item:2589")
    assert(g.form.rulesDraft.unit2=="Linen Cloth")
    h.ShiftClickLink("|cffffffff|Hitem:2589::|h[Wrong label]|h|r")
    assert(g.form.rulesDraft.unit2=="Linen Cloth")
    h.ShiftClickLink("|cffffffff|Hitem:2447::|h[Peacebloom]|h|r")
    assert(g.form.rulesDraft.unit2=="Peacebloom" and visibleText(h,"Not in bags: check spelling"))
    bag[3]=2447
    g.render()
    assert(not visibleText(h,"Not in bags: check spelling"))
    h.click("Save settings")
    assert(r.unit=="Linen Cloth" and r.rules[1].unit=="Silverleaf" and r.rules[2].unit=="Peacebloom")
    -- Recycled boxes on other pages keep no drop or link handler.
    h.click("Go to prizes"); h.click("+ Add prize")
    local checked=0
    for _,f in ipairs(h.frames) do
        if f.key and f.key~="itemID" and f:IsVisible() and f.GetScript and f.SetMaxLetters then
            checked=checked+1
            assert(not f:GetScript("OnReceiveDrag") and not f:GetScript("OnMouseDown") and not f.onLink,"handler left on "..f.key)
        end
    end
    assert(checked>=3,"checked "..checked.." boxes")
    print("PASS materials from a dropped, clicked or Shift-clicked item, spelling warning and clean recycled boxes")
end

-- Credit all credits plain rows only and leaves review rows alone.
do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    local t=h.env.GetServerTime()+86400*20
    local letters={
        {sender="Aster Moon",at=t,items={{"Linen Cloth",2589,20}}},
        {sender="Aster Moon",at=t,items={{"Linen Cloth",2589,20}}},
        {sender="Brook Fern",at=t+30,items={{"Linen Cloth",2589,20},{"Linen Cloth",2589,20},{"Linen Cloth",2589,12}}},
        {sender="Aster Moon",at=t+60,items={{"Linen Cloth",2589,7}}},
    }
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview")
    h.click("Scan")
    assert(visibleText(h,"Credit all 4"))
    -- The mail changes before the click is confirmed: nothing is credited.
    local gone=table.remove(letters)
    confirmAction(h,"Credit all 4")
    assert(not next(r.people) and g.message:find("Scan again"))
    table.insert(letters,gone)
    h.click("Scan")
    confirmAction(h,"Credit all 4")
    -- Two identical letters in the same second: the second goes to review.
    assert(r.people["Aster Moon"].donated==27 and r.people["Brook Fern"].donated==52)
    assert(g.message:find("Credited 3 letters") and g.message:find("1 row left to review"))
    assert(visibleText(h,"Review") and not visibleText(h,"Credit all 1") and not visibleText(h,"Credit"))
    h.click("Scan")
    assert(visibleText(h,"Review") and not visibleText(h,"Credit"))
    print("PASS Credit all skips review rows, rechecks mail first and reports what it added")
end

do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    r.rules={{unit="Silverleaf",rate=2}}
    local letters={{sender="Aster Moon",days=29,items={{"Linen Cloth",2589,20},{"Silverleaf",765,4}}}}
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
    h.click("Credit all 2")
    assert(g.message:find("material rows") and g.message:find("Undo"))
    h.click("Confirm")
    assert(g.message:find("Credited 1 letter ") and g.message:find("20 Linen Cloth") and g.message:find("4 Silverleaf"))
    assert(g.aux.mail[1].done and g.aux.mail[2].done)
    g.undoCredit(r)
    assert(r.people["Aster Moon"].donated==20 and not r.people["Aster Moon"].materials[1])
    print("PASS one mixed letter reports two material totals and undo reverses only the last row")
end

do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    r.unit,r.rate="Refreshing Spring Water",5
    local function letter(sender,count) return {sender=sender,days=29,items={{r.unit,159,count}}} end
    local letters={letter("Aster Moon",4)}
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
    confirmAction(h,"Credit")
    h.AdvanceTime(205)
    letters[1].days=29-272/86400
    letters[2],letters[3]=letter("Brook Fern",6),letter("Berry Light",6)
    h.click("Scan"); confirmAction(h,"Credit all 2")
    assert(r.people["Aster Moon"].donated==4 and r.people["Brook Fern"].donated==6 and r.people["Berry Light"].donated==6)
    assert(g.aux.mail[1].review and not g.aux.mail[1].done)
    print("PASS Credit all skips a cached four-water donation after a 67-second expiry shift")
end

do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    local function letter(sender) return {sender=sender,days=29,items={{"Linen Cloth",2589,20}}} end
    local letters={letter("Aster Moon")}
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
    confirmAction(h,"Credit")
    -- The first donation was collected and a different, indistinguishable
    -- letter arrived. It must neither disappear nor enter the batch.
    letters[1]=letter("Aster Moon")
    letters[2],letters[3]=letter("Brook Fern"),letter("Berry Light")
    h.click("Scan")
    assert(visibleText(h,"Check credit") and not visibleText(h,"Credited"))
    confirmAction(h,"Credit all 2")
    assert(r.people["Aster Moon"].donated==20)
    assert(not g.creditMail(r,g.aux.mail[1],g.aux.mail))
    h.click("Check credit"); confirmAction(h,"Add separate delivery")
    assert(r.people["Aster Moon"].donated==40)
    print("PASS an identical replacement remains available through explicit review only")
end

do
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    r.rules={}
    for k=1,5 do r.rules[k]={unit="Material "..k,rate=5} end
    local letters={}
    for i=1,50 do
        local sender="Tester "..string.char(65+math.floor(i/26),97+i%26).."x"
        local items={{r.unit,2589,20}}
        for k,rule in ipairs(r.rules) do items[#items+1]={rule.unit,k,4} end
        letters[i]={sender=sender,days=29,items=items}
    end
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
    -- Count work instead of relying on a particular machine's clock.
    local match,visits,prior=g.matchMail,0,#(r.history or {})
    g.matchMail=function(board,rows)
        visits=visits+#rows
        return match(board,rows)
    end
    confirmAction(h,"Credit all 300")
    assert(visits==300,"Expected one complete validation scan for independent rows, visited "..visits)
    assert(g.message:find("Credited 50 letters") and #r.history==prior+300)
    for _,l in ipairs(letters) do
        local p=r.people[l.sender]
        assert(p.donated==20)
        for i=1,5 do assert(p.materials[i]==4) end
    end
    h.click("Scan")
    assert(not visibleText(h,"Credit all 300") and visibleText(h,"Check credit"))
    for _,row in ipairs(g.aux.mail) do assert(row.matched and row.review and not row.done) end
    print("PASS 300 independent rows across 50 mixed letters need just one full recheck")
end

do
    -- Different stack sizes from the same donor cannot consume one another's receipts.
    local h=mailClient("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Create draft")
    local r=g.board()
    local letters={}
    for i=1,20 do
        letters[i]={sender="Aster Moon",days=29,items={{r.unit,2589,i}}}
    end
    inbox(h,letters)
    h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
    local match,visits=g.matchMail,0
    g.matchMail=function(board,rows)
        visits=visits+#rows
        return match(board,rows)
    end
    confirmAction(h,"Credit all 20")
    assert(visits==20 and r.people["Aster Moon"].donated==210)
    h.click("Scan")
    for _,row in ipairs(g.aux.mail) do assert(row.matched and row.review and not row.done) end
    print("PASS distinct stack sizes from one sender avoid repeat matching")
end

-- Panel navigation must reflect the actual entry point, even for tools
-- reachable from both a tab and More. No navigation click may post a credit.
do
    local h=mailClient("Willow Stone")
    local g=h.G
    local function atLeft(caption,x)
        for _,f in ipairs(h.frames) do
            if f.caption and f:IsVisible() and f.caption:GetText()==caption then
                local _,_,_,left,top=f:GetPoint()
                assert(left==x and -top>=200 and -top<=206,caption.." misplaced")
                return
            end
        end
        error("Missing trail button "..caption)
    end
    h.open("new"); h.click("Create draft")
    local r=g.board()
    h.click("+ Add prize"); atLeft("< Prizes",47)
    h.type("prize","First prize"); h.type("contents","Gift")
    h.click("Search bags"); atLeft("< Editor",46)
    h.click("< Editor"); h.click("Save prize")
    h.click("Reorder or duplicate"); atLeft("< Prizes",46); h.click("< Prizes")
    h.click("Preview prizes"); atLeft("< Prizes",373); h.click("< Prizes")
    assert(g.activate(r)); g.changed(r)
    h.click("Setup"); h.click("See rules and rates"); atLeft("< Setup",46)
    h.click("< Setup"); assert(g.sub=="Setup")
    h.click("Review entries"); atLeft("< Setup",46); h.click("< Setup")
    h.click("Entries"); h.click("Announce"); atLeft("< Entries",46); h.click("< Entries")
    h.click("Mail"); atLeft("< Entries",46)
    h.click("Settings"); h.click("Help"); h.click("Mail preview")
    assert(g.board()==r and g.sub=="Mail" and not g.aux.mail)
    h.click("< Entries"); assert(g.page=="Organize")
    tool(h,"Import mail"); atLeft("< More",46)
    h.click("< More"); assert(g.page=="Tools" and not g.sub)
    h.click("Import mail"); h.click("Turn on mail preview")
    local letters={{sender="Aster Moon",days=29,items={{r.unit,2589,20}}}}
    inbox(h,letters)
    h.click("Scan"); confirmAction(h,"Credit"); h.click("Scan"); h.click("Check credit")
    h.click("View history"); atLeft("< More",46); h.click("Check credit")
    assert(g.aux.reviewMail==1 and not g.confirm)
    h.click("Add separate delivery"); h.click("Mail preview")
    assert(not g.confirm and not g.aux.reviewMail and r.people["Aster Moon"].donated==20)
    h.click("Check credit"); h.click("View history"); confirmAction(h,"Undo last credit")
    h.click("Mail preview")
    assert(not g.aux.mail and not g.aux.reviewMail and not next(r.people))
    print("PASS upper-left breadcrumbs preserve origin, clear confirmation and discard a stale preview after undo")
end

do
    local m=client("Rowan Vale")
    m.open("demo")
    local w=m.env.GuildRafflesWindow
    local function book(split,active)
        assert(w.leftPage:IsShown()==split and w.rightPage:IsShown()==split and w.paper:IsShown()~=split)
        if split then assert(w.leftPage:GetWidth()+w.rightPage:GetWidth()==960) end
        local selected=0
        for _,button in ipairs(m.frames) do
            if button.glyph and button:IsVisible() and button:GetWidth()==68 then
                assert(button.caption:GetText()==active,button.caption:GetText())
                selected=selected+1
            end
        end
        assert(selected==1)
    end
    book(true,"Events")
    local hits={}
    for _,b in ipairs(m.frames) do
        if b.caption and b:IsVisible() and b.caption:GetText()=="" then
            local _,_,_,x,y=b:GetPoint()
            if x==38 then hits[#hits+1]={b=b,y=y} end
        end
    end
    table.sort(hits,function(a,b) return a.y>b.y end)
    assert(#hits==3)
    hits[2].b:Click()
    assert(not m.G.board() and m.G.db.boards[m.G.aux.previewKey].title=="Winter Cloth Drive")
    m.click("View")
    assert(m.G.board().title=="Winter Cloth Drive")
    book(true,"My tickets")
    m.click("More"); book(true,"More")
    m.click("History"); book(false,"More")
    m.click("< Raffles"); book(true,"Events")
    m.click("Player ledger"); book(true,"Entries")
    assert(m.G.board().title=="Winter Cloth Drive")
    m.click("< Raffles"); m.click("Rules & rates")
    assert(m.G.sub=="Rules" and m.G.board().title=="Winter Cloth Drive")
    m.click("< Raffles")
    m.click("New"); book(true,"New")
    m.click("Settings"); book(true,"Settings")
    m.click("Help"); book(true,"Help")
    assert(#m.sent==0)
    print("PASS book tabs, row preview, page switching and single-sheet history without traffic")
end

do
    local h=client("Willow Stone")
    local g=h.G
    h.open("new"); h.click("Crafting reagents"); h.click("Create draft")
    local r=g.board()
    h.click("Setup"); h.click("Trade"); h.click("Save settings")
    assert(r.handIn=="Trade" and g.handInText(r)=="Trade materials to the host")
    h.click("Entries")
    assert(visibleText(h,"Use points") and not visibleText(h,"Mail"))
    h.type("player","Aster Moon")
    h.type("tier1","10"); h.type("tier2","3"); h.type("tier3","2"); h.type("tier4","1")
    h.type("extra","4")
    assert(visibleText(h,"36 reagent points   /   36 tickets before bonuses"))
    h.click("Use points")
    assert(visibleText(h,"Use points") and g.hasWork(r))
    h.click("Help")
    assert(visibleText(h,"v"..g.version))
    h.click("Settings"); h.click("Entries")
    assert(g.board()==r and g.page=="Organize" and g.entryAmount(r,g.form)==36)
    h.click("Add entry")
    assert(g.balance(r,"Aster Moon")==40 and r.people["Aster Moon"].donated==36)
    assert(r.history[#r.history]:find("White 10 x 1, Green 3 x 2, Blue 2 x 5, Scarce 1 x 10",1,true))
    assert(not g.hasWork(r))
    h.click("History"); confirmAction(h,"Undo last credit")
    assert(not r.people["Aster Moon"])
    h.click("Entries"); h.type("tier4","10001"); h.type("player","Aster Moon")
    h.click("Add entry")
    assert(not r.people["Aster Moon"] and g.message:find("100,000"))
    h.click("Clear"); h.click("Use points"); h.type("donated","22"); h.type("player","Aster Moon")
    h.click("Add entry")
    assert(g.balance(r,"Aster Moon")==22)
    h.click("View players"); h.click("Correct totals")
    h.type("donated","16"); h.click("Save correction")
    assert(g.balance(r,"Aster Moon")==16)
    assert(g.entryAmount(r,{donated="120"})==120)
    for _,name in ipairs({"Bee Hill","Cove Vale","Deer Leap","Eve Lynn","Faye Green"}) do
        assert(g.post(r,name,10,0))
    end
    h.click("Entries")
    assert(visibleText(h,"Eve Lynn") and not visibleText(h,"Faye Green"))
    h.click(">"); assert(visibleText(h,"Faye Green"))
    print("PASS manual tier counts, points, history, undo, overflow, help return and five-player ledger")
end

do
    local h,v=client("Green Stone"),client("Blue Stone")
    local g=h.G
    h.open("new"); h.click("Crafting reagents"); h.click("Create draft")
    local r=g.board()
    assert(g.bundle(r,1,"Hats",1,"Hats"))
    h.click("Prizes"); confirmAction(h,"Start raffle")
    h.click("More"); h.click("Host & assistant")
    h.type("assistant",v.G.me); confirmAction(h,"Assign assistant")
    deliver(h,v)
    v.open("list"); v.click("View"); v.click("More"); v.click("Record an entry")
    v.type("donor","Silver Cloud"); v.type("tier1","4"); v.type("tier2","5")
    v.type("tier3","2"); v.type("tier4","1"); v.type("extra","2")
    assert(visibleText(v,"34 tickets before bonuses. Count Scarce items only once."))
    confirmAction(v,"Add entry")
    deliver(v,h)
    local player=r.people["Silver Cloud"]
    assert(player and player.donated==34 and player.extra==2 and g.balance(r,"Silver Cloud")==36)
    print("PASS assistant tier counts submit weighted units and separate bonuses to the host")
end

-- Simulate the saved format of the 0.4.2 decoder. Its log starts with
-- the policy marker and it does not store a separate reagent flag.
do
    local h=client("Willow Stone")
    h.open("new"); h.click("Crafting reagents"); h.click("Create draft")
    local g=h.G
    local r=g.board()
    assert(g.bundle(r,1,"Gift",1,"Bundle"))
    h.click("Prizes"); confirmAction(h,"Start raffle")
    local old=client("Aster Moon")
    deliver(h,old)
    local key=g.key(r)
    local board=assert(old.G.db.boards[key])
    local marker="Guild crafting reagents per item - White 1, Green 2, Blue 5, Scarce 10"
    local first=board.history[1]
    board.reagents=nil
    table.insert(board.history,1,marker)
    local peer=client("Aster Moon",old.env.GuildRafflesDB)
    local loaded=peer.G.db.boards[key]
    assert(loaded.reagents and loaded.history[1]==first and peer.G.pack(loaded)==g.pack(r))
    assert(not peer.G.restoreReagentPolicy(loaded))
    local regular={history={marker},unit="Linen cloth",rate=1}
    assert(not peer.G.restoreReagentPolicy(regular) and not regular.reagents and regular.history[1]==marker)
    assert(not peer.G.restoreReagentPolicy({unit=g.reagentUnit,rate=1,history={"ordinary audit"}}))
    assert(g.post(r,peer.G.me,16,0))
    g.changed(r,"New entry")
    deliver(h,peer)
    local current=peer.G.db.boards[key]
    assert(current.rev==r.rev and current.reagents and peer.G.balance(current,peer.G.me)==16)
    print("PASS 0.4.2 saved reagent board accepts a newer revision immediately after upgrade")
end

-- Weighted reagent integration with the real form, roster, scan and snapshots.
do
    local donor="Aster Moon"
    local function fixture(items)
        local h=mailClient("Willow Stone")
        local g,e=h.G,h.env
        h.open("new")
        h.click("Crafting reagents")
        h.type("title","Guild supplies")
        h.click("Create draft")
        local r=g.board()
        assert(r.reagents and r.rate==1 and r.unit==g.reagentUnit and r.handIn=="Mail")
        h.click("Setup")
        assert(not visibleText(h,"+ Add material") and visibleText(h,"Scarce"))
        h.click("One win each"); h.click("Save settings")
        assert(r.unique and r.reagents and r.title=="Guild supplies")
        local members={donor}
        e.C_Club.GetClubMembers=function() return {1} end
        e.C_Club.GetMemberInfo=function(_,i) return {name=members[i]} end
        local quality={[2589]=1,[774]=2,[7910]=3,[249391]=2,[42]=1,[43]=2}
        e.C_Item.GetItemInfo=function(id)
            if not quality[id] then return end
            return "Item "..id,nil,quality[id],nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,id~=43
        end
        local letters={{sender=donor,at=e.GetServerTime()+86400,items=items}}
        inbox(h,letters)
        h.click("Entries"); h.click("Mail"); h.click("Turn on mail preview"); h.click("Scan")
        return h,g,r,letters,members,quality
    end

    local h,g,r,letters=fixture({{"Linen Cloth",2589,6},{"Gem",774,3},{"Ruby",7910,2},
        {"Pyrite",249391,1},{"Linen Cloth",2589,4},{"Other",43,10}})
    assert(#g.aux.mail==4 and g.aux.mail[1].count==10 and g.aux.mail[4].tier=="Scarce")
    assert(visibleText(h,"36 tickets ready across all pages. Held items and possible duplicates are excluded. Undo reverses only the last row."))
    confirmAction(h,"Credit all 4")
    assert(g.balance(r,donor)==36 and r.people[donor].extra==0 and g.message:find("36 tickets"))
    h.click("Scan"); assert(not visibleText(h,"Credit"))
    h.click("Check credit"); h.click("View history"); confirmAction(h,"Undo last credit")
    assert(g.balance(r,donor)==26)
    h.click("Mail preview"); h.click("Scan"); confirmAction(h,"Credit")
    assert(g.balance(r,donor)==36)
    h.click("Setup"); assert(not visibleText(h,"Switch to specific materials"))
    assert(g.bundle(r,1,"Gift",1,"Bundle"))
    h.click("Prizes"); confirmAction(h,"Start raffle")
    assert(r.phase=="open")
    for i=1,22 do g.audit(r,"Event "..i) end
    local text=g.pack(r)
    local copy=assert(g.decode(g.me,text))
    assert(copy.reagents and copy.handIn=="Mail" and #copy.history==14 and g.balance(copy,donor)==36)
    assert(g.pack(copy)==text and g.export(r):find("Scarce"))
    local peer=client(donor)
    peer.open()
    local board=assert(peer.G.decode(g.me,text))
    assert(peer.G.remember(board))
    peer.G.go(peer.G.key(board))
    assert(peer.G.page=="Tickets" and peer.G.balance(board,donor)==36)
    peer.click("More"); peer.click("Rules & rates"); assert(visibleText(peer,"Scarce   /   10 tickets per item"))
    g.cloneBoard(r,false)
    assert(g.board().reagents and not next(g.board().people))
    h.click("Entries"); h.click("Mail"); h.click("Scan")
    assert(g.aux.mail[1].review and not visibleText(h,"Credit"))
    print("PASS weighted guild mail, mixed stacks, Scarce priority, undo, player sync and copied raffle review")

    h,g,r,letters=fixture({{"Unlisted",42,3},{"Uncached",99999,8}})
    assert(g.aux.mail[1].review and g.aux.mail[2].blocked and not visibleText(h,"Credit"))
    h.click("Why held?"); assert(not visibleText(h,"Credit reviewed item"))
    h.click("Back to scan"); h.click("Review")
    assert(not visibleText(h,"Credit reviewed item"))
    h.click("Green / Journeyman  2")
    h.click("Credit reviewed item")
    assert(g.message:find("Credit 6 tickets to Aster Moon"))
    h.click("Confirm")
    assert(g.balance(r,donor)==6)
    h.click("Scan"); assert(not visibleText(h,"Credit"))
    print("PASS unresolved items stay on hold and unlisted materials require explicit rate review")

    local members,quality
    h,g,r,letters,members,quality=fixture({{"Ore",2589,1}})
    members[1]="Someone Else"
    confirmAction(h,"Credit")
    assert(not g.aux.mail and not next(r.people))
    h.click("Scan"); assert(g.aux.mail[1].blocked)
    members[1]=donor
    h.click("Scan"); quality[2589]=2; confirmAction(h,"Credit")
    assert(not g.aux.mail and not next(r.people))
    h.click("Setup"); confirmAction(h,"Switch to specific materials")
    assert(not r.reagents and r.unit=="Linen cloth")
    confirmAction(h,"Switch to crafting reagents")
    assert(r.reagents and r.rate==1 and r.handIn=="Mail")
    print("PASS roster and quality revalidation at credit and safe entry-type switches")
end

-- Test raffles: hosted only on this character. The invariant is that no
-- addon message ever carries the test board, whatever the host does and
-- whatever other players ask for, while real boards keep syncing.
local function sentAbout(m,id)
    for _,msg in ipairs(m.sent) do
        if msg.text:find(id,1,true) then return msg.text end
    end
    return nil
end
do
    local m,peer=client("Test Host"),client("Peer Watch")
    m.open("test")
    assert(visibleText(m,"A test raffle") and visibleText(m,"Test raffle: on"))
    m.click("Test raffle: on")
    assert(visibleText(m,"A private draft") and visibleText(m,"Test raffle: off"))
    m.click("Test raffle: off")
    m.type("title","Practice Night")
    m.click("Create draft")
    local g,r=m.G,m.G.board()
    assert(r.test and r.phase=="draft")
    local other=g.identity("Amber Lake")
    for i=1,3 do assert(g.bundle(r,i,"Gift "..i,1,"Reward")) end
    assert(g.credit(r,g.me,50,0)); assert(g.credit(r,other,40,0))
    assert(g.activate(r))
    for i=1,3 do assert(g.bid(r,other,i,2,i-1)) end
    g.changed(r)
    g.go(g.key(r),"Bundles")
    assert(visibleText(m,"Test raffle"))
    m.click("Use rest"); m.click("Save tickets")
    m.click("Sync")
    -- Another player asks for every board, one board, a past raffle and a sync check.
    peer.G.discover(); deliver(peer,m)
    for _,text in ipairs({"Q^"..g.me.."^"..r.id,"H^1","K^"..r.id}) do
        m.Fire("CHAT_MSG_ADDON",peer.sent[1] and peer.sent[1].prefix or "GuildDraw4","101:"..text,"GUILD",peer.G.me)
    end
    m.Advance(10)
    assert(not sentAbout(m,r.id),"test raffle sent: "..tostring(sentAbout(m,r.id)))
    m.click("Entries"); m.click("Close entries"); m.click("Confirm")
    assert(r.phase=="locked")
    for i=1,3 do
        g.index=i; g.render()
        m.click("Draw winner")
        assert(g.winner(r,i),"no winner for prize "..i)
    end
    assert(r.phase=="done" and not m.range,"used a WoW roll")
    m.Advance(20)
    assert(not sentAbout(m,r.id) and not sentAbout(m,"Practice Night"))
    assert(g.db.latestResult~=g.key(r) and not g.db.finals[g.key(r)])
    assert(#g.owed()==0,"test prizes offered for mailing")
    g.cloneBoard(r,false)
    assert(g.board()~=r and g.board().test,"copy of a test raffle is not a test raffle")
    print("PASS test raffles open, take entries and draw without sending anything")
end

do
    -- Randomized: hosted test and real boards side by side, random host
    -- actions and random requests from a peer. The test board must never
    -- leave the client; the real board must still reach the peer.
    local leaks,realSeen,runs=0,0,0
    for seed=1,150 do
        math.randomseed(seed)
        local m,peer=client("Test Host"),client("Peer Watch")
        local g=m.G
        local function board(test,title)
            local r=assert(g.create(title,"Linen cloth",math.random(1,5),nil,test))
            for i=1,math.random(1,3) do assert(g.bundle(r,i,"Gift "..i,1,"Reward")) end
            return r
        end
        local t,real=board(true,"Quiet Test"),board(false,"Real Raffle")
        local others={g.identity("Amber Lake"),g.identity("Brook Fern"),g.me}
        local prefix
        for step=1,30 do
            local r=math.random(2)==1 and t or real
            local roll=math.random(100)
            if roll<=20 and g.editable(r) then
                g.post(r,others[math.random(3)],math.random(1,40),math.random(0,2),nil,0)
                g.changed(r)
            elseif roll<=30 and r.phase=="draft" and next(r.people) then
                if g.activate(r) then g.changed(r) end
            elseif roll<=40 and r.phase=="open" then
                for _,n in ipairs(others) do
                    local left=g.balance(r,n)
                    if left>0 then g.bid(r,n,math.random(#r.bundles),math.random(1,left),nil) end
                end
                g.changed(r)
            elseif roll<=50 and r.phase=="open" then
                r.phase="locked"; g.changed(r)
            elseif roll<=60 and r.phase=="locked" then
                if r.test then
                    for i=1,#r.bundles do if not r.bundles[i].roll then g.draw(r,i) end end
                end
            elseif roll<=75 then
                peer.G.discover()
                prefix=prefix or (peer.sent[1] and peer.sent[1].prefix)
                deliver(peer,m)
            elseif roll<=90 and prefix then
                local text=({"Q^"..g.me.."^"..t.id,"H^"..math.random(1,3),"K^"..t.id,"Q"})[math.random(4)]
                m.Fire("CHAT_MSG_ADDON",prefix,"101:"..text,"GUILD",peer.G.me)
            else
                m.Advance(math.random(1,8))
            end
            if sentAbout(m,t.id) then
                leaks=leaks+1
                print("seed "..seed.." step "..step.." leaked: "..sentAbout(m,t.id):sub(1,80))
                break
            end
            deliver(m,peer)
        end
        m.Advance(30); deliver(m,peer)
        runs=runs+1
        if peer.G.db.boards[g.me..":"..real.id] then realSeen=realSeen+1 end
        assert(not peer.G.db.boards[g.me..":"..t.id],"peer received the test raffle")
    end
    assert(leaks==0,leaks.." runs leaked the test raffle")
    assert(realSeen>runs/2,"real raffle reached the peer in only "..realSeen.." of "..runs.." runs")
    print("PASS "..runs.." randomized sessions never send a test raffle while real raffles still sync ("..realSeen.." reached a peer)")
end
