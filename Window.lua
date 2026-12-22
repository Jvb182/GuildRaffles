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
    if G.compact then size=math.max(size,14) end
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
local function styleButton(b,style,enabled)
    local bg, fg = surface, white
    if style == "gold" then bg,fg = gold,ink
    elseif style == "active" then bg,fg = "393359","e4dcff"
    elseif style == "quiet" then bg,fg = ink,muted
    elseif style == "red" then bg,fg = "612e44","ffccdb"
    elseif style == "hit" then bg = nil end
    if not enabled then bg,fg = "24263a","888da9" end
    b.bg:SetShown(bg ~= nil)
    if bg then b.bg:SetColorTexture(rgb(bg)) end
    font(b.caption,13,fg,"CENTER")
    b:SetEnabled(enabled)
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
    styleButton(b,style,action ~= nil)
    b.caption:SetText(text)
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
        f:SetScript("OnEscapePressed",function(self)
            if self.dismissNames then return self.dismissNames() end
            self:ClearFocus()
        end)
        f:SetScript("OnEnterPressed",function(self)
            if self.chooseName then return self.chooseName() end
            self:ClearFocus()
        end)
        f:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
        -- A click sets the caret after focus is gained. Select again on release.
        f:SetScript("OnMouseUp",function(self,button)
            if button=="LeftButton" and self.data==G.amounts then self:HighlightText() end
        end)
        f:SetScript("OnEditFocusLost",function(self) self:HighlightText(0,0) end)
        f:SetScript("OnTextChanged",function(self,user)
            if user then
                self.data[self.key] = self:GetText()
                local refresh=G.confirm
                G.confirm=nil
                if self.afterEdit then self.afterEdit() end
                if refresh then G.render() end
            end
        end)
        return f
    end)
    local invalid = G.form.invalidField==key
    rect(x-1,y-1,w+2,34,invalid and coral or border,"BORDER")
    rect(x,y,w,32,"101220","ARTWORK")
    place(edit,x,y,w,32)
    if edit.key ~= key or edit.data ~= data then edit:ClearFocus() end
    -- Drop, click and link handlers belong to one field. Boxes are recycled
    -- across pages, so every box starts without them.
    edit:SetScript("OnReceiveDrag",nil)
    edit:SetScript("OnMouseDown",nil)
    edit.data, edit.key, edit.afterEdit, edit.onLink = data, key, nil, nil
    edit.dismissNames,edit.chooseName=nil,nil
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
        local function step(n) return function()
            if G.confirm and G.confirm:match("^receipt%d+$") then G.confirm=nil; G.notice("") end
            G.offsets[key] = current+n
            G.render()
        end end
        button(x,y,26,24,"<",current>1 and step(-1) or nil)
        label(x+28,y,58,24,current .. " / " .. pages,12,muted,"CENTER")
        button(x+88,y,26,24,">",current<pages and step(1) or nil)
    end
    return (current-1)*size
end
local function tab(name)
    if name~="Bundles" then G.returnPage,G.compactList=nil,nil end
    G.sub=nil
    G.page, G.confirm = name, nil
    G.inspect = nil
    if name ~= "Bundles" and name~="Tickets" then G.proxy = nil end
    G.notice("")
    G.render()
end
local function showBundle(index)
    if G.page=="Ledger" or G.page=="Tickets" or G.page=="Results" then G.returnPage=G.page
    elseif G.page=="Organize" and G.board().phase~="open" then G.returnPage="Results" end
    G.compactList=nil
    G.index = index
    G.offsets.entries = 1
    G.offsets.bundles = math.ceil(index/(G.expanded and 8 or 6))
    tab("Bundles")
