-- Run from GuildDraw with the sibling Taskboard WoW Forever test fixture.
QB_TEST_ROOT = "../taskboard/tests/"
local Mock = dofile(QB_TEST_ROOT .. "wowmock.lua")
local function client(name, saved)
    local m = Mock.new({ name=name })
    local env, G = m.env, {}
    env.GetGuildInfo = function() return "Moonwatch" end
    local first,last = name:match("^(%S+) (%S+)$")
    env.RegionalUniqueNamesEnabled = function() return last ~= nil end
    env.UnitNameUnmodified = function() return first or name,last end
    env.IsInGuild = function() return true end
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
forms.open("demo")
for pass=1,3 do
    forms.click("Ledger")
    forms.click("Edit credit")
    assert(not visibleText(forms,"Place entries") and not visibleText(forms,"BUNDLE ENTRIES"))
    assert(visibleText(forms,"Record donations") and visibleText(forms,"Set totals"))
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
a.click("Add or edit linked items (0)")
a.type("quantity","20")
for _,f in ipairs(a.frames) do
    if f.key=="itemID" and f:IsVisible() then f:SetFocus() end
end
a.ShiftClickLink(a.ItemLink(2589))
assert(G.form.items[1].qty==20 and G.form.items[1].id==2589)
a.type("itemID","2447")
a.type("quantity","5")
a.click("Add item")
a.click("Done")
a.click("Add bundle")
a.type("player","Birch")
a.type("donated","212")
a.type("extra","0")
a.click("Set totals")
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
a.Fire("CHAT_MSG_ADDON","GuildDraw1","E^"..G.me.."^"..r.id.."^1^0^2","GUILD","Fake-Forever")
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
organizer.click("Add or edit linked items (0)")
organizer.type("itemID","2447")
organizer.click("Add item")
organizer.click("Open entries")
organizer.click("Confirm")
assert(board.phase=="draft" and H.form.items[1].id==2447)
organizer.click("Done")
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
organizer.click("Set totals")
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
organizer.click("Confirm")
assert(board.phase=="open" and H.form.extra=="2")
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
assert(not V.pending and visibleText(visitor,"Save entry") and V.message:find("unconfirmed"))
print("PASS disconnected host timeout and retry controls")
