local _,G=...

-- Practice raffles hosted by made-up guildmates. They live only in this
-- character's saved boards, are marked demo, and never touch the network.
-- /guildraffles demo        adds or resets them
-- /guildraffles demo clear  removes them

local hosts={"Mira Ashwhisper","Korvak Stonehand","Thandrel Brightforge"}

local function person(donated,extra,bids)
    return {donated=donated,extra=extra or 0,bids=bids or {},proxy={},seq=0}
end
local function prize(title,category,items,contents)
    return {title=title,category=category,contents=contents or "",items=items}
end

local function boards()
    local now=GetServerTime and GetServerTime() or 0
    local me=G.me
    local cloth={id="demo1",title="Winter Cloth Drive",unit="Linen cloth",rate=5,host=hosts[1],
        phase="open",rev=1,demo=true,window=0,
        bundles={
            prize("Cat Carrier (Bombay)",1,{{id=8485,qty=1}}),
            prize("Mechanical Squirrel",1,{{id=4401,qty=1}}),
            prize("Tuxedo Shirt",2,{{id=10034,qty=1}}),
            prize("Silk Cloth stack",3,{{id=4306,qty=20}}),
            prize("Healer's Kit",4,{{id=3928,qty=10},{id=6149,qty=10}},"Ten of each potion for one winner."),
        },
        people={
            ["Bryn Hollow"]=person(100,0,{[1]=10,[3]=5,[5]=5}),
            ["Dace Morrow"]=person(45,2,{[1]=6,[2]=5}),
            ["Elowen Fairbrook"]=person(80,0,{[2]=8,[4]=8}),
            ["Grisk Ironjaw"]=person(25,0,{[5]=5}),
        }}
    cloth.people[me]=person(60,0)
    local herbs={id="demo2",title="Herbalist's Hoard",unit="Peacebloom",rate=10,host=hosts[2],
        phase="open",rev=1,demo=true,window=0,unique=true,
        bundles={
            prize("Alchemy starter bundle",3,{{id=2447,qty=40},{id=765,qty=40},{id=785,qty=20}}),
            prize("Swiftthistle haul",3,{{id=2452,qty=30}}),
            prize("Mystery gold envelope",4,{},"50 gold mailed by the host."),
        },
        people={
            ["Bryn Hollow"]=person(120,0,{[1]=8,[3]=4}),
            ["Elowen Fairbrook"]=person(60,1,{[2]=7}),
        }}
    local gear={id="demo3",title="Autumn Gear Giveaway",unit="Wool cloth",rate=2,host=hosts[3],
        phase="done",rev=4,demo=true,window=0,
        bundles={
            prize("Red Linen Bag",4,{{id=5762,qty=1}}),
            prize("Fine Leather Boots",2,{{id=2307,qty=1}}),
            prize("Wool Cloth bundle",3,{{id=2592,qty=40}}),
        },
        people={
            ["Bryn Hollow"]=person(30,0,{[1]=10,[2]=5}),
            ["Dace Morrow"]=person(20,0,{[2]=10}),
            ["Grisk Ironjaw"]=person(16,0,{[3]=8}),
        }}
    gear.people[me]=person(24,0,{[1]=4,[3]=8})
    -- Let every practice player try the receipt step regardless of name order.
    gear.phase="locked"
    for i,roll in ipairs({2,3,9}) do
        local rows,total=G.entries(gear,i)
        if i==1 then
            for _,row in ipairs(rows) do
                if row.name==me then roll=math.min(row.first+1,row.last); break end
            end
        end
        if total>0 then G.record(gear,i,math.min(roll,total)) end
    end
    gear.bundles[1].delivered=true
    gear.phase="done"
    return {cloth,herbs,gear}
end

function G.isDemo(r) return r and r.demo end

function G.clearDemo()
    local removed=0
    for i=#G.db.order,1,-1 do
        local key=G.db.order[i]
        if G.db.boards[key] and G.db.boards[key].demo then
            table.remove(G.db.order,i)
            G.db.boards[key]=nil
            if G.plans then G.plans[key]=nil end
            if G.db.hidden then G.db.hidden[key]=nil end
            removed=removed+1
        end
    end
    return removed
end

function G.addDemo()
    if not G.db then return G.notice("Join a guild to try the demo raffles.") end
    G.clearDemo()
    for _,r in ipairs(boards()) do G.remember(r) end
    G.current=nil
    G.notice("Added 3 practice raffles from made up hosts. They stay on this character and nothing is sent.")
end

-- Ticket saves on a demo board are confirmed locally instead of by a host.
function G.demoSave(r,plan)
    local p=r.people[G.me]
    if not p then return G.notice("Demo: you have no tickets in this raffle yet.") end
    local ok,err=G.allocate(r,G.me,plan,p.seq)
    if not ok then return G.notice(err) end
    r.rev=(r.rev or 1)+1
    G.notice("Entry confirmed by "..G.short(r.host).." (demo, saved only on this character).",true)
    G.render()
end
