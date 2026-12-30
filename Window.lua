local _, G = ...
-- Logical page coordinates run from x26 to 894 and y59 to 584.
-- Leather trim and the index tabs live outside that grid.
local W,H,inset=1024,640,24
local win, content
local artRoot="Interface\\AddOns\\GuildRaffles\\assets\\"
local fold
local function spread(x) fold=x or 460 end
local ink,panel,surface,border="fff1ce","f4d99e","e6bd76","c9a06b"
local white,muted,gold,mint,lilac="422918","705034","8f321f","285639","794120"
local coral="9c2114"
-- Native tooltips and bag slots keep the client's dark background.
local tip={gold="ffd278",white="fff6db",mint="8ef4c3",muted="c7bba8"}
local theme = {ink=ink,panel=panel,surface=surface,border=border,
    white=white,muted=muted,gold=gold,mint=mint,lilac=lilac,coral=coral}
local categoryColor = { "306443", "803458", "824812", "445274" }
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
    if G.compact and size==13 then size=14 end
    -- Keep the client font for headings and its chat typeface for controls.
    local face=size<=16 and ChatFontNormal and ChatFontNormal.GetFont and ChatFontNormal:GetFont()
    f:SetFont(face or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size)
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
local function atlas(texture,x,y,w,h)
    texture:SetTexture(artRoot.."BookTools")
    texture:SetTexCoord((x+.5)/512,(x+w-.5)/512,(y+.5)/256,(y+h-.5)/256)
end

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
    if color==panel then return end -- leave the grain and binding visible
    layer = layer or "BACKGROUND"
    local t = take(layer,function() return content:CreateTexture(nil,layer) end)
    place(t,x,y,w,h)
    t:SetColorTexture(rgb(color))
    t:SetAlpha(color==surface and .42 or 1)
end
local function label(x,y,w,h,text,size,color,align,wrap)
    local f = take("text", function() return content:CreateFontString(nil,"OVERLAY") end)
    place(f,x,y,w,h)
    font(f,size or 13,color or white,align)
    f:SetWordWrap(wrap or false)
    f:SetText(text)
    return f
end
-- Measure the actual chat font at the guide's wrap width.
local measure
local function textHeight(text,width,size)
    if not measure then
        measure=content:CreateFontString(nil,"OVERLAY")
        measure:Hide()
    end
    font(measure,size,white)
    measure:SetWordWrap(true)
    measure:SetWidth(width)
    measure:SetText(text)
    return math.ceil(measure:GetStringHeight())
end

local function reportBox(x,y,w,h,text)
    local scroll=take("reportScroll",function()
        local frame=CreateFrame("ScrollFrame",nil,content,"UIPanelScrollFrameTemplate")
        local box=CreateFrame("EditBox",nil,frame)
        frame.box=box
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject("ChatFontNormal")
        box:SetTextColor(rgb(white))
        box:SetMaxLetters(0)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        box:SetScript("OnTextChanged",function(self,user)
            if user then self:SetText(self.original) end
        end)
        frame:SetScrollChild(box)
        return frame
    end)
    rect(x-1,y-1,w+2,h+2,border,"BORDER")
    rect(x,y,w,h,ink,"ARTWORK")
    place(scroll,x+10,y+8,w-42,h-16)
    local box=scroll.box
    box:SetWidth(w-44)
    if box.original~=text then
        box.original=text
        box:ClearFocus()
        box:SetText(text)
        box:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
    end
    return box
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
    local primary=style=="gold" or style=="current"
    local flat=style=="hit" or style=="nav" or style=="crumb" or style=="quiet"
    local fg=primary and ink or style=="red" and coral or (style=="crumb" or style=="active") and gold or white
    if not enabled then fg=muted end
    b.bg:SetShown(not flat)
    if not flat then
        atlas(b.bg,256,primary and enabled and 64 or 0,256,64)
        b.bg:SetAlpha(enabled and 1 or .45)
    end
    local selected=style=="selected" or style=="active"
    b.rail:SetShown(selected and enabled)
    if selected then
        b.rail:ClearAllPoints()
        b.rail:SetColorTexture(rgb(gold))
        b.rail:SetPoint("LEFT")
        b.rail:SetSize(3,b:GetHeight())
    end
    local nav=style=="nav" or style=="selected"
    b.caption:ClearAllPoints()
    if nav then
        b.caption:SetPoint("LEFT",b,"LEFT",10,0)
        b.caption:SetPoint("RIGHT",b,"RIGHT",-10,0)
    else b.caption:SetAllPoints() end
    font(b.caption,nav and 13 or 14,fg,nav and "LEFT" or "CENTER")
    b:SetEnabled(enabled)
end

