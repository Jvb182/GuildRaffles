local _,G=...
local U=G.ui
local button,label,rect,page=U.button,U.label,U.rect,U.page
local theme=U.theme

G.helpTopics={
    {id="start",group="Playing",title="Start here",blocks={
        {"How it works","Give materials to the host to earn tickets. Place tickets on prizes you want. Each prize has its own draw and one winner."},
        {"Joining a raffle","Check the rate and how to donate. Once the host credits you, open My tickets, pick prizes and select Save tickets. Wait for Entry confirmed."},
        {"Hosting a raffle","Choose New raffle, set a ticket rate and add prizes. Start raffle opens entries to the guild. Record donations in Entries, then close entries and draw in Results."},
    }},
    {id="earn",title="Earning tickets",blocks={
        {"Check the rate","Open Rules & rates under More. Check how to give items to the host and look for a deadline. Times use your local clock."},
        {"Leftovers carry over","At 5 cloth per ticket, 7 cloth earns one ticket. Give the host 3 more cloth in the same raffle to earn your second ticket."},
        {"Find your balance","In Entries, Earned includes bonus tickets. Placed shows tickets on prizes. Left shows unused tickets. Only placed tickets count in a draw."},
        {"Missing a donation?","Search Entries for your character. Tell the host your full name and what you sent so they can check their records."},
    }},
    {id="place",title="Placing tickets",blocks={
        {"Choose a prize","Open My tickets. Select a prize name to see its items. Set your total with + and - or type a number. Use rest adds all your remaining tickets."},
        {"Send your choices","Choose Save tickets. Wait for Entry confirmed and check the Confirmed column to see what the host accepted."},
        {"Move tickets","While entries are open, use Clear on a prize, put those tickets elsewhere and save again. Reset edits restores your confirmed totals."},
        {"Check your odds","Your odds depend on your share of the tickets on that prize. Other players can change their choices until entries close."},
    }},
    {id="draw",title="Draws and odds",blocks={
        {"How tickets win","For each prize, the addon numbers tickets in player name order. If your tickets are 21 through 40, any roll from 21 through 40 wins."},
        {"Who sees the roll","Draw winner asks WoW to roll from 1 to the total eligible tickets. Players grouped with the host can watch the roll. With 30 of 100 tickets, your chance is 30%."},
        {"Winning more than once","With One win each, previous winners sit out later draws. With Repeat wins, each prize is independent."},
        {"Receiving a prize","Results shows the winner, winning number and delivery status. Once everything arrives, choose Confirm receipt while the host is online."},
    }},
    {id="setup",group="Hosting",title="Setting up",blocks={
        {"Create a private draft","Choose New raffle, then Specific materials or Crafting reagents. Only you see the draft. Discard draft deletes its prizes and entries after confirmation."},
        {"Set rates and rules","For specific materials, drop or Shift-click items into Setup for exact names. Set up to six rates. Save settings before starting. Rules lock when you start."},
        {"Add prizes","In Prizes, choose Add prize. Search bags, drop an item or enter its ID. A bundle goes to one winner. Use Reorder or duplicate for a second draw. Items stay in your bags."},
        {"Schedule if needed","In Setup, choose a local opening time today or tomorrow. Stay online for the start. You can also set a timer to pause entries. Choose Save settings."},
    }},
    {id="run",title="Running entries",blocks={
        {"Invite the guild","Choose Start raffle and confirm to share with addon users. For a chat invitation, choose Announce, then Select message. Copy with Ctrl+C and paste into guild chat with /g."},
        {"Record donations","Enter a name, quantity and any bonus tickets. For reagent raffles, enter counts by tier or choose Use points. Choose Add entry. Undo the last change in History."},
        {"Players without the addon","Once entries open, choose View players in Entries. Select a player and choose Place tickets. An asterisk marks tickets you place for someone else."},
        {"Pause or close","Pause stops changes temporarily. Review entries for unused tickets and prizes with no entries. Close entries locks all choices and opens Results."},
    }},
    G.features.mailCredits and {id="mail",title="Mail donations",blocks={
        {"Scan at the mailbox","In Entries > Mail, turn on mail preview and choose Scan. Keep attachments in the mailbox until you finish checking."},
        {"Check earlier credits","Review and Check credit rows need attention. Compare them with History. Use Add separate delivery only for an entirely new delivery."},
        {"Crafting reagents","Only guild mail can be scanned. Verify unknown materials are farmable. White earns 1, green 2, blue 5 and Scarce 10 per item."},
        {"Credit donations","Credit all skips held rows on every page. Undo reverses only the last row. Enter partial credits manually."},
    }} or {id="manual",title="Checking donations",blocks={
        {"Verify the delivery","For mailed donations, check the sender and items in your mailbox. Compare with History before adding an entry. Guild Raffles does not scan the inbox."},
        {"Enter the quantity","For specific materials, select the material in Entries and record only the new quantity. Check the updated total before moving to the next delivery."},
        {"Crafting reagents","Verify the guild member and items. Enter counts by tier. Count Scarce items only under Scarce. Use points accepts a total you already calculated."},
    }},
    {id="finish",title="Drawing and delivery",blocks={
        {"Draw in Results","Choose Draw winner for a single prize or Draw all to roll for every eligible prize. Empty prizes are skipped. Finish rolling before drawing in another raffle."},
        {"Share results","Announce winners prepares a message to paste into guild chat. For a longer report, open More and choose Copy report."},
        {"Deliver each prize","At a mailbox, choose Fill in to address the letter. Attach items and press Send. Mailing all items marks the prize delivered. For trades or gold, use Mark delivered."},
        {"Repeat the event","Choose Copy raffle under More to reuse prizes and rates. Give each raffle its own name. Tickets, timers and winners stay separate."},
    }},
    {id="fix",group="Reference",title="Troubleshooting",blocks={
        {"Can't find a raffle?","Check that the host is online. You both need the same addon version and Guild sync enabled in Settings. Choose Refresh on the raffle list."},
        {"Entry still pending?","Only the host can confirm your tickets. After a timeout, choose Refresh, then check Confirmed in My tickets before saving again."},
        {"Can't find a player?","Type the full character name. Include the last name if more than one player has the same first name."},
        {"Seeing a saved copy?","The last board you received may be out of date. Refresh when the host comes back online."},
    }},
    {id="words",title="Terms and controls",blocks={
        {"Raffle status","Drafts are private. Open raffles accept tickets. Paused raffles are on hold. Locked entries are final. Complete means all draws have finished."},
        {"Prize and bundle","Each prize has one draw and one winner. A bundle is a prize with several items for the same winner."},
        {"Tickets marked with *","The host placed these tickets on the player's behalf."},
        {"Archive and remove","Archive hides a raffle from All. Open Past to restore it. Remove deletes your saved copy after confirmation. The host keeps the original."},
    }},
    {id="privacy",title="Privacy and chat",blocks={
        {"What the guild sees","Guild members with this addon see shared raffles, names, credits, placed tickets and results. Drafts stay on the host's character."},
        {"Chat messages","Announce prepares text you can paste in chat. Sync and Refresh exchange data through hidden addon messages. They never post in guild chat."},
        {"Mailbox access",G.features.mailCredits and "Mail preview starts off. Scans check the sender, time left, COD, return status and attachments. The addon never reads mail bodies, collects items or sends mail."
            or "Guild Raffles does not scan incoming mail. The prize helper can fill in outgoing mail and track items you send. You attach items and press Send."},
        {"Opt out","Turn off Guild sync in Settings to stop sending and receiving raffle updates on this character. Finish hosting and wait for outstanding confirmations first."},
    }},
}