end
local function confirm(key,caption,x,y,w,fn,style)
    local pending = G.confirm == key
    button(x,y,w,34,pending and "Confirm" or caption,function()
        if G.confirm == key then G.confirm = nil; fn(); G.render()
        else
            G.confirm = key
            local r=G.board()
            if key:sub(1,6)=="forget" then G.notice("Remove only this saved copy? The host keeps the original.")
            elseif r and key:match("^receipt%d+$") then
                local prize=r.bundles[tonumber(key:sub(8))]
                G.notice("Have you received everything in "..prize.title.."?")
            elseif key=="timer" then
                G.notice("Check the opening time and timer, then confirm.")
            elseif key=="creditAll" then
                G.notice(caption.." eligible material rows across all pages? Undo reverses only the last row.")
            elseif r and key=="draft" then
                local rates={r.rate.." "..r.unit}
                for _,m in ipairs(r.rules or {}) do rates[#rates+1]=m.rate.." "..m.unit end
                G.notice("Open to the guild now? Per ticket • "..table.concat(rates," / "))
            elseif r and key=="undo" and r.undo then
                G.notice("Undo the last credit? "..r.undo.summary)
            else G.notice("Click Confirm to " .. caption:lower() .. ". Review this change first.") end
            G.render()
        end
    end,pending and "red" or style or "gold")
end

local function lobby()
    label(26,78,340,38,"Guild raffles",26)
    label(26,118,526,25,G.guild() and ("Guild  "..G.guildName) or G.guildUnavailable(),14,muted)
    label(573,118,321,25,"Guild Raffles "..G.version,12,lilac,"RIGHT")
    button(406,80,102,34,"Help",function() G.go(nil,"Guide") end)
    button(516,80,106,34,"Settings",function() G.go(nil,"Settings") end)
    button(630,80,100,34,"Refresh",G.discover,"active")
    button(742,80,152,34,"New raffle",function() G.go(nil,"Create") end,"gold")
    local list={}
    local filter=G.clean(G.search.raffles):lower()
    for _,key in ipairs(G.db.order) do
        local b=G.db.boards[key]
        local match=(b.title.." "..b.host.." "..G.status(b)):lower():find(filter,1,true)
        local past=b.phase=="done" or b.phase=="cancelled"
        if match and ((G.pastOnly and past) or (not G.pastOnly and not (G.db.hidden and G.db.hidden[key]) and (not G.activeOnly or G.accepting(b)))) then list[#list+1]=key end
    end
    local rank={}
    for i,key in ipairs(G.db.order) do rank[key]=i end
    local function priority(key)
        local b=G.db.boards[key]
        return G.accepting(b) and 0 or b.phase=="draft" and 1 or (b.phase=="done" or b.phase=="cancelled") and 3 or 2
    end
    table.sort(list,function(a,b)
        local x,y=priority(a),priority(b)
        return x<y or (x==y and rank[a]<rank[b])
    end)
    rect(26,156,868,425,panel)
    label(42,169,45,30,"Find",13,lilac)
    local search=field(88,168,201,"raffles","",64,false,G.search)
    search.afterEdit=function() G.offsets.boards=1; G.render() end
    -- Three fixed filters. The selected one is highlighted; labels never swap.
    local view=G.pastOnly and "past" or G.activeOnly and "open" or "all"
    local function filterButton(x,w,caption,key)
        button(x,168,w,32,caption,function()
            G.pastOnly,G.activeOnly=key=="past" or nil,key=="open" or nil
            G.offsets.boards,G.past=1,nil
            G.render()
        end,view==key and "active" or "quiet")
    end
    filterButton(302,96,"All","all")
    filterButton(404,150,"Taking entries","open")
    filterButton(560,96,"Past","past")
    local rows=G.pastOnly and 6 or 7
    if G.pastOnly then
        -- Older boards live with their hosts. This sends a request, so it sits
        -- apart from the filters at the bottom of the list.
        label(46,532,565,44,"Archive hides a raffle from All. Restore brings it back.\nRemove deletes your local copy. The host keeps the original.",13,muted,"LEFT",true)
        button(626,536,250,34,"Ask hosts for older raffles",function()
            G.past=(G.past or 0)%30+1; G.activeOnly=nil; G.search.raffles=""; G.offsets.boards=1; G.fetchArchive(G.past)
            G.notice("Asked online hosts for older raffle #"..G.past..". Press again to go further back.")
            G.render()
        end)
    end
    local offset = page("boards",#list,rows,760,172)
    if #list == 0 then
        local filtered = filter~="" or G.activeOnly or G.pastOnly
        label(56,268,808,38,filtered and "No matching raffles" or "No raffles here yet",21,white,"CENTER")
        label(72,311,776,52,filtered and "Clear your search or choose All." or
            "Joining a raffle? Refresh when your host is online.\nHosting one? Choose New raffle to start a private draft.",15,muted,"CENTER",true)
        if filtered then
            button(373,373,174,34,"Clear filters",function()
                G.activeOnly,G.search.raffles,G.offsets.boards,G.pastOnly=nil,"",1,nil
                G.render()
            end,"active")
        end
    end
    for row=1,rows do
        local key = list[offset+row]
        if key then
            local r = G.db.boards[key]
            local y = 210+(row-1)*53
            local host = G.host(r)
            local color = G.accepting(r) and mint or r.phase=="draft" and lilac or gold
            rect(42,y,836,1,border,"BORDER")
            rect(43,y+10,3,33,color,"BORDER")
            label(57,y+3,G.pastOnly and 348 or 470,25,r.title,15)
            local count=#r.bundles
            label(57,y+28,G.pastOnly and 348 or 470,20,(host and "Hosted by you" or "Host  "..G.short(r.host)).."   /   "..count..(count==1 and " prize" or " prizes"),12,muted)
            if G.pastOnly and not host and not G.inheritedDraft(key) and not G.pendingByKey[key] then
                confirm("forget"..key,"Remove",413,y+9,115,function()
                    if G.db.boards[key]~=r or (r.phase~="done" and r.phase~="cancelled") then return G.notice("Board changed. Review it again.") end
                    for i,v in ipairs(G.db.order) do if v==key then table.remove(G.db.order,i); break end end
                    G.db.boards[key],G.seen[key],G.plans[key],G.observed[key],G.unverified[key]=nil,nil,nil,nil,nil
                    if G.db.hidden then G.db.hidden[key]=nil end
                    G.notice("Removed this local copy. The host keeps the original.")
                end,"quiet")
            end
            if G.pastOnly then
                local hidden=G.db.hidden and G.db.hidden[key]
                button(630,y+9,118,34,hidden and "Restore" or "Archive",function()
                    G.db.hidden=G.db.hidden or {}
                    G.db.hidden[key]=not hidden or nil
                    G.notice(hidden and "Restored to the main list." or "Hidden locally. Find it under Past raffles.")
                    G.render()
                end)
            end
            if G.pastOnly then
                label(536,y,90,50,G.status(r),14,color,"RIGHT")
            else
                label(536,y+3,207,25,G.status(r),14,color,"RIGHT")
                local left,earned=G.balance(r,G.me)
                local mine
                if r.phase=="open" and host then
                    -- Hosts care about the raffle as a whole, not their own tickets.
                    mine=G.hostSummary(r); left=0
                elseif r.phase=="open" then
                    if earned==0 then
                        if not host then mine="You have no tickets yet" end
                    else
                        mine=left>0 and G.countLabel(left,"ticket").." to place" or "All tickets placed"
                    end
                elseif r.phase=="draft" then mine="Only you can see this"
                elseif host and (r.phase=="locked" or r.phase=="done") and G.owedFor(r)>0 then
                    mine=G.countLabel(G.owedFor(r),"prize").." to send"; left=1
                elseif host and r.phase=="done" then mine="All prizes sent"
                elseif r.phase=="locked" then mine=earned>0 and "Drawing in progress" or nil
                elseif r.phase=="done" and earned>0 then
                    local wins=0
                    for _,b in ipairs(r.bundles) do if b.winner==G.me then wins=wins+1 end end
                    mine=wins>0 and ("You won "..G.countLabel(wins,"prize")) or "No wins this time"
                    if wins>0 then left=1 end
                end
                if mine then label(536,y+28,207,20,mine,12,left>0 and gold or muted,"RIGHT") end
            end
            local function openBoard()
                G.listView={search=G.search.raffles,page=G.offsets.boards}
                G.go(key,G.pastOnly and "Results" or nil)
            end
            button(43,y,G.pastOnly and 362 or 709,50,"",openBoard,"hit")
            button(762,y+9,114,34,G.pastOnly and "Results" or "View",openBoard,"active")
        end
    end
end

local function create()
    button(26,86,116,31,"< Raffles",function() G.go(nil) end)
    rect(160,126,600,393,panel)
    label(194,154,536,35,"Start a guild raffle",25)
    label(194,202,536,22,"Raffle name",14,muted)
    field(194,230,530,"title","Guild raffle",58)
    label(194,280,310,23,"Entry item",14,muted)
    local item = field(194,308,312,"unit","Linen cloth",32)
    label(526,280,200,23,"Units per ticket",14,muted)
    local rate = field(526,308,198,"rate","5",6,true)
    local rule = label(194,353,530,23,"",15,gold)
    local example = label(194,379,530,50,"",14,muted,"LEFT",true)
    local function preview()
        local unit, n = G.clean(G.form.unit), G.number(G.form.rate)
        if unit=="" or #unit>32 or not n or n==0 then
            rule:SetText((unit=="" or #unit>32) and "Enter an entry item." or "Enter a ticket rate from 1 to 100,000.")
            example:SetText("Choose how many items a player needs to turn in to earn one ticket.")
            return
        end
        rule:SetText(n.." "..unit.." = 1 ticket")
        if n==1 then
            example:SetText("Each item earns one ticket. A player who turns in 10 gets 10 tickets.")
        else
            local extra = math.floor(n/2)
            local carry = extra==1 and "The extra item counts" or ("The extra "..extra.." count")
            example:SetText("A player who turns in "..(n+extra).." earns 1 ticket. "..carry.." toward their next ticket.")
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
    if f.single then return true end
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
    return (f or G.form).rulesDraft or creditChanged(r,f) or prizeChanged(r,f)
end

local function unfinished(r)
    if r.host ~= G.me then return false end
    if G.form.rulesDraft then G.notice("Save or reset the changes in Setup first."); return true end
    if r.phase=="draft" and prizeChanged(r) then
        G.notice("Finish your prize in Prizes. Save it or choose Cancel.")
        return true
    end
    if (r.phase=="draft" or r.phase=="open") and creditChanged(r) then
        G.notice("Save the unfinished entry or choose Clear form first.")
        return true
    end
end

local function boardHeader(r)
    G.balanceLabel=nil
    local host=G.host(r)
    local _,hostEarned=G.balance(r,G.me)
    local personal=not host or G.proxy or G.page=="Tickets" or (r.phase=="open" and G.page=="Bundles" and hostEarned>0)
    button(26,79,99,34,"< Raffles",function() G.go(nil) end)
    label(141,63,475,30,r.title,21)
    local byline=host and "Hosting" or "Host  "..G.short(r.host)
    local rate=r.rate.." "..r.unit.." per ticket"
    if #(r.rules or {})>0 then rate=rate.."  +"..#r.rules.." more" end
    label(141,94,475,21,byline.."   /   "..rate,13,muted)
    local wins=r.unique and "One win each" or "Repeat wins allowed"
    label(141,115,475,22,wins..((G.accepting(r) or r.phase=="draft") and "   •   "..G.handInText(r) or ""),13,lilac)
    if #(r.rules or {})>0 and not host then
        button(141,94,475,21,"",function() G.tool("Rules") end,"hit")
    end
    -- One header on every tab: status on top, your tickets (or the prize count) below.
    local available,earned=G.balance(r,G.actor(r))
    local count=#r.bundles
    local prizes=count..(count==1 and " prize" or " prizes")
    label(622,63,272,30,G.status(r),18,G.accepting(r) and mint or r.phase=="draft" and lilac or gold,"RIGHT")
    if G.accepting(r) then label(622,94,272,21,G.cutoff(r),13,muted,"RIGHT") end
    local sub,color=prizes,muted
    if r.phase=="draft" then
        sub=G.form.rulesDraft and (G.page=="Setup" and "Unsaved settings • Save settings" or "Unsaved settings • See Setup") or "Private until you start the raffle"
    elseif G.host(r) and not G.proxy and r.phase=="open" and G.page~="Tickets" and G.page~="Bundles" then
        sub=G.hostSummary(r)
    elseif personal or earned>0 then
        local who=G.proxy and (G.short(G.proxy)..":  ") or ""
        if r.phase=="open" then
            sub=earned==0 and (G.proxy and who.."No tickets" or "You have no tickets yet") or (who..G.countLabel(available,"ticket").." left")
            color=available>0 and gold or muted
        elseif earned>0 then
            local wins=0
            for _,b in ipairs(r.bundles) do if b.winner==G.actor(r) then wins=wins+1 end end
            sub=wins>0 and (who.."Won "..G.countLabel(wins,"prize")) or r.phase=="locked" and (who.."Drawing in progress") or (who.."No wins this time")
            color=wins>0 and gold or muted
        end
    end
    local subLabel=label(622,115,272,22,sub,13,color,"RIGHT")
    if r.phase=="open" and earned>0 and not G.proxy then G.balanceLabel=subLabel end

    local tabs={}
    local function add(id,caption) tabs[#tabs+1]={id,caption} end
    local draft=host and r.phase=="draft" and not r.inherited and not r.awaiting
    local managing=host and (r.phase=="draft" or r.phase=="open")
    if managing and not r.awaiting and not r.offer then add("Setup","Setup") end
    -- Players start from their tickets; hosts start from setup and prizes.
    if not managing then add("Tickets","My tickets") end
    add(draft and "PrizeSetup" or "Bundles","Prizes")
    if managing then add("Organize","Entries"); add("Tickets","My tickets") end
    if G.proxy then add("ProxyTickets","Their tickets") end
    if not managing then add("Ledger","Entries") end
    if r.phase=="locked" or r.phase=="done" or r.phase=="cancelled" or G.page=="Results" then add("Results","Results") end
    add("Tools","More")
    local active=G.page
    if active=="Organize" and not managing then active="Results" end
    if active=="Tickets" and G.proxy then active="ProxyTickets" end
    if managing and active=="Ledger" then active="Organize" end
    if draft and active=="Bundles" then active="PrizeSetup" end
    if active=="Tools" then
        if G.sub=="Setup" then active="Setup"
        elseif draft and (G.sub=="Prizes" or G.sub=="BagSearch") then active="PrizeSetup"
        elseif G.sub=="Breakdown" and G.toolOrigin=="Tickets" then active="Tickets"
        elseif G.sub=="Draw" and G.toolOrigin~="Tools" then active="Results"
        elseif G.sub=="Breakdown" or G.sub=="Review" or G.sub=="Mail" then active=managing and "Organize" or "Ledger"
        elseif G.sub=="History" and (G.toolOrigin=="Organize" or G.toolOrigin=="Ledger") then active=managing and "Organize" or "Ledger" end
    end
    local width=math.min(126,math.floor(550/#tabs))
    for i,entry in ipairs(tabs) do
        local id=entry[1]
        local x=26+(i-1)*width
        local selected=active==id
        button(x,142,width-5,34,entry[2],function()
            if id=="Setup" then
                if not selected then G.tool("Setup") end
            elseif id=="ProxyTickets" then tab("Tickets")
            elseif id=="Tickets" then G.proxy=nil; tab("Tickets")
            elseif id=="Bundles" then G.returnPage=nil; G.compactList=G.compact; tab(id)
            else tab(id) end
        end,(selected or (id=="Tickets" and not G.proxy and G.accepting(r) and G.balance(r,G.me)>0)) and "active" or "quiet")
        if selected then rect(x,176,width-5,2,gold,"BORDER") end
    end
    if host and not G.proxy and r.phase=="open" and not r.offer and not r.awaiting then
        button(584,143,108,32,"Announce",function() G.tool("Announce") end,"active")
    end
    if r.phase=="draft" then
        label(710,143,184,32,#r.bundles..(#r.bundles==1 and " prize" or " prizes"),13,lilac,"RIGHT")
    else
        local status=""
        if r.host~=G.me and (not G.seen[G.current] or GetTime()-G.seen[G.current]>65) then status="Saved copy" end
        if G.unverified[G.key(r)] then status="Unconfirmed" end
        if r.demo then label(600,144,200,30,"Practice raffle",13,gold,"RIGHT")
        else label(699,144,101,30,status,12,muted,"RIGHT") end
        button(804,143,90,32,host and "Sync" or "Refresh",function()
            if r.host == G.me then G.publish(r); G.notice("Sync updates Guild Raffles users. It does not post in guild chat.")
            elseif r.demo then G.notice("Demo raffle. Nothing to refresh, and nothing is sent.")
            else G.notice("Requested the latest board from the host."); G.refreshBoard(r) end
        end)
    end
end

local function odds(count,total)
    if count==0 or total==0 then return "0%" end
    if count==total then return "100%" end
    local percent=100*count/total
    if percent<.1 then return "<0.1%" end
    if percent>99.9 then return ">99.9%" end
    return string.format("%.1f%%",percent)
end

-- A direct credit check must never silently select a different player.
function G.checkLedger(name)
    G.search.term,G.search.exact=G.short(name),name
    G.person,G.offsets.people,G.offsets.allocations=name,1,1
    tab("Ledger")
end

function G.previewBalance(r,name,left,changes)
    if G.ticketSaved and changes~=0 then G.notice("") end
    G.updateFooter(r)
    if not G.balanceLabel or G.proxy then return end
    local text=G.countLabel(G.balance(r,name),"ticket").." left"
    if not left then text="Check quantities"
    elseif changes>0 then text=left<0 and ("Over by "..(-left)) or (left.." left after edits  •  not saved") end
    G.balanceLabel:SetText(text)
    G.balanceLabel:SetTextColor(rgb(changes and changes>0 and coral or gold))
end

local function bidControls(r,total)
    local name=G.actor(r)
    local person=r.people[name]
    local stalled=G.unverified[G.key(r)]
    local waiting=G.pendingByKey[G.key(r)]
    if stalled or waiting or not G.accepting(r) or not person or select(2,G.balance(r,name))==0 then
        local needed=r.rate-(person and person.donated or 0)
        local msg,caption,action=needed.." "..r.unit.." needed for your first ticket. "..G.handInText(r)..".","How to earn",function() tab("Tickets") end
        if r.demo then msg="No tickets for you in this practice raffle. No items are needed." end
        if stalled then
            msg,caption="Delivery uncertain. Check with the host before trying again.","Refresh entries"
            action=function() G.refreshBoard(r); G.notice("Waiting for a fresh copy of the entries from the host.") end
        elseif waiting then
            msg,caption,action="Entry sent. The list below shows confirmed tickets only.","Waiting for host…",nil
        elseif not G.accepting(r) then
            msg,caption,action="Placement paused. Review confirmed tickets in Entries.","View entries",function() G.checkLedger(name) end
        elseif G.host(r) and not G.proxy then
            msg,caption,action="No tickets for your character. Record an entry to earn tickets.","Record entries",function() tab("Organize") end
        end
        label(377,326,314,66,msg,14,white,"LEFT",true)
        button(701,342,171,34,caption,action,"active")
        return
    end
    local plan,left=G.plan(r,name)
    local allocated=person.bids[G.index] or 0
    local max=plan and math.max(0,left+plan[G.index]) or G.balance(r,name)+allocated
    local key=name..":"..G.index
    local seq=person.seq
    label(377,323,173,24,G.proxy and "For "..G.short(name) or "Your ticket total",14,gold)
    local preview=label(554,323,318,24,"",13,white,"RIGHT")
    local box = field(418,354,65,key,allocated,6,true,G.amounts)
    local minus,plus,rest,clear,submit
    local function update()
        local n=G.number(box:GetText())
        local text
        if not n or n>max then text="Enter a total from 0 to "..max
        elseif n==allocated then text=allocated.." confirmed    /    up to "..max
        elseif n==0 then text="Choose Save tickets to clear this prize"
        else text="Preview   "..odds(n,total-allocated+n).." chance    /    "..(max-n).." left" end
        preview:SetText(text)
        local _,remaining,changes=G.plan(r,name)
        styleButton(minus,nil,n~=nil and n>0)
        styleButton(plus,nil,n~=nil and n<max)
        styleButton(rest,nil,n~=max)
        styleButton(clear,nil,n~=0)
        styleButton(submit,remaining and remaining>=0 and "gold" or nil,changes~=0)
        G.previewBalance(r,name,remaining,changes)
    end
    box.afterEdit=update
    local function set(n)
        G.amounts[key] = tostring(math.min(max,math.max(0,n)))
        box:SetText(G.amounts[key])
        box:ClearFocus()
        update()
    end
    minus=button(377,353,34,34,"-",function() set((tonumber(box:GetText()) or 0)-1) end)
    plus=button(490,353,34,34,"+",function() set((tonumber(box:GetText()) or 0)+1) end)
    rest=button(533,353,81,34,"Use rest",function() set(max) end)
    clear=button(620,353,90,34,"Clear",function() set(0) end)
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
    submit=button(716,353,156,34,"Save tickets",save,"gold")
    update()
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
        if IsShiftKeyDown() and not (G.form.picking and G.page=="PrizeSetup") then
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

local function inspectBundle(b,draft)
    rect(351,191,543,387,panel)
    label(373,201,337,35,b.title,18)
    if draft then
        button(724,205,148,30,"< Prizes",function() tab("PrizeSetup") end,"active")
    else
        button(724,205,148,30,"< Prize",function() G.inspect=nil; G.render() end,"active")
    end
    label(373,239,493,20,#b.items>0 and "Click for details   /   Shift-click to link in chat" or "Prize description",12,muted)
    local offset = page(draft and "preview"..G.index or "prizes",#b.items,6,draft and 602 or 759,540)
    for i=1,6 do
        local item = b.items[offset+i]
        if item then itemRow(374,265+(i-1)*34,493,item,26) end
    end
    local top=265+math.min(6,#b.items)*34
    label(374,top,491,530-top,b.contents,13,white,"LEFT",true)
    if draft then label(374,535,220,27,"Private prize preview",13,lilac) end
end

local function bundles(r)
    if #r.bundles==0 then
        rect(26,191,868,387,panel)
        if G.host(r) and r.phase=="draft" and not r.inherited and G.editable(r) then
            local resume=G.form.editing or prizeChanged(r)
            label(86,266,748,41,resume and "Finish your first prize" or "What can players win?",23,white,"CENTER")
            label(123,314,674,55,"Group items for one winner in a bundle. Each bundle gets its own draw.",15,muted,"CENTER",true)
            button(350,385,220,40,resume and "Resume prize" or "+ Add prize",function() G.startBundle(r) end,"gold")
        else
            label(86,290,748,41,"No prizes available",22,white,"CENTER")
            button(350,355,220,38,"< Raffles",function() G.go(nil) end,"active")
        end
        return
    end
    if not r.bundles[G.index] then G.index,G.offsets.bundles=1,1 end
    if G.compact and G.compactList and r.phase~="draft" then
        local first=page("bundles",#r.bundles,6,760,187)
        label(26,187,666,26,"Choose a prize to see items and place tickets",16,lilac)
        for i=1,6 do
            local k=first+i
            local b=r.bundles[k]
            if b then
                local y=220+(i-1)*59
                local _,total=G.entries(r,k)
                local me=r.people[G.actor(r)]
                rect(26,y,868,54,panel)
                prizeIcon(39,y+7,39,b)
                label(92,y,442,54,b.title,18)
                label(536,y,333,54,(me and me.bids[k] or 0).." placed   /   "..total.." eligible   ›",16,gold,"RIGHT")
                button(26,y,868,54,"",function() showBundle(k) end,"hit")
            end
        end
        return
    end
    local count=G.expanded and 8 or 6
    local start = (not G.compact or r.phase=="draft") and page("bundles",#r.bundles,count,206,187) or 0
    if G.returnPage then
        button(26,185,168,28,"< "..({Tickets="My tickets",Ledger="Entries",Results="Results"})[G.returnPage],function() tab(G.returnPage) end,"active")
    else label(26,187,165,24,r.phase=="draft" and "Preview prizes" or "Choose a prize",15,lilac) end
    if G.compact and r.phase~="draft" then
        button(26,223,304,43,"< All prizes",function() G.compactList=true; G.render() end,"active")
        local b=r.bundles[G.index]
        label(26,285,304,85,b.title,20,gold,"LEFT",true)
        label(26,381,304,120,"One winner receives all items in this prize.",16,muted,"LEFT",true)
    end
    for row = 1,G.compact and r.phase~="draft" and 0 or count do
        local i = start+row
        local b = r.bundles[i]
        if b then
            local height=G.expanded and 45 or 60
            local y = 219+(row-1)*height
            local active = G.index == i
            rect(26,y,305,height-3,active and "34304e" or panel)
            if active then rect(26,y,3,height-3,lilac,"BORDER") end
            prizeIcon(39,y+(G.expanded and 4 or 10),35,b)
            label(86,y+(G.expanded and 0 or 5),232,21,b.title,14)
            local eligible,total = G.entries(r,i)
            local me = r.people[G.actor(r)]
            local mine = me and me.bids[i] or 0
            local status = b.roll and "Drawn" or (mine > 0 and (mine .. " placed") or G.types[b.category])
            if mine>0 and not b.roll then
                status="Already won"
                for _,e in ipairs(eligible) do
                    if e.name==G.actor(r) then status=mine.." • "..odds(mine,total); break end
                end
            end
            if r.phase=="draft" then status=G.types[b.category] end
            label(86,y+(G.expanded and 21 or 28),121,20,status,12,mine > 0 and gold or categoryColor[b.category])
            local detail=r.phase=="draft" and (#b.items==0 and "Notes only" or #b.items==1 and (b.items[1].qty>1 and (b.items[1].qty.." of one item") or "1 item") or #b.items.." different items")
                or total..(total==1 and " ticket" or " tickets")
            label(211,y+(G.expanded and 21 or 28),105,20,detail,12,muted,"RIGHT")
            button(26,y,305,height-3,"",function() showBundle(i) end,"hit")
        end
    end
    local b = r.bundles[G.index]
    if G.inspect or r.phase=="draft" then return inspectBundle(b,r.phase=="draft") end
    local rows,total = G.entries(r,G.index)
    rect(351,191,543,387,panel)
    prizeIcon(377,210,50,b)
    label(443,203,248,23,G.types[b.category],13,categoryColor[b.category])
    label(443,226,283,35,b.title,19)
    -- Only offer the full view when something is hidden here: more than four
    -- items, notes beside items, or notes too long for the space below.
    local notes=G.clean(b.contents or "")~=""
    local caption=#b.items>4 and ("All items (" .. #b.items .. ")") or (#b.items>0 and notes and "Items & notes")
        or (#b.items==0 and #b.contents>140 and "Prize details")
    if caption then
        button(730,214,141,32,caption,function() G.inspect=true; G.offsets.prizes=1; G.render() end,"active")
    end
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
    rect(351,318,543,80,"25253b")
    if r.phase == "open" then bidControls(r,total)
    elseif b.roll then
        label(377,325,495,33,G.short(G.winner(r,G.index)) .. " wins",20,gold)
        local source=b.manual and "Manual" or total==1 and "Sole ticket" or
            r.host==G.me and "WoW roll" or b.chatMatch and "Matching roll seen in chat" or "Reported by host"
        label(377,359,495,25,"Winning ticket #" .. b.roll .. " of " .. total.."  •  "..source,14,muted)
    elseif r.phase == "cancelled" then label(377,335,495,42,r.handoff and ("Transferred to "..r.handoff) or "The host cancelled this raffle.",15,muted)
    elseif total == 0 then label(377,335,495,42,"No eligible tickets. This bundle is skipped.",15,muted)
    else
        label(377,341,296,32,"Locked   /   Tickets 1–" .. total,15,mint)
        if G.host(r) then
            button(675,340,196,34,"Draw winner",function() G.draw(r,G.index) end,"gold")
        end
    end
    for i,entry in ipairs(rows) do
        if entry.name==G.actor(r) then
            button(593,405,156,24,(G.proxy and "Their chance  " or "Your chance  ")..odds(entry.count,total),function()
                G.offsets.entries=math.ceil(i/4); G.render()
            end,"active")
            break
        end
    end
    if G.proxy then
        button(377,405,204,25,"Done",function() tab("Ledger") end)
    else
        label(377,405,214,25,#rows .. (#rows==1 and " player" or " players") .. "   /   " .. total .. (total==1 and " ticket" or " tickets"),13,white)
    end
    if r.unique and (r.phase=="locked" or r.phase=="done") then
        local eligible={}
        for _,row in ipairs(rows) do eligible[row.name]=true end
        for _,name in ipairs(G.names(r)) do
            local count=r.people[name].bids[G.index]
            if count and count>0 and not eligible[name] then
                rows[#rows+1]={name=name,count=count,excluded=true}
            end
        end
    end
    if #rows == 0 then
        label(377,462,494,45,"No entries yet",15,muted,"CENTER")
        return
    end
    local first = page("entries",#rows,4,757,405)
    local starred=false
    for _,row in ipairs(rows) do if row.proxy then starred=true end end
    label(377,435,190,18,starred and "PLAYER   (* placed by host)" or "PLAYER",11,muted)
    label(574,435,70,18,"TICKETS",11,muted,"RIGHT")
    label(648,435,112,18,"RANGE",11,muted,"RIGHT")
    label(767,435,104,18,"CHANCE",11,muted,"RIGHT")
    for row=1,4 do
        local entry = rows[first+row]
        if entry then
            local y = 458+(row-1)*26
            local you = entry.name == G.actor(r)
            local winner = not entry.excluded and b.roll and b.roll >= entry.first and b.roll <= entry.last
            label(377,y,203,24,G.short(entry.name) .. (entry.proxy and " *" or ""),13,winner and gold or you and mint or white)
            label(587,y,57,24,entry.count,13,white,"RIGHT")
            if entry.excluded then
                label(646,y,226,24,"Already won • excluded",13,muted,"RIGHT")
            else
                label(646,y,114,24,entry.first .. "–" .. entry.last,12,muted,"RIGHT")
                rect(775,y+11,38,4,border,"BORDER")
                rect(775,y+11,math.max(1,38*entry.count/total),4,you and mint or lilac,"ARTWORK")
                label(816,y,56,24,odds(entry.count,total),12,white,"RIGHT")
            end
        end
    end
end

local function donationFor(r,name,edit)
    local f,p=G.form,r.people[name]
    if creditChanged(r) then
        tab("Organize")
        return G.notice("Save or clear the unfinished entry before starting another.")
    end
    f.reduceFor,f.targetPlaced,f.material=nil,nil,0
    f.donor,f.creditRev=edit and name or nil,edit and (p.creditRev or 0) or nil
    f.player=G.short(name)
    f.donated,f.extra=edit and tostring(p.donated) or "0",edit and tostring(p.extra) or "0"
    tab("Organize")
end

-- Keep the source fixed while the host chooses an existing record to keep.
local function recordAction(r,action)
    local name,target=action.source,action.target
    local function cancel() G.sub=nil; G.notice(""); G.render() end
    label(560,207,314,30,action.merge and "Merge records" or "Remove player",18,gold)
    label(560,239,314,42,name,15,white,"LEFT",true)
    button(560,521,130,34,"Cancel",cancel)
    if action.merge and not target then
        label(560,281,314,32,"Merge into which player? Their records are combined and this one is removed.",12,lilac,"LEFT",true)
        local search=field(560,315,185,"match","",90,false,action)
        search.afterEdit=function() G.offsets.merge=1; G.render() end
        local matches,needle={},G.clean(action.match):lower()
        for _,other in ipairs(G.names(r)) do
            if other~=name and other:lower():find(needle,1,true) then
                matches[#matches+1]=other
            end
        end
        local offset=page("merge",#matches,4,760,319)
        if #matches==0 then label(560,360,314,50,"No other matching players.",14,muted) end
        for i=1,4 do
            local other=matches[offset+i]
            if other then
                button(560,358+(i-1)*38,314,32,other,function()
                    action.target=other
                    G.render()
                end,"active")
            end
        end
        return
    end
    local _,earned,placed=G.balance(r,name)
    label(560,285,314,27,earned.." earned   /   "..placed.." placed",14,lilac)
    if target then
        label(560,323,314,58,"Move all entry items, extra tickets and ticket placements to",14,white,"LEFT",true)
        label(560,383,314,50,target,16,mint,"LEFT",true)
        label(560,440,314,56,"Only the combined record will remain.",13,muted,"LEFT",true)
    elseif placed>0 then
        label(560,327,314,110,"This player still has entries. Clear their tickets and save before removing them.",15,white,"LEFT",true)
        return
    else
        label(560,327,314,110,"Remove this player and all their entries and tickets from this raffle?",15,white,"LEFT",true)
    end
    button(701,521,173,34,"Confirm",function()
        if G.sub~=action or G.person~=name or G.board()~=r or not G.host(r) or not G.editable(r) or action.rev~=r.rev then
            cancel()
            return G.notice("Entries changed. Review the player again.")
        end
        local affected=G.form.donor and (G.form.donor==name or G.form.donor==target)
        if affected and creditChanged(r) then return G.notice("Finish editing this entry before changing the player record.") end
        local ok,err=G.combine(r,name,target)
        if not ok then return G.notice(err) end
        if affected then
            G.form.player,G.form.donated,G.form.extra="","0","0"
            G.form.donor,G.form.reduceFor,G.form.creditRev=nil,nil,nil
        end
        G.sub,G.person=nil,target
        G.search.term,G.search.exact="",nil
        G.offsets.allocations=1
        G.changed(r,(target and "Records merged." or "Player removed.").." To undo, open More > History & undo.")
    end,"red")
end

local function ledger(r)
    local names={}
    local needle=G.clean(G.search.term):lower()
    local actor=G.actor(r)
    local ownPage
    local players=G.names(r)
    for i,n in ipairs(players) do
        if n==actor then ownPage=math.ceil(i/9) end
        if (not G.search.exact or G.search.exact==n) and n:lower():find(needle,1,true) then names[#names+1]=n end
    end
    if not G.person or not r.people[G.person] or not G.person:lower():find(needle,1,true) then
        G.person = needle=="" and ownPage and actor or names[1]
        G.offsets.people = G.person==actor and needle=="" and ownPage or 1
        G.offsets.allocations=1
    end
    local manage=G.host(r) and G.editable(r)
    if G.sub and (not manage or G.sub.source~=G.person) then G.sub=nil end
    local offset=page("people",#names,9,405,192)
    label(26,190,52,28,"Find",14,lilac)
    local filter=field(81,187,152,"term","",60,false,G.search)
    filter.afterEdit=function() G.search.exact=nil; G.offsets.people=1; G.offsets.allocations=1; G.person=nil; G.render() end
    button(241,190,65,27,"Clear",function() G.search.term=""; G.search.exact=nil; G.person=nil; G.offsets.people=1;G.render() end)
    button(313,190,84,27,"Find me",function()
        if not ownPage then return G.checkLedger(actor) end
        G.search.term,G.search.exact="",nil
        G.person,G.offsets.people,G.offsets.allocations=actor,ownPage,1
        G.render()
    end,"active")
    local headings = { "PLAYER", "EARNED", "PLACED", "LEFT" }
    local cols = { {38,213}, {254,86}, {346,85}, {437,73} }
    for i,col in ipairs(cols) do
        label(col[1],226,col[2],21,headings[i],11,muted,i==1 and "LEFT" or "RIGHT")
    end
    for i = 1,9 do
        local name = names[i+offset]
        if name then
            local y = 251+(i-1)*35
            local left,earned,usedCount = G.balance(r,name)
            rect(26,y,497,33,G.person==name and "363151" or panel)
            if G.person==name then rect(26,y,3,33,lilac,"BORDER") end
            local values = { G.short(name), earned, usedCount, left }
            for j,col in ipairs(cols) do
                label(col[1],y,col[2],33,values[j],13,j==4 and gold or j==1 and name==actor and mint or white,j==1 and "LEFT" or "RIGHT")
            end
            button(26,y,497,33,"",function()
                G.person,G.sub = name,nil
                G.offsets.allocations = 1
                G.render()
            end,"hit")
        end
    end
    local missing=G.search.exact==G.me and not r.people[G.me]
    if #names == 0 then
        label(34,299,480,30,missing and "You have no recorded entry yet." or needle~="" and "No match. Clear the search to see everyone." or "No entries recorded yet.",14,muted,"CENTER")
    end
    rect(540,193,354,384,panel)
    if not G.person then
        if G.host(r) and G.editable(r) then
            label(565,243,302,75,"Record an entry or give a player extra tickets.",15,white,"LEFT",true)
            button(565,345,302,36,"Record entries",function() tab("Organize") end,"gold")
        elseif missing and G.accepting(r) then
            local help=r.demo and "This practice raffle has no entry for you. Try Winter Cloth Drive to place tickets." or
                "Already handed in materials? Ask "..G.short(r.host).." to check the entry for "..G.me.."."
            label(565,243,302,100,help,15,white,"LEFT",true)
            button(565,361,302,36,"How to earn",function() tab("Tickets") end,"active")
        else
            label(565,243,302,100,"Missing an entry? Ask the host to check the credit under your full character name.",15,white,"LEFT",true)
            button(565,361,302,36,"Rules & rates",function() G.tool("Rules") end,"active")
        end
        return
    end
    if G.sub then return recordAction(r,G.sub) end
    local name = G.person
    local p = r.people[name]
    label(560,207,206,28,G.short(name),19)
    button(770,206,102,28,"Breakdown",function() G.tool("Breakdown") end,"active")
    -- List every material this player turned in, not only the first one.
    local turned={}
    if p.donated>0 then turned[#turned+1]=p.donated.." "..r.unit end
    for i,m in ipairs(r.rules or {}) do
        local n=(p.materials or {})[i] or 0
        if n>0 then turned[#turned+1]=n.." "..m.unit end
    end
    label(560,237,314,21,#turned>0 and table.concat(turned,"  •  ") or "No materials recorded",13,white)
    label(560,259,314,21,G.countLabel(p.extra,"bonus ticket").." from the host   •   Breakdown shows leftovers",13,muted)
    local items = {}
    for i in ipairs(r.bundles) do if p.bids[i] then items[#items+1] = i end end
    local rows=manage and 4 or 6
    local first = page("allocations",#items,rows,760,284)
    label(560,284,191,24,"CONFIRMED ENTRIES",12,lilac)
    if #items == 0 then label(560,320,300,32,"No tickets placed yet.",13,muted) end
    for j=1,rows do
        local i = items[first+j]
        if i then
            local y = 314+(j-1)*26
            label(560,y,232,25,r.bundles[i].title,13)
            label(796,y,78,25,p.bids[i] .. (p.proxy[i] and " *" or ""),13,gold,"RIGHT")
            button(555,y,322,25,"",function() G.proxy=nil; showBundle(i) end,"hit")
        end
    end
    if next(p.proxy or {}) then label(560,manage and 418 or 477,290,21,"* Entered by host",12,muted) end
    if manage then
        local function review(merge)
            G.sub={source=name,merge=merge,rev=r.rev}
            G.offsets.merge=1
            G.notice("")
            G.render()
        end
        button(560,444,153,33,"Add entry",function() donationFor(r,name,false) end,"active")
        button(721,444,153,33,"Correct totals",function() donationFor(r,name,true) end)
        if G.accepting(r) then
            button(560,484,314,33,"Place tickets",function()
                G.proxy = name ~= G.me and name or nil
                tab("Tickets")
            end,"active")
        end
        if #players>1 then
            button(560,527,153,30,"Merge records",function() review(true) end,"quiet")
        end
        button(721,527,153,30,"Remove player",function() review(false) end,"quiet")
    end
end

local function resetBundle(i, b)
    local form = G.form
    form.totals,form.invalidField,form.bundleError,form.focusError = {},nil,nil,nil
    form.savedTitle,form.single = nil,nil
    form.picking, form.itemID, form.quantity, G.confirm = b ~= nil, "", "1", nil
    G.offsets.editItems = 1
    form.editing = i
    form.prize = b and b.title or ""
    form.category = b and b.category or 4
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
-- "Quantity" input. Check every page before applying changes to the draft.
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
    G.notice("Item added. Change the total beside its name, then save the prize.")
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

-- A separate pool keeps the drop handler off recycled action buttons.
local function prizeSlot(search)
    local slot=take("prizeSlot",function()
        local b=CreateFrame("Button",nil,content)
        local empty=b:CreateTexture(nil,"BACKGROUND")
        empty:SetAllPoints()
        empty:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        b.mark=b:CreateFontString(nil,"OVERLAY")
        b.mark:SetAllPoints()
        font(b.mark,30,gold,"CENTER")
        b.mark:SetText("+")
        b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        b:GetHighlightTexture():SetVertexColor(1,.83,.48,.18)
        b:SetScript("OnReceiveDrag",dragItem)
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText("Add a prize item",rgb(gold))
            GameTooltip:AddLine("Drop a bag item here or click to search your bags.",rgb(white))
            GameTooltip:AddLine("Uses the quantity beside the slot. The item stays in your bags.",.65,.67,.78,true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        return b
    end)
    rect(45,288,58,58,"95754c","BORDER")
    rect(46,289,56,56,ink,"ARTWORK")
    place(slot,47,290,54,54)
    slot:SetScript("OnClick",function(_,mouse)
        if mouse~="LeftButton" then return end
        local kind=GetCursorInfo()
        if kind=="item" then dragItem()
        elseif not kind then search() end
    end)
end

-- Items section of the single prize editor (left side).
local function itemEditor(form)
    label(47,244,200,20,"ITEMS    "..#form.items.." / 12",12,lilac)
    local function search()
        if form.itemID~="" then return bundleError("itemID","Add this item or clear Item ID before searching.") end
        G.tool("BagSearch")
    end
    prizeSlot(search)
    local itemError = form.invalidField and (form.invalidField=="itemID" or form.invalidField=="quantity" or form.invalidField:match("^total:"))
    label(47,264,330,20,itemError and form.bundleError or "Drop a bag item on the slot, or use Search bags.",13,itemError and coral or muted)
    label(114,290,76,16,"How many",12,muted)
    label(194,290,92,16,"Item ID",12,muted)
    quantityBox = field(114,308,72,"quantity","1",4,true)
    itemBox = field(194,308,92,"itemID","",7,true)
    itemBox:SetScript("OnReceiveDrag",dragItem)
    itemBox:SetScript("OnMouseDown",function(_,mouse)
        if mouse=="LeftButton" then dragItem() end
    end)
    button(294,307,96,32,"Add item",function() addItem(itemBox:GetText()) end,"active")
    button(398,307,102,32,"Search bags",search,"active")
    rect(47,356,453,1,border,"BORDER")
    local first = page("editItems",#form.items,rowsPerPage,386,242)
    if #form.items==0 then
        label(47,380,453,52,"No items yet. Add one above, or describe the reward under Notes.",14,muted,"CENTER",true)
    end
    for i=1,rowsPerPage do
        local index = first+i
        local item = form.items[index]
        if item then
            local y = 364+(i-1)*36
            local key = "total:"..item.id
            itemRow(47,y+2,270,item,24,true)
            local total = field(359,y,56,key,item.qty,4,true,form.totals)
            local function step(delta)
                local n = (tonumber(total:GetText()) or 0)+delta
                form.totals[key] = tostring(math.max(1,math.min(9999,n)))
                if form.invalidField==key then form.invalidField,form.bundleError=nil,nil; G.notice("") end
                G.render()
            end
            button(326,y+1,28,30,"-",function() step(-1) end)
            button(420,y+1,28,30,"+",function() step(1) end)
            button(456,y+1,30,30,"X",function()
                form.totals[key] = nil
                table.remove(form.items,index)
                if form.invalidField==key then form.invalidField,form.bundleError=nil,nil; G.notice("") end
                G.render()
            end,"red")
        end
    end
end

local function pendingBundle(r)
    local f = G.form
    return prizeChanged(r) or (not f.editing and ((f.category or 4)~=4 or (f.quantity or "1")~="1"))
end

local function editor(r)
    local form = G.form
    form.items = form.items or {}
    form.totals = form.totals or {}
    local index = form.editing
    -- Legacy single-item drafts store the same stack in both fields.
    if form.single then form.single,form.items=nil,{} end
    label(47,204,400,28,index and ("Edit prize " .. index) or "New prize",20)
    button(724,203,148,30,"< Prizes",function()
        form.picking,G.confirm=nil,nil
        if not pendingBundle(r) then resetBundle(nil) end
        G.notice(pendingBundle(r) and "Prize not saved. Resume it from Prizes." or "")
        G.render()
    end)
    rect(514,244,1,262,border,"BORDER")
    -- Details section (right side). Everything here is optional for one item.
    label(530,244,342,20,"DETAILS",12,lilac)
    local nameError = form.invalidField=="prize"
    label(530,264,90,19,"Name",13,white)
    label(620,264,252,19,nameError and form.bundleError or "Optional for one item",12,nameError and coral or gold,"RIGHT")
    field(530,288,342,"prize","",45)
    label(530,330,342,20,"Category",13,muted)
    for i,name in ipairs(G.types) do
        local widths, positions = {58,92,106,66}, {530,594,692,804}
        button(positions[i],352,widths[i],29,name,function() form.category=i; G.render() end,
            (form.category or 1)==i and "active" or nil)
    end
    label(530,396,342,20,"Notes or other rewards",13,white)
    field(530,420,342,"contents","",220)
    local rewardError = form.invalidField=="contents"
    if rewardError then label(530,458,342,40,form.bundleError,13,coral,"LEFT",true) end
    rect(47,512,825,1,border,"BORDER")
    label(450,528,422,30,"One winner gets every item and reward in this prize.",13,muted,"RIGHT")
    button(47,524,180,35,"Save prize",function()
        local name = G.clean(form.prize)
        if #form.items==0 and form.itemID~="" and not addItem(form.itemID) then return end
        if not finishItems(form) then return end
        if name=="" then
            if #form.items==0 and G.clean(form.contents)=="" then return bundleError("itemID","Choose an item or describe a reward.") end
            if #form.items~=1 then return bundleError("prize","Enter a prize name") end
            local id=form.items[1].id
            do
                local base=G.clean(itemInfo(id))
                if #base>45 then base="Item #"..id end
                name=base
                local used={}
                for k,b in ipairs(r.bundles) do if k~=index then used[b.title:lower()]=true end end
                local n=2
                while used[name:lower()] do
                    local suffix=" ("..n..")"
                    name=(#base+#suffix<=45 and base or "Item #"..id)..suffix
                    n=n+1
                end
            end
        end
        if #name>45 then return bundleError("prize","Shorten the name") end
        if #form.items==0 and G.clean(form.contents)=="" then
            return bundleError("contents","Add an item or enter a reward above.")
        end
        local slot=index or #r.bundles+1
        if slot>24 then return G.notice("This raffle already has 24 prizes.") end
        local ok,err = G.bundle(r,slot,name,form.category or 1,form.contents,form.items)
        if not ok then
            if #G.clean(form.contents)>220 then return bundleError("contents","Shorten the prize notes.") end
            return bundleError("prize","Choose a different name")
        end
        resetBundle(nil)
        form.savedTitle = name
        G.index,G.offsets.bundles = slot, math.ceil(slot/6)
        G.offsets.organize = math.ceil(slot/5)
        G.changed(r,"Saved "..name..".")
    end,"gold")
    button(235,524,90,35,"Cancel",function()
        resetBundle(nil)
        G.notice("Prize edits cleared.")
        G.render()
    end)
    if index then
        confirm("remove"..index,"Remove",333,524,93,function()
            table.remove(r.bundles,index)
            G.index, G.offsets.bundles = 1,1
            resetBundle(nil)
            G.changed(r,"Removed prize.")
        end,"quiet")
    end
    itemEditor(form)
end

function G.startBundle(r)
    if not G.host(r) or r.phase~="draft" or r.inherited or r.offer or r.awaiting then return end
    if not G.form.editing and not pendingBundle(r) then
        resetBundle(nil)

    end
    G.form.picking=true
    tab("PrizeSetup")
end

local function prizeList(r)
    -- One full-width list of the prizes. Adding opens the editor.
    local form = G.form
    local resume = form.editing or pendingBundle(r)
    local count = #r.bundles
    label(47,208,400,25,"Prizes ("..count.." / 24)",18)
    if resume then
        button(722,204,150,32,"Resume prize",function() G.startBundle(r) end,"gold")
    else
        button(722,204,150,32,"+ Add prize",count<24 and function() G.startBundle(r) end or nil,"gold")
        if count>0 then button(510,204,200,32,"Reorder or duplicate",function() G.tool("Prizes") end) end
    end
    if count==0 then
        label(47,286,826,36,"No prizes yet",19,white,"CENTER")
        label(120,328,680,48,"Choose + Add prize. Each prize has one winner. Put several items in one prize to make a bundle.",14,muted,"CENTER",true)
        return
    end
    local hint = resume and "Unfinished prize. Resume it to save or cancel before editing another."
        or form.savedTitle and ("Saved  •  "..form.savedTitle)
        or (count==24 and "All 24 prize slots are in use." or "One winner per prize. To give away two of something, duplicate it.")
    label(47,239,660,22,hint,13,resume and gold or form.savedTitle and mint or muted)
    local first = page("organize",count,5,760,455)
    for i=1,5 do
        local slot = first+i
        local b = r.bundles[slot]
        if b then
            local y = 264+(i-1)*36
            rect(47,y,826,1,border,"BORDER")
            prizeIcon(49,y+6,24,b)
            label(82,y+2,420,32,b.title,14)
            local n = #b.items
            label(510,y+2,190,32,n==0 and "Notes only" or n==1 and (b.items[1].qty>1 and (b.items[1].qty.." of one item") or "1 item") or n.." different items",12,muted,"RIGHT")
            local function edit()
                resetBundle(slot,b)
                G.notice("")
                G.render()
            end
            button(794,y+4,78,28,"Edit",not resume and edit or nil)
        end
    end
    button(47,451,180,30,"Preview prizes",function() showBundle(G.index) end)
end

function G.discardDraft(r)
    if G.board()~=r or r.phase~="draft" or not G.host(r) then return end
    if r.sourceKey and G.inheritedDraft(r.sourceKey)==r then G.db.accepted[r.sourceKey]=nil end
    local key = G.key(r)
    G.db.boards[key]=nil
    if G.db.forms then G.db.forms[key]=nil end
    for i,value in ipairs(G.db.order) do
        if value == key then table.remove(G.db.order,i); break end
    end
    G.go(nil)
end

local function entryStats(r)
    local spent, available, donors = 0,0,0
    for name in pairs(r.people) do
        local left,_,usedCount = G.balance(r,name)
        spent,available,donors = spent+usedCount,available+left,donors+1
    end
    return spent,available,donors
end

-- Player table across the bottom of the single Entries panel.
local function entryOverview(r)
    local spent,available,donors=entryStats(r)
    local names=G.names(r)
    if G.sortUnused then
        table.sort(names,function(a,b)
            local x,y=G.balance(r,a),G.balance(r,b)
            return x>y or (x==y and a<b)
        end)
    end
    rect(47,350,825,1,border,"BORDER")
    local first=page("quickPlayers",#names,3,758,354)
    label(47,356,200,21,"PLAYER",12,lilac)
    for i,key in ipairs({"EARNED","PLACED"}) do label(430+(i-1)*100,356,90,21,key,12,lilac,"RIGHT") end
    -- Looks like the other headings; clicking sorts by unused tickets.
    label(630,356,90,21,G.sortUnused and "LEFT v" or "LEFT",12,lilac,"RIGHT")
    button(630,352,90,27,"",function()
        G.sortUnused=not G.sortUnused; G.offsets.quickPlayers=1; G.render()
    end,"hit")
    for i=1,3 do
        local name=names[first+i]
        if name then
            local y=380+(i-1)*34
            local left,earned,used=G.balance(r,name)
            rect(47,y,825,32,name==G.person and "393359" or surface,"BORDER")
            if name==G.person then rect(47,y,3,32,lilac,"ARTWORK") end
            label(56,y,360,32,G.short(name),13)
            for j,n in ipairs({earned,used,left}) do label(430+(j-1)*100,y,90,32,n,14,j==3 and gold or white,"RIGHT") end
            button(47,y,825,32,"",function()
                G.search.term,G.search.exact="",nil
                G.person,G.offsets.allocations=name,1
                for j,n in ipairs(G.names(r)) do if n==name then G.offsets.people=math.ceil(j/9); break end end
                tab("Ledger")
            end,"hit")
        end
    end
    if donors==0 then label(47,390,825,40,"No entries yet. Record the first player's items above. Tickets are calculated for you.",14,muted,"CENTER",true) end
    return spent,available
end

function G.openEntriesButton(r,x,y,w)
    confirm("draft","Start raffle",x,y,w,function()
        if not G.guild() then return G.notice("Reconnect to your guild to continue.") end
        if unfinished(r) then return G.render() end
        local ok,err = G.activate(r)
        if not ok then return G.notice(err) end
        G.form,G.page,G.index,G.offsets,G.sub,G.aux = {},"Organize",1,{},nil,{}
        G.db.forms[G.key(r)]=G.form
        G.changed(r,"Entries open. Choose Announce for a guild chat invitation.")
    end)
end

-- Keep phase changes separate from credit entry and outline their effect inline.
local function hostActions(r,spent,unsavedCredit,available)
    local draft = r.phase=="draft"
    rect(26,501,868,76,panel)
    local hint, color = "",muted
    if draft then
        local unsavedPrize = prizeChanged(r)
        if G.confirm=="discard" then
            hint,color="Discard this draft and all its prizes and credits?",coral
        elseif G.form.rulesDraft then
            hint,color="Save or reset your changes in Setup before starting.",gold
        elseif unsavedPrize then
            hint,color="Finish your edits in Prizes before starting.",gold
        elseif unsavedCredit then
            hint,color="Save or clear the entry form before starting.",gold
        elseif #r.bundles==0 then
            hint="Add at least one prize before starting the raffle."
        elseif r.startAt and G.confirm~="draft" then
            hint="Scheduled to open in "..math.max(0,math.ceil((r.startAt-GetServerTime())/60)).." min. Stay online or open now."
        else
            hint=G.confirm=="draft" and "Start now and share with the guild? Prizes and rates will be fixed." or "Starting shares prizes and rates with the guild. Check them first."
        end
        confirm("discard","Discard draft",47,522,147,function() G.discardDraft(r) end,"quiet")
        if G.confirm=="discard" then
            -- Keep the go-live action out of reach while a discard is pending.
        elseif G.form.rulesDraft or #r.bundles==0 or unsavedPrize or unsavedCredit then
            button(673,522,198,34,"Start raffle",nil)
        else
            G.openEntriesButton(r,673,522,198)
        end
    else
        if spent==0 then
            hint=r.paused and "No tickets placed. Resume entries to let players enter." or
                "Announce the raffle, record items here, then let players place tickets."
        elseif available==0 then
            hint="All tickets placed. Close entries to review and lock them."
        else
            hint=G.countLabel(available,"unused ticket")..". Review entries before closing."
        end
        if unsavedCredit then hint,color="Save or clear the unfinished entry before locking.",gold end
        if G.form.reduceFor and r.people[G.form.reduceFor] then
            button(47,522,147,34,"Adjust entries",function()
                if not G.accepting(r) and not G.canReduce(r,G.form.reduceFor) then return G.notice("Check the player record before correcting it.") end
                G.proxy=G.form.reduceFor~=G.me and G.form.reduceFor or nil
                tab("Tickets")
            end,"active")
            hint,color="Free tickets before reducing the player's credit.",gold
        else
            button(47,522,147,34,r.paused and "Resume" or "Pause",function() G.togglePause(r) end,"active")
        end
        button(673,522,198,34,"Close entries",spent>0 and not unsavedCredit and function()
            if unfinished(r) then return end
            G.tool("Review")
            G.confirm="lock"
            G.render()
        end or nil,"gold")
    end
    label(212,509,442,60,hint,14,color,"LEFT",true)
end

local function prizeSetup(r)
    if G.form.picking then
        rect(26,193,868,384,panel)
        return editor(r)
    end
    rect(26,193,868,296,panel)
    prizeList(r)
    hostActions(r,nil,creditChanged(r))
end

-- Session-only state, never part of a saved draft or a published board.
local picker
local function memberField(r)
    local f=G.form
    local raw=f.player or ""
    local edit=field(47,288,340,"player","",90)
    if not picker or picker.form~=f or picker.raw~=raw or picker.guild~=G.guildID then
        local hits,complete=G.guildSuggestions(raw)
        picker={form=f,raw=raw,guild=G.guildID,hits=hits,complete=complete}
        G.offsets.members=1
    end
    local state=picker
    local hits=state.hits
    local exact=G.identity(raw)
    if not G.regional and not raw:find("-",1,true) and #hits>1 then exact=nil end
    local verified=false
    for _,name in ipairs(hits) do if name==exact then verified=true; break end end
    edit.afterEdit=function()
        picker=nil
        f.reduceFor,f.targetPlaced=nil,nil
        G.notice("")
        G.render()
    end
    local function manual()
        state.manual=true
        edit:ClearFocus()
        G.render()
    end
    local function choose(name)
        if picker~=state or G.form~=f or G.board()~=r then return end
        if G.guildMemberPresent(name) then
            f.player=name
            edit:ClearFocus()
            picker=nil
            G.notice("")
            G.render()
            return
        end
        picker=nil
        G.notice("Guild roster changed. Check the name again.")
        G.render()
    end
    local show=#hits>0 and not verified and not state.manual
    local text=verified and "Character  /  Guild member" or show and "Character  /  Choose a guild member" or
        G.clean(raw)=="" and "Character  /  Type to search your guild" or
        state.manual and "Character  /  Manual entry" or
        state.complete and "Character  /  No guild match" or "Character  /  Roster unavailable"
    label(47,266,340,20,text,12,verified and mint or show and lilac or G.clean(raw)=="" and muted or gold)
    if show then
        edit.dismissNames=manual
        edit.chooseName=function()
            if #hits==1 and state.complete then return choose(hits[1]) end
            G.notice("Select the full name from the list.")
        end
        local offset=page("members",#hits,3,400,330)
        label(47,330,180,24,#hits..(#hits==1 and " match" or " matches"),13,lilac)
        button(264,330,123,24,"Manual entry",manual,"quiet")
        for j=1,3 do
            local member=hits[offset+j]
            if member then
                button(47,360+(j-1)*35,340,32,member,function() choose(member) end,"active")
            end
        end
        return true
    end
    return false,verified and exact
end

local function organizer(r)
    if r.offer or r.awaiting then return G.transferPanel(r) end
    if r.phase == "cancelled" then
        rect(26,193,868,384,panel)
        label(48,267,824,36,"Raffle closed",21,white,"CENTER")
        label(48,318,824,55,"Entries are still available for review.",16,muted,"CENTER")
        button(260,396,190,36,"View players",function() tab("Ledger") end)
        button(470,396,190,36,"New raffle",function() G.go(nil,"Create") end,"gold")
        return
    end
    if r.phase=="locked" or r.phase=="done" then return G.results(r) end
    local draft = r.phase=="draft"
    rect(26,193,868,296,panel)
    local spent,available,donors=entryStats(r)
    -- Header: what's recorded so far and where to see more.
    label(47,203,90,28,"Entries",18)
    label(140,206,420,24,G.countLabel(donors,"player").."  •  "..spent.." placed  •  "..available.." left",13,gold)
    if donors>0 then button(r.phase~="draft" and 612 or 744,203,128,28,"View players",function() tab("Ledger") end,"active") end
    if r.phase~="draft" then button(748,203,124,28,"Review entries",function() G.tool("Review") end) end
    -- Record or correct an entry.
    label(47,240,160,22,G.form.donor and "Correct totals" or "Record an entry",14,lilac)
    G.donationPanel(r)
    button(806,287,66,32,"Clear",function()
        G.form.reduceFor,G.form.targetPlaced=nil,nil
        G.form.player,G.form.donated,G.form.extra,G.form.donor = "","0","0",nil
        G.confirm = nil
        G.render()
        G.notice("Form cleared. Saved entries are unchanged.")
    end)
    local unsavedCredit=creditChanged(r)
    local picking,member=memberField(r)
    if picking then
        hostActions(r,spent,unsavedCredit,available)
        return
    end
    local preview=label(47,324,825,22,"",12,mint)
    local function updateCredit(changed)
        if changed and G.form.reduceFor then
            G.form.reduceFor,G.form.targetPlaced=nil,nil
            G.render()
            return
        end
        if creditChanged(r)~=unsavedCredit then G.render(); return end
        local f=G.form
        local resolved,name=G.resolveEntry(r,f.player,f.donor)
        if not resolved then preview:SetText(G.clean(f.player)~="" and name or ""); return end
        local p=r.people[name]
        local i=f.material or 0
        local m=i==0 and r or (r.rules or {})[i]
        local old=p and (i==0 and p.donated or (p.materials or {})[i] or 0) or 0
        local n,extra=G.number(f.donated,10000000),G.number(f.extra)
        if not name or not n or not extra or not m then preview:SetText(""); return end
        local qty=f.donor and n or old+n
        local _,earned=G.balance(r,name)
        local after=earned+math.floor(qty/m.rate)-math.floor(old/m.rate)+extra-(f.donor and p and p.extra or 0)
        local link=name~=resolved and ("Link "..G.short(name).." • ") or ""
        local spare=qty%m.rate>0 and ("  •  "..qty%m.rate.." left over toward the next ticket") or ""
        if old==0 and earned==0 then
            preview:SetText(link..G.countLabel(qty,"item").." = "..G.countLabel(after,"ticket")..spare)
        else
            preview:SetText(link.."Items "..old.." to "..qty.."  •  tickets "..earned.." to "..after..spare)
        end
    end
    local function editedCredit() updateCredit(true) end
    label(400,266,130,20,G.form.donor and "Total units" or "Quantity received",12,muted)
    label(540,266,125,20,G.form.donor and "Total extra" or "Extra tickets",12,muted)
    field(400,288,130,"donated","0",8,true).afterEdit=editedCredit
    field(540,288,120,"extra","0",6,true).afterEdit=editedCredit
    updateCredit()
    button(670,287,128,32,G.form.donor and "Save correction" or "Add entry",function()
        if member and not G.guildMemberPresent(member) then
            picker=nil
            G.render()
            return G.notice("Guild match changed. Check the name before saving.")
        end
        G.donateUI(r)
    end,"gold")
    if draft and r.inherited then
        label(47,390,825,40,"Transferred raffle. Prizes and rules are fixed to keep existing entries. Check them, then Start raffle to resume.",14,muted,"CENTER",true)
    else
        entryOverview(r)
    end
    hostActions(r,spent,unsavedCredit,available)
end

local function hideUnused()
    for kind,pool in pairs(pools) do
        for i=(used[kind] or 0)+1,#pool do
            if pool[i]==itemBox then
                itemBox:SetScript("OnReceiveDrag",nil)
                itemBox:SetScript("OnMouseDown",nil)
                itemBox=nil
            end
            pool[i]:Hide()
        end
    end
end

local function drawPage()
    local r = G.board()
    if r then
        if G.page=="PrizeSetup" and r.phase~="draft" then G.page="Organize" end
        boardHeader(r)
        if G.page=="Tools" or G.page=="Results" or G.page=="Tickets" then G.desk(r)
        elseif G.page=="Ledger" then ledger(r)
        elseif G.page=="PrizeSetup" and G.host(r) and r.phase=="draft" and not r.inherited and G.editable(r) then prizeSetup(r)
        elseif (G.page=="Organize" or G.page=="PrizeSetup") and G.host(r) then organizer(r)
        else
            bundles(r)
            if r.phase=="draft" and not r.inherited and r.bundles[G.index] and not G.inspect then
                button(745,533,124,30,"Edit",function()
                    if pendingBundle(r) then return G.notice("Resume your unfinished prize in Prizes and save or cancel it first.") end
                    G.page = "PrizeSetup"
                    resetBundle(G.index,r.bundles[G.index])
                    G.notice("")
                    G.render()
                end)
            end
        end
    elseif G.page=="Settings" or G.page=="Guide" then G.helpPage()
    elseif G.page=="Create" then create()
    else lobby() end
    G.updateFooter(r)
    G.feedback:SetText(G.message or "")
end

function G.updateFooter(r)
    local hint = "Drag the header to move Guild Raffles. Use /guildraffles to reopen it."
    if r and G.host(r) and r.phase=="draft" then
        hint="Private draft    /    1. Set ticket rates    2. Add prizes    3. Start raffle    4. Announce the raffle"
    elseif r and G.sub=="Breakdown" then
        hint="This breakdown shows the host’s confirmed totals for "..G.short(G.person).."."
    elseif r and r.phase=="open" and (G.page=="Tickets" or G.page=="Bundles") then
        hint=G.nextStep(r)
    elseif r and G.host(r) and r.phase=="open" then
        hint="Steps:   Announce    >    Record entries    >    Close entries    >    Draw winners (a Results tab appears)"
    elseif r and G.host(r) and r.phase=="locked" then
        hint="Host    /    Draw in Results. Guild Raffles syncs results automatically. Guild chat announcements are manual."
    elseif r and G.page=="Ledger" then
        local starred=false
        for _,p in pairs(r.people) do for _,flag in pairs(p.proxy or {}) do if flag then starred=true end end end
        hint="Entries show confirmed totals from the host."..(starred and "    * Placed by the host" or "")
    elseif r and r.phase=="locked" then hint="Entries are closed. Winners appear in Results as the host draws."
    elseif r and r.phase=="done" then hint="Raffle complete. Results shows every winner and delivery." end
    G.footer:SetText(hint)
    G.footer:SetTextColor(rgb(hint:find("^Next:") and gold or muted))
end

-- One plain sentence telling a player what to do next on an open board.
function G.nextStep(r)
    if G.proxy then return "Placing for "..G.short(G.proxy).." • Choose Save tickets to apply edits.    * Placed by the host" end
    if not G.accepting(r) then return "Paused • You can review confirmed tickets while placement is paused." end
    if G.unverified[G.key(r)] then return "Next: refresh entries and check confirmed totals before saving again." end
    if G.pendingByKey[G.key(r)] then return "Waiting for host confirmation. Only confirmed tickets count." end
    local _,earned=G.balance(r,G.me)
    if earned==0 then
        if G.host(r) then return "Next: record your own entry in Entries to earn tickets." end
        if r.demo then return "Practice only. No tickets for you in this raffle. Browse prizes or try Winter Cloth Drive." end
        return "Next: "..G.handInText(r)..". If you already turned in items, check Entries."
    end
    local _,left,changes=G.plan(r,G.me)
    if not left then return "Next: enter a whole number for each prize before saving." end
    if left<0 then return "Next: remove "..G.countLabel(-left,"ticket").." before saving." end
    if changes>0 then
        local balance=left==0 and "All tickets allocated" or G.countLabel(left,"ticket").." to place"
        return "Next: "..balance.." • Unsaved changes. Choose Save tickets to submit."
    end
    if left>0 and G.page=="Bundles" then return "Next: set tickets for this prize and choose Save tickets, or use My tickets to split "..G.countLabel(left,"ticket").."." end
    local starred=""
    for _,flag in pairs(r.people[G.me].proxy or {}) do if flag then starred="    * Placed for you by the host" end end
    if left>0 then return "Next: place your "..G.countLabel(left,"ticket").." and choose Save tickets."..starred end
    return "All your tickets are placed. You can move them until entries close."..starred
end

-- "3 players • 140 unused tickets" for the host's view of an open raffle.
function G.hostSummary(r)
    local players,unused=0,0
    for name in pairs(r.people) do
        players=players+1
        unused=unused+(G.balance(r,name))
    end
    return G.countLabel(players,"player").."  •  "..G.countLabel(unused,"unused ticket")
end

local previousPage, previousBoard
function G.render()
    if not win or not win:IsShown() then return end
    local scale=win:GetScale()
    local expanded=scale>=1.15
    if expanded~=G.expanded and G.index and G.offsets then G.offsets.bundles=math.ceil(G.index/(expanded and 8 or 6)) end
    G.expanded,G.compact=expanded,scale<.90
    used = {}
    -- Retire the old screen before a new form can fail. On same-screen
    -- updates keep active edit boxes visible to preserve keyboard focus.
    if previousPage ~= G.page or previousBoard ~= G.current then
        picker=nil
        hideUnused()
        G.footer:SetText("")
        previousPage,previousBoard = G.page,G.current
    end
    local ok,err = pcall(drawPage)
    if not ok then used = {} end
    hideUnused()
    if not ok then
        G.feedback:SetText("Guild Raffles  /  " .. tostring(err))
        error(err,0)
    end
end

function G.visible()
    return win and win:IsShown()
end

-- The panels share a fixed coordinate system. Scale the entire window so
-- text, item icons and click targets stay aligned at every size.
local function fitScale(requested)
    local limit=math.min((UIParent:GetWidth()-24)/W,(UIParent:GetHeight()-24)/H)
    return math.max(.01,math.min(limit,math.max(.75,tonumber(requested) or 1)))
end

local function setupResize()
    local grip=CreateFrame("Button","GuildRafflesResizeGrip",win)
    grip:SetSize(30,30)
    grip:SetPoint("BOTTOMRIGHT")
    grip:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
    grip:GetHighlightTexture():SetVertexColor(1,1,1,.12)
    for row=0,2 do
        for col=0,2-row do
            local dot=grip:CreateTexture(nil,"ARTWORK")
            dot:SetSize(4,4)
            dot:SetPoint("BOTTOMRIGHT",-5-col*6,5+row*6)
            dot:SetColorTexture(rgb(lilac))
        end
    end
    local function stop() grip:SetScript("OnUpdate",nil) end
    grip:RegisterForDrag("LeftButton")
    grip:RegisterForClicks("RightButtonUp")
    grip:SetScript("OnDragStart",function()
        GameTooltip:Hide()
        local x,y=GetCursorPosition()
        local scale=win:GetScale()
        local parentScale=UIParent:GetEffectiveScale()
        local left,top=win:GetLeft()*scale,win:GetTop()*scale
        grip:SetScript("OnUpdate",function()
            local cx,cy=GetCursorPosition()
            local dx,dy=(cx-x)/W,(y-cy)/H
            local delta=math.abs(dx)>math.abs(dy) and dx or dy
            local size=fitScale(scale+delta/parentScale)
            if size==win:GetScale() then return end
            G.prefs.windowScale=size
            win:SetScale(size)
            if (size<.90)~=G.compact or (size>=1.15)~=G.expanded then G.render() end
            win:ClearAllPoints()
            win:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left/size,top/size)
        end)
    end)
    grip:SetScript("OnDragStop",stop)
    grip:SetScript("OnHide",stop)
    grip:SetScript("OnClick",function()
        stop()
        G.prefs.windowScale=nil
        win:SetScale(fitScale(1))
        G.render()
        win:ClearAllPoints()
        win:SetPoint("CENTER")
    end)
    grip:SetScript("OnEnter",function(self)
        if self:GetScript("OnUpdate") then return end
        GameTooltip:SetOwner(self,"ANCHOR_LEFT")
        GameTooltip:SetText("Drag to resize",rgb(gold))
        GameTooltip:AddLine("Right-click to reset size and center the window.",rgb(white))
        GameTooltip:Show()
    end)
    grip:SetScript("OnLeave",function() GameTooltip:Hide() end)
    win:RegisterEvent("UI_SCALE_CHANGED")
    win:RegisterEvent("DISPLAY_SIZE_CHANGED")
    win:SetScript("OnEvent",function()
        stop()
        win:SetScale(fitScale(G.prefs.windowScale))
        G.render()
    end)
end

function G.show()
    if not win then
        win = CreateFrame("Frame","GuildRafflesWindow",UIParent)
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
        emblem:SetTexture("Interface\\AddOns\\GuildRaffles\\GuildRaffles")
        emblem:SetTexCoord(.07,.93,.07,.93)
        local title = head:CreateFontString(nil,"OVERLAY")
        title:SetPoint("LEFT",70,0)
        font(title,22,white)
        title:SetText("|cffffcc74Guild|r Raffles")
        local feedback = head:CreateFontString(nil,"OVERLAY")
        feedback:SetPoint("LEFT",264,0)
        feedback:SetSize(595,51)
        font(feedback,14,gold,"RIGHT")
        feedback:SetWordWrap(true)
        G.feedback=feedback
        local close = CreateFrame("Button",nil,head,"UIPanelCloseButton")
        close:SetPoint("RIGHT",-13,0)
        close:SetScript("OnClick",function() win:Hide() end)
        local footer = win:CreateFontString(nil,"OVERLAY")
        footer:SetPoint("BOTTOMLEFT",26,9)
        footer:SetSize(858,23)
        font(footer,13,muted)
        G.footer = footer
        content = CreateFrame("Frame",nil,win)
        content:SetAllPoints(win)
        content:EnableMouse(false)
        setupResize()
        if ChatFrameUtil and ChatFrameUtil.InsertLink then
            hooksecurefunc(ChatFrameUtil,"InsertLink",function(link)
                -- A focused field that takes item links, such as a material name.
                for _,box in ipairs(G.linkTargets or {}) do
                    if box.onLink and box:IsVisible() and box:HasFocus() and type(link)=="string" then
                        return box.onLink(link)
                    end
                end
                if not itemBox or not itemBox:IsVisible() or not itemBox:HasFocus()
                    or not G.form.picking or G.page~="PrizeSetup" or type(link)~="string" then return end
                local id = linkID(link)
                if id then addItem(id) end
            end)
        end
        table.insert(UISpecialFrames,"GuildRafflesWindow")
    end
    win:SetScale(fitScale(G.prefs.windowScale))
    win:Show()
end

function G.setupMinimap(open)
    if not Minimap or G.minimapButton then return end
    -- Character preferences stay separate from the guild ledgers in slot 2.
    GuildRafflesDB[1] = GuildRafflesDB[1] or {}
    local settings = GuildRafflesDB[1]
    local button = CreateFrame("Button","GuildRafflesMinimapButton",Minimap)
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
    gift:SetTexture("Interface\\AddOns\\GuildRaffles\\GuildRaffles")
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
        GameTooltip:SetText("Guild Raffles",rgb(gold))
        local r = G.board()
        if r and G.guild() then
            GameTooltip:AddLine(r.title,rgb(white))
            if r.phase=="open" then
                local left,_,placed = G.balance(r,G.actor(r))
                GameTooltip:AddLine(left.." tickets left  /  "..placed.." placed",rgb(mint))
            else GameTooltip:AddLine(G.phases[r.phase],rgb(mint)) end
        end
        GameTooltip:AddLine("Left-click to open or close Guild Raffles",rgb(white))
        GameTooltip:AddLine("Right-click for the raffle list",rgb(white))
        GameTooltip:AddLine("Drag to move around the minimap",rgb(muted))
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    button:SetScript("OnClick",function(_,mouse)
        GameTooltip:Hide()
        if mouse=="RightButton" then
            if G.page=="Create" then
                G.show()
                G.render()
                G.notice("Choose Raffles to leave this form.")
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

G.ui={rgb=rgb,styleButton=styleButton,odds=odds,prizeIcon=prizeIcon,button=button,label=label,field=field,page=page,rect=rect,confirm=confirm,tab=tab,
    showBundle=showBundle,prizeChanged=prizeChanged,creditChanged=creditChanged,
    itemInfo=itemInfo,addItem=addItem,resetBundle=resetBundle}