local function button(x,y,w,h,text,action,style)
    local b = take("btn",function()
        local f = CreateFrame("Button",nil,content)
        f.bg = solid(f,"BACKGROUND",surface)
        f.rail = f:CreateTexture(nil,"BORDER")
        f:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        f:GetHighlightTexture():SetVertexColor(1,.76,.33,.23)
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

-- A shared left-aligned route for panels. Only ancestors are buttons.
-- Leave the remaining width to the current title, which can be user text.
local function trail(x,y,width,parents,title,size,color)
    local right=x+width
    for i,part in ipairs(parents) do
        local caption=(i==1 and "< " or "")..part[1]
        local w=part[3] or math.max(80,24+#caption*8)
        button(x,y,w,30,caption,part[2],"crumb")
        rect(x+w+11,y+6,1,18,border,"BORDER")
        x=x+w+26
    end
    return label(x,y,right-x,30,title,size or 20,color or gold)
end

local function raffleList()
    G.go(nil)
end

local function field(x,y,w,key,default,limit,numeric,tableRef)
    local data = tableRef or G.form
    local kind = numeric and "numberInput" or "textInput"
    local edit = take(kind, function()
        local f = CreateFrame("EditBox",nil,content,"BackdropTemplate")
        f:SetSize(w,32)
        f:SetAutoFocus(false)
        f:SetFontObject("ChatFontNormal")
        f:SetTextColor(rgb(white))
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
        f.focusLine=f:CreateTexture(nil,"BORDER")
        f.focusLine:SetPoint("BOTTOMLEFT")
        f.focusLine:SetColorTexture(rgb(lilac))
        f.focusLine:Hide()
        f:SetScript("OnEditFocusGained",function(self)
            self.focusLine:Show()
            self:HighlightText()
        end)
        -- A click sets the caret after focus is gained. Select again on release.
        f:SetScript("OnMouseUp",function(self,button)
            if button=="LeftButton" and self.data==G.amounts then self:HighlightText() end
        end)
        f:SetScript("OnEditFocusLost",function(self) self.focusLine:Hide(); self:HighlightText(0,0) end)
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
    rect(x,y,w,32,ink,"ARTWORK")
    place(edit,x,y,w,32)
    edit.focusLine:SetSize(w,2)
    if edit.key ~= key or edit.data ~= data then edit:ClearFocus() end
    -- Drop, click and link handlers belong to one field. Boxes are recycled
    -- across pages, so every box starts without them.
    edit:SetScript("OnTabPressed",nil)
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
            elseif key=="timer" then
                G.notice("Check the opening time and timer, then confirm.")
            elseif r and r.reagents and (key:match("^credit%d+$") or key:match("^separate%d+$")) then
                local row=G.aux.mail[tonumber(key:match("%d+$"))]
                local rate=key:match("^separate") and G.aux.reviewRate or row.rate
                G.notice("Credit "..G.countLabel(row.count*rate,"ticket").." to "..row.sender.." for "..row.count.." "..row.unit.."?")
            elseif key=="creditAll" then
                G.notice(caption.." eligible material rows across all pages? Undo reverses only the last row.")
            elseif key=="changeType" then
                G.notice(G.hasWork(r) and "Save or undo unfinished edits before switching entry types." or r.reagents and
                    "Confirm to replace reagent scoring immediately with 5 Linen cloth per ticket. Save settings is not required." or
                    "Confirm to replace all rates with reagent scoring and Mail immediately. Save settings is not required.")
            elseif r and key=="discard" then
                G.notice("Discard "..r.title.." and all its prizes and credits? This cannot be undone.")
            elseif r and key=="draft" then
                local rates={r.rate.." "..r.unit}
                for _,m in ipairs(r.rules or {}) do rates[#rates+1]=m.rate.." "..m.unit end
                if r.reagents then G.notice("Open to the guild? Tickets per item: "..G.reagentRates)
                else G.notice("Open to the guild now? Per ticket • "..table.concat(rates," / ")) end
            elseif r and key=="undo" and r.undo then
                G.notice("Undo the last credit? "..r.undo.summary)
            else G.notice("Click Confirm to " .. caption:lower() .. ". Review this change first.") end
            G.render()
        end
    end,pending and "red" or style or "gold")
end

local function lobby()
    G.ui.spread()
    local guild=G.guild()
    label(38,62,285,21,"Guild raffles",14,gold)
    label(38,85,285,36,guild and G.guildName or G.guildUnavailable(),guild and 24 or 13,guild and white or muted,"LEFT",true)
    button(331,73,98,33,"Refresh",G.discover)
    local list={}
    local filter=G.clean(G.search.raffles):lower()
    for _,key in ipairs(G.db.order) do
        local b=G.db.boards[key]
        local match=(b.title.." "..b.host.." "..G.status(b)..(b.demo and " Practice" or "")):lower():find(filter,1,true)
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
    local rows=G.pastOnly and 6 or 7
    label(38,129,61,32,"Search",14,muted)
    local search=field(102,129,326,"raffles","",64,false,G.search)
    search.afterEdit=function() G.offsets.boards=1; G.aux.previewKey=nil; G.render() end
    local view=G.pastOnly and "past" or G.activeOnly and "open" or "all"
    local function filterButton(x,w,caption,key)
        button(x,169,w,30,caption,function()
            G.pastOnly,G.activeOnly=key=="past" or nil,key=="open" or nil
            G.offsets.boards,G.past,G.aux.previewKey,G.confirm=1,nil,nil,nil
            G.notice("")
            G.render()
        end,view==key and "current" or "tab")
    end
    filterButton(38,96,"All","all")
    filterButton(138,185,"Taking entries","open")
    filterButton(327,102,"Past","past")
    local offset=page("boards",#list,rows,38,545)
    button(283,539,146,36,"New raffle",function() G.go(nil,"Create") end,"gold")
    if G.pastOnly then
        button(38,489,391,34,"Ask hosts for older raffles",function()
            G.past=(G.past or 0)%30+1; G.activeOnly=nil; G.search.raffles=""; G.offsets.boards=1; G.fetchArchive(G.past)
            G.notice("Asked online hosts for older raffle #"..G.past..". Press again to go further back.")
            G.render()
        end)
    end
    if #list==0 then
        if filter~="" or G.activeOnly or G.pastOnly then
            local searching=filter~=""
            local title=searching and "No matching raffles" or G.pastOnly and "No past raffles" or "No raffles are taking entries"
            label(38,250,391,54,title,20,white,"CENTER",true)
            label(50,305,367,60,searching and ("No results for “"..G.clean(G.search.raffles).."”") or
                "Choose All to see raffles in other stages.",15,muted,"CENTER",true)
            button(147,372,174,34,searching and "Clear search" or "Show all raffles",function()
                if searching then G.search.raffles=""; search:ClearFocus()
                else G.activeOnly,G.pastOnly=nil,nil end
                G.offsets.boards,G.aux.previewKey,G.confirm=1,nil,nil
                G.notice("")
                G.render()
            end,"active")
            label(491,88,389,34,"Finding a raffle",22)
            rect(491,131,389,1,border,"BORDER")
            label(491,229,389,100,searching and "Search by raffle name, host or status. Clear search to see every raffle in this tab."
                or G.pastOnly and "Completed and cancelled raffles appear here, including archived copies."
                or "This tab shows raffles accepting tickets right now. Paused raffles appear under All.",15,muted,"CENTER",true)
            return
        end
        label(38,262,391,35,"No raffles here yet",20,white,"CENTER")
        label(50,303,367,54,"Refresh while your host is online to find their raffle.",15,muted,"CENTER",true)
        label(491,62,360,21,"Getting started",14,gold)
        label(491,88,389,34,"Your first raffle",22)
        rect(491,131,389,1,border,"BORDER")
        G.ui.seal(647,163,78)
        label(508,268,355,30,"Join a raffle",18,gold,"CENTER")
        label(508,301,355,64,"Give the host the listed materials. When your tickets appear, place them on the prizes you want.",15,white,"CENTER",true)
        label(508,402,355,30,"Host a raffle",18,gold,"CENTER")
        label(508,440,355,64,"Choose New raffle to start a private draft. Set a rate, add prizes and choose when to open entries.",15,white,"CENTER",true)
        return
    end

    -- Keep selection on the visible page as filters, incoming boards and
    -- paging change the order. A row previews the raffle without opening it.
    local key=list[offset+1]
    for i=1,rows do
        if list[offset+i] and list[offset+i]==G.aux.previewKey then key=G.aux.previewKey end
    end
    G.aux.previewKey=key
    local function summary(r)
        local host=G.host(r)
        local left,earned=G.balance(r,G.me)
        if r.phase=="open" then
            if host then return G.hostSummary(r) end
            if earned==0 then return "You have no tickets yet" end
            return left>0 and G.countLabel(left,"ticket").." to place" or "All tickets placed"
        elseif r.phase=="draft" then return "Only you can see this"
        elseif host and (r.phase=="locked" or r.phase=="done") and G.owedFor(r)>0 then
            return G.countLabel(G.owedFor(r),"prize").." to send"
        elseif host and r.phase=="done" then return "All prizes sent"
        elseif r.phase=="locked" then return "Drawing in progress"
        elseif r.phase=="done" and earned>0 then
            local wins=0
            for _,b in ipairs(r.bundles) do if b.winner==G.me then wins=wins+1 end end
            return wins>0 and ("You won "..G.countLabel(wins,"prize")) or "No wins this time"
        end
    end
    local roomy=#list<=4
    local height=roomy and (G.pastOnly and 68 or 76) or 46
    for row=1,rows do
        local choice=list[offset+row]
        if not choice then break end
        local r=G.db.boards[choice]
        local y=205+(row-1)*height
        if choice==key then
            rect(34,y,395,height-2,surface)
            rect(33,y,3,height-2,gold,"BORDER")
        end
        local size=roomy and 46 or 34
        local top=y+math.floor((height-size)/2)-1
        if r.bundles[1] then prizeIcon(42,top,size,r.bundles[1])
        else icon(42,top,size,"Interface\\Icons\\INV_Misc_Gift_02") end
        local x=roomy and 98 or 86
        local titleY=roomy and top-2 or y
        local detailY=roomy and top+25 or y+23
        label(x,titleY,323-x,23,r.title,roomy and 17 or 15,choice==key and gold or white)
        label(324,titleY,105,23,G.status(r),13,G.accepting(r) and mint or muted,"RIGHT")
        label(x,detailY,279-x,20,(r.demo and "Practice" or r.test and "Test" or G.host(r) and "You" or G.short(r.host)).." • "..G.countLabel(#r.bundles,"prize"),13,muted)
        label(280,detailY,149,20,summary(r) or "",12,muted,"RIGHT")
        rect(38,y+height-2,391,1,border,"BORDER")
        button(38,y,391,height-2,"",function()
            G.aux.previewKey,G.confirm=choice,nil
            G.notice("")
            G.render()
        end,"hit")
    end

    local r=G.db.boards[key]
    local host=G.host(r)
    label(491,62,170,21,r.demo and "Practice raffle" or r.test and "Test raffle" or "Raffle details",14,gold)
    label(667,62,192,21,G.status(r),14,G.accepting(r) and mint or gold,"RIGHT")
    label(491,88,389,55,r.title,24,white,"LEFT",true)
    rect(491,149,389,1,border,"BORDER")
    G.ui.seal(502,165,58)
    label(576,165,304,21,"Hosted by",13,muted)
    label(576,187,304,32,host and "You" or r.host,19)
    local left,earned=G.balance(r,G.me)
    local function stat(x,number,caption)
        label(x,242,129,30,tostring(number),21,gold,"CENTER")
        label(x,273,129,21,caption,13,muted,"CENTER")
    end
    rect(491,234,389,1,border,"BORDER")
    stat(491,#r.bundles,"Prizes")
    local draft=host and r.phase=="draft" and not r.inherited
    if draft then
        label(621,245,259,44,r.startAt and "Scheduled" or #r.bundles==0 and "Add a prize" or "Review setup",17,gold,"CENTER")
    else
        stat(621,earned,"My tickets")
        stat(751,left,"Unused")
    end
    rect(491,302,389,1,border,"BORDER")
    label(491,314,389,25,"Prize preview",16,gold,"CENTER")
    local shown=math.min(5,#r.bundles)
    local first=686-30*(shown+(#r.bundles>shown and 1 or 0))
    for i=1,shown do prizeIcon(first+6+60*(i-1),350,48,r.bundles[i]) end
    if shown==0 then label(491,350,389,48,"No prizes added yet",14,muted,"CENTER")
    elseif #r.bundles>shown then label(first+300,350,60,48,"+"..(#r.bundles-shown),16,muted,"CENTER") end
    label(491,411,389,26,summary(r) or G.status(r),15,gold,"CENTER")
    local detail
    if G.pastOnly then
        detail="Archive hides a raffle from All. Restore brings it back. Remove deletes only your own copy."
    elseif r.phase=="draft" then
        detail="Resume this draft to check the prizes and entry rules before sharing it with your guild."
    elseif r.phase=="open" then
        detail=(r.reagents and G.reagentRates or r.rate.." "..r.unit.." per ticket").."\n"..G.handInText(r)
    elseif r.phase=="cancelled" then detail="This raffle was cancelled."
    else detail="View the results for winning tickets and delivery status." end
    label(496,445,379,68,detail,14,muted,"CENTER",true)
    rect(491,526,389,1,border,"BORDER")
    local function open(page)
        G.listView={search=G.search.raffles,page=G.offsets.boards,key=key}
        G.go(key,page)
    end
    if G.pastOnly then
        local hidden=G.db.hidden and G.db.hidden[key]
        button(491,539,109,34,hidden and "Restore" or "Archive",function()
            G.db.hidden=G.db.hidden or {}
            G.db.hidden[key]=not hidden or nil
            G.notice(hidden and "Restored to the main list." or "Hidden locally. Find it under Past raffles.")
            G.render()
        end)
        if not host and not G.inheritedDraft(key) and not G.pendingByKey[key] then
            confirm("forget"..key,"Remove",610,539,109,function()
                if G.db.boards[key]~=r or (r.phase~="done" and r.phase~="cancelled") then return G.notice("Board changed. Review it again.") end
                for i,v in ipairs(G.db.order) do if v==key then table.remove(G.db.order,i); break end end
                G.db.boards[key],G.seen[key],G.plans[key],G.observed[key],G.unverified[key]=nil,nil,nil,nil,nil
                if G.db.hidden then G.db.hidden[key]=nil end
                G.notice("Removed this local copy. The host keeps the original.")
            end,"quiet")
        end
    else
        button(491,539,119,36,"Player ledger",function() open("Ledger") end,"crumb")
        button(615,539,126,36,host and "Host tools" or "Rules & rates",function()
            open("Tools")
            if not host then G.tool("Rules") end
        end,"crumb")
    end
    button(748,539,132,36,G.pastOnly and "Results" or draft and "Resume draft" or "View",function()
        open(G.pastOnly and "Results" or nil)
    end,"gold")
end

local function create()
    G.ui.spread()
    local reagents=G.form.reagents
    label(38,62,217,21,"Guild Raffles / Host",14,gold)
    label(38,88,391,34,"New raffle",23)
    rect(38,131,391,1,border,"BORDER")
    label(39,155,386,24,"Raffle name",14,muted)
    local name=field(39,184,388,"title","Guild raffle",58)
    label(38,246,391,26,"How players earn tickets",17,gold)
    button(38,286,190,36,"Specific materials",function()
        G.form.reagents=nil; G.notice(""); G.render()
    end,reagents and "tab" or "current")
    button(234,286,195,36,"Crafting reagents",function()
        G.form.reagents=true; G.notice(""); G.render()
    end,reagents and "current" or "tab")
    label(491,62,350,21,"Rate preview",14,gold)
    label(491,88,389,34,reagents and "Tickets per item" or "A sample donation",23)
    rect(491,131,389,1,border,"BORDER")
    if reagents then
        label(39,356,388,30,"Farmable crafting reagents",17)
        label(39,397,388,90,"Mail is the default. Change hand-in in Setup. Check guild membership and eligibility, then enter the item counts in Entries.",14,muted,"LEFT",true)
        for i,tier in ipairs(G.reagentTiers) do
            local y=145+42*(i-1)
            label(498,y,278,40,tier[1],15)
            label(784,y,87,40,tostring(tier[2]),18,gold,"RIGHT")
            rect(491,y+40,389,1,border,"BORDER")
        end
        label(491,325,389,30,"Scarce overrides item color.",14,muted,"CENTER")
    else
        label(39,351,230,25,"Entry item",14,muted)
        local item=field(39,382,232,"unit","Linen cloth",32)
        label(287,351,140,25,"Units per ticket",14,muted)
        local rate=field(287,382,140,"rate","5",6,true)
        label(39,435,388,47,"You can add more materials in Setup.",14,muted,"LEFT",true)
        local rule=label(491,162,389,74,"",19,gold,"CENTER",true)
        local example=label(504,251,363,92,"",15,white,"CENTER",true)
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
        local function advance(nextBox)
            return function(self) self:ClearFocus(); nextBox:SetFocus(); nextBox:HighlightText() end
        end
        name:SetScript("OnTabPressed",advance(item))
        item:SetScript("OnTabPressed",advance(rate))
        rate:SetScript("OnTabPressed",advance(name))
    end
    rect(491,371,389,1,border,"BORDER")
    G.ui.seal(499,409,63)
    if G.form.test then
        label(580,398,300,28,"A test raffle",18,gold)
        label(580,433,300,61,"It stays on this character. Open, credit and draw it without sending anything to the guild.",14,muted,"LEFT",true)
    else
        label(580,398,300,28,"A private draft",18,gold)
        label(580,433,300,61,"Only you can see a draft. Add prizes before you share it.",14,muted,"LEFT",true)
    end
    rect(38,526,391,1,border,"BORDER")
    rect(491,526,389,1,border,"BORDER")
    button(38,539,121,36,"< Raffles",raffleList,"crumb")
    button(491,539,190,36,G.form.test and "Test raffle: on" or "Test raffle: off",function()
        G.form.test=not G.form.test or nil; G.notice(""); G.render()
    end,G.form.test and "current" or "tab")
    button(697,539,183,36,"Create draft",function()
        G.create(G.form.title,G.form.unit,G.form.rate,reagents,G.form.test)
    end,"gold")
end

local function creditChanged(r,f)
    f = f or G.form
    local p=r.people[f.donor]
    if not p then return G.clean(f.player)~="" or G.entryAmount(r,f)~=0 or G.number(f.extra or "0")~=0 end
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

-- The rail contains only routes available to this character and raffle.
local function bookmark(index,caption,glyph,active,action)
    local b=take("bookmark",function()
        local f=CreateFrame("Button",nil,win)
        f.cover=f:CreateTexture(nil,"BACKGROUND")
        f.cover:SetAllPoints()
        f.glyph=f:CreateTexture(nil,"ARTWORK")
        f.glyph:SetSize(24,24)
        f.glyph:SetPoint("CENTER",0,10)
        f.caption=f:CreateFontString(nil,"OVERLAY")
        f.caption:SetPoint("CENTER",0,-16)
        f:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        f:GetHighlightTexture():SetVertexColor(1,.68,.29,.16)
        return f
    end)
    b:ClearAllPoints()
    b:SetPoint("RIGHT",win,"TOPLEFT",68,-60-(index-1)*74)
    b:SetSize(active and 68 or 62,68)
    atlas(b.cover,active and 128 or 0,0,128,128)
    atlas(b.glyph,192+(glyph%5)*64,128+math.floor(glyph/5)*64,64,64)
    font(b.caption,G.compact and 14 or 12,active and "fff6db" or "ffe1a9","CENTER")
    b.caption:SetWidth(b:GetWidth()-2)
    b.caption:SetWordWrap(true)
    b.caption:SetText(caption)
    b:SetScript("OnClick",action)
end

local function library()
    local current=G.page
    local function visit(page)
        if current~=page then G.go(nil,page,G.aux.helpOrigin) end
    end
    bookmark(1,"Events",0,current~="Create" and current~="Guide" and current~="Settings",raffleList)
    bookmark(2,"New",1,current=="Create",function() visit("Create") end)
    bookmark(7,"Help",6,current=="Guide",function() visit("Guide") end)
    bookmark(8,"Settings",7,current=="Settings",function() visit("Settings") end)
end

local glyphs={Setup=7,PrizeSetup=2,Bundles=2,Organize=3,Ledger=3,Tickets=4,ProxyTickets=4,Results=9,Tools=5}

local function entryPage(r)
    return G.page=="Organize" and G.host(r) and G.editable(r)
end

local function boardHeader(r)
    G.balanceLabel=nil
    local host=G.host(r)
    local _,hostEarned=G.balance(r,G.me)
    local personal=not host or G.proxy or G.page=="Tickets" or (r.phase=="open" and G.page=="Bundles" and hostEarned>0)
    bookmark(1,"< Raffles",0,false,raffleList)
    local entries=entryPage(r)
    local leftWidth=G.page=="Bundles" and 295 or 394
    local wins=r.unique and "One win each" or "Repeat wins allowed"
    local rules=wins..((G.accepting(r) or r.phase=="draft") and "   •   "..G.handInText(r) or "")
    if entries then
        -- Entry rate and player totals already appear beside the inputs.
        label(31,59,402,40,r.title,#r.title>30 and 17 or 21,white,"LEFT",true)
        label(31,99,402,30,rules,13,lilac,"LEFT",true)
    else
        label(26,62,leftWidth,20,host and "GUILD RAFFLES   /   HOST" or "HOSTED BY    "..G.short(r.host),12,gold)
        label(26,83,leftWidth,40,r.title,#r.title>30 and 18 or 22,white,"LEFT",true)
        local rate=G.rateLabel(r)
        if #(r.rules or {})>0 then rate=rate.."  +"..#r.rules.." more" end
        label(26,123,leftWidth,22,rate,14,muted)
        label(26,146,leftWidth,30,rules,13,lilac,"LEFT",true)
        if (r.reagents or #(r.rules or {})>0) and not host then
            button(26,123,leftWidth,22,"",function() G.tool("Rules") end,"hit")
        end
    end
    -- One header on every tab: status on top, your tickets (or the prize count) below.
    local available,earned=G.balance(r,G.actor(r))
    local count=#r.bundles
    local prizes=count..(count==1 and " prize" or " prizes")
    local stateColor=G.accepting(r) and mint or r.phase=="draft" and lilac or gold
    if entries then
        label(488,62,135,24,G.status(r),15,stateColor)
        if G.accepting(r) then label(626,62,264,24,G.cutoff(r),13,muted,"RIGHT") end
    else
        label(558,62,336,24,G.status(r),15,stateColor,"RIGHT")
        if G.accepting(r) then label(558,88,336,21,G.cutoff(r),13,muted,"RIGHT") end
    end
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
    if entries then
        if r.phase=="draft" then label(488,92,401,30,sub,14,color,"RIGHT") end
    else
        local subLabel=label(558,110,336,24,sub,15,color,"RIGHT")
        if r.phase=="open" and earned>0 and not G.proxy then G.balanceLabel=subLabel end
    end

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
        if G.sub=="Setup" or (G.sub and G.toolOrigin=="Setup") then active="Setup"
        elseif draft and (G.sub=="Prizes" or G.sub=="BagSearch") then active="PrizeSetup"
        elseif G.sub and G.toolOrigin=="Tickets" then active=G.proxy and "ProxyTickets" or "Tickets"
        elseif G.sub and (G.toolOrigin=="Organize" or G.toolOrigin=="Ledger") then
            active=managing and "Organize" or (G.toolOrigin=="Ledger" and "Ledger" or "Results")
        elseif G.sub and G.toolOrigin then active=G.toolOrigin end
    end
    for i,entry in ipairs(tabs) do
        local id=entry[1]
        bookmark(i+1,entry[2],glyphs[id],active==id,function()
            if id=="Setup" then
                if G.sub~="Setup" then G.tool("Setup") end
            elseif id=="ProxyTickets" then tab("Tickets")
            elseif id=="Tickets" then G.proxy=nil; tab("Tickets")
            elseif id=="Bundles" then G.returnPage=nil; G.compactList=G.compact; tab(id)
            else tab(id) end
        end)
    end
    bookmark(8,"Help",6,false,function() G.openHelp("Guide") end)
    local actionY=entries and 92 or 143
    if host and not G.proxy and r.phase=="open" and not r.offer and not r.awaiting then
        button(entries and 488 or 584,actionY,108,32,"Announce",function() G.tool("Announce") end,"active")
    end
    if r.phase=="draft" then
        label(entries and 628 or 710,entries and 62 or 143,entries and 262 or 184,entries and 24 or 32,prizes,13,lilac,"RIGHT")
    else
        local status=""
        if r.host~=G.me and (not G.seen[G.current] or GetTime()-G.seen[G.current]>65) then status="Saved copy" end
        if G.unverified[G.key(r)] then status="Unconfirmed" end
        if r.demo then label(696,actionY+1,104,30,"Practice raffle",13,gold,"RIGHT")
        elseif r.test then label(696,actionY+1,104,30,"Test raffle",13,gold,"RIGHT")
        else label(699,actionY+1,101,30,status,12,muted,"RIGHT") end
        button(804,actionY,90,32,host and "Sync" or "Refresh",function()
            if r.test then G.notice("Test raffle. Nothing is sent to the guild.")
            elseif r.host == G.me then G.publish(r); G.notice("Sync updates Guild Raffles users. It does not post in guild chat.")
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

local function needsReview(changes,current,confirmed)
    return changes and changes>(current~=confirmed and 1 or 0)
end

local function bidControls(r,total)
    local name=G.actor(r)
    local person=r.people[name]
    local stalled=G.unverified[G.key(r)]
    local waiting=G.pendingByKey[G.key(r)]
    if stalled or waiting or not G.accepting(r) or not person or select(2,G.balance(r,name))==0 then
        local needed=r.rate-(person and person.donated or 0)
        local msg,caption,action=needed.." "..r.unit.." needed for your first ticket. "..G.handInText(r)..".","How to earn",function() tab("Tickets") end
        if r.reagents then msg="Farmable crafting reagents earn tickets. "..G.handInText(r).."." end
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
        else text="Confirmed "..odds(allocated,total).."   /   Preview "..odds(n,total-allocated+n) end
        preview:SetText(text)
        local _,remaining,changes=G.plan(r,name)
        local review=needsReview(changes,n,allocated)
        submit.caption:SetText(review and ("Review "..G.countLabel(changes,"change")) or "Save tickets")
        styleButton(minus,nil,n~=nil and n>0)
        styleButton(plus,nil,n~=nil and n<max)
        styleButton(rest,nil,n~=max)
        styleButton(clear,nil,n~=0)
        styleButton(submit,remaining and remaining>=0 and "gold" or nil,changes~=0)
        G.previewBalance(r,name,remaining,changes)
    end
    box.afterEdit=function() G.editPlan(); update() end
    local function set(n)
        G.editPlan()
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
        local values,remaining,changes=G.plan(r,name)
        if not values then return G.notice("Enter a whole number in each ticket field.",nil,true) end
        if needsReview(changes,values[G.index],allocated) then
            tab("Tickets")
            return G.notice("Review the + and - amounts next to your new totals, then choose Save tickets.",nil,true)
        end
        if remaining<0 then return tab("Tickets") end
        G.savePlan(r,name,seq)
    end
    submit=button(716,353,156,34,"Save tickets",save,"gold")
    update()
end

local quality = { [0]=muted, [1]=white, [2]="285a33", [3]="174f85", [4]="6e347d", [5]="964214" }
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
    local function back()
        if draft then tab("PrizeSetup")
        else G.inspect=nil; G.render() end
    end
    trail(373,204,499,{{draft and "Prizes" or "Prize",back}},b.title,18,white)
    label(373,238,493,20,#b.items>0 and "Click to inspect an item. Shift-click to link it in chat." or "Prize description",13,muted)
    local offset = page(draft and "preview"..G.index or "prizes",#b.items,6,draft and 602 or 759,540)
    for i=1,6 do
        local item = b.items[offset+i]
        if item then itemRow(374,263+(i-1)*30,493,item,24) end
    end
    local top=263+math.min(6,#b.items)*30
    if #b.items>0 and G.clean(b.contents)~="" then rect(374,top,493,1,border,"BORDER") end
    local notes=label(374,top+5,491,525-top,b.contents,13,white,"LEFT",true)
    notes:SetJustifyV("TOP")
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
        end
        return
    end
    if not r.bundles[G.index] then G.index,G.offsets.bundles=1,1 end
    if G.compact and G.compactList and r.phase~="draft" then
        local first=page("bundles",#r.bundles,6,760,187)
        label(26,187,666,26,r.phase=="open" and "Choose a prize to see items and place tickets" or "Choose a prize to see its entries",16,lilac)
        for i=1,6 do
            local k=first+i
            local b=r.bundles[k]
            if b then
                local y=220+(i-1)*59
                local _,total=G.entries(r,k)
                local me=r.people[G.actor(r)]
                rect(26,y,868,54,panel)
                prizeIcon(39,y+7,39,b)
                label(92,y+4,442,25,b.title,17)
                label(92,y+29,442,20,G.types[b.category],13,categoryColor[b.category])
                label(536,y,333,54,(me and me.bids[k] or 0).." placed   /   "..total.." eligible   ›",15,white,"RIGHT")
                button(26,y,868,54,"",function() showBundle(k) end,"hit")
            end
        end
        return
    end
    spread(341)
    local count=G.expanded and 8 or 6
    local start = (not G.compact or r.phase=="draft") and page("bundles",#r.bundles,count,206,187) or 0
    if G.returnPage then
        button(26,185,168,28,"< "..({Tickets="My tickets",Ledger="Entries",Results="Results"})[G.returnPage],function() tab(G.returnPage) end,"active")
    else label(26,187,165,24,r.phase=="draft" and "Preview prizes" or "Prizes",15,white) end
    if G.compact and r.phase~="draft" then
        local b=r.bundles[G.index]
        rect(26,219,305,359,panel)
        button(42,234,273,34,"< All prizes",function() G.compactList=true; G.render() end,"active")
        prizeIcon(146,292,64,b)
        label(42,370,273,78,b.title,19,white,"CENTER",true)
        label(42,451,273,28,"Prize "..G.index.." of "..#r.bundles,14,muted,"CENTER")
        button(42,516,131,36,"Previous",G.index>1 and function() showBundle(G.index-1) end or nil)
        button(184,516,131,36,"Next",G.index<#r.bundles and function() showBundle(G.index+1) end or nil)
    end
    for row = 1,G.compact and r.phase~="draft" and 0 or count do
        local i = start+row
        local b = r.bundles[i]
        if b then
            local height=G.expanded and 45 or 60
            local y = 219+(row-1)*height
            local active = G.index == i
            rect(26,y,305,height-3,active and surface or panel)
            if active then rect(26,y,3,height-3,gold,"BORDER") end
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
            local detail=r.phase=="draft" and (#b.items==0 and "Notes only" or #b.items==1 and ("×"..b.items[1].qty) or #b.items.." items")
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
    -- Only offer the full view when something is hidden here: more than four
    -- items, notes beside items, or notes too long for the space below.
    local notes=G.clean(b.contents or "")~=""
    local caption=#b.items>4 and ("All items (" .. #b.items .. ")") or (#b.items>0 and notes and "Items & notes")
        or (#b.items==0 and #b.contents>140 and "Prize details")
    label(443,226,caption and 283 or 428,35,b.title,18,white,"LEFT",true)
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
    rect(351,318,543,80,surface)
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
            button(593,405,156,24,(b.roll and "Odds at draw  " or G.proxy and "Their chance  " or "Your chance  ")..odds(entry.count,total),function()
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
    label(377,435,190,18,starred and "Player   (* placed by host)" or "Player",13,muted)
    label(574,435,70,18,"Tickets",13,muted,"RIGHT")
    label(648,435,112,18,"Range",13,muted,"RIGHT")
    label(767,435,104,18,"Chance",13,muted,"RIGHT")
    rect(377,455,494,1,border,"BORDER")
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
    f.reagentCounts,f.byPoints=nil,nil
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
    spread(533)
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
    rect(26,193,497,384,panel)
    local offset=page("people",#names,9,399,209)
    label(38,205,38,32,"Find",14,muted)
    local filter=field(81,205,152,"term","",60,false,G.search)
    filter.afterEdit=function() G.search.exact=nil; G.offsets.people=1; G.offsets.allocations=1; G.person=nil; G.render() end
    button(241,205,61,32,"Clear",function() G.search.term=""; G.search.exact=nil; G.person=nil; G.offsets.people=1;G.render() end,"quiet")
    button(310,205,80,32,"Find me",function()
        if not ownPage then return G.checkLedger(actor) end
        G.search.term,G.search.exact="",nil
        G.person,G.offsets.people,G.offsets.allocations=actor,ownPage,1
        G.render()
    end,"active")
    local headings = { "Player", "Earned", "Placed", "Unused" }
    local cols = { {38,213}, {254,86}, {346,85}, {437,73} }
    for i,col in ipairs(cols) do
        label(col[1],241,col[2],26,headings[i],13,muted,i==1 and "LEFT" or "RIGHT")
    end
    for i = 1,9 do
        local name = names[i+offset]
        if name then
            local y = 269+(i-1)*33
            local left,earned,usedCount = G.balance(r,name)
            rect(32,y,485,31,G.person==name and surface or panel,"BORDER")
            if G.person==name then rect(32,y,3,31,lilac,"ARTWORK") end
            local values = { G.short(name), earned, usedCount, left }
            for j,col in ipairs(cols) do
                label(col[1],y,col[2],31,values[j],13,j==4 and gold or j==1 and name==actor and mint or white,j==1 and "LEFT" or "RIGHT")
            end
            button(32,y,485,31,"",function()
                G.person,G.sub = name,nil
                G.offsets.allocations = 1
                G.render()
            end,"hit")
        end
    end
    local missing=G.search.exact==G.me and not r.people[G.me]
    if #names == 0 then
        label(34,357,480,30,missing and "You have no recorded entry yet." or needle~="" and "No match. Clear the search to see everyone." or "No entries recorded yet.",14,muted,"CENTER")
    end
    rect(540,193,354,384,panel)
    if not G.person then
        if G.host(r) and G.editable(r) then
            label(565,275,302,75,"Record an entry or give a player extra tickets.",15,white,"CENTER",true)
            button(590,370,252,36,"Record entries",function() tab("Organize") end,"gold")
        elseif missing and G.accepting(r) then
            local practice=r.demo and G.practiceBoard()
            local help=r.demo and "This practice raffle has no entry for you. No items are needed." or
                "Already handed in materials? Ask "..G.short(r.host).." to check the entry for "..G.me.."."
            label(565,262,302,100,help,15,white,"CENTER",true)
            if practice then
                button(590,370,252,36,"Open Winter Cloth Drive",function() G.go(practice,"Tickets") end,"gold")
            else
                button(590,370,252,36,"How to earn",function() tab("Tickets") end,"active")
            end
        else
            label(565,262,302,100,"Missing an entry? Ask the host to check the credit under your full character name.",15,white,"CENTER",true)
            button(590,370,252,36,"Rules & rates",function() G.tool("Rules") end,"active")
        end
        return
    end
    if G.sub then return recordAction(r,G.sub) end
    local name = G.person
    local p = r.people[name]
    label(560,207,206,28,G.short(name),19)
    button(770,205,102,32,"Breakdown",function() G.tool("Breakdown") end,"active")
    -- Keep long lists in Breakdown so the summary fits even with six rates.
    local turned={}
    if p.donated>0 then turned[#turned+1]=p.donated.." "..r.unit end
    for i,m in ipairs(r.rules or {}) do
        local n=(p.materials or {})[i] or 0
        if n>0 then turned[#turned+1]=n.." "..m.unit end
    end
    local materials=#turned>1 and #turned.." materials recorded" or turned[1] or "No materials recorded"
    label(560,239,314,21,materials,13,white)
    label(560,260,314,21,G.countLabel(p.extra,"bonus ticket").." from the host",13,muted)
    rect(560,283,314,1,border,"BORDER")
    local items = {}
    for i in ipairs(r.bundles) do if p.bids[i] then items[#items+1] = i end end
    local rows=manage and 4 or 6
    local first = page("allocations",#items,rows,760,287)
    label(560,287,191,24,"Confirmed tickets",14,muted)
    if #items == 0 then label(560,347,314,32,"No tickets placed yet.",14,muted,"CENTER") end
    for j=1,rows do
        local i = items[first+j]
        if i then
            local y = 314+(j-1)*26
            prizeIcon(561,y+3,19,r.bundles[i])
            label(589,y,203,25,r.bundles[i].title,13,lilac)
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
        button(560,444,153,33,"Add entry",function() donationFor(r,name,false) end,"gold")
        button(721,444,153,33,"Correct totals",function() donationFor(r,name,true) end)
        if G.accepting(r) then
            button(560,484,314,33,"Place tickets",function()
                G.proxy = name ~= G.me and name or nil
                tab("Tickets")
            end,"active")
        end
        rect(560,522,314,1,border,"BORDER")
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
        font(b.mark,30,tip.gold,"CENTER")
        b.mark:SetText("+")
        b:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        b:GetHighlightTexture():SetVertexColor(1,.83,.48,.18)
        b:SetScript("OnReceiveDrag",dragItem)
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText("Add a prize item",rgb(tip.gold))
            GameTooltip:AddLine("Drop a bag item here or click to search your bags.",rgb(tip.white))
            GameTooltip:AddLine("Uses the quantity beside the slot. The item stays in your bags.",.65,.67,.78,true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        return b
    end)
    rect(47,251,56,56,border,"BORDER")
    place(slot,48,252,54,54)
    slot:SetScript("OnClick",function(_,mouse)
        if mouse~="LeftButton" then return end
        local kind=GetCursorInfo()
        if kind=="item" then dragItem()
        elseif not kind then search() end
    end)
end

-- Items section of the single prize editor (left side).
local function itemEditor(form)
    local function search()
        if form.itemID~="" then return bundleError("itemID","Add this item or clear Item ID before searching.") end
        G.tool("BagSearch")
    end
    prizeSlot(search)
    local itemError = form.invalidField and (form.invalidField=="itemID" or form.invalidField=="quantity" or form.invalidField:match("^total:"))
    label(114,250,72,20,"Quantity",13,muted)
    quantityBox = field(114,274,72,"quantity","1",4,true)
    button(196,274,112,32,"Search bags",search,"active")
    rect(318,252,1,54,border,"BORDER")
    label(330,250,86,20,"Item ID",13,muted)
    itemBox = field(330,274,82,"itemID","",7,true)
    itemBox:SetScript("OnReceiveDrag",dragItem)
    itemBox:SetScript("OnMouseDown",function(_,mouse)
        if mouse=="LeftButton" then dragItem() end
    end)
    button(420,274,80,32,"Add item",function() addItem(itemBox:GetText()) end)
    itemBox.chooseName=function() addItem(itemBox:GetText()) end
    local first = page("editItems",#form.items,rowsPerPage,386,322)
    label(47,318,#form.items>rowsPerPage and 332 or 453,33,
        itemError and form.bundleError or "Items   "..#form.items.." / 12",13,itemError and coral or muted,"LEFT",true)
    rect(47,354,453,1,border,"BORDER")
    if #form.items==0 then
        label(47,391,453,27,"Drop a bag item on the + slot",16,white,"CENTER")
        label(47,420,453,26,"For a custom reward, just fill in the name and notes.",13,muted,"CENTER")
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
            button(470,y+1,30,30,"X",function()
                form.totals[key] = nil
                table.remove(form.items,index)
                if form.invalidField==key then form.invalidField,form.bundleError=nil,nil; G.notice("") end
                G.render()
            end,"quiet")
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
    local function back()
        form.picking,G.confirm=nil,nil
        if not pendingBundle(r) then resetBundle(nil) end
        G.notice(pendingBundle(r) and "Prize not saved. Resume it from Prizes." or "")
        G.render()
    end
    trail(47,203,375,{{"Prizes",back}},index and ("Edit prize "..index) or "New prize")
    spread(515)
    label(530,201,342,36,"One winner gets every item and reward in this prize.",13,muted,"LEFT",true)
    -- Details section (right side). Everything here is optional for one item.
    local nameError = form.invalidField=="prize"
    label(530,250,98,20,"Prize name",13,muted)
    label(630,250,242,20,nameError and form.bundleError or (#form.items>1 and "Required for bundles" or "Optional for one item"),12,nameError and coral or muted,"RIGHT")
    field(530,274,342,"prize","",45)
    label(530,324,342,20,"Category",13,muted)
    for i,name in ipairs(G.types) do
        local widths, positions = {58,92,106,66}, {530,594,692,804}
        button(positions[i],348,widths[i],32,name,function() form.category=i; G.render() end,
            (form.category or 1)==i and "active" or nil)
    end
    label(530,396,342,20,"Notes or other rewards",13,muted)
    field(530,420,342,"contents","",220)
    local rewardError = form.invalidField=="contents"
    if rewardError then label(530,458,342,40,form.bundleError,13,coral,"LEFT",true) end
    rect(47,512,453,1,border,"BORDER")
    rect(530,512,342,1,border,"BORDER")
    button(722,526,150,35,"Save prize",function()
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
        G.index,G.offsets.bundles = slot, math.ceil(slot/(G.expanded and 8 or 6))
        G.offsets.organize = math.ceil(slot/5)
        G.changed(r,"Saved "..name..".")
    end,"gold")
    button(610,526,100,35,"Cancel",function()
        resetBundle(nil)
        G.notice("Prize edits cleared.")
        G.render()
    end)
    if index then
        confirm("remove"..index,"Remove",47,526,110,function()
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
    spread()
    local form = G.form
    local resume = form.editing or pendingBundle(r)
    local count = #r.bundles
    local function add() G.startBundle(r) end
    if count==0 then
        G.ui.seal(200,225,70)
        label(38,307,394,32,resume and "Finish your first prize" or "What can players win?",21,white,"CENTER")
        label(54,345,362,50,"Add a single item, a bundle or a custom reward for one winner.",15,muted,"CENTER",true)
        button(142,414,186,38,resume and "Resume prize" or "+ Add prize",add,"gold")
        label(493,225,377,34,"Preparing the draw",20,gold)
        for i,tip in ipairs({
            {"Items","Drop an item from your bags or enter its item ID."},
            {"Bundles","Add up to 12 items to a prize for one winner."},
            {"Other rewards","Give the prize a name and describe it in the notes."},
        }) do
            local y=274+(i-1)*69
            rect(493,y,379,1,border)
            label(493,y+3,379,26,tip[1],16,white)
            label(493,y+29,379,37,tip[2],14,muted,"LEFT",true)
        end
        return
    end
    label(47,205,230,32,"Prizes   "..count.." / 24",18,gold)
    button(283,205,148,32,"Preview prizes",function() showBundle(G.index) end)
    if resume then
        button(722,205,150,32,"Resume prize",add,"gold")
    else
        button(488,205,222,32,"Reorder or duplicate",function()
            G.offsets.prizes=G.offsets.organize or 1
            G.tool("Prizes")
        end)
        button(722,205,150,32,"+ Add prize",count<24 and add or nil,"gold")
    end
    local hint = resume and "Finish the open prize to edit the others."
        or form.savedTitle and ("Saved  •  "..form.savedTitle)
        or (count==24 and "All 24 prize slots are in use." or "Each prize has one winner.")
    label(47,455,384,24,hint,13,resume and gold or form.savedTitle and mint or muted)
    local first = page("organize",count,5,758,455)
    for i=1,5 do
        local slot = first+i
        local b = r.bundles[slot]
        if b then
            local y = 247+(i-1)*40
            rect(47,y,384,1,border,"BORDER")
            rect(488,y,384,1,border,"BORDER")
            prizeIcon(49,y+6,28,b)
            label(89,y,342,40,b.title,15)
            label(488,y,120,40,G.types[b.category],13,categoryColor[b.category])
            local n = #b.items
            label(608,y,162,40,n==0 and "Notes only" or n==1 and (b.items[1].qty>1 and (b.items[1].qty.." of one item") or "1 item") or n.." different items",13,muted,"RIGHT")
            local function edit()
                resetBundle(slot,b)
                G.notice("")
                G.render()
            end
            if not resume then button(47,y,384,40,"",edit,"hit") end
            button(794,y+6,78,28,"Edit",not resume and edit or nil)
        end
    end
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

-- Keep the current ledger on the facing page while the host enters a credit.
local function entryOverview(r,spent,available,donors)
    local draft=r.phase=="draft"
    label(31,142,246,32,"Player ledger",19,white)
    if donors>0 then button(291,142,142,32,"View players",function() tab("Ledger") end,"active") end
    if not draft then button(291,411,142,30,"Review entries",function() G.tool("Review") end) end
    if donors==0 and not (draft and r.inherited) then
        label(43,267,376,30,"No entries yet",18,gold,"CENTER")
        label(43,307,376,72,r.reagents and
            "Check guild membership and eligibility, then enter the quantities received. Count each item once." or
            "Enter a character and the items received. Tickets are calculated automatically.",14,muted,"CENTER",true)
        return
    end
    label(31,176,402,25,G.countLabel(donors,"player").."  •  "..spent.." placed  •  "..available.." left",14,muted)
    if draft and r.inherited then
        label(43,281,376,92,"Transferred raffle. Prizes and rules are fixed to keep existing entries. Check them, then Start raffle to resume.",14,muted,"CENTER",true)
        return
    end
    local names=G.names(r)
    if G.sortUnused then
        table.sort(names,function(a,b)
            local x,y=G.balance(r,a),G.balance(r,b)
            return x>y or (x==y and a<b)
        end)
    end
    local first=page("quickPlayers",#names,5,31,414)
    label(38,204,164,24,"Player",13,muted)
    for i,key in ipairs({"Earned","Placed"}) do label(207+(i-1)*75,204,70,24,key,13,muted,"RIGHT") end
    button(357,204,70,24,G.sortUnused and "Unused  v" or "Unused",function()
        G.sortUnused=not G.sortUnused; G.offsets.quickPlayers=1; G.render()
    end,G.sortUnused and "active" or nil)
    rect(31,229,402,1,border,"BORDER")
    for i=1,5 do
        local name=names[first+i]
        if name then
            local y=232+(i-1)*35
            local left,earned,used=G.balance(r,name)
            if name==G.person then
                rect(31,y,402,33,surface,"BORDER")
                rect(31,y,3,33,lilac,"ARTWORK")
            end
            label(38,y,164,33,G.short(name),14,name==G.person and gold or white)
            for j,n in ipairs({earned,used,left}) do label(207+(j-1)*75,y,70,33,n,14,j==3 and gold or white,"RIGHT") end
            rect(31,y+33,402,1,border,"BORDER")
            button(31,y,402,33,"",function()
                G.search.term,G.search.exact="",nil
                G.person,G.offsets.allocations=name,1
                for j,n in ipairs(G.names(r)) do if n==name then G.offsets.people=math.ceil(j/9); break end end
                tab("Ledger")
            end,"hit")
        end
    end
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
    -- The prize list uses both footer halves. On Entries, keep raffle-wide
    -- actions under the ledger, away from the credit button.
    local entries=spent~=nil
    local firstX,secondX,y=entries and 31 or 486,entries and 262 or 704,entries and 539 or 522
    local actionWidth=entries and 171 or 190
    rect(31,entries and 455 or 501,402,1,border,"BORDER")
    if not entries then rect(486,501,408,1,border,"BORDER") end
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
        confirm("discard","Discard draft",firstX,y,151,function() G.discardDraft(r) end,"quiet")
        if G.confirm=="discard" then
            -- Keep the go-live action out of reach while a discard is pending.
        elseif G.form.rulesDraft or #r.bundles==0 or unsavedPrize or unsavedCredit then
            button(secondX,y,actionWidth,34,"Start raffle",nil)
        else
            G.openEntriesButton(r,secondX,y,actionWidth)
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
            button(firstX,y,151,34,"Adjust entries",function()
                if not G.accepting(r) and not G.canReduce(r,G.form.reduceFor) then return G.notice("Check the player record before correcting it.") end
                G.proxy=G.form.reduceFor~=G.me and G.form.reduceFor or nil
                tab("Tickets")
            end,"active")
            hint,color="Free tickets before reducing the player's credit.",gold
        else
            button(firstX,y,151,34,r.paused and "Resume" or "Pause",function() G.togglePause(r) end,"active")
        end
        button(secondX,y,actionWidth,34,"Close entries",spent>0 and not unsavedCredit and function()
            if unfinished(r) then return end
            G.tool("Review")
            G.confirm="lock"
            G.render()
        end or nil,"gold")
    end
    label(31,entries and 463 or 509,402,60,hint,14,color,"LEFT",true)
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
    local edit=field(489,203,401,"player","",90)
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
    label(488,178,402,21,text,12,verified and mint or show and lilac or G.clean(raw)=="" and muted or gold)
    if show then
        edit.dismissNames=manual
        edit.chooseName=function()
            if #hits==1 and state.complete then return choose(hits[1]) end
            G.notice("Select the full name from the list.")
        end
        label(31,194,245,32,"Guild matches",19,white)
        local offset=page("members",#hits,3,316,198)
        label(31,230,245,29,#hits..(#hits==1 and " match" or " matches"),14,lilac)
        button(291,230,142,29,"Manual entry",manual,"quiet")
        for j=1,3 do
            local member=hits[offset+j]
            if member then
                button(31,271+(j-1)*45,402,38,member,function() choose(member) end,"active")
            end
        end
        return true
    end
    return false,verified and exact,edit
end

local function organizer(r)
    if r.offer or r.awaiting then return G.transferPanel(r) end
    if r.phase=="locked" or r.phase=="done" then return G.results(r) end
    G.ui.spread()
    if r.phase=="cancelled" then
        label(31,210,402,36,"Raffle closed",21,white)
        label(31,265,402,65,"This raffle was cancelled. Entries are still available for review.",15,muted,"LEFT",true)
        button(31,362,182,36,"View players",function() tab("Ledger") end)
        G.ui.seal(658,219,64)
        label(495,307,387,37,"Host another raffle",19,gold,"CENTER")
        button(594,362,190,36,"New raffle",function() G.go(nil,"Create") end,"gold")
        return
    end
    local spent,available,donors=entryStats(r)
    label(488,142,195,32,G.form.donor and "Correct totals" or "Record an entry",19,white)
    G.donationPanel(r)
    rect(488,523,402,1,border,"BORDER")
    button(488,539,95,34,"Clear",function()
        G.form.reduceFor,G.form.targetPlaced=nil,nil
        G.form.reagentCounts,G.form.byPoints=nil,nil
        G.form.player,G.form.donated,G.form.extra,G.form.donor = "","0","0",nil
        G.confirm = nil
        G.render()
        G.notice("Form cleared. Saved entries are unchanged.")
    end,"quiet")
    local unsavedCredit=creditChanged(r)
    local picking,member,playerEdit=memberField(r)
    if picking then
        label(488,381,402,85,"Choose a character on the left, or use Manual entry to keep the name as typed.",15,muted,"LEFT",true)
        hostActions(r,spent,unsavedCredit,available)
        return
    end
    local counts=G.countingReagents(r,G.form)
    local preview=label(488,444,402,72,"",14,mint,"LEFT",true)
    local heading=label(488,410,402,30,"Credit preview",14,gold)
    local function updateCredit(changed)
        if changed and G.form.reduceFor then
            G.form.reduceFor,G.form.targetPlaced=nil,nil
            G.render()
            return
        end
        if creditChanged(r)~=unsavedCredit then G.render(); return end
        local f=G.form
        local n,err=G.entryAmount(r,f)
        if counts then
            heading:SetText(n and (G.countLabel(n,"reagent point").."   /   "..G.countLabel(n,"ticket").." before bonuses") or "Check quantities")
            if not n then preview:SetText(err); return end
        end
        local resolved,name=G.resolveEntry(r,f.player,f.donor)
        if not resolved then
            preview:SetText(G.clean(f.player)~="" and name or "Choose a character to preview the ticket balance.")
            return
        end
        local p=r.people[name]
        local i=f.material or 0
        local m=i==0 and r or (r.rules or {})[i]
        local old=p and (i==0 and p.donated or (p.materials or {})[i] or 0) or 0
        local extra=G.number(f.extra)
        if not name or not n or not extra or not m then preview:SetText(""); return end
        local qty=f.donor and n or old+n
        local _,earned=G.balance(r,name)
        local after=earned+math.floor(qty/m.rate)-math.floor(old/m.rate)+extra-(f.donor and p and p.extra or 0)
        local link=name~=resolved and ("Link "..G.short(name).." • ") or ""
        local spare=qty%m.rate>0 and ("  •  "..qty%m.rate.." left over toward the next ticket") or ""
        if r.reagents then
            preview:SetText(link.."Reagent points "..old.." to "..qty.."   /   tickets "..earned.." to "..after)
        elseif old==0 and earned==0 then
            preview:SetText(link..G.countLabel(qty,"item").." = "..G.countLabel(after,"ticket")..spare)
        else
            preview:SetText(link.."Items "..old.." to "..qty.."  •  tickets "..earned.." to "..after..spare)
        end
    end
    local function editedCredit() updateCredit(true) end
    local fields={playerEdit}
    if counts then
        G.reagentFields(G.form,489,280,400,fields,editedCredit)
        label(488,353,201,46,"Extra tickets",14,muted)
    else
        label(488,312,193,23,r.reagents and (G.form.donor and "Total points" or "Reagent points") or G.form.donor and "Total units" or "Items received",13,muted)
        label(701,312,189,23,G.form.donor and "Total extra" or "Extra tickets",13,muted)
        local quantity=field(489,338,190,"donated","0",8,true)
        quantity.afterEdit=editedCredit
        fields[#fields+1]=quantity
        if r.reagents then label(488,377,402,27,G.reagentRates,13,muted) end
    end
    local extra=field(702,counts and 360 or 338,188,"extra","0",6,true)
    extra.afterEdit=editedCredit
    fields[#fields+1]=extra
    G.cycleFields(fields)
    updateCredit()
    button(713,539,177,34,G.form.donor and "Save correction" or "Add entry",function()
        if member and not G.guildMemberPresent(member) then
            picker=nil
            G.render()
            return G.notice("Guild match changed. Check the name before saving.")
        end
        G.donateUI(r)
    end,"gold")
    entryOverview(r,spent,available,donors)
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
    fold=nil
    if not r then library() end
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
    -- Wide ledgers use a single uninterrupted sheet. Two-page views
    -- share one texture, split and sized to their column widths.
    if r then
        local seam=fold or 460
        local divider=entryPage(r) and 132 or 179
        rect(26,divider,seam-48,1,border,"BORDER")
        rect(seam+22,divider,872-seam,1,border,"BORDER")
    end
    win.paper:SetShown(not fold)
    win.leftPage:SetShown(fold~=nil)
    win.rightPage:SetShown(fold~=nil)
    if fold then
        win.leftPage:SetWidth(20+fold)
        win.rightPage:SetWidth(940-fold)
    end
    G.updateFooter(r)
    G.showNotice(G.message or "")
end

-- Persistent guidance yields its space to errors and action confirmations.
function G.showNotice(text)
    win.noticePaper:SetShown((text or "")~="" or (G.footer:GetText() or "")~="")
    G.footer:SetShown(not text or text=="")
    G.feedback:SetText(text or "")
end

function G.updateFooter(r)
    local hint = ""
    if r and G.host(r) and r.phase=="draft" then
        hint=G.form.picking and "Save your prize to return to the draft." or ""
    elseif r and G.sub=="Breakdown" then
        hint="This breakdown shows the host’s confirmed totals for "..G.short(G.person).."."
    elseif r and r.phase=="open" and (G.page=="Tickets" or G.page=="Bundles") then
        hint=G.nextStep(r)
    elseif r and G.host(r) and r.phase=="open" then
        hint=""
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
        if r.demo then return "Practice only. No items are needed. Browse prizes or open My tickets." end
        return "Next: "..G.handInText(r)..". If you already turned in items, check Entries."
    end
    local values,left,changes=G.plan(r,G.me)
    if not left then return "Next: enter a whole number for each prize before saving." end
    if left<0 then return "Next: remove "..G.countLabel(-left,"ticket").." before saving." end
    if changes>0 then
        local balance=left==0 and "All tickets allocated" or G.countLabel(left,"ticket").." to place"
        if G.page=="Bundles" then
            local saved=r.people[G.me].bids[G.index] or 0
            if needsReview(changes,values[G.index],saved) then
                return "Next: "..balance.." • Review your changes in My tickets before saving."
            end
        end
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
        G.showNotice("Guild Raffles  /  " .. tostring(err))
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
            dot:SetSize(3,3)
            dot:SetPoint("BOTTOMRIGHT",-5-col*6,5+row*6)
            dot:SetColorTexture(rgb(border))
        end
    end
    -- A quick drag can start and finish between two rendered frames.
    local downX,downY
    local function stop()
        grip:SetScript("OnUpdate",nil)
        downX,downY=nil,nil
    end
    grip:SetScript("OnMouseDown",function(_,button)
        if button=="LeftButton" then downX,downY=GetCursorPosition() end
    end)
    grip:RegisterForDrag("LeftButton")
    grip:RegisterForClicks("RightButtonUp")
    grip:SetScript("OnDragStart",function()
        GameTooltip:Hide()
        local x,y=downX,downY
        if not x then x,y=GetCursorPosition() end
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
    grip:SetScript("OnDragStop",function()
        local update=grip:GetScript("OnUpdate")
        if update then update() end
        stop()
    end)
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
        GameTooltip:SetText("Drag to resize",rgb(tip.gold))
        GameTooltip:AddLine("Right-click to reset size and center the window.",rgb(tip.white))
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
        local function pageTexture(path,point,offset,a,b)
            local t=win:CreateTexture(nil,"BACKGROUND")
            t:SetPoint(point,win,point,offset,0)
            t:SetSize(960,H)
            t:SetTexture(artRoot..path)
            t:SetTexCoord(a,b,0,1)
            return t
        end
        win.paper=pageTexture("Folio","LEFT",64,0,1)
        win.leftPage=pageTexture("Book","LEFT",64,0,.5)
        win.rightPage=pageTexture("Book","RIGHT",0,.5,1)
        win.leftPage:Hide()
        win.rightPage:Hide()
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart",function() win:StartMoving() end)
        win:SetScript("OnDragStop",function() win:StopMovingOrSizing() end)
        content=CreateFrame("Frame",nil,win)
        content:SetPoint("TOPLEFT",win,"TOPLEFT",84,inset)
        content:SetSize(920,H+inset)
        content:EnableMouse(false)
        local close=CreateFrame("Button",nil,win)
        close:SetSize(33,33)
        close:SetPoint("TOPRIGHT",-4,-4)
        local rivet=close:CreateTexture(nil,"ARTWORK")
        rivet:SetAllPoints()
        atlas(rivet,128,128,64,64)
        close:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        close:GetHighlightTexture():SetVertexColor(1,.6,.25,.22)
        close:SetScript("OnClick",function() win:Hide() end)
        local function statusLine(size,color)
            local text=win:CreateFontString(nil,"OVERLAY")
            text:SetPoint("BOTTOMLEFT",119,30)
            text:SetSize(850,39)
            font(text,size,color)
            text:SetWordWrap(true)
            return text
        end
        win.noticePaper=win:CreateTexture(nil,"ARTWORK")
        win.noticePaper:SetSize(868,40)
        win.noticePaper:SetPoint("BOTTOMLEFT",110,30)
        win.noticePaper:SetColorTexture(rgb("f9e4b7"))
        G.feedback=statusLine(14,gold)
        G.footer=statusLine(13,muted)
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
        GameTooltip:SetText("Guild Raffles",rgb(tip.gold))
        local r = G.board()
        if r and G.guild() then
            GameTooltip:AddLine(r.title,rgb(tip.white))
            if r.phase=="open" then
                local left,_,placed = G.balance(r,G.actor(r))
                GameTooltip:AddLine(left.." tickets left  /  "..placed.." placed",rgb(tip.mint))
            else GameTooltip:AddLine(G.phases[r.phase],rgb(tip.mint)) end
        end
        GameTooltip:AddLine("Left-click to open or close Guild Raffles",rgb(tip.white))
        GameTooltip:AddLine("Right-click for the raffle list",rgb(tip.white))
        GameTooltip:AddLine("Drag to move around the minimap",rgb(tip.muted))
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

G.ui={theme=theme,textHeight=textHeight,reportBox=reportBox,spread=spread,seal=function(x,y,size)
    local t=icon(x,y,size,artRoot.."BookTools")
    t:SetTexCoord(0,.25,.5,1)
    return t
end,icon=icon,rgb=rgb,styleButton=styleButton,odds=odds,prizeIcon=prizeIcon,button=button,label=label,field=field,page=page,rect=rect,confirm=confirm,tab=tab,trail=trail,
    showBundle=showBundle,prizeChanged=prizeChanged,creditChanged=creditChanged,
    itemInfo=itemInfo,addItem=addItem,resetBundle=resetBundle}
