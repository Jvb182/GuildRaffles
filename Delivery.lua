local _,G=...

-- Prize delivery helper for hosts.
-- * Lists every drawn prize you still owe, across your raffles.
-- * At a mailbox, shows a small panel: Fill in puts the winner and a subject
--   into the mail. You attach the items and press Send yourself.
-- * When a mail goes out, Guild Raffles adds up what was attached and marks the
--   prize delivered once the winner has received everything in it.
-- Guild Raffles never sends mail on its own and never takes items from the inbox.

local SUBJECT="Guild Raffles prize: "

local function norm(name)
    return (G.clean(name or ""):gsub("%-.*$",""):lower())
end
-- Mail recipients are typed by hand, so accept the full name, the name without
-- realm, or the first name alone.
local function sameName(typed,winner)
    local a,b=norm(typed),norm(winner)
    if a=="" or b=="" then return false end
    return a==b or a==(b:match("^(%S+)") or b)
end

function G.markDelivered(r,i,how)
    local b=r.bundles[i]
    local winner=G.winner(r,i)
    if not b or not winner or b.delivered then return false end
    b.delivered=true
    b.deliveryRev=r.rev+1
    G.audit(r,"#"..i.." • "..winner.." marked delivered "..(how or "by host"))
    G.changed(r,"Marked "..b.title.." delivered to "..G.short(winner)..".")
    if G.refreshMailPanel then G.refreshMailPanel() end
    return true
end

