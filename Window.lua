local _, G = ...
local W, H = 920, 622
local win, content
local ink, panel, surface, border = "11121e", "191b2b", "24273c", "353850"
local white, muted, gold, mint, lilac = "f5f3fc", "a6abc6", "ffcc74", "75e1be", "b7a3ff"
local coral = "ff968e"
local categoryColor = { "85deca", "eea3d0", "e8bd7b", "a9bafe" }
local categoryIcon = { "INV_Box_PetCarrier_01", "INV_Shirt_03", "Trade_LeatherWorking", "INV_Misc_Gift_02" }
local function rgb(hex)
    return tonumber(hex:sub(1,2),16)/255, tonumber(hex:sub(3,4),16)/255, tonumber(hex:sub(5,6),16)/255
end
local function place(f,x,y,w,h)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",content,"TOPLEFT",x,-y)
    f:SetSize(w,h)
end
local function font(f, size, color, align)
    f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size)
    f:SetTextColor(rgb(color))
    f:SetJustifyH(align or "LEFT")
    f:SetJustifyV("MIDDLE")
    f:SetWordWrap(false)
end
local function solid(parent,layer,color)
    local t = parent:CreateTexture(nil, layer)
    t:SetAllPoints()
    t:SetColorTexture(rgb(color))
    return t
end

-- A fixed pool for each widget kind keeps refreshes and page changes bounded.
local pools, used = {}, {}
local function take(kind, create)
    local pool = pools[kind]
    if not pool then pool = {}; pools[kind] = pool end
    local index = (used[kind] or 0)+1
    used[kind] = index
    if not pool[index] then pool[index] = create() end
    local widget = pool[index]
    widget:Show()
    return widget
end

local function rect(x,y,w,h,color,layer)
    layer = layer or "BACKGROUND"
    local t = take(layer,function() return content:CreateTexture(nil,layer) end)
    place(t,x,y,w,h)
    t:SetColorTexture(rgb(color))
end
local function label(x,y,w,h,text,size,color,align,wrap)
    local f = take("text", function() return content:CreateFontString(nil,"OVERLAY") end)
    place(f,x,y,w,h)
    font(f,size or 13,color or white,align)
    f:SetWordWrap(wrap or false)
    f:SetText(text)
    return f
end
local function icon(x,y,size,texture)
    local t = take("icon", function() return content:CreateTexture(nil,"ARTWORK") end)
    place(t,x,y,size,size)
    t:SetTexture(texture)
    t:SetTexCoord(.07,.93,.07,.93)
    return t
end
local function prizeIcon(x,y,size,b)
    local texture
    if b.items[1] then texture = C_Item.GetItemIconByID(b.items[1].id) end
    rect(x-1,y-1,size+2,size+2,categoryColor[b.category],"BORDER")
    icon(x,y,size,texture or "Interface\\Icons\\" .. categoryIcon[b.category])
end
local function button(x,y,w,h,text,action,style)
    local b = take("btn",function()
        local f = CreateFrame("Button",nil,content)
        f.bg = solid(f,"BACKGROUND",surface)
        f:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        f:GetHighlightTexture():SetVertexColor(1,1,1,.09)
        f.caption = f:CreateFontString(nil,"OVERLAY")
        f.caption:SetAllPoints()
        return f
    end)
    place(b,x,y,w,h)
    local bg, fg = surface, white
    if style == "gold" then bg,fg = gold,ink
    elseif style == "active" then bg,fg = "393359","e4dcff"
    elseif style == "quiet" then bg,fg = ink,muted
    elseif style == "red" then bg,fg = "612e44","ffccdb"
    elseif style == "hit" then bg = nil end
    if not action then bg,fg = "24263a","888da9" end
    b.bg:SetShown(bg ~= nil)
    if bg then b.bg:SetColorTexture(rgb(bg)) end
    font(b.caption,13,fg,"CENTER")
    b.caption:SetText(text)
    b:SetEnabled(action ~= nil)
    b:SetScript("OnClick",action)
    b:SetScript("OnEnter",nil)
    b:SetScript("OnLeave",nil)
    return b
end

local function field(x,y,w,key,default,limit,numeric,tableRef)
    local data = tableRef or G.form
    local kind = numeric and "numberInput" or "textInput"
    local edit = take(kind, function()
        local f = CreateFrame("EditBox",nil,content,"BackdropTemplate")
        f:SetSize(w,32)
        f:SetAutoFocus(false)
        f:SetFontObject("ChatFontNormal")
        if numeric then f:SetNumeric(true) end
        f:SetTextInsets(9,9,0,0)
        f:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        f:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        f:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
        f:SetScript("OnEditFocusLost",function(self) self:HighlightText(0,0) end)
        f:SetScript("OnTextChanged",function(self,user)
            if user then
                self.data[self.key] = self:GetText()
                if G.confirm then G.confirm=nil; G.render() end
                if self.afterEdit then self.afterEdit() end
            end
        end)
        return f
    end)
    local invalid = G.form.invalidField==key
    rect(x-1,y-1,w+2,34,invalid and coral or border,"BORDER")
    rect(x,y,w,32,"101220","ARTWORK")
    place(edit,x,y,w,32)
    if edit.key ~= key or edit.data ~= data then edit:ClearFocus() end
    if edit.key=="itemID" then
        edit:SetScript("OnReceiveDrag",nil)
        edit:SetScript("OnMouseDown",nil)
    end
    edit.data, edit.key, edit.afterEdit = data, key, nil
    edit:SetMaxLetters(limit or 50)
    local value = data[key] or tostring(default or "")
    if not tableRef then data[key] = value end
    if edit:GetText() ~= value then edit:SetText(value); edit:SetCursorPosition(0) end
    if invalid then
        edit.afterEdit = function()
            G.form.invalidField, G.form.bundleError = nil,nil
            G.notice("")
            G.render()
        end
        if G.form.focusError then
            G.form.focusError = nil
            edit:SetFocus()
            edit:HighlightText()
        end
    end
    return edit
end

local function page(key, count, size, x, y)
    local pages = math.max(1,math.ceil(count/size))
    local current = math.min(pages,G.offsets[key] or 1)
    if pages > 1 then
        local function step(n) return function() G.offsets[key] = current+n; G.render() end end
        button(x,y,26,24,"<",current>1 and step(-1) or nil)
        label(x+28,y,58,24,current .. " / " .. pages,12,muted,"CENTER")
        button(x+88,y,26,24,">",current<pages and step(1) or nil)
    end
    return (current-1)*size
end
local function tab(name)
    G.sub=nil
    G.page, G.confirm = name, nil
    G.inspect = nil
    if name ~= "Bundles" and name~="Tickets" then G.proxy = nil end
    G.notice("")
    G.render()
