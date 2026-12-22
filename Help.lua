local _,G=...
local U=G.ui
local button,label,rect,page=U.button,U.label,U.rect,U.page
local white,gold,mint,lilac,muted,panel="f5f3fc","ffcc74","75e1be","b7a3ff","a6abc6","191b2b"

-- Each topic is a list of {heading, body}. Pages are split automatically so
-- text never runs past the panel. Keep bodies short and in plain language.
G.helpTopics={
    {id="start",title="Start here",who="Everyone",blocks={
        {"What Guild Raffles does","Players turn in materials to the host to earn tickets, then spread those tickets across the prizes they want. More tickets on a prize means better odds of winning it."},
        {"Joining a raffle","1. Open a raffle. If you have tickets to place, it opens on My tickets.\n2. Assign tickets and choose Save tickets.\n3. Wait for Entry confirmed. Winners appear in Results."},
        {"Hosting a raffle","1. New raffle, add prizes, then Start raffle.\n2. Record what players turn in on Entries.\n3. Close entries, draw in Results, deliver and Mark delivered."},
        {"Practice first","Type /guildraffles demo for three practice raffles. Nothing is sent to anyone."},
    }},
    {id="earn",title="Earning tickets",who="Players",blocks={
        {"How tickets are earned","Check the hand-in instructions under the raffle name before you mail or trade items. The host records your materials. If a timer is set, the header shows when entries pause in your local time. Otherwise the host closes manually."},
        {"Leftovers carry over","At 5 cloth per ticket, turning in 7 cloth earns 1 ticket and the extra 2 wait for your next one. Turn in 3 more later and you'll have 2 tickets."},
        {"Earned, placed and left","Earned is every ticket the host credited to you. Placed is how many you've put on prizes. Left is what's still unused, shown as tickets to place in the raffle list. Unused tickets don't enter any draw."},
        {"Tickets missing?","Open Entries and search your name. If you're not listed, whisper the host your full character name and what you sent. Bonus tickets from the host show as Extra."},
    }},
    {id="place",title="Placing tickets",who="Players",blocks={
        {"Where to place them","Open My tickets. Each prize has a row. Type a number under New total, or use + and -. Use rest puts all your remaining tickets on that row. Choose a prize name to see what's in it."},
        {"Save tickets to submit","Nothing counts until you choose Save tickets and see Entry confirmed. The Confirmed column shows what the host has accepted. Reset edits throws away unsaved changes."},
        {"Changing your mind","Clear sets a prize’s new total to zero. You can reassign those tickets to other prizes. Choose Save tickets to submit your changes, or Reset edits to keep the confirmed totals."},
        {"Reading the odds","Odds are your share of the tickets on that prize right now. They move as other players place tickets, so check again before entries close."},
    }},
    {id="draw",title="Draws and fairness",who="Everyone",blocks={
        {"How a winner is picked","Each prize is its own draw. Tickets are numbered in a row, player by player in alphabetical order. If you hold tickets 21 to 40 and the roll lands in that range, you win."},
        {"The roll is public","Draw winner makes a WoW roll from 1 to that prize's ticket total, so a player with 30 of 100 tickets has a 30% chance. The game server makes the roll and anyone grouped with the host sees it."},
        {"Repeat wins","The host picks this before opening. With One win each, a player who already won is skipped in later draws. With Repeat wins, every prize is drawn on its own."},
        {"After the draw","Results lists each winner, the winning number and whether the prize was delivered. When your prize arrives, choose Confirm receipt while the host is online."},
    }},
    {id="setup",title="Host: set up",who="Hosts",blocks={
        {"Create a draft","Choose New raffle, name it, then set the entry item and how many make one ticket. Drafts stay private until you open entries. You can have several live raffles at once."},
        {"Add prizes","In Prizes choose Add prize. Pick an item with Search bags, drop one on the slot, or type an item ID. Add more items to make a bundle for a single winner. Items stay in your bags."},
        {"Settings","Setup is one page with one Save settings button. On the left, name the raffle and list up to six materials with how many make a ticket. On the right, pick Repeat wins or One win each, and how players hand items in. These lock when the raffle starts."},
        {"Pick materials","Mail needs exact item names. In Setup, drop an item on a material box or focus the box and Shift-click the item. Check any spelling warning, then choose Save settings."},
        {"Timing (optional)","Opens: When I start, or At a set time with Today or Tomorrow and a clock time in your local time. You must be online then. Pauses: Never, or After a time in hours and minutes. Save settings saves the timing too."},
        {"Two of the same prize","Each prize has exactly one winner. To give away two of something, save it twice or use Reorder or duplicate."},
    }},
    {id="run",title="Host: run entries",who="Hosts",blocks={
        {"Start raffle","Choose Start raffle, check prizes and rates, then Confirm. This shares the board with guild members who have Guild Raffles. It does not post in guild chat."},
        {"Announce","Announce writes an invitation for you to copy. Choose Select message, press Ctrl+C, then paste it into guild chat yourself with /g. Guild Raffles never posts in chat on its own."},
        {"Record what players turn in","On Entries, type a name, the quantity received and any extra tickets, then choose Add entry. Unique first names work. History lets you undo the last change."},
        {"Mail donations","At the mailbox, choose Entries, then Mail. Turn on mail preview and choose Scan. Each row totals one material in one letter. Credit one row or use Credit all for eligible rows across every page. Undo reverses only the last row."},
        {"Check earlier credits","Check credit and Review stay out of Credit all. Check History before collecting items. Choose Add separate delivery only for a completely new row. If some items already counted, enter just the missing quantity manually."},
        {"Players without the addon","Once the raffle has started, open Entries, then View players, pick the player and choose Place tickets. Tickets you place for someone show a * beside them."},
        {"Pause and close","Pause stops ticket changes while you check things. Review entries lists unused tickets and empty prizes. Close entries locks entries so no tickets can change, then a Results tab appears where you draw."},
    }},
    {id="finish",title="Host: draw and deliver",who="Hosts",blocks={
        {"Draw winners","Results lists every prize. Choose Draw winner for one, or Draw all. Empty prizes are skipped. Finish the current roll or Draw all before drawing in another raffle."},
        {"Tell the guild","Announce winners writes the results for you to copy and paste into guild chat yourself. More, then Copy report, gives you text to share anywhere else."},
        {"Deliver prizes","Open any mailbox and Guild Raffles lists what you still owe. Fill in adds the winner and a subject; attach the items and press Send. Once everything in a prize is mailed, it's marked delivered. For trades or gold, choose Mark delivered."},
        {"Run another raffle","Use New raffle or More, then Copy raffle. Give each board a distinct name. Each has its own tickets, timer and winners."},
    }},
    {id="fix",title="Troubleshooting",who="Everyone",blocks={
        {"I can't see the raffle","The host has to be online with Guild Raffles. Choose Refresh on the raffle list. Check that you both run the same version and Guild sync is on in Settings."},
        {"My entry isn't confirmed","Only the host's copy counts. If it times out, choose Refresh, then check the Confirmed column in My tickets before saving again."},
        {"A name won't match","Type the full character name. When two members share a first name, the last name is required."},
        {"It says Saved copy","You're looking at your last saved copy of the board. It may be out of date until the host is back online."},
        {"Use the same version","Everyone in the raffle should run a matching Guild Raffles version. Yours is shown at the top right of the raffle list."},
    }},
    {id="words",title="Words and buttons",who="Everyone",blocks={
        {"Raffle status","Draft: private to the host.  Entries open: tickets can be placed.  Paused: placing is on hold.  Entries locked: drawing has started.  Complete: all draws are done."},
        {"Sync and Refresh","Sync for hosts and Refresh for players swap the latest board with other Guild Raffles users in the background. Neither one posts in chat."},
        {"Prize and bundle","A prize is one draw with one winner. A bundle is a prize made of several items that all go to that winner."},
        {"The * mark","A * beside tickets means the host placed them for that player."},
        {"Archive and Remove","In Past, Archive hides a raffle from All until you choose Restore. Remove deletes your local copy after confirmation. The host keeps the original."},
    }},
    {id="privacy",title="Privacy and chat",who="Everyone",blocks={
        {"What others can see","Open raffles, credited names, placed tickets and results are visible to guild members with Guild Raffles. Drafts stay on the host's character."},
        {"What posts in chat","Nothing. Guild Raffles never types in chat. Announce gives the host text to paste themselves. Boards and tickets travel as hidden addon messages that only Guild Raffles users receive."},
        {"Mail","Mail preview is off by default. Scans check the sender, remaining time, COD and return status, and attached items. The addon never reads mail bodies, takes items or sends mail."},
        {"Opting out","Turn off Guild sync in Settings to stop sending and receiving raffle updates on this character."},
    }},
}