-- Budget for the wider client font as well as the chat font.
local CHARS, LINE, HEAD, GAP = 44, 18, 25, 10
local function height(text)
    local width,lines=0,1
    for word in text:gmatch("%S+") do
        if width>0 and width+1+#word>CHARS then lines=lines+1; width=#word
        else width=width+(width>0 and 1 or 0)+#word end
    end
    return lines*LINE+5
end
local function pages(topic)
    if topic.pages then return topic.pages end
    local budget=topic.id=="start" and 321 or 418
    local list,current,used={},{},0
    for _,b in ipairs(topic.blocks) do
        local body=height(b[2])
        local h=HEAD+body+GAP
        if used+h>budget and #current>0 then list[#list+1]=current; current,used={},0 end
        current[#current+1]={b[1],b[2],body}
        used=used+h
    end
    list[#list+1]=current
    topic.pages=list
    return list
end

-- Reopen existing practice tickets. Adding demos normally replaces old demos
-- and can evict saved raffles when storage is full, so avoid both here.
local function practice()
    local function findPractice()
        local other
        for _,key in ipairs(G.db.order) do
            local r=G.db.boards[key]
            if G.isDemo(r) then
                if G.accepting(r) and r.people[G.me] then return key,"Tickets" end
                other=key
            end
        end
        return other
    end
    local key,tab=findPractice()
    if not key then
        if #G.db.order>27 then return G.notice("Practice needs space for three raffles. Remove unused copies first.") end
        G.addDemo()
        key,tab=findPractice()
    end
    if key then G.go(key,tab) end
end

function G.docs()
    local topics=G.helpTopics
    local index=topics[G.helpTopic] and G.helpTopic or 1
    G.helpTopic=index
    local y=140
    for i,t in ipairs(topics) do
        if t.group then
            if i>1 then y=y+5 end
            label(46,y,375,21,t.group:upper(),12,theme.lilac)
            y=y+21
        end
        button(38,y,391,27,t.title,function()
            G.helpTopic=i; G.offsets.help=1; G.notice(""); G.render()
        end,i==index and "selected" or "nav")
        y=y+28
    end
    local topic=topics[index]
    local list=pages(topic)
    label(491,62,345,21,"Field guide / "..index.." of "..#topics,14,theme.gold)
    label(491,87,267,35,topic.title,21,theme.white)
    local offset=page("help",#list,1,766,92)
    rect(491,130,389,1,theme.border,"BORDER")
    y=144
    for _,b in ipairs(list[offset+1] or {}) do
        label(493,y,385,HEAD,b[1],16,theme.gold)
        label(493,y+HEAD,385,b[3],b[2],14,theme.white,"LEFT",true):SetJustifyV("TOP")
        y=y+HEAD+b[3]+GAP
    end
    if topic.id=="start" then
        rect(491,470,389,1,theme.border,"BORDER")
        label(491,481,389,26,"Practice with sample raffles",16,theme.mint)
        label(491,510,226,65,"Practice stays on this character. Use /gr demo clear to remove the samples.",13,theme.muted,"LEFT",true)
        button(726,532,154,36,"Try a raffle",practice,"active")
    end
end
