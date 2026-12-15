-- Run from GuildDraw with the sibling Taskboard WoW Forever test fixture.
QB_TEST_ROOT = "../taskboard/tests/"
local Mock = dofile(QB_TEST_ROOT .. "wowmock.lua")
local function client(name, saved, guild)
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
    env.GuildDrawDB = saved
    env.RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
    env.RandomRoll = function(low, high) m.range = {low,high} end
    env.C_Item.GetItemIconByID = function() return 123 end
    env.C_Item.GetItemInfo = function(id)
        if m.items[id] and m.items[id].cached then return m.items[id].name,m.ItemLink(id),2 end
    end
    env.SetItemRef = function(ref,link) m.reference,m.link = ref,link end
    env.GameTooltip.SetHyperlink = function(_,link) m.tooltipRef=link end
    env.ChatFrameUtil.InsertLink = function(link) m.chatLink=link; return true end
    for line in io.lines("GuildDraw.toc") do
        local file = line:match("^([%a]+%.lua)")
        if file then setfenv(assert(loadfile(file)),env)("GuildDraw",G) end
    end
    local render = G.render
    G.render = function()
        render()
        local controls, visual = {}, {}
        local function check(set, x,y,right,bottom,name)
            assert(x>=0 and y>=59 and right<=920 and bottom<=584,"outside board: "..name)
            for _,box in ipairs(set) do
                assert(x>=box.right or y>=box.bottom or right<=box.x or bottom<=box.y,
                    "overlap: "..box.name.." and "..name)
            end
            set[#set+1]={x=x,y=y,right=right,bottom=bottom,name=name}
        end
        for _,f in ipairs(m.frames) do
            if f:IsVisible() and (f.caption or f.data or f._type=="FontString") then
                local anchor,_,_,x,y = f:GetPoint()
                if anchor == "TOPLEFT" then
                    y = -y
                    local right,bottom = x+f:GetWidth(),y+f:GetHeight()
                    local name=tostring(f.caption and f.caption:GetText() or f.key or f:GetText())
                    if f.caption or f.data then check(controls,x,y,right,bottom,name) end
                    -- Transparent click targets intentionally contain labels.
                    if not f.caption or name~="" then check(visual,x,y,right,bottom,name) end
                end
            end
        end
    end
    m.Fire("PLAYER_LOGIN")
    m.open = function(text) env.SlashCmdList.GUILDDRAW(text or "") end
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
assert(not visibleText(forms,"Open demo") and not visibleText(forms,"Try a practice draw"),
    "old lobby survived interrupted New raffle render")
forms.env.CreateFrame = makeFrame
forms.G.render()
assert(visibleText(forms,"Create draft") and visibleText(forms,"Units per ticket"))
assert(visibleText(forms,"5 Linen cloth = 1 ticket"))
assert(visibleText(forms,"A player who donates 7 earns 1 ticket. The extra 2 count toward their next ticket."))
forms.type("unit","Silk Cloth")
forms.type("rate","2")
assert(visibleText(forms,"2 Silk Cloth = 1 ticket"))
assert(visibleText(forms,"A player who donates 3 earns 1 ticket. The extra item counts toward their next ticket."))
forms.type("rate","1")
assert(visibleText(forms,"Each item earns one ticket. A player who donates 10 gets 10 tickets."))
for _,bad in ipairs({"","0","100001"}) do
    forms.type("rate",bad)
    assert(visibleText(forms,"Enter a ticket rate from 1 to 100,000."))
end
forms.type("rate","100000")
assert(visibleText(forms,"100000 Silk Cloth = 1 ticket"))
forms.type("unit","")
assert(visibleText(forms,"Enter a donation item."))
print("PASS Create draft previews the chosen donation item, rate, carry and invalid values")
forms.open("demo")
for pass=1,3 do
    forms.click("Ledger")
    forms.click("Edit credit")
    assert(not visibleText(forms,"Place entries") and not visibleText(forms,"BUNDLE ENTRIES"))
    assert(visibleText(forms,"Edit credit") and visibleText(forms,"Set totals"))
    assert(forms.G.form.player=="Robin Hearth" and forms.G.form.donated=="210")
    forms.type("extra",tostring(pass))
    forms.click("Set totals")
    assert(forms.G.balance(forms.G.board(),forms.G.me)==42+pass)
    forms.click("View ledger")
    assert(not visibleText(forms,"Record donations") and not visibleText(forms,"Set totals"))
    forms.click("Bundles")
    assert(visibleText(forms,"Save entry") and visibleText(forms,"Feathers & fur"))
    assert(not visibleText(forms,"No tickets placed yet.") and not visibleText(forms,"BUNDLE ENTRIES"))
end
print("PASS interrupted New raffle, clean Ledger to Edit credit transitions and saved totals")

local itemClient=client("Rowan Twig")
local itemAPI=itemClient.env.C_Item
local readItem=itemAPI.GetItemInfo
itemClient.open("demo")
itemAPI.GetItemInfo=function() error("injected item failure") end
assert(not pcall(itemClient.click,"All items (2)"))
assert(not visibleText(itemClient,"Save entry") and not visibleText(itemClient,"Back to entries"))
itemAPI.GetItemInfo=readItem
itemClient.Advance(6)
itemClient.items[8492]={name="Macaw",cached=false}
itemClient.G.render()
itemClient.Advance(1)
assert(visibleText(itemClient,"Macaw"))
assert(#itemClient.sent==0)
print("PASS interrupted item view cleanup and retry after missing item data")

local solo = client("Shimmer")
solo.open("demo")
solo.click("All")
solo.click("Save entry")
assert(solo.G.balance(solo.G.demo,solo.G.me)==0)
solo.click("Clear")
solo.click("Save entry")
assert(solo.G.balance(solo.G.demo,solo.G.me)==42)
solo.click("Ledger")
solo.click("Organize")
solo.click("Lock entries")
solo.click("Confirm")
for i=1,5 do
    solo.G.index=i
    solo.G.render()
    solo.click("Draw winner")
    assert(solo.G.winner(solo.G.demo,i))
end
assert(solo.G.demo.phase=="done")
solo.click("Organize")
solo.click("<  Raffles")
solo.Advance(20)
assert(#solo.sent==0)
print("PASS demo, controls, all draws and local isolation")

local a, b = client("Willow"), client("Birch")
local G, B = a.G, b.G
a.open()
a.click("New raffle")
a.click("Create draft")
a.type("prize","Pets")
a.type("contents","Macaw x1, Squirrel x1")
a.click("Add bundle")
a.type("prize","Materials")
a.type("contents","Leather and " .. string.rep("cloth ",20))
a.click("Add items")
a.type("quantity","20")
for _,f in ipairs(a.frames) do
    if f.key=="itemID" and f:IsVisible() then f:SetFocus() end
end
a.ShiftClickLink(a.ItemLink(2589))
assert(G.form.items[1].qty==20 and G.form.items[1].id==2589)
a.type("itemID","2447")
a.type("quantity","5")
a.click("Add item")
a.click("Close items")
a.click("Add bundle")
a.type("player","Birch")
a.type("donated","212")
a.type("extra","0")
a.click("Add donation")
local r=G.board()
assert(G.balance(r,B.me)==42)
assert(G.credit(r,B.me,212,0) and G.balance(r,B.me)==42)
assert(G.credit(r,G.me,300,0))
a.click("Open entries")
a.click("Confirm")
assert(r.phase=="open")
assert(G.bid(r,G.me,1,10,0))
G.changed(r)
b.open()
deliver(a,b)
assert(#B.db.order==1, "board discovery")
b.click("Open")
assert(B.board().host==G.me)
assert(B.board().bundles[2].items[1].qty==20)
B.index=2
B.render()
b.click("All items (2)")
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
b.click("Back to entries")
B.index=1
B.render()
print("PASS Shift-click item entry, quantities across clients, hover, click, chat links")
b.type(B.me..":1","20")
b.click("Save entry")
assert(B.pending)
deliver(b,a)
deliver(a,b)
assert(not B.pending and B.balance(B.board(),B.me)==22)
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

a.click("Organize")
a.click("Lock entries")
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
local restored=client("Willow",a.env.GuildDrawDB)
assert(restored.G.db.boards[restored.G.db.hosted].phase=="done")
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
c.click("Cancel raffle")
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
host.open("demo")
assert(host.G.me=="Robin Hearth" and #host.G.names(host.G.demo)==6)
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
guest.click("Open")
assert(guest.G.balance(guest.G.board(),guest.G.me)==12)
guest.click("All")
guest.click("Save entry")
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
organizer.type("prize","Pets")
organizer.type("contents","Choose a pet")
organizer.click("Add bundle")
organizer.type("prize","Herbs")
organizer.click("Add items")
organizer.type("itemID","2447")
organizer.click("Add item")
assert(not visibleText(organizer,"Open entries"))
organizer.click("Close items")
organizer.click("Open entries")
organizer.click("Confirm")
assert(board.phase=="draft" and H.form.items[1].id==2447)
organizer.click("Bundles")
organizer.click("Edit")
assert(H.page=="Bundles" and H.form.prize=="Herbs")
organizer.click("Organize")
organizer.click("Add bundle")
organizer.type("player",V.me)
organizer.type("donated","210")
organizer.click("Open entries")
organizer.click("Confirm")
assert(board.phase=="draft" and H.form.player==V.me)
organizer.click("Add donation")
organizer.click("Open entries")
organizer.click("Confirm")
assert(board.phase=="open" and #board.bundles==2)
deliver(organizer,visitor)
visitor.open()
visitor.click("Open")
local function value(m,key)
    for _,f in ipairs(m.frames) do
        if f:IsVisible() and f.key==key then return f:GetText() end
    end
end
local fieldKey=V.me..":1"
assert(value(visitor,fieldKey)=="0")
organizer.click("Ledger")
organizer.click("Place entries")
organizer.type(fieldKey,"21")
organizer.click("Save entry")
deliver(organizer,visitor)
assert(value(visitor,fieldKey)=="21","stale default after host proxy")
visitor.type(fieldKey,"10")
organizer.type(fieldKey,"22")
organizer.click("Save entry")
deliver(organizer,visitor)
assert(value(visitor,fieldKey)=="22","stale edit after host proxy")
organizer.click("Organize")
organizer.type("player",V.me)
organizer.type("extra","2")
organizer.click("Lock entries")
assert(not H.confirm and board.phase=="open" and H.form.extra=="2")
organizer.click("Clear form")
organizer.click("Lock entries")
visitor.click("Save entry")
deliver(visitor,organizer)
assert(not H.confirm and board.people[V.me].bids[1]==22)
deliver(organizer,visitor)
assert(not V.pending and value(visitor,fieldKey)=="22")
print("PASS unsaved prizes and credits, proxy updates, refreshed confirmation after a late bid")

organizer.click("Lock entries")
organizer.click("Confirm")
deliver(organizer,visitor)
organizer.click("Draw winner")
organizer.Fire("CHAT_MSG_SYSTEM","River Birch rolls 5 (1-22)")
assert(board.phase=="done")
organizer.open("new")
organizer.click("Create draft")
assert(H.db.hosted==H.key(board) and H.page=="Create")
deliver(organizer,visitor)
assert(V.board().phase=="done" and V.winner(V.board(),1)==V.me)
organizer.click("Create draft")
assert(H.board().phase=="draft" and H.db.hosted~=H.key(board))
print("PASS final winner is sent before the next draft can replace the host board")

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
V.go(H.key(large))
visitor.type(fieldKey,"25")
visitor.click("Save entry")
assert(V.pending)
deliver(visitor,organizer)
stream()
assert(not V.pending and V.message:find("Entry confirmed") and value(visitor,fieldKey)=="25")
assert(V.balance(V.board(),V.me)==52)
print("PASS 200 players across 24 bundles, slow confirmation during a large guild transfer")
visitor.click("Save entry")
assert(visibleText(visitor,"Waiting for host…"))
visitor.Advance(19)
assert(not V.pending and visibleText(visitor,"Refresh ledger") and V.message:find("unconfirmed") and not visibleText(visitor,"Save entry"))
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
assert(not M.db.hosted and #M.db.order==0 and M.board()==nil)
for _,msg in ipairs(owner.sent) do assert(msg.text=="202:Q") end
owner.sent={}
owner.guild.id="101"
owner.guild.name="Renamed guild"
owner.Fire("PLAYER_GUILD_UPDATE","player")
assert(M.db.boards[M.db.hosted]==original and M.guildName=="Renamed guild")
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
assert(switching.G.pending)
switching.guild.id=202
switching.Fire("PLAYER_GUILD_UPDATE")
switching.sent={}
switching.G.submit(old,1,5)
switching.Advance(20)
assert(not switching.G.pending and #switching.sent==0)
print("PASS partial packets, pending bids and stale board actions isolated across guild changes")

local legacy={Moonwatch=M.db}
local isolated=client("Test Host",legacy)
isolated.Advance(5)
assert(#isolated.sent==0 and #isolated.G.db.order==0 and legacy.Moonwatch.boards[M.key(original)]==original)
local saved=owner.env.GuildDrawDB
local delayed=client("Test Host",saved,{name="Moonwatch"})
delayed.G.create("No ID","Cloth",1)
delayed.G.discover()
delayed.Advance(3)
assert(#delayed.sent==0 and #delayed.G.db.order==0)
delayed.open("demo")
assert(delayed.G.board().id=="demo")
delayed.guild.id=101
delayed.Fire("INITIAL_CLUBS_LOADED")
assert(delayed.G.db.boards[M.key(original)]==original and delayed.G.board().id=="demo")
delayed.guild.id=nil
delayed.Fire("PLAYER_GUILD_UPDATE")
delayed.Advance(5)
assert(not delayed.G.guild() and #delayed.sent==0 and #delayed.G.db.order==0)
print("PASS name-only saves quarantined, unavailable ID, delayed club initialization and demo")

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
    assert(not wide.G.guild() and not wide.G.db.hosted)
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
    local m=client("Meadow Vale")
    local map=m.env.Minimap
    local icon=m.env.GuildDrawMinimapButton
    assert(icon:IsVisible() and icon:GetParent()==map)
    icon:GetScript("OnEnter")(icon)
    assert(m.tooltip[1]=="GuildDraw")
    icon:GetScript("OnLeave")(icon)
    local x,y=map:GetCenter()
    m.cursor={x+100,y}
    icon:GetScript("OnDragStart")(icon)
    icon:GetScript("OnUpdate")(icon)
    icon:GetScript("OnDragStop")(icon)
    local _,_,_,dx,dy=icon:GetPoint()
    assert(dx==75 and dy==0 and not icon:GetScript("OnUpdate"))
    assert(not m.G.visible() and #m.sent==0)
    local reload=client("Meadow Vale",m.env.GuildDrawDB)
    local _,_,_,sx,sy=reload.env.GuildDrawMinimapButton:GetPoint()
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
    m.type("prize","Tailoring")
    icon:Click()
    icon:Click("RightButton")
    assert(m.G.visible() and value(m,"prize")=="Tailoring" and #m.sent==0)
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
    local icon=guest.env.GuildDrawMinimapButton
    icon:Click()
    assert(g.visible() and visibleText(guest,"Guild raffles"))
    assert(#guest.sent==1 and guest.sent[1].text=="101:Q")
    deliver(guest,host)
    deliver(host,guest)
    guest.click("Open")
    assert(visibleText(guest,"42 tickets left") and not visibleText(guest,"Organize"))
    guest.type(g.me..":1","20")
    icon:Click()
    assert(not g.visible())
    icon:Click()
    assert(value(guest,g.me..":1")=="20")
    local function save()
        guest.click("Save entry")
        assert(g.pending and visibleText(guest,"Waiting for host…"))
        deliver(guest,host)
        deliver(host,guest)
        assert(not g.pending and g.message:find("Entry confirmed"))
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
    guest.click("All")
    save()
    assert(h.balance(r,g.me)==0 and r.people[g.me].bids[1]==20 and r.people[g.me].bids[2]==22)
    guest.type(g.me..":2","12")
    save()
    assert(h.balance(r,g.me)==10)
    guest.click("Clear")
    save()
    assert(h.balance(r,g.me)==22 and not r.people[g.me].bids[2])
    guest.click("Ledger")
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
        h.type("player",name)
        h.type("donated",tostring(n))
        h.click("Add donation")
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
    h.click("Open entries")
    h.click("Confirm")
    deliver(h,v)
    v.open()
    v.click("Open")
    v.click("All")
    v.click("Save entry")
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
    h.type("player","lark")
    h.type("donated","60")
    h.click("Add donation")
    assert(G.balance(r,"Lark")==12 and G.person=="Lark")
    h.click("Open entries")
    h.click("Confirm")
    h.click("Ledger")
    h.click("Place entries")
    h.click("All")
    h.click("Save entry")
    deliver(h,v)
    local key=G.key(r)
    local remote=v.G.db.boards[key]
    assert(remote.people.Lark.bids[1]==12 and remote.people.Lark.proxy[1])
    assert(not G.identity("Lark") and not G.bid(r,v.G.me,1,0,1))
    h.click("Ledger")
    h.click("Edit credit")
    h.type("player","Lark Field")
    h.type("donated","5")
    h.click("Set totals")
    assert(r.people.Lark and not r.people[v.G.me],"failed edit moved tickets")
    h.type("donated","70")
    h.click("Set totals")
    assert(not r.people.Lark and #G.names(r)==1 and G.balance(r,v.G.me)==2)
    deliver(h,v)
    remote=v.G.db.boards[key]
    assert(remote.people[v.G.me].bids[1]==12 and remote.people[v.G.me].proxy[1])
    assert(not remote.people.Lark and v.G.balance(remote,v.G.me)==2)
    h.open("demo")
    h.click("Organize")
    h.type("player","brindle")
    h.type("donated","50")
    h.click("Add donation")
    local left,earned,used=G.balance(G.demo,"Brindle Moonfaire")
    assert(earned==80 and used==62 and left==18 and #G.names(G.demo)==6)
    print("PASS first-name-only credits, proxy bids, safe surname addition, sync and demo lookup")
end

do
    local m=client("Test Host")
    local G=m.G
    m.open("new")
    m.click("Create draft")
    m.type("prize","Herbs")
    m.click("Add items")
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
    m.click("Close items")
    assert(not idBox:GetScript("OnMouseDown") and not idBox:GetScript("OnReceiveDrag"))
    m.click("Add bundle")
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
    m.type("player","Test Guest")
    m.click("Professions")
    m.click("Add items")
    m.type("itemID","3357")
    m.click("Add item")
    assert(visibleText(m,"Liferoot") and value(m,"total:3357")=="1")
    m.type("total:3357","100")
    m.click("Add bundle")
    assert(visibleText(m,"Enter a bundle name") and m.focus.key=="prize")
    assert(#r.bundles==0 and value(m,"total:3357")=="100")
    m.type("prize","Herbalist's kit")
    assert(not visibleText(m,"Enter a bundle name"))
    m.click("Add bundle")
    assert(r.bundles[1].items[1].qty==100 and r.bundles[1].category==3)
    assert(value(m,"player")=="Test Guest" and visibleText(m,"Saved  •  Herbalist's kit"))
    m.click("View bundles (1)")
    m.click("Edit")
    assert(value(m,"total:3357")=="100" and visibleText(m,"Save bundle"))
    m.click("-")
    assert(value(m,"total:3357")=="99")
    m.click("+")
    assert(value(m,"total:3357")=="100")
    m.type("total:3357","7")
    m.click("Cancel")
    assert(r.bundles[1].items[1].qty==100)
    m.click("Bundles")
    m.click("Edit")
    m.type("total:3357","12")
    m.click("Close items")
    assert(visibleText(m,"×12") and r.bundles[1].items[1].qty==100)
    m.click("Edit items (1)")
    m.click("Save bundle")
    assert(r.bundles[1].items[1].qty==12)
    m.type("prize","herbalist's KIT")
    m.type("contents","Shirt")
    m.click("Add bundle")
    assert(visibleText(m,"Choose a different name") and #r.bundles==1)
    m.click("Cancel")
    m.type("prize","Cosmetics")
    m.click("Add bundle")
    assert(m.focus.key=="contents" and visibleText(m,"Add an item or enter a reward below."))
    assert(#m.sent==0)
    print("PASS inline errors and focus, 1 to 100, edit saved totals, +/- controls, cancel and donation preservation")
end

do
    local m=client("Test Host")
    local G=m.G
    m.open("new")
    m.click("Create draft")
    m.type("prize","Herb collection")
    m.click("Add items")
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
    m.click("Add bundle")
    assert(m.focus.key=="total:3006" and visibleText(m,"Enter a total from 1 to 9,999."))
    m.type("total:3006","0")
    m.click("Close items")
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
    m.click("Add bundle")
    local items=G.board().bundles[1].items
    assert(#items==11 and items[1].qty==100 and items[5].qty==25 and items[11].qty==9)
    m.click("Open entries")
    m.click("Confirm")
    local decoded=G.decode(G.me,G.pack(G.board()))
    assert(decoded.bundles[1].items[5].qty==25 and not visibleText(m,"Edit"))
    print("PASS multi-page item totals, row removal, validation across pages, duplicate additions, caps and sync")
end

local function tool(m,name)
    m.click("Tools")
    m.click(name)
end
local function confirmAction(m,name)
    m.click(name)
    m.click("Confirm")
end

do
    local h=client("April Brook")
    local g=h.G
    h.open("settings")
    assert(not g.prefs.mail)
    h.click("Sync • On")
    h.click("Reminders • On")
    h.click("Gift • On")
    h.click("Guide • Off")
    h.click("Guide")
    h.click("Practice from scratch")
    local r=g.board()
    h.type("prize","Profession pack")
    h.type("contents","Herbs")
    h.click("Add bundle")
    h.type("player","Aster Moon")
    h.type("donated","15")
    h.click("Add donation")
    confirmAction(h,"Open entries")
    h.click("Ledger")
    h.click("Play as")
    assert(not g.host(r) and g.actor(r)=="Aster Moon")
    h.click("Tickets")
    h.click("Rest")
    h.click("Confirm all entries")
    assert(r.people["Aster Moon"].bids[1]==3)
    h.click("Host view")
    confirmAction(h,"Lock entries")
    tool(h,"Draw controls")
    h.click("Draw all")
    h.Advance(4)
    assert(r.phase=="done" and #h.sent==0 and not h.range)
    h.click("Results")
    h.click("Mark delivered")
    assert(r.bundles[1].delivered)
    h.click("Delivered • undo")
    h.click("Draw controls")
    confirmAction(h,"Reset result")
    assert(r.phase=="locked" and not r.bundles[1].roll)
    h.click("Draw winner")
    assert(r.phase=="done")
    tool(h,"Copy report")
    h.click("Select report")
    assert(g.aux.report:find("Aster Moon"))
    tool(h,"History & undo")
    tool(h,"Rules & rates")
    tool(h,"Guide & settings")
    h.click("Settings")
    local re=client("April Brook",h.env.GuildDrawDB)
    assert(re.G.prefs.mute and re.G.prefs.offline and not re.G.minimapButton:IsShown())
    re.open("list")
    re.Advance(2)
    assert(#re.sent==0)
    re.open("settings")
    re.click("Gift • Off")
    re.G.minimapButton:Click()
    re.G.minimapButton:Click()
    assert(re.G.page=="Guide")
    print("PASS private host and guest rehearsal, settings persistence, drawing, delivery and export")
end
do
    local h=client("Willow Stone")
    local g=h.G
    h.open("new")
    h.click("Create draft")
    local r=g.board()
    local reads,stacks=0,{20,20,12}
    h.env.MailFrame={IsShown=function() return true end}
    h.env.GetInboxNumItems=function() reads=reads+1; return 3 end
    h.env.GetInboxHeaderInfo=function(i) return nil,nil,"Aster Moon",nil,nil,i==2 and 4 or 0,nil,true,nil,i==3 end
    h.env.GetInboxItem=function(_,j) if stacks[j] then return "Linen Cloth",2589,nil,stacks[j] end end
    assert(#g.mailRows(r)==0 and reads==0)
    h.click("Mail")
    assert(not visibleText(h,"Scan"))
    h.click("Settings")
    h.click("Mail • Off")
    assert(g.prefs.mail and reads==0)
    g.go(g.key(r),"Organize")
    h.click("Mail")
    assert(reads==0)
    h.click("Scan")
    assert(#g.aux.mail==3 and not next(r.people))
    h.click("Credit")
    stacks[1],stacks[2]=nil,nil
    h.click("Confirm")
    assert(not next(r.people))
    h.click("Scan")
    confirmAction(h,"Credit")
    assert(r.people["Aster Moon"].donated==12)
    assert(not g.post(r,"Aster Moon",12,0,nil,0,g.aux.mail[1].key))
    h.click("Scan")
    assert(visibleText(h,"Review • 1 prior") and not visibleText(h,"Credit"))
    h.click("Review • 1 prior")
    h.click("Go back")
    assert(r.people["Aster Moon"].donated==12)
    tool(h,"History & undo")
    confirmAction(h,"Undo credit")
    assert(not next(r.people) and not next(r.imported))
    h.open("settings")
    h.click("Mail • On")
    local old=reads
    assert(#g.mailRows(r)==0 and reads==old)
    print("PASS mail off by default, explicit scan, COD and return filters, stale preview, duplicate guard, undo and opt out")
end

do
    local h=client("Ash Bloom")
    h.open("new")
    h.click("Create draft")
    local g=h.G
    local r=g.board()
    h.click("Raffle settings")
    h.type("title","Spring")
    h.type("rate","3")
    h.click("Save settings")
    h.click("Add rate")
    h.type("unit","Silk Cloth")
    h.type("rate","2")
    h.click("Save settings")
    h.click("Repeat wins")
    assert(r.title=="Spring" and r.rate==3 and r.rules[1].rate==2 and r.unique)
    h.click("Organize")
    h.type("prize","Spring herbs")
    h.env.C_Container={GetContainerNumSlots=function() return 1 end,GetContainerItemID=function() return 3357 end}
    h.items[3357]={name="Liferoot",cached=true}
    tool(h,"Manage prizes")
    h.type("query","life")
    h.click("Find item")
    h.click("Liferoot  •  #3357")
    h.click("Add bundle")
    assert(r.bundles[1].items[1].id==3357)
    tool(h,"Manage prizes")
    h.click("Duplicate")
    h.click("Down")
    assert(r.bundles[2].title=="Spring herbs")
    h.click("Organize")
    h.type("player","Rose Bush")
    h.type("donated","5")
    h.click("Add donation")
    h.click(r.unit.."  /  3 per ticket")
    h.type("player","Rose Bush")
    h.type("donated","10")
    h.click("Add donation")
    assert(g.balance(r,"Rose Bush")==6)
    h.click("Ledger")
    h.type("term","rose")
    h.click("Edit credit")
    h.type("player","Rose Bud")
    h.click("Set totals")
    assert(not r.people["Rose Bush"] and g.balance(r,"Rose Bud")==6)
    assert(g.post(r,"Pink Rose",1,2))
    g.changed(r)
    tool(h,"Donor tools")
    h.type("target","Pink Rose")
    confirmAction(h,"Merge into donor")
    assert(not r.people["Rose Bud"] and g.balance(r,"Pink Rose")==9)
    tool(h,"History & undo")
    confirmAction(h,"Undo credit")
    assert(g.balance(r,"Rose Bud")==6)
    h.click("Ledger")
    h.type("term","pink")
    tool(h,"Donor tools")
    confirmAction(h,"Remove donor")
    assert(not r.people["Pink Rose"])
    h.click("Organize")
    h.type("prize","Unsaved")
    local re=client("Ash Bloom",h.env.GuildDrawDB)
    re.open("list")
    re.click("Open")
    re.click("Organize")
    assert(value(re,"prize")=="Unsaved")
    re.click("Cancel")
    confirmAction(re,"Open entries")
    assert(re.G.decode(g.me,g.pack(r)))
    tool(re,"Copy raffle")
    re.click("Create copy")
    local copy=re.G.board()
    assert(copy.phase=="draft" and not next(copy.people) and #copy.bundles==2 and not re.G.canOpen(copy))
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
    h.click("Raffle settings")
    h.type("start","1")
    h.type("minutes","2")
    confirmAction(h,"Set schedule")
    assert(r.startAt and r.phase=="draft")
    h.AdvanceTime(61)
    assert(r.phase=="open" and r.deadline)
    deliver(h,v)
    v.open("list")
    v.click("Open")
    v.click("Tickets")
    v.type(b.me..":1","20")
    v.click(">")
    v.type(b.me..":7","23")
    v.click("Confirm all entries")
    assert(not b.pending and not next(r.people[b.me].bids))
    v.type(b.me..":7","22")
    v.click("Confirm all entries")
    deliver(v,h)
    deliver(h,v)
    assert(not b.pending and g.balance(r,b.me)==0)
    local donor=r.people[b.me]
    assert(donor.bids[1]==20 and donor.bids[7]==22 and donor.seq==1)
    v.type(b.me..":7","2")
    v.click("<")
    v.type(b.me..":1","40")
    v.click("Confirm all entries")
    deliver(v,h)
    deliver(h,v)
    assert(donor.bids[1]==40 and donor.bids[7]==2 and donor.seq==2)
    tool(h,"Review entries")
    h.click("Check sync")
    deliver(h,v)
    deliver(v,h)
    assert(g.peers[b.me].rev==r.rev)
    h.click("Pause")
    assert(r.paused and not g.allocate(r,b.me,{1,0,0,0,0,0,0},2,false))
    deliver(h,v)
    assert(not visibleText(v,"Confirm all entries"))
    deliver(v,h)
    assert(g.peers[b.me].rev==r.rev)
    h.click("Resume")
    confirmAction(h,"Remind players")
    h.AdvanceTime(122)
    assert(r.paused and r.reminder==1)
    h.click("Resume")
    assert(not r.deadline)
    confirmAction(h,"Lock entries")
    deliver(h,v)
    tool(h,"Draw controls")
    confirmAction(h,"Reopen entries")
    deliver(h,v)
    assert(b.board().phase=="open")
    confirmAction(h,"Lock entries")
    deliver(h,v)
    tool(h,"Draw controls")
    h.click("Draw winner")
    h.Advance(13)
    assert(g.late and not r.bundles[1].roll)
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
    late.click("Fetch past raffle")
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
    confirmAction(h,"Open entries")
    tool(h,"Host & assistant")
    h.type("assistant",b.me)
    confirmAction(h,"Assign assistant")
    deliver(h,v)
    v.open("list")
    v.click("Open")
    tool(v,"Credit a donor")
    v.type("donor","Silver Cloud")
    v.type("units","50")
    confirmAction(v,"Add donation")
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
    assert(copy.awaiting and not b.canOpen(copy) and not visibleText(v,"Add bundle"))
    deliver(v,h)
    assert(r.phase=="cancelled" and r.handoff==b.me)
    deliver(h,v)
    assert(not copy.awaiting and b.canOpen(copy))
    confirmAction(v,"Open entries")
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
    h.click("Ledger")
    h.click("Breakdown")
    assert(visibleText(h,"35 Linen cloth"))
    h.click("Back to ledger")
    h.click("Edit credit")
    h.type("donated","40")
    local function credit(host,name)
        local request=table.concat({"C",host,r.id,r.rev,"Red Leaf",15,0},"^")
        h.Fire("CHAT_MSG_ADDON","GuildDraw4","101:"..request,"GUILD",name)
    end
    credit("Another Host","Bee Hive")
    credit(g.me,"Wrong Officer")
    assert(r.people["Red Leaf"].donated==35)
    credit(g.me,"Bee Hive")
    h.click("Set totals")
    assert(g.message:find("credit changed") and r.people["Red Leaf"].donated==50)
    h.click("Clear form")
    h.click("Ledger")
    h.click("Place entries")
    h.click("Tickets")
    h.click("Rest")
    h.click("Confirm all entries")
    assert(r.people["Red Leaf"].bids[1]==11 and r.people["Red Leaf"].proxy[1])
    h.click("Ledger")
    h.click("Edit credit")
    h.type("donated","0")
    h.click("Set totals")
    assert(r.people["Red Leaf"].donated==50)
    h.click("Clear form")
    h.open("settings")
    h.click("Sync • On")
    assert(not g.prefs.offline)
    print("PASS donor breakdown, stale credit protection, assistant identity, proxy balance and active host sync guard")
end
do
    local h=client("Sunny Vale")
    h.open("demo")
    local g=h.G
    h.type(g.me..":1","20")
    g.ui.showBundle(4)
    h.click("All")
    h.click("Save entry")
    assert(g.page=="Tickets" and not next(g.board().people[g.me].bids))
    h.click("Confirm all entries")
    assert(g.board().people[g.me].bids[1]==20 and g.board().people[g.me].bids[4]==22)
    h.click("Bundles")
    h.click("Clear")
    h.click("Save entry")
    assert(g.balance(g.board(),g.me)==22)
    h.open("list")
    h.click("Active only")
    h.click("Show all")
    assert(#h.sent==0)
    print("PASS staged split via bundle tabs, explicit combined review, withdrawal, active filter and private return")
end

-- Reproduce the ten 0.2.0 workflow regressions with actual UI controls.
do
local function decide(m,name) confirmAction(m,name) end
local function draft()
    local h=client("Spring Bloom")
    h.open("new"); h.click("Create draft")
    h.type("prize","Pet pack"); h.type("contents","Macaw"); h.click("Add bundle")
    h.type("player","Cliff Pine"); h.type("donated","210"); h.click("Add donation")
    return h,h.G,h.G.board()
end
local function visit(h)
    local guest=client("Cliff Pine")
    deliver(h,guest); guest.open("list"); guest.click("Open")
    return guest
end
local function check(desc,condition,detail)
    assert(condition,desc.." | "..detail)
    print("PASS "..desc)
end
do
    local h,g,r=draft()
    h.type("prize","Shirts"); h.type("contents","Shirt"); h.click("Add bundle")
    decide(h,"Open entries")
    local v=visit(h)
    v.type("Cliff Pine:1","20")
    for _,button in ipairs(v.frames) do
        if button.caption and button:IsVisible() then
            local _,_,_,x,y=button:GetPoint()
            if x==26 and y==-279 then button:Click(); break end
        end
    end
    assert(v.G.index==2)
    v.click("Save entry")
    deliver(v,h); deliver(h,v)
    local n=r.people[v.G.me].bids[1] or 0
    check("Save on Shirts must not submit an unreviewed edit to Pets",n==0,"Host received "..n.." on Pets")
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
    local v=visit(h)
    v.click("All"); v.click("Save entry")
    tool(h,"Review entries"); h.click("Pause"); deliver(v,h); deliver(h,v)
    assert(not v.G.pending and not r.people[v.G.me].bids[1])
    h.click("Resume"); deliver(h,v)
    local shown
    for _,field in ipairs(v.frames) do
        if field:IsVisible() and field.key=="Cliff Pine:1" then shown=field:GetText() end
    end
    check("Rejected entry resets to the last confirmed total on Resume",shown=="0","Input shows "..tostring(shown)..", confirmed 0")
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
    h.click("Ledger"); h.click("Place entries"); h.click("All"); h.click("Save entry")
    h.click("Organize"); decide(h,"Lock entries"); h.Advance(5)
    tool(h,"Draw controls"); decide(h,"Reopen entries")
    h.click("Organize"); h.type("player","Aster Blue"); h.type("donated","400")
    h.open("list"); h.click("Open"); h.click("Organize")
    check("Unfinished donation survives switching boards after reopening",g.form.player=="Aster Blue" and g.form.donated=="400","Units after returning = "..g.form.donated)
end
for _,action in ipairs({"Undo credit","Remove donor"}) do
    local h,g,r=draft()
    h.type("player","Cloud Rain"); h.type("donated","53")
    h.click("Ledger")
    tool(h,action=="Undo credit" and "History & undo" or "Donor tools")
    decide(h,action)
    check(action.." preserves an unrelated unfinished donation",g.form.player=="Cloud Rain" and g.form.donated=="53","Units after operation = "..g.form.donated)
end
do
    local h,g,r=draft()
    h.open("settings"); h.click("Mail • Off"); g.go(g.key(r),"Organize")
    local n=2
    h.env.MailFrame={IsShown=function() return true end}
    h.env.GetInboxNumItems=function() return n end
    h.env.GetInboxHeaderInfo=function() return nil,nil,"Anise Seed",nil,nil,0,nil,true,nil,false end
    h.env.GetInboxItem=function(_,i) if i==1 then return "Linen Cloth",2589,nil,20 end end
    h.click("Mail"); h.click("Scan"); decide(h,"Credit")
    n=1 -- remove the first, already credited message
    h.click("Scan")
    check("An identical remaining stack should be eligible for review",not visibleText(h,"Credited"),"Remaining match marked Credited = "..tostring(visibleText(h,"Credited")))
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
    tool(h,"Host & assistant"); h.type("assistant","Cliff Pine"); decide(h,"Assign assistant")
    local v=visit(h)
    decide(h,"Transfer to Cliff Pine")
    check("Prior board stays usable until the assistant accepts",r.phase=="open","Original phase = "..r.phase)
    deliver(h,v)
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    assert(v.G.board().inherited)
    decide(v,"Discard draft")
    v.click("Open"); tool(v,"Accept hosting")
    local stuck=visibleText(v,"Already accepted. Open your board from Raffles.") and #v.G.db.order==1
    check("Assistant can recover a discarded handoff draft",not stuck,"Already accepted with no draft = "..tostring(stuck))
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
    local v=visit(h)
    v.type(v.G.me..":1","10"); v.click("Save entry")
    deliver(v,h); deliver(h,v)
    tool(h,"Review entries")
    v.type(v.G.me..":1","30"); v.click("Save entry")
    h.click("Check sync"); deliver(h,v)
    local delayed
    for _,msg in ipairs(v.sent) do
        if msg.text:find(":V^",1,true) then delayed=msg
        else h.Fire("CHAT_MSG_ADDON",msg.prefix,msg.text,msg.channel,v.G.me) end
    end
    assert(delayed and g.peers[v.G.me].state=="pending")
    decide(h,"Lock entries")
    h.Fire("CHAT_MSG_ADDON",delayed.prefix,delayed.text,delayed.channel,v.G.me)
    deliver(h,v)
    check("Lock should wait for known pending changes",r.phase=="open","Host "..r.phase.." with "..r.people[v.G.me].bids[1].." of 30 requested")
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
    h.open("new"); h.type("title","Scheduled"); h.click("Create draft")
    local nextRaffle=g.board()
    h.type("prize","Professions"); h.type("contents","Leather"); h.click("Add bundle")
    h.click("Raffle settings"); h.type("start","1"); h.type("minutes","1"); decide(h,"Set schedule")
    assert(nextRaffle.startAt)
    h.AdvanceTime(320)
    assert(nextRaffle.phase=="draft")
    g.go(g.key(r),"Organize"); decide(h,"Cancel raffle")
    h.AdvanceTime(20)
    check("Blocked raffle should require review after missing its whole window",nextRaffle.phase=="draft","Next board "..nextRaffle.phase.." several minutes late")
end


do
    local h,g,r=draft()
    h.type("prize","Material pack"); h.type("contents","Silk"); h.click("Add bundle")
    decide(h,"Open entries")
    local v=visit(h)
    v.type("Cliff Pine:1","20")
    v.G.ui.showBundle(2)
    v.click("Save entry")
    assert(v.G.page=="Tickets" and visibleText(v,"Edited • Pet pack") and not v.G.pending)
    v.click("Rest")
    v.click("Confirm all entries")
    deliver(v,h); deliver(h,v)
    assert(r.people[v.G.me].bids[1]==42)
    v.click("Clear"); v.click("Confirm all entries")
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
    assert(not visibleText(h,"Remind players"))
    h.click("Resume")
    h.Fire("CHAT_MSG_ADDON",delayed.prefix,delayed.text,delayed.channel,v.G.me)
    deliver(h,v)
    assert(not v.G.pending and r.people[v.G.me].bids[1]==42)
    assert(value(v,"Cliff Pine:1")=="42" and v.G.message:find("not confirmed"))
    print("PASS hidden edit review, pending receipt survival, stale request across pause and resume")
end

do
    local h,g,r=draft()
    decide(h,"Open entries")
    local v=visit(h)
    v.click("All"); v.click("Save entry")
    deliver(v,h); deliver(h,v)
    h.click("Ledger"); h.click("Edit credit")
    h.type("donated","200"); h.click("Set totals")
    assert(visibleText(h,"Adjust entries") and r.people[v.G.me].donated==210)
    h.click("Adjust entries"); h.type("Cliff Pine:1","40"); h.click("Confirm all entries")
    h.click("Edit credit"); h.click("Set totals")
    assert(g.balance(r,v.G.me)==0 and r.people[v.G.me].donated==200)
    deliver(h,v)
    assert(v.G.board().people[v.G.me].bids[1]==40)
    print("PASS guided credit reduction preserves pending correction and host identity")
end

do
    local h,g,r=draft()
    h.open("settings"); h.click("Mail • Off")
    g.go(g.key(r),"Organize")
    local size=2
    h.env.MailFrame={IsShown=function() return true end}
    h.env.GetInboxNumItems=function() return size end
    h.env.GetInboxHeaderInfo=function() return nil,nil,"Anise Seed",nil,nil,0,nil,true,nil,false end
    h.env.GetInboxItem=function(_,slot) if slot==1 then return "Linen Cloth",2589,nil,20 end end
    h.click("Mail"); h.click("Scan"); decide(h,"Credit")
    size=1; h.click("Scan")
    h.click("Review • 1 prior"); h.click("Add separate delivery")
    size=0; h.click("Confirm")
    assert(r.people["Anise Seed"].donated==20 and not visibleText(h,"Credit"))
    size=1; h.click("Scan"); h.click("Review • 1 prior")
    decide(h,"Add separate delivery")
    assert(r.people["Anise Seed"].donated==40 and visibleText(h,"Review • 2 prior"))
    tool(h,"History & undo"); decide(h,"Undo credit")
    assert(r.people["Anise Seed"].donated==20)
    h.click("Organize"); h.click("Mail"); h.click("Scan")
    assert(visibleText(h,"Review • 1 prior"))
    print("PASS confirmed separate mail delivery, stale inbox protection and undo")
end

do
    local h,g,r=draft()
    decide(h,"Open entries")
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
    v.click("Open")
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    deliver(v,h)
    assert(r.phase=="cancelled" and r.handoff==v.G.me)
    h.Advance(5); h.sent={} -- lose the final snapshot
    v=client("Cliff Pine",v.env.GuildDrawDB)
    v.open("list"); v.click("Open"); v.click("Organize")
    assert(v.G.board().awaiting)
    v.click("Retry acceptance"); deliver(v,h); deliver(h,v)
    assert(not v.G.board().awaiting and visibleText(v,"Open entries"))
    decide(v,"Discard draft")
    v.click("Open")
    tool(v,"Accept hosting"); decide(v,"Accept hosting")
    assert(v.G.board().inherited and v.G.balance(v.G.board(),v.G.me)==42)
    decide(v,"Open entries")
    assert(v.G.board().phase=="open" and not g.accepting(r))
    print("PASS spoofed and stale accepts, withdrawal, lost transfer confirmation, reload, retry and recovery after discard")
end


do
    local h,g,r=draft()
    h.type("prize","Herbs"); h.type("contents","Liferoot"); h.click("Add bundle")
    decide(h,"Open entries")
    local v=visit(h)
    v.click("Tickets")
    v.type("Cliff Pine:1","20"); v.type("Cliff Pine:2","22")
    v.click("Confirm all entries")
    deliver(v,h); deliver(h,v)
    h.click("Organize"); decide(h,"Lock entries"); deliver(h,v)
    tool(h,"Draw controls")
    h.click("Draw winner"); h.Advance(13)
    assert(g.late.index==1 and r.pendingRoll==1)
    h.click("Next prize"); h.click("Draw winner"); h.click("Draw all")
    assert(g.late.index==1 and not g.rolling and not g.runningDraw)
    decide(h,"Reopen entries")
    assert(r.phase=="locked")
    h=client("Spring Bloom",h.env.GuildDrawDB); g=h.G
    h.open("list"); h.click("Open"); h.Advance(4)
    tool(h,"Draw controls")
    assert(g.late.index==1 and visibleText(h,"Retry missing roll"))
    decide(h,"Retry missing roll")
    assert(g.rolling.index==1)
    v.Fire("CHAT_MSG_SYSTEM","Wrong Person rolls 14 (1-22)")
    v.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 4 (1-20)")
    h.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 4 (1-20)")
    assert(r.bundles[1].roll==4 and not r.pendingRoll and not g.late)
    h.click("Next prize"); h.click("Draw winner")
    h.Fire("CHAT_MSG_SYSTEM","Spring Bloom rolls 14 (1-22)")
    deliver(h,v)
    assert(v.G.board().bundles[1].chatMatch and not v.G.board().bundles[2].chatMatch)
    assert(v.G.pack(v.G.board())==g.pack(r))
    v.click("Bundles")
    assert(visibleText(v,"Winning ticket #4 of 20  •  Matching roll seen in chat"))
    h.click("Results"); h.click("Mark delivered")
    deliver(h,v)
    v.click("Results"); decide(v,"Confirm receipt")
    local packet
    for _,m in ipairs(v.sent) do if m.text:find(":D^",1,true) then packet=m end end
    assert(packet)
    h.Fire("CHAT_MSG_ADDON",packet.prefix,packet.text,packet.channel,"Other Winner")
    assert(not r.bundles[1].received)
    h.click("Delivered • undo"); h.click("Mark delivered")
    deliver(v,h); deliver(h,v)
    assert(not r.bundles[1].received)
    decide(v,"Confirm receipt"); deliver(v,h); deliver(h,v)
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
    h.click("Ledger & results")
    assert(g.aux.report:find("Cliff Pine"))
    h.open("list")
    h.type("raffles","No matches")
    assert(not visibleText(h,"Open"))
    h.type("raffles","spring")
    assert(visibleText(h,"Open"))
    print("PASS paged audit and prize-only export, search by host")
end

do
    local h,g,r=draft()
    decide(h,"Open entries")
    local v=visit(h)
    v.click("All"); v.click("Save entry")
    v.sent={}
    v.Advance(19)
    assert(not v.G.pending and v.G.unverified[g.key(r)])
    v.click("Refresh ledger")
    assert(not v.G.pending and v.G.message:find("fresh ledger"))
    v.click("Tickets")
    assert(not visibleText(v,"Confirm all entries"))
    deliver(v,h); deliver(h,v)
    assert(not v.G.unverified[g.key(r)] and visibleText(v,"Confirm all entries"))
    assert(value(v,"Cliff Pine:1")=="0")
    print("PASS offline submission cannot be resent before reconciliation with the host")
end
do
    local h,g,r=draft()
    decide(h,"Open entries")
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
    h.click("Raffle settings"); h.type("start","1"); decide(h,"Set schedule")
    h.AdvanceTime(300)
    assert(r.phase=="draft" and r.missed and not r.startAt)
    h.AdvanceTime(600)
    assert(r.phase=="draft")
    h.click("Organize")
    decide(h,"Open entries")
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
