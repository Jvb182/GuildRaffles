-- Standalone Lua 5.1 checks. No game or saved character data required.
local G={me="River Reed",regional=true,db={boards={}},prefs={mail=true}}
for _,file in ipairs({"Raffle.lua","Reagents.lua","Workflows.lua"}) do
    assert(loadfile(file))("GuildRaffles",G)
end
G.features.mailCredits=true -- Exercise the deferred inbox workflow in isolation.
local sender="Fern Hill"
local roster={sender}
G.guildRoster=function() return roster,true end
G.changed=function(r) r.rev=r.rev+1 end
GetServerTime=function() return 1000 end
MailFrame={IsShown=function() return true end}
local function draft(id)
    local r=assert(G.new("Winter",G.reagentUnit,1,id))
    r.reagents=true
    G.db.boards[id]=r
    return r
end
local r=draft("first")
local items={
    [2589]={1,true},[774]={2,true},[7909]={3,true},[999]={2,true},
    [998]={4,true},[997]={1,false},[996]={1,true},[995]={1,true},
}
local requested
C_Item={
    GetItemInfo=function(id)
        local item=items[id]
        if item then return unpack({[1]="Item "..id,[3]=item[1],[17]=item[2]},1,17) end
    end,
    RequestLoadItemDataByID=function(id) requested=id end,
}
local messages={{sender,{2589,5},{2589,3},{774,3},{7909,2},{249391,1},{997,7}}}
GetInboxNumItems=function() return #messages end
GetInboxHeaderInfo=function(i)
    local m=messages[i]
    return nil,nil,m[1],nil,nil,m.cod or 0,30,true,nil,m.returned
end
GetInboxItem=function(i,j)
    local item=messages[i][j+1]
    if item then return "Item "..item[1],item[1],nil,item[2] end
end
C_TooltipInfo={GetInboxItem=function(i,j)
    local id=messages[i][j+1][1]
    return {lines={{leftText=id==996 and "|cff00ff00Scarce|r" or "A scarce herb"}}}
end}
for _,id in ipairs({249391,249425,249426,249399,249424,249274,249427,249428,249429}) do
    items[id]={2,true}
    assert(G.reagentInfo(id).rate==10)
end
local rows=G.mailRows(r)
assert(#rows==4 and rows[1].count==8 and rows[2].tickets==6 and rows[3].tickets==10)
for _,row in ipairs(rows) do
    assert(not row.review and G.creditMail(r,row,rows))
    G.changed(r)
end
local p=r.people[sender]
assert(p.donated==34 and p.extra==0 and G.balance(r,sender)==34)
assert(r.history[4]:find("Scarce x 10") and G.export(r):find("Scarce 10"))
for _,row in ipairs(G.mailRows(r)) do assert(row.review and row.duplicate) end
table.remove(messages[1],2)
assert(G.mailRows(r)[1].duplicate,"partial collection must retain its receipt")
G.undoCredit(r)
assert(G.balance(r,sender)==24 and not G.mailRows(r)[4].review)
local other=draft("second")
assert(G.mailRows(other)[1].otherRaffle and not G.mailRows(other)[4].otherRaffle)
print("PASS Scarce overrides, mixed stacks, weighted receipts, undo and cross-raffle checks")

messages={{sender,{999,2},{998,2},{996,2},{995,2},{994,2}},
    {"Unlisted Guest",{2589,1}},{"Fern",{2589,1}},
    {sender,{2589,1},returned=true},{sender,{2589,1},cod=20}}
rows=G.mailRows(r)
assert(#rows==7 and rows[1].reason and rows[1].rate==2 and not rows[1].duplicate)
assert(rows[2].reason and not rows[2].rate)
assert(rows[3].tier=="Scarce" and rows[3].rate==10)
assert(rows[4].reason and rows[4].rate==1)
assert(requested==994)
for i=5,7 do
    assert(rows[i].blocked and rows[i].review)
    assert(not G.creditMail(r,rows[i],rows,true,5))
end
assert(not G.creditMail(r,rows[1],rows,true))
assert(not G.creditMail(r,rows[1],rows,true,3))
assert(not G.creditMail(r,rows[1],rows,false,5))
assert(G.creditMail(r,rows[1],rows,true,5))
assert(rows[1].tickets==10 and G.balance(r,sender)==34)
local again=G.mailRows(r)
assert(again[1].reason and again[1].duplicate)
assert(not G.creditMail(r,again[1],again,true))
items[994]={3,true}
assert(not G.sameMailRow(rows[5],G.mailRows(r)[5]))
roster={}
assert(not G.sameMailRow(rows[3],G.mailRows(r)[3]))
assert(not G.settings(r,"Winter","Cloth",1,0))
assert(not G.rulePreview(r,{title="Winter",unit=G.reagentUnit,rate=2,count=0}))
print("PASS guild identity, farmability review, uncached items and stale scans")