end
local function showBundle(index)
    G.index = index
    G.offsets.entries = 1
    G.offsets.bundles = math.ceil(index/6)
    tab("Bundles")
end
local function confirm(key,caption,x,y,w,fn)
    local pending = G.confirm == key
    button(x,y,w,34,pending and "Confirm" or caption,function()
        if G.confirm == key then G.confirm = nil; fn(); G.render()
        else
            G.confirm = key
            G.notice("Click Confirm to " .. caption:lower() .. ". Review this change first.")
            G.render()
        end
    end,pending and "red" or "gold")
end

local function lobby()
    label(26,84,335,38,"Guild raffles",27)
    label(26,131,610,21,G.guild() and G.guildName or G.guildUnavailable(),14,muted)
    label(650,131,243,21,"GuildDraw "..G.version.."  •  Match host version",12,lilac,"RIGHT")
    button(385,90,113,36,"Guide",function() G.go(nil,"Guide") end,"active")
    button(508,90,125,36,"Settings",function() G.go(nil,"Settings") end)
    button(646,90,94,36,"Refresh",G.discover)
    button(750,90,144,36,"New raffle",function() G.go(nil,"Create") end,"gold")
    rect(26,166,868,87,"292541")
    icon(44,181,54,"Interface\\Icons\\INV_Misc_Gift_02")
    label(118,177,452,26,"Try a practice draw",18,white)
    label(118,207,456,26,"Try bidding or host a private practice event.",13,"c5bfdb")
    button(588,191,145,35,"Practice setup",G.practice)
    button(744,191,130,35,"Open demo",G.demoStart,"active")
    local list={}
    local filter=G.clean(G.search.raffles):lower()
    for _,key in ipairs(G.db.order) do
        local b=G.db.boards[key]
        local match=(b.title.." "..b.host.." "..G.status(b)):lower():find(filter,1,true)
        if match and (not G.activeOnly or b.phase=="open" or b.phase=="locked") then list[#list+1]=key end
    end
    label(26,267,46,28,"Find",13,lilac)
    local search=field(75,265,175,"raffles","",64,false,G.search)
    search.afterEdit=function() G.offsets.boards=1; G.render() end
    button(258,268,144,26,G.activeOnly and "Show all" or "Active only",function()
        G.activeOnly=not G.activeOnly; G.offsets.boards=1; G.render()
    end)
    button(418,268,169,26,"Fetch past raffle",function()
        G.past=(G.past or 0)%30+1; G.activeOnly=nil; G.search.raffles=""; G.offsets.boards=1; G.fetchArchive(G.past); G.render()
    end)
    if G.past then button(598,268,155,26,"Restart history",function() G.past=nil;G.render() end) end
    local offset = page("boards",#list,5,780,268)
    if #list == 0 then
        label(80,346,760,30,filter~="" and "No matching raffle. Clear Find to see all boards." or "Waiting for a host to open entries",19,white,"CENTER")
        label(80,384,760,46,"Hosting? Create a raffle, add bundles and record donations.\nJoining? Open this list when your host is online, then choose their board.",14,muted,"CENTER",true)
    end
    for row=1,5 do
        local key = list[offset+row]
        if key then
            local r = G.db.boards[key]
            local y = 303+(row-1)*53
            rect(26,y,868,49,panel)
            label(42,y,338,49,r.title,15)
            label(394,y,222,49,r.host == G.me and "Hosted by you" or G.short(r.host),13,muted)
            label(622,y,140,49,G.status(r),13,r.phase=="open" and mint or gold)
            button(776,y+8,102,33,"Open",function() G.go(key) end)
        end
    end
end

local function create()
    button(26,86,116,31,"<  Raffles",function() G.go(nil) end)
    rect(160,126,600,393,panel)
    label(194,154,536,35,"Start a guild raffle",25)
    label(194,202,536,22,"Raffle name",14,muted)
    field(194,230,530,"title","Guild raffle",58)
    label(194,280,310,23,"Donation item",14,muted)
    local item = field(194,308,312,"unit","Linen cloth",32)
    label(526,280,200,23,"Units per ticket",14,muted)
    local rate = field(526,308,198,"rate","5",6,true)
    local rule = label(194,353,530,23,"",15,gold)
    local example = label(194,379,530,50,"",14,muted,"LEFT",true)
    local function preview()
        local unit, n = G.clean(G.form.unit), G.number(G.form.rate)
        if unit=="" or #unit>32 or not n or n==0 then
            rule:SetText((unit=="" or #unit>32) and "Enter a donation item." or "Enter a ticket rate from 1 to 100,000.")
            example:SetText("Choose how many items a player needs to donate to earn one ticket.")
            return
        end
        rule:SetText(n.." "..unit.." = 1 ticket")
        if n==1 then
            example:SetText("Each item earns one ticket. A player who donates 10 gets 10 tickets.")
        else
            local extra = math.floor(n/2)
            local carry = extra==1 and "The extra item counts" or ("The extra "..extra.." count")
            example:SetText("A player who donates "..(n+extra).." earns 1 ticket. "..carry.." toward their next ticket.")
        end
    end
    item.afterEdit,rate.afterEdit=preview,preview
    preview()
    button(194,447,166,38,"Create draft",function()
        G.create(G.form.title,G.form.unit,G.form.rate)
    end,"gold")
    label(376,442,350,48,"Only you can see a draft.",13,muted)
end

local function creditChanged(r,f)
    f = f or G.form
    local p=r.people[f.donor]
    if not p then return G.clean(f.player)~="" or G.number(f.donated or "0")~=0 or G.number(f.extra or "0")~=0 end
    local units=(f.material or 0)>0 and ((p.materials or {})[f.material] or 0) or p.donated
    return G.ledgerName(f.player)~=f.donor or G.number(f.donated,10000000)~=units or G.number(f.extra)~=p.extra
end

local function prizeChanged(r,f)
    f = f or G.form
    local b = r.bundles[f.editing]
    if (f.itemID or "") ~= "" or (f.prize or "") ~= (b and b.title or "")
        or (f.contents or "") ~= (b and b.contents or "") then return true end
    if not b then return f.items and #f.items>0 end
    if f.category ~= b.category or #f.items ~= #b.items then return true end
    for i,item in ipairs(f.items) do
        local pending = f.totals and f.totals["total:"..item.id]
        if pending and tonumber(pending)~=item.qty then return true end
        if item.id ~= b.items[i].id or item.qty ~= b.items[i].qty then return true end
    end
    return false
end

function G.hasWork(r,f)
    return creditChanged(r,f) or prizeChanged(r,f)
end

local function unfinished(r)
    if r.host ~= G.me then return false end
    if r.phase=="draft" and prizeChanged(r) then
        G.notice("Finish the bundle in Organize. Save it or click Cancel first.")
        return true
    end
    if (r.phase=="draft" or r.phase=="open") and creditChanged(r) then
        G.notice("Unsaved donation. In Organize, save it or click Clear form first.")
        return true
    end
end

local function boardHeader(r)
    button(25,77,85,30,"<  Raffles",function() if not unfinished(r) then G.go(nil) end end,"quiet")
    label(124,72,478,35,r.title,22)
    label(125,109,507,20,"Host  " .. G.short(r.host) .. "     /     " .. r.rate .. " " .. r.unit .. " per ticket",13,muted)
    local actor=G.actor(r)
    local available,earned=G.balance(r,actor)
    local title=G.proxy and ("For "..G.short(actor)) or (G.guest and G.short(actor) or (available.." tickets left"))
    label(620,74,268,28,title,18,gold,"RIGHT")
    local summary=(G.proxy or G.guest) and (available.." left  /  "..earned.." earned") or ((earned-available).." placed  /  "..earned.." earned")
    label(640,106,248,20,summary,13,muted,"RIGHT")
    local tabs={"Bundles","Tickets","Ledger"}
    if G.host(r) then tabs[#tabs+1]="Organize" end
    tabs[#tabs+1]="Results"
    tabs[#tabs+1]="Tools"
    for i,name in ipairs(tabs) do
        button(26+(i-1)*93,143,89,32,name,function() tab(name) end,G.page==name and "active" or "quiet")
    end
    label(586,144,111,30,G.status(r),13,G.accepting(r) and mint or gold,"RIGHT")
    if r.id=="demo" then
        button(706,143,96,32,G.guest and "Host view" or "Reset demo",function()
            if G.guest then G.guest=nil; tab("Organize") else G.demoStart() end
        end)
        button(808,143,86,32,"Practice",G.practice)
    elseif r.phase=="draft" then
        button(717,143,177,32,"Raffle settings",function() G.tool("Setup") end,"active")
    else
        local status="Rev "..r.rev
        if r.host~=G.me and (not G.seen[G.current] or GetTime()-G.seen[G.current]>65) then status="Saved copy" end
        if G.unverified[G.key(r)] then status="Unconfirmed" end
        label(699,144,101,30,status,12,muted,"RIGHT")
        button(804,143,90,32,"Refresh",function()
            if r.host == G.me and G.db.hosted ~= G.key(r) then return G.notice("Archived raffle. Use Fetch past raffle from the list.") end
            if r.host == G.me then G.publish(); G.notice("Board queued for guild sync.")
            else G.notice("Requested the latest board from the host."); G.discover() end
        end)
    end
end

local function bidControls(r,b)
    local name=G.actor(r)
    local person=r.people[name]
    if not G.accepting(r) or not person or select(2,G.balance(r,name))==0 then
        local msg=not G.accepting(r) and "Entries paused. Review your confirmed tickets in Ledger." or
            "No tickets credited yet. Ask the host to check your donation and full character name."
        label(377,492,490,69,msg,14,gold,"LEFT",true)
        return
    end
    local plan,left=G.plan(r,name)
    local allocated=person.bids[G.index] or 0
    local max=plan and math.max(0,left+plan[G.index]) or G.balance(r,name)+allocated
    local key=name..":"..G.index
    local seq=person.seq
    local who = G.proxy and "For " .. G.short(name) or "Your entry"
    label(377,491,G.proxy and 338 or 294,23,who .. "    /    " .. allocated .. " placed",14,gold)
    if G.proxy then
        button(723,488,149,26,"Back to my entries",function() G.proxy=nil; G.render() end)
    else label(678,491,195,23,"Set total  ·  Max " .. max,13,muted,"RIGHT") end
    local box = field(418,525,65,key,allocated,6,true,G.amounts)
    local function set(n)
        G.amounts[key] = tostring(math.min(max,math.max(0,n)))
        box:SetText(G.amounts[key])
        box:ClearFocus()
    end
    button(377,524,34,34,"-",function() set((tonumber(box:GetText()) or 0)-1) end)
    button(490,524,34,34,"+",function() set((tonumber(box:GetText()) or 0)+1) end)
    button(533,524,52,34,"All",function() set(max) end)
    button(592,524,62,34,"Clear",function() set(0) end)
    local function save()
        G.amounts[key]=box:GetText()
        local values,remaining=G.plan(r,name)
        if not values then return G.notice("Enter a whole number in each ticket field.") end
        for i,n in ipairs(values) do
            if i~=G.index and n~=(person.bids[i] or 0) then
                tab("Tickets")
                return G.notice("Another prize has an edit. Review the highlighted rows before confirming.")
            end
        end
        if remaining<0 then return tab("Tickets") end
        G.savePlan(r,name,seq)
    end
    if G.unverified[G.key(r)] then
        button(669,524,203,34,"Refresh ledger",function() G.discover(); G.notice("Waiting for a fresh ledger from the host.") end,"active")
    elseif not G.host(r) and G.pending then
        button(669,524,203,34,"Waiting for host…")
    else
        button(669,524,203,34,"Save entry",save,"gold")
    end
end

local quality = { [0]="acacac", [1]=white, [2]="73e567", [3]="70b8ff", [4]="cb98ff", [5]="ffac53" }
local waiting, retryAt = {}, {}
local function itemInfo(id)
    local name,link,rarity = C_Item.GetItemInfo(id)
    if not name and not waiting[id] and GetTime() >= (retryAt[id] or 0) then
        waiting[id] = true
        C_Item.RequestLoadItemDataByID(id)
    end
    return name or ("Item #" .. id), link, quality[rarity] or white
end

function G.itemLoaded(id, success)
    if not waiting[id] then return end
    waiting[id] = nil
    retryAt[id] = not success and GetTime()+5 or nil
    if success then G.render() end
end

local function itemRow(x,y,width,item,size,editable)
    local name,_,color = itemInfo(item.id)
    local reference = "item:" .. item.id
    icon(x,y+2,size,C_Item.GetItemIconByID(item.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    label(x+size+8,y,width-size-(editable and 8 or 67),size+4,name,13,color)
    if not editable then label(x+width-58,y,56,size+4,"×" .. item.qty,13,gold,"RIGHT") end
    local target = button(x,y,width,size+4,"",function()
        local _,link = itemInfo(item.id)
        if IsShiftKeyDown() and not (G.form.picking and G.page=="Organize") then
            if link and ChatFrameUtil.InsertLink(link) then return end
            return G.notice("Open a chat input first, then Shift-click the item to share its link.")
        end
        SetItemRef(reference,link or ("|H" .. reference .. "|h[" .. name .. "]|h"),"LeftButton")
    end,"hit")
    target:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(reference)
        GameTooltip:Show()
    end)
    target:SetScript("OnLeave",function() GameTooltip:Hide() end)
end

local function inspectBundle(b)
    rect(351,191,543,387,panel)
    label(373,201,337,35,b.title,18)
    button(724,205,148,30,"Back to entries",function() G.inspect=nil; G.render() end,"active")
    label(373,239,493,20,"Click for details   /   Shift-click to link in chat",12,muted)
    local offset = page("prizes",#b.items,6,759,540)
    for i=1,6 do
        local item = b.items[offset+i]
        if item then itemRow(374,265+(i-1)*34,493,item,26) end
    end
    label(374,471,491,69,b.contents,13,white,"LEFT",true)
end

local function bundles(r)
    local start = page("bundles",#r.bundles,6,206,187)
    label(26,187,165,24,"PRIZES   /   " .. #r.bundles,12,lilac)
    for row = 1,6 do
        local i = start+row
        local b = r.bundles[i]
        if b then
            local y = 219+(row-1)*60
            local active = G.index == i
            rect(26,y,305,55,active and "34304e" or panel)
            if active then rect(26,y,3,55,lilac,"BORDER") end
            prizeIcon(39,y+10,35,b)
            label(86,y+5,232,23,b.title,14)
            local _,total = G.entries(r,i)
            local me = r.people[G.actor(r)]
            local mine = me and me.bids[i] or 0
            local status = b.roll and "Drawn" or (mine > 0 and (mine .. " placed") or G.types[b.category])
            label(86,y+28,121,20,status,12,mine > 0 and gold or categoryColor[b.category])
            label(211,y+28,105,20,total .. " tickets",12,muted,"RIGHT")
            button(26,y,305,55,"",function() showBundle(i) end,"hit")
        end
    end
    local b = r.bundles[G.index]
    if not b then
        label(355,314,510,50,"Add prizes under Organize to get started.",16,muted,"CENTER")
        return
    end
    if G.inspect then return inspectBundle(b) end
    local rows,total = G.entries(r,G.index)
    rect(351,191,543,387,panel)
    prizeIcon(377,210,50,b)
    label(443,203,248,23,G.types[b.category],13,categoryColor[b.category])
    label(443,226,283,35,b.title,19)
    local caption = #b.items > 0 and ("All items (" .. #b.items .. ")") or "Prize details"
    button(730,214,141,32,caption,function() G.inspect=true; G.offsets.prizes=1; G.render() end,"active")
    if #b.items == 0 then
        label(377,263,494,52,b.contents,13,muted,"LEFT",true)
    else
        for i=1,math.min(4,#b.items) do
            local columns = #b.items>2
            local x = columns and 377+((i-1)%2)*252 or 377
            local y = columns and 264+math.floor((i-1)/2)*26 or 264+(i-1)*26
            itemRow(x,y,columns and 241 or 494,b.items[i],20)
        end
    end
    rect(377,318,495,1,border,"BORDER")
    label(377,323,214,25,#rows .. " players   /   " .. total .. " tickets",13,white)
    for i,entry in ipairs(rows) do
        if entry.name==G.actor(r) then
            button(593,323,156,24,string.format("Mine  %.1f%%",entry.count*100/total),function()
                G.offsets.entries=math.ceil(i/4); G.render()
            end,"active")
            break
        end
    end
    local first = page("entries",#rows,4,757,323)
    label(377,350,165,18,"PLAYER",11,muted)
    label(552,350,92,18,"TICKETS",11,muted,"RIGHT")
    label(648,350,112,18,"RANGE",11,muted,"RIGHT")
    label(767,350,104,18,"CHANCE",11,muted,"RIGHT")
    if #rows == 0 then label(377,389,494,45,"No entries yet",15,muted,"CENTER") end
    for row=1,4 do
        local entry = rows[first+row]
        if entry then
            local y = 370+(row-1)*26
            local you = entry.name == G.actor(r)
            local winner = b.roll and b.roll >= entry.first and b.roll <= entry.last
            label(377,y,203,24,G.short(entry.name) .. (entry.proxy and " *" or ""),13,winner and gold or you and mint or white)
            label(587,y,57,24,entry.count,13,white,"RIGHT")
            label(646,y,114,24,entry.first .. "–" .. entry.last,12,muted,"RIGHT")
            rect(775,y+11,38,4,border,"BORDER")
            rect(775,y+11,math.max(1,38*entry.count/total),4,you and mint or lilac,"ARTWORK")
            label(816,y,56,24,string.format("%.1f%%",entry.count*100/total),12,white,"RIGHT")
        end
    end
    rect(377,482,495,1,border,"BORDER")
    if r.phase == "open" then bidControls(r,b)
    elseif b.roll then
        label(377,496,495,33,G.short(G.winner(r,G.index)) .. " wins",20,gold)
        local source=b.manual and "Manual" or r.id=="demo" and "Practice" or total==1 and "Sole ticket" or
            r.host==G.me and "WoW roll" or b.chatMatch and "Matching roll seen in chat" or "Reported by host"
        label(377,530,495,25,"Winning ticket #" .. b.roll .. " of " .. total.."  •  "..source,14,muted)
    elseif r.phase == "draft" then label(377,489,495,35,"Open entries in Organize when your prizes are ready.",14,muted)
    elseif r.phase == "cancelled" then label(377,505,495,42,r.handoff and ("Transferred to "..r.handoff) or "The host cancelled this raffle.",15,muted)
    elseif total == 0 then label(377,505,495,42,"No eligible tickets. This bundle is skipped.",15,muted)
    else
        label(377,497,296,28,"Locked   /   Tickets 1–" .. total,15,mint)
        label(377,534,486,26,"* An entry recorded by the host on a player's behalf.",12,muted)
        if G.host(r) then
            button(675,497,196,34,"Draw winner",function() G.draw(r,G.index) end,"gold")
        end
    end
end

local function ledger(r)
    local names={}
    local needle=G.clean(G.search.term):lower()
    for _,n in ipairs(G.names(r)) do if n:lower():find(needle,1,true) then names[#names+1]=n end end
    local offset=page("people",#names,9,405,192)
    label(26,190,112,28,"Find donor",14,lilac)
    local filter=field(143,187,173,"term","",60,false,G.search)
    filter.afterEdit=function() G.offsets.people=1; G.offsets.allocations=1; G.person=nil; G.render() end
    button(323,190,74,27,"Clear",function() G.search.term=""; G.person=nil; G.offsets.people=1;G.render() end)
    local headings = { "PLAYER", "UNITS", "EXTRA", "EARNED", "USED", "LEFT" }
    local cols = { {38,142}, {183,64}, {249,55}, {307,72}, {380,64}, {445,65} }
    for i,col in ipairs(cols) do
        label(col[1],226,col[2],21,headings[i],11,muted,i==1 and "LEFT" or "RIGHT")
    end
    if not G.person or not r.people[G.person] or not G.person:lower():find(needle,1,true) then G.person = needle=="" and r.people[G.actor(r)] and G.actor(r) or names[1] end
    for i = 1,9 do
        local name = names[i+offset]
        if name then
            local y = 251+(i-1)*35
            local person = r.people[name]
            local left,earned,usedCount = G.balance(r,name)
            rect(26,y,497,33,G.person==name and "363151" or panel)
            local values = { G.short(name), person.donated, person.extra, earned, usedCount, left }
            for j,col in ipairs(cols) do
                label(col[1],y,col[2],33,values[j],13,j==6 and gold or white,j==1 and "LEFT" or "RIGHT")
            end
            button(26,y,497,33,"",function()
                G.person = name
                G.offsets.allocations = 1
                G.render()
            end,"hit")
        end
    end
    if #names == 0 then label(34,299,480,30,needle~="" and "No match. Clear the search to see everyone." or "No donations recorded yet.",14,muted,"CENTER") end
    rect(540,193,354,384,panel)
    if not G.person then
        label(565,243,302,75,"The host can record donated items and extra tickets in Organize.",15,muted,"LEFT",true)
        return
    end
    local name = G.person
    local p = r.people[name]
    label(560,207,206,28,G.short(name),19)
    button(770,206,102,28,"Breakdown",function() G.tool("Breakdown") end,"active")
    label(560,237,314,42,p.donated .. " " .. r.unit .. "  /  " .. (p.donated%r.rate) .. " carried toward the next ticket",13,muted,"LEFT",true)
    local items = {}
    for i in ipairs(r.bundles) do if p.bids[i] then items[#items+1] = i end end
    local first = page("allocations",#items,6,760,284)
    label(560,284,191,24,"BUNDLE ENTRIES",12,lilac)
    if #items == 0 then label(560,320,300,32,"No tickets placed yet.",13,muted) end
    for j=1,6 do
        local i = items[first+j]
        if i then
            local y = 314+(j-1)*26
            label(560,y,232,25,r.bundles[i].title,13)
            label(796,y,78,25,p.bids[i] .. (p.proxy[i] and " *" or ""),13,gold,"RIGHT")
            button(555,y,322,25,"",function() G.proxy=G.host(r) and r.phase=="open" and name~=G.me and name or nil; showBundle(i) end,"hit")
        end
    end
    label(560,477,177,24,"* Entered by host",12,muted)
    if G.host(r) and G.editable(r) then
        if r.id=="demo" and r.phase=="open" then button(743,478,130,24,"Play as",function() G.guest=name; G.proxy=nil; showBundle(1) end) end
        button(560,519,144,33,"Edit credit",function()
            if creditChanged(r) then return G.notice("Save or clear the current donation in Organize first.") end
            G.form.reduceFor=nil
            G.form.donor,G.form.material,G.form.creditRev=name,0,p.creditRev or 0
            G.form.player, G.form.donated, G.form.extra = G.short(name), tostring(p.donated), tostring(p.extra)
            tab("Organize")
        end)
        if r.phase == "open" then
            button(715,519,159,33,"Place entries",function()
                G.proxy = name ~= G.me and name or nil
                showBundle(1)
            end,"active")
        end
    end
end

local function resetBundle(i, b)
    local form = G.form
    form.totals,form.invalidField,form.bundleError,form.focusError = {},nil,nil,nil
    form.savedTitle = nil
    form.picking, form.itemID, form.quantity, G.confirm = b and #b.items>0, "", "1", nil
    G.offsets.editItems = 1
    form.editing = i
    form.prize = b and b.title or ""
    form.category = b and b.category or 1
    form.contents = b and b.contents or ""
    form.items = {}
    if b then
        for i,item in ipairs(b.items) do form.items[i] = {id=item.id,qty=item.qty} end
    end
end

local itemBox, quantityBox
local rowsPerPage = 4
local function bundleError(key,message)
    G.form.invalidField,G.form.bundleError,G.form.focusError = key,message,true
    G.notice(message)
    G.render()
end

-- Keep partially typed totals separate from both the saved bundle and the
-- "Add qty" input. Check every page before applying changes to the draft.
local function applyTotals(form)
    for i,item in ipairs(form.items) do
        local key = "total:"..item.id
        local n = G.number(form.totals[key] or item.qty,9999)
        if not n or n==0 then
            G.offsets.editItems = math.ceil(i/rowsPerPage)
            bundleError(key,"Enter a total from 1 to 9,999.")
            return false
        end
    end
    for _,item in ipairs(form.items) do
        local key = "total:"..item.id
        item.qty = tonumber(form.totals[key]) or item.qty
        form.totals[key] = nil
    end
    return true
end

local function finishItems(form)
    if not form.picking then return true end
    if form.itemID~="" then
        bundleError("itemID","Add this item or clear Item ID.")
        return false
    end
    return applyTotals(form)
end

local function addItem(id)
    local form = G.form
    -- The visible edit can be ahead of the saved value while it has focus.
    local qty = G.number(quantityBox:GetText(),9999)
    id = G.number(id,9999999)
    if not id or id==0 then return bundleError("itemID","Enter an item ID or drag an item from your bags.") end
    if not qty or qty==0 then return bundleError("quantity","Enter a quantity from 1 to 9,999.") end
    if not applyTotals(form) then return end
    local target,position
    for i,item in ipairs(form.items) do if item.id==id then target,position=item,i end end
    if not target then
        if #form.items >= 12 then return G.notice("Up to 12 different items per bundle.") end
        target = { id=id,qty=0 }
        table.insert(form.items,target)
    end
    if target.qty+qty > 9999 then return bundleError("quantity","This would exceed 9,999 of that item.") end
    target.qty = target.qty+qty
    form.quantity, form.itemID = "1",""
    form.invalidField,form.bundleError,form.focusError = nil,nil,nil
    G.offsets.editItems = math.ceil((position or #form.items)/rowsPerPage)
    G.notice("Item added. Change the total beside its name, then save the bundle.")
    G.render()
    return true
end

local function linkID(link)
    if type(link)=="string" then return link:match("|Hitem:(%d+)") or link:match("^item:(%d+)") end
end

local function dragItem()
    local kind,id,link = GetCursorInfo()
    if kind~="item" then return end
    if issecretvalue and (issecretvalue(id) or issecretvalue(link)) then
        return G.notice("WoW is hiding this item. Try again outside combat or type its item ID.")
    end
    local item = G.number(linkID(link) or linkID(id) or id,9999999)
    if not item or item==0 then
        return G.notice("Couldn't read the dropped item. Focus Item ID and Shift-click it in your bags.")
    end
    if addItem(item) then ClearCursor() end
end

local function itemEditor(form)
    label(478,208,235,25,"Bundle items",18)
    button(736,206,135,30,"Close items",function()
        if not finishItems(form) then return end
        form.picking=nil
        G.notice("Items ready. Save the bundle to keep your changes.")
        G.render()
    end,"active")
    local itemError = form.invalidField and (form.invalidField=="itemID" or form.invalidField=="quantity" or form.invalidField:match("^total:"))
    label(478,239,394,39,itemError and form.bundleError or "Drag onto Item ID or click it and Shift-click a bag item. Edit existing totals below.",13,itemError and coral or muted,"LEFT",true)
    label(478,282,154,18,"Item ID",12,muted)
    label(648,282,98,18,"Add qty",12,muted)
    itemBox = field(478,304,157,"itemID","",7,true)
    itemBox:SetScript("OnReceiveDrag",dragItem)
    itemBox:SetScript("OnMouseDown",function(_,mouse)
        if mouse=="LeftButton" then dragItem() end
    end)
    quantityBox = field(648,304,92,"quantity","1",4,true)
    button(753,304,118,32,"Add item",function() addItem(itemBox:GetText()) end,"active")
    rect(478,347,393,1,border,"BORDER")
    label(478,352,209,20,"IN BUNDLE    "..#form.items.." / 12",12,lilac)
    label(692,352,134,20,"TOTAL",12,gold,"CENTER")
    local first = page("editItems",#form.items,rowsPerPage,757,540)
    if #form.items==0 then
        label(478,396,393,76,"No items yet. Add your first prize above.",14,muted,"CENTER",true)
    end
    for i=1,rowsPerPage do
        local index = first+i
        local item = form.items[index]
        if item then
            local y = 377+(i-1)*40
            local key = "total:"..item.id
            itemRow(478,y+2,206,item,24,true)
            local total = field(727,y,64,key,item.qty,4,true,form.totals)
            local function step(delta)
                local n = (tonumber(total:GetText()) or 0)+delta
                form.totals[key] = tostring(math.max(1,math.min(9999,n)))
                if form.invalidField==key then form.invalidField,form.bundleError=nil,nil; G.notice("") end
                G.render()
            end
            button(692,y+1,29,30,"-",function() step(-1) end)
            button(797,y+1,29,30,"+",function() step(1) end)
            button(840,y+1,31,30,"X",function()
                form.totals[key] = nil
                table.remove(form.items,index)
                if form.invalidField==key then form.invalidField,form.bundleError=nil,nil; G.notice("") end
                G.render()
            end,"red")
        end
    end
    label(478,538,272,26,"Type a total or use − and +.",12,muted)
end

local function editor(r)
    local form = G.form
    form.items = form.items or {}
    form.totals = form.totals or {}
    local index = form.editing
    label(47,208,210,25,index and ("Edit bundle " .. index) or "New bundle",18)
    if #r.bundles>0 then
        button(263,205,152,29,"View bundles ("..#r.bundles..")",function() showBundle(G.index) end)
    end
    local nameError = form.invalidField=="prize"
    label(47,239,113,19,"Bundle name",13,white)
    label(161,239,254,19,nameError and form.bundleError or "Required  •  e.g. Herbalist's kit",12,nameError and coral or gold,"RIGHT")
    field(47,263,368,"prize","",45)
    for i,name in ipairs(G.types) do
        local widths, positions = {62,99,119,70}, {47,115,220,345}
        button(positions[i],306,widths[i],29,name,function() form.category=i; G.render() end,
            (form.category or 1)==i and "active" or nil)
    end
    if form.picking then
        label(47,347,368,32,index and "Edit totals, then click Save bundle." or "Add items, then click Add bundle.",14,lilac)
    else
        button(47,347,368,32,#form.items==0 and "Add items" or "Edit items ("..#form.items..")",function()
            form.picking,form.savedTitle,G.confirm = true,nil,nil
            G.notice("")
            G.render()
        end,"active")
    end
    local rewardError = form.invalidField=="contents"
    if rewardError then
        label(47,384,368,26,form.bundleError,13,coral)
    elseif form.picking then
        label(47,384,368,26,#form.items.." of 12 item slots used",13,muted)
    elseif #form.items>0 then
        local more = #form.items>1
        itemRow(47,384,more and 276 or 368,form.items[1],22)
        if more then label(325,384,90,26,"+"..(#form.items-1).." more",12,lilac,"RIGHT") end
    else
        label(47,384,368,26,"Add an item or describe the reward below.",13,muted)
    end
    label(47,415,368,20,"Prize notes or other rewards",13,muted)
    field(47,439,368,"contents","",220)
    button(47,485,180,35,index and "Save bundle" or "Add bundle",function()
        local name = G.clean(form.prize)
        if name=="" then return bundleError("prize","Enter a bundle name") end
        if #name>45 then return bundleError("prize","Shorten the name") end
        if not finishItems(form) then return end
        if #form.items==0 and G.clean(form.contents)=="" then
            return bundleError("contents","Add an item or enter a reward below.")
        end
        local slot=index or #r.bundles+1
        if slot>24 then return G.notice("This raffle already has 24 bundles.") end
        local ok,err = G.bundle(r,slot,name,form.category or 1,form.contents,form.items)
        if not ok then
            if #G.clean(form.contents)>220 then return bundleError("contents","Shorten the prize notes.") end
            return bundleError("prize","Choose a different name")
        end
        resetBundle(nil)
        form.savedTitle = name
        G.index,G.offsets.bundles = slot, math.ceil(slot/6)
        G.changed(r,"Saved "..name..". Choose View bundles to review it.")
    end,"gold")
    button(235,485,80,35,"Cancel",function()
        resetBundle(nil)
        G.notice("Bundle edits cleared.")
        G.render()
    end)
    if index then
        confirm("remove"..index,"Remove",322,485,93,function()
            table.remove(r.bundles,index)
            G.index, G.offsets.bundles = 1,1
            resetBundle(nil)
            G.changed(r,"Removed bundle.")
        end)
    end
    local hint = index and "Save changes before opening entries." or "Each bundle gets its own draw."
    if form.savedTitle then hint = "Saved  •  "..form.savedTitle end
    label(47,530,368,34,hint,13,form.savedTitle and mint or muted,"LEFT",true)
end

function G.discardDraft(r)
    if G.board()~=r or r.phase~="draft" or not G.host(r) then return end
    if r.sourceKey and G.inheritedDraft(r.sourceKey)==r then G.db.accepted[r.sourceKey]=nil end
    local key = G.key(r)
    G.db.boards[key]=nil
    if G.db.hosted==key then G.db.hosted=nil end
    if G.db.forms then G.db.forms[key]=nil end
    for i,value in ipairs(G.db.order) do
        if value == key then table.remove(G.db.order,i); break end
    end
    G.go(nil)
end

local function organizer(r)
    if r.offer or r.awaiting then return G.transferPanel(r) end
    rect(26,193,413,384,panel)
    rect(456,193,438,384,panel)
    if r.phase == "cancelled" then
        label(48,220,360,90,"This raffle is closed. The ledger is available for review.",16,muted,"LEFT",true)
        button(48,350,178,36,"New raffle",function() G.go(nil,"Create") end,"gold")
        return
    end
    if r.phase == "locked" or r.phase == "done" then
        label(50,225,367,33,r.phase=="done" and "Winners recorded" or "Ready for the draw",21,gold)
        label(50,266,360,120,"Each ticket owns one number in the public ranges on the Bundles tab. Draw each populated bundle once. " .. (r.unique and "One win per player." or "Repeat wins allowed."),15,white,"LEFT",true)
        label(50,390,360,84,r.id=="demo" and "Demo draws use local random numbers. No guild messages are sent." or "GuildDraw records your WoW system roll. Group up with observers who want to watch the original roll in chat.",14,muted,"LEFT",true)
        button(50,497,245,37,"View bundles",function() tab("Bundles") end,"gold")
        label(478,213,260,25,"Results",18)
        local first = page("results",#r.bundles,8,755,211)
        for i=1,8 do
            local index = first+i
            local b = r.bundles[index]
            if b then
                local y = 247+(i-1)*39
                local winName = G.winner(r,index)
                local _,count = G.entries(r,index)
                label(478,y,194,37,b.title,13)
                label(674,y,194,37,winName and G.short(winName) .. "  #" .. b.roll or (count==0 and "Skipped" or "Draw >"),13,winName and gold or muted,"RIGHT")
                button(472,y,402,37,"",function() showBundle(index) end,"hit")
            end
        end
        return
    end
    if r.phase == "draft" then
        if r.inherited then label(48,240,356,101,"Transferred raffle. Prizes and rules are fixed to preserve existing entries. Open entries to resume.",15,white,"LEFT",true)
        else editor(r) end
        if G.form.picking then return itemEditor(G.form) end
    else
        local spent, available = 0,0
        for name in pairs(r.people) do
            local left,_,usedCount = G.balance(r,name)
            spent,available = spent+usedCount,available+left
        end
        label(48,218,364,35,G.accepting(r) and "Entries are open" or "Entries paused",22,mint)
        label(48,274,365,35,spent .. " placed    /    " .. available .. " left",19,gold)
        label(48,320,363,118,"Everyone can check the ledger. To enter for a guildmate, choose their name in Ledger, then Place entries. Those entries get an asterisk.",15,white,"LEFT",true)
        label(48,445,363,88,"Locking freezes credits and entries. Let everyone confirm their totals first. Draw each winner from Bundles.",14,muted,"LEFT",true)
        if spent==0 and r.id~="demo" then
            confirm("cancel","Cancel raffle",48,536,145,function()
                local ok,err = G.cancel(r)
                if ok then G.changed(r,"Empty raffle cancelled.") else G.notice(err) end
            end)
        end
    end
    G.donationPanel(r)
    label(478,208,260,25,G.form.donor and "Edit credit" or "Record donations",18)
    button(749,206,122,30,"Clear form",function()
        G.form.reduceFor=nil
        G.form.player,G.form.donated,G.form.extra,G.form.donor = "","0","0",nil
        G.confirm = nil
        G.render()
        G.notice("Form cleared. Saved credits are unchanged.")
    end)
    label(478,293,392,22,G.regional and "Character  /  First name or first and last" or "Character  /  Name-Realm for another realm",13,muted)
    field(478,320,393,"player","",72)
    label(478,364,191,20,G.form.donor and "Total units" or "Units to add",13,muted)
    label(684,364,183,20,G.form.donor and "Total extra tickets" or "Extra tickets to add",13,muted)
    field(478,390,187,"donated","0",8,true)
    field(684,390,187,"extra","0",6,true)
    button(478,438,186,34,G.form.donor and "Set totals" or "Add donation",function() G.donateUI(r) end,"active")
    button(685,438,186,34,"View ledger",function() tab("Ledger") end)
    rect(478,489,394,1,border,"BORDER")
    local draft = r.phase=="draft"
    if draft then
        confirm("discard","Discard draft",478,511,156,function()
            G.discardDraft(r)
        end)
    elseif G.form.reduceFor and r.people[G.form.reduceFor] then
        button(478,511,175,34,"Adjust entries",function()
            if not G.accepting(r) then return G.notice("Resume bidding first in Tools > Review entries.") end
            G.proxy=G.form.reduceFor~=G.me and G.form.reduceFor or nil
            tab("Tickets")
        end,"active")
    else label(478,502,186,53,"Review before locking",13,muted,"LEFT",true) end
    if not draft then
        button(672,511,199,34,"Lock entries",function()
            if unfinished(r) then return end
            G.tool("Review")
            G.confirm="lock"
            G.render()
        end,"gold")
        return
    end
    confirm(r.phase,"Open entries",672,511,199,function()
        if r.id ~= "demo" and not G.guild() then return G.notice("Reconnect to your guild to continue.") end
        if unfinished(r) then return G.render() end
        local ok,err = G.activate(r)
        if not ok then return G.notice(err) end
        G.form, G.page, G.index, G.offsets = {}, "Bundles", 1, {}
        if r.id~="demo" then G.db.forms[G.key(r)]=G.form end
        G.changed(r,draft and "Entries open. Guildmates can use /guilddraw to join." or "Entries locked. Select a bundle to draw.")
    end)
end

local function hideUnused()
    for kind,pool in pairs(pools) do
        for i=(used[kind] or 0)+1,#pool do
            pool[i]:Hide()
        end
    end
end

local function drawPage()
    local r = G.board()
    if r then
        boardHeader(r)
        if G.page=="Tools" or G.page=="Results" or G.page=="Tickets" then G.desk(r)
        elseif G.page=="Ledger" then ledger(r)
        elseif G.page=="Organize" and G.host(r) then organizer(r)
        else
            bundles(r)
            if r.phase=="draft" and not r.inherited and r.bundles[G.index] and not G.inspect then
                button(745,533,124,30,"Edit",function()
                    if prizeChanged(r) then return G.notice("Save or cancel the current bundle in Organize first.") end
                    G.page = "Organize"
                    resetBundle(G.index,r.bundles[G.index])
                    G.notice("")
                    G.render()
                end)
            end
        end
    elseif G.page=="Settings" or G.page=="Guide" then G.helpPage()
    elseif G.page=="Create" then create()
    else lobby() end
    local hint = "Use /guilddraw to reopen    ·    Drag the header to move"
    if r and r.id == "demo" then hint = "Practice only    /    No guild messages    ·    Organize to lock and draw"
    elseif r and r.phase=="open" then hint = "Set the total per bundle. Save 0 to withdraw.    * Host-entered tickets"
    elseif r and r.phase=="draft" then hint = "Draft    /    Only visible to you until you open entries" end
    G.footer:SetText(G.message and G.message~="" and G.message or hint)
end

local previousPage, previousBoard
function G.render()
    if not win or not win:IsShown() then return end
    used = {}
    -- Retire the old screen before a new form can fail. On same-screen
    -- updates keep active edit boxes visible to preserve keyboard focus.
    if previousPage ~= G.page or previousBoard ~= G.current then
        hideUnused()
        G.footer:SetText("")
        previousPage,previousBoard = G.page,G.current
    end
    local ok,err = pcall(drawPage)
    if not ok then used = {} end
    hideUnused()
    if not ok then
        G.footer:SetText("GuildDraw  /  " .. tostring(err))
        error(err,0)
    end
end

function G.visible()
    return win and win:IsShown()
end

function G.show()
    if not win then
        win = CreateFrame("Frame","GuildDrawWindow",UIParent)
        win:SetSize(W,H)
        win:SetScript("OnHide",function() G.confirm=nil end)
        win:SetPoint("CENTER")
        win:SetFrameStrata("DIALOG")
        win:SetClampedToScreen(true)
        win:SetMovable(true)
        win:EnableMouse(true)
        solid(win,"BACKGROUND",ink)
        local head = CreateFrame("Frame",nil,win)
        head:SetPoint("TOPLEFT")
        head:SetSize(W,59)
        solid(head,"BACKGROUND","211f35")
        head:EnableMouse(true)
        head:RegisterForDrag("LeftButton")
        head:SetScript("OnDragStart",function() win:StartMoving() end)
        head:SetScript("OnDragStop",function() win:StopMovingOrSizing() end)
        local emblem = head:CreateTexture(nil,"ARTWORK")
        emblem:SetPoint("LEFT",24,0)
        emblem:SetSize(34,34)
        emblem:SetTexture("Interface\\Icons\\INV_Misc_Gift_02")
        emblem:SetTexCoord(.07,.93,.07,.93)
        local title = head:CreateFontString(nil,"OVERLAY")
        title:SetPoint("LEFT",70,0)
        font(title,22,white)
        title:SetText("|cffffcc74Guild|rDraw")
        local close = CreateFrame("Button",nil,head,"UIPanelCloseButton")
        close:SetPoint("RIGHT",-13,0)
        close:SetScript("OnClick",function() win:Hide() end)
        local footer = win:CreateFontString(nil,"OVERLAY")
        footer:SetPoint("BOTTOMLEFT",26,9)
        footer:SetSize(868,23)
        font(footer,13,muted)
        G.footer = footer
        content = CreateFrame("Frame",nil,win)
        content:SetAllPoints(win)
        content:EnableMouse(false)
        if ChatFrameUtil and ChatFrameUtil.InsertLink then
            hooksecurefunc(ChatFrameUtil,"InsertLink",function(link)
                if not itemBox or not itemBox:IsVisible() or not itemBox:HasFocus()
                    or not G.form.picking or G.page~="Organize" or type(link)~="string" then return end
                local id = linkID(link)
                if id then addItem(id) end
            end)
        end
        table.insert(UISpecialFrames,"GuildDrawWindow")
    end
    win:SetScale(math.min(1,(UIParent:GetWidth()-24)/W,(UIParent:GetHeight()-24)/H))
    win:Show()
end

function G.setupMinimap(open)
    if not Minimap or G.minimapButton then return end
    -- Character preferences stay separate from the guild ledgers in slot 2.
    GuildDrawDB[1] = GuildDrawDB[1] or {}
    local settings = GuildDrawDB[1]
    local button = CreateFrame("Button","GuildDrawMinimapButton",Minimap)
    G.minimapButton = button
    button:SetShown(not G.prefs.hide)
    button:SetSize(31,31)
    button:SetFrameLevel(Minimap:GetFrameLevel()+8)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local gift = button:CreateTexture(nil,"ARTWORK")
    gift:SetSize(20,20)
    gift:SetPoint("CENTER",0,1)
    gift:SetTexture("Interface\\Icons\\INV_Misc_Gift_02")
    local rim = button:CreateTexture(nil,"OVERLAY")
    rim:SetSize(53,53)
    rim:SetPoint("TOPLEFT",0,0)
    rim:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    local function place()
        local angle = tonumber(settings.angle) or math.rad(240)
        local x,y = math.cos(angle),math.sin(angle)
        if GetMinimapShape and GetMinimapShape()=="SQUARE" then
            local edge = math.max(math.abs(x),math.abs(y))
            x,y = x/edge,y/edge
        end
        button:ClearAllPoints()
        button:SetPoint("CENTER",Minimap,"CENTER",x*(Minimap:GetWidth()/2+5),y*(Minimap:GetHeight()/2+5))
    end
    local function drag()
        local x,y = Minimap:GetCenter()
        if not x or not y then return end
        local cx,cy = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        settings.angle = math.atan2(cy/scale-y,cx/scale-x)
        place()
    end
    local function stop(self) self:SetScript("OnUpdate",nil) end
    button:SetScript("OnDragStart",function(self)
        GameTooltip:Hide()
        self:SetScript("OnUpdate",drag)
    end)
    button:SetScript("OnDragStop",stop)
    button:SetScript("OnHide",stop)
    button:SetScript("OnEnter",function(self)
        if self:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("GuildDraw",rgb(gold))
        local r = G.board()
        if r and (r.id=="demo" or G.guild()) then
            GameTooltip:AddLine((r.id=="demo" and "Practice  /  " or "")..r.title,rgb(white))
            if r.phase=="open" then
                local left,_,placed = G.balance(r,G.me)
                GameTooltip:AddLine(left.." tickets left  /  "..placed.." placed",rgb(mint))
            else GameTooltip:AddLine(G.phases[r.phase],rgb(mint)) end
        end
        GameTooltip:AddLine("Left-click to open or close GuildDraw",rgb(white))
        GameTooltip:AddLine("Right-click for the raffle list",rgb(white))
        GameTooltip:AddLine("Drag to move around the minimap",rgb(muted))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    button:SetScript("OnClick",function(_,mouse)
        GameTooltip:Hide()
        if mouse=="RightButton" then
            local r = G.board()
            if G.page=="Create" or (r and unfinished(r)) then
                G.show()
                G.render()
                if G.page=="Create" then G.notice("Choose Raffles to leave this form.") end
                return
            end
            open("list")
        elseif G.visible() then win:Hide()
        elseif settings.guide and not G.guideSeen then G.guideSeen=true; open("help")
        else open("") end
    end)
    Minimap:HookScript("OnSizeChanged",place)
    place()
end

G.ui={button=button,label=label,field=field,page=page,rect=rect,confirm=confirm,tab=tab,
    showBundle=showBundle,prizeChanged=prizeChanged,creditChanged=creditChanged,
    itemInfo=itemInfo,addItem=addItem,resetBundle=resetBundle}