local CHARS, LINE, HEAD, GAP, BUDGET = 82, 17, 24, 14, 362
-- Greedy word wrap, the same way the game breaks lines, so boxes are tall enough.
local function height(text)
    local lines=0
    for part in (text.."\n"):gmatch("(.-)\n") do
        local width=0
        lines=lines+1
        for word in part:gmatch("%S+") do
            if width>0 and width+1+#word>CHARS then lines=lines+1; width=#word
            else width=width+(width>0 and 1 or 0)+#word end
        end
    end
    return lines*LINE+8
end
local function pages(topic)
    if topic.pages then return topic.pages end
    local list,current,used={},{},0
    for _,b in ipairs(topic.blocks) do
        local h=HEAD+height(b[2])+GAP
        if used+h>BUDGET and #current>0 then list[#list+1]=current; current,used={},0 end
        current[#current+1]={b[1],b[2],height(b[2])}
        used=used+h
    end
    list[#list+1]=current
    topic.pages=list
    return list
end

function G.docs()
    local index=G.helpTopic or 1
    local topics=G.helpTopics
    if not topics[index] then index=1 end
    G.helpTopic=index
    for i,t in ipairs(topics) do
        button(26,140+(i-1)*42,188,36,t.title,function()
            G.helpTopic=i; G.offsets.help=1; G.notice(""); G.render()
        end,i==index and "active" or "quiet")
    end
    local topic=topics[index]
    rect(226,140,668,436,panel)
    label(248,152,420,32,topic.title,20,mint)
    label(248,184,420,20,"For "..topic.who:lower(),12,lilac)
    local list=pages(topic)
    local offset=page("help",#list,1,766,158)
    local y=214
    for _,b in ipairs(list[offset+1] or {}) do
        label(248,y,624,HEAD,b[1],15,gold)
        label(248,y+HEAD,624,b[3],b[2],14,white,"LEFT",true):SetJustifyV("TOP")
        y=y+HEAD+b[3]+GAP
    end
end