-- Everything you host that has a winner and has not been delivered yet.
function G.owed()
    local list={}
    if not G.db or not G.db.boards then return list end
    for _,key in ipairs(G.db.order or {}) do
        local r=G.db.boards[key]
        if r and r.host==G.me and not r.demo and not r.test and (r.phase=="done" or r.phase=="locked") then
            for i,b in ipairs(r.bundles) do
                local winner=b.roll and G.winner(r,i)
                if winner and not b.delivered and not b.received then
                    list[#list+1]={r=r,i=i,b=b,winner=winner,key=key}
                end
            end
        end
    end
    return list
end

function G.owedFor(r)
    local n=0
    for _,o in ipairs(G.owed()) do if o.r==r then n=n+1 end end
    return n
end

-- Items still to send for one prize, after what earlier mails covered.
local function sent(o)
    G.db.mailed=G.db.mailed or {}
    local id=o.key..":"..o.i..":"..(o.b.roll or 0)
    G.db.mailed[id]=G.db.mailed[id] or {}
    return G.db.mailed[id]
end
local function missing(o)
    local done,need=sent(o),{}
    for _,item in ipairs(o.b.items or {}) do
        local left=item.qty-(done[item.id] or 0)
        if left>0 then need[#need+1]={id=item.id,qty=left} end
    end
    return need
end
local function itemName(id)
    local name=C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
    return name or ("item "..id)
end
local function have(id)
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) or 0 end
    return 0
end

-- Mailbox panel ---------------------------------------------------------------
local panel
local rows={}
local function setText(box,text)
    if box and box.SetText then box:SetText(text) end
end
local function fill(o)
    if MailFrameTab2 and MailFrameTab2.Click then MailFrameTab2:Click() end
    setText(SendMailNameEditBox,o.winner)
    setText(SendMailSubjectEditBox,SUBJECT..o.b.title)
    setText(SendMailBodyEditBox,o.r.title.." • winning ticket #"..(o.b.roll or "?")..". Thanks for joining!")
    G.mailPrep={key=o.key,i=o.i}
    local need=missing(o)
    local parts={}
    for _,n in ipairs(need) do parts[#parts+1]=n.qty.."x "..itemName(n.id) end
    G.deliveryNote=#parts>0 and ("Attach "..table.concat(parts,", ").." and press Send.")
        or "Add the reward described in the prize notes, press Send, then choose Mark delivered."
    G.refreshMailPanel()
end

local function build()
    panel=CreateFrame("Frame","GuildRafflesMailPanel",UIParent,"BackdropTemplate")
    panel:SetSize(340,120)
    panel:SetFrameStrata("HIGH")
    local U=G.ui
    if panel.SetBackdrop then
        panel:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Buttons\\WHITE8X8",edgeSize=1})
        panel:SetBackdropColor(U.rgb(U.theme.panel))
        panel:SetBackdropBorderColor(U.rgb(U.theme.lilac))
    end
    panel.title=panel:CreateFontString(nil,"OVERLAY","GameFontNormal")
    panel.title:SetTextColor(U.rgb(U.theme.gold))
    panel.title:SetPoint("LEFT",panel,"TOPLEFT",12,-18)
    panel.title:SetText("Guild Raffles • Prizes to send")
    panel.note=panel:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
    panel.note:SetTextColor(U.rgb(U.theme.white))
    panel.note:SetPoint("BOTTOMLEFT",12,10)
    panel.note:SetWidth(316)
    panel.note:SetJustifyH("LEFT")
    panel.note:SetWordWrap(true)
end

local function row(index)
    if rows[index] then return rows[index] end
    local f=CreateFrame("Frame",nil,panel)
    f:SetSize(316,60)
    f.raffle=f:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    f.raffle:SetTextColor(G.ui.rgb(G.ui.theme.muted))
    f.raffle:SetPoint("LEFT",f,"TOPLEFT",0,-8)
    f.raffle:SetSize(316,16)
    f.raffle:SetJustifyH("LEFT")
    f.raffle:SetWordWrap(false)
    f.name=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    f.name:SetTextColor(G.ui.rgb(G.ui.theme.white))
    f.name:SetPoint("LEFT",f,"TOPLEFT",0,-27)
    f.name:SetWidth(150)
    f.name:SetJustifyH("LEFT")
    f.items=f:CreateFontString(nil,"OVERLAY","GameFontDisableSmall")
    f.items:SetPoint("LEFT",f,"TOPLEFT",0,-45)
    f.items:SetWidth(150)
    f.items:SetJustifyH("LEFT")
    f.fillButton=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    f.fillButton:SetSize(60,22); f.fillButton:SetPoint("TOPRIGHT",-100,-20); f.fillButton:SetText("Fill in")
    f.markButton=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    f.markButton:SetSize(96,22); f.markButton:SetPoint("TOPRIGHT",0,-20); f.markButton:SetText("Mark delivered")
    rows[index]=f
    return f
end

function G.refreshMailPanel()
    if not panel or not panel:IsShown() then return end
    local list=G.owed()
    if #list==0 then
        G.deliveryNote=nil
        panel:Hide()
        return
    end
    local shown=math.min(6,#list)
    for index=1,6 do
        local f=rows[index]
        local o=list[index]
        if o then
            f=row(index)
            f:SetPoint("TOPLEFT",12,-32-(index-1)*62)
            f.raffle:SetText(o.r.title)
            f.name:SetText(o.b.title.."  →  "..G.short(o.winner))
            local parts,short={},false
            for _,n in ipairs(missing(o)) do
                local got=have(n.id)
                if got<n.qty then short=true end
                parts[#parts+1]=n.qty.."x "..itemName(n.id).." ("..got.." in bags)"
            end
            f.items:SetText(#parts>0 and table.concat(parts,", ") or (o.b.contents~="" and o.b.contents or "See prize notes"))
            f.items:SetTextColor(G.ui.rgb(short and G.ui.theme.coral or G.ui.theme.muted))
            f.fillButton:SetScript("OnClick",function() fill(o) end)
            f.markButton:SetScript("OnClick",function()
                if G.markDelivered(o.r,o.i,"from the mailbox") then
                    G.deliveryNote="Marked "..o.b.title.." delivered."
                end
                G.refreshMailPanel()
            end)
            f:Show()
        elseif f then f:Hide() end
    end
    local more=#list-shown
    panel.note:SetText((G.deliveryNote or "Fill in a mail, attach the items and press Send. Guild Raffles marks the prize delivered when everything is sent.")
        ..(more>0 and ("  "..more.." more not shown.") or ""))
    panel:SetHeight(32+shown*62+52)
end

local function showPanel()
    if #G.owed()==0 then
        if panel then panel:Hide() end
        return
    end
    if not panel then build() end
    panel:ClearAllPoints()
    if MailFrame then panel:SetPoint("TOPLEFT",MailFrame,"TOPRIGHT",8,0)
    else panel:SetPoint("CENTER",UIParent,"CENTER",300,0) end
    panel:Show()
    G.refreshMailPanel()
end

-- Watching sent mail -----------------------------------------------------------
local outgoing
local function capture(recipient,subject)
    local items={}
    if GetSendMailItem then
        for slot=1,(ATTACHMENTS_MAX_SEND or 12) do
            local _,id,_,count=GetSendMailItem(slot)
            if id then items[id]=(items[id] or 0)+(count or 1) end
        end
    end
    outgoing={to=recipient,subject=subject or "",items=items}
end

local function delivered(o)
    local done=sent(o)
    for _,item in ipairs(o.b.items or {}) do
        if (done[item.id] or 0)<item.qty then return false end
    end
    return #(o.b.items or {})>0
end

function G.mailSent()
    local mail=outgoing
    outgoing=nil
    if not mail then return end
    local list=G.owed()
    -- A player can win the same item on several boards. Only credit a
    -- unique match unless Fill in explicitly selected the raffle and prize.
    local prep=G.mailPrep
    G.mailPrep=nil
    local pick,best,ambiguous=nil,0,false
    for _,o in ipairs(list) do
        if sameName(mail.to,o.winner) then
            local score=0
            if prep and prep.key==o.key and prep.i==o.i then score=4
            else
                if mail.subject==SUBJECT..o.b.title then score=2 end
                for _,item in ipairs(o.b.items or {}) do
                    if mail.items[item.id] then score=score+1; break end
                end
            end
            if score>best then pick,best,ambiguous=o,score,false
            elseif score==best and score>0 then ambiguous=true end
        end
    end
    if ambiguous then
        G.deliveryNote="Mail matched multiple prizes. Check the raffle and mark the correct prize delivered manually."
        print("|cffffcc72Guild Raffles|r: "..G.deliveryNote)
        return G.refreshMailPanel()
    end
    if not pick then return end
    local done=sent(pick)
    for id,count in pairs(mail.items) do done[id]=(done[id] or 0)+count end
    local say=print
    if delivered(pick) then
        G.markDelivered(pick.r,pick.i,"automatically after mailing")
        G.deliveryNote="Sent! "..pick.b.title.." is marked delivered to "..G.short(pick.winner).."."
        say("|cffffcc72Guild Raffles|r: "..G.deliveryNote)
    else
        local parts={}
        for _,n in ipairs(missing(pick)) do parts[#parts+1]=n.qty.."x "..itemName(n.id) end
        G.deliveryNote=#parts>0 and ("Sent part of "..pick.b.title..". Still to send: "..table.concat(parts,", ").."." )
            or ("Mail sent to "..G.short(pick.winner)..". Choose Mark delivered once the whole prize has gone out.")
        say("|cffffcc72Guild Raffles|r: "..G.deliveryNote)
    end
    G.refreshMailPanel()
end

local frame=CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("MAIL_SHOW")
frame:RegisterEvent("MAIL_CLOSED")
frame:RegisterEvent("MAIL_SEND_SUCCESS")
frame:RegisterEvent("MAIL_FAILED")
frame:RegisterEvent("BAG_UPDATE_DELAYED")
frame:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_LOGIN" then
        if type(SendMail)=="function" then hooksecurefunc("SendMail",capture) end
        C_Timer.After(10,function()
            if not G.db or not G.prefs or G.prefs.mute then return end
            local list=G.owed()
            if #list>0 then
                print("|cffffcc72Guild Raffles|r: You still have "..G.countLabel(#list,"prize").." to send. Open a mailbox and Guild Raffles will list them.")
            end
        end)
    elseif event=="MAIL_SHOW" then showPanel()
    elseif event=="MAIL_CLOSED" then
        if panel then panel:Hide() end
        G.mailPrep,G.deliveryNote,outgoing=nil,nil,nil
    elseif event=="MAIL_SEND_SUCCESS" then G.mailSent()
    elseif event=="MAIL_FAILED" then outgoing=nil
    elseif event=="BAG_UPDATE_DELAYED" then G.refreshMailPanel() end
end)
