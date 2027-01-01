<img src="assets/GuildRaffles.png" width="112" alt="Purple gift with a gold raffle ticket">

# Guild Raffles 0.4.4

Host guild raffles, manage tickets, and draw winners in-game. Guild Raffles for WoW Forever is the new name for GuildDraw. Players on GuildDraw 0.3.0 or 0.3.1 and Guild Raffles 0.3.2 can still share boards with you. Hosts can run simultaneous raffles starting with 0.4.0. Upgrade between events if anyone uses an older version.

## Installation and upgrades

Extract the main ZIP into `World of Warcraft/_forever_/Interface/AddOns`. Check for `GuildRaffles/GuildRaffles.toc` and restart the client.

**Upgrading from GuildDraw?** Exit WoW and back up your WTF folder first. Replace the old `Interface/AddOns/GuildDraw` addon with the **GuildDraw data loader** from the [separate migration ZIP](https://github.com/Jvb182/GuildRaffles/raw/refs/heads/main/compat/GuildDraw-Migration.zip). Leave your saved variables in WTF in place. Enable the loader and Guild Raffles together before your first login on each character. After checking your boards and settings, log out normally. Once all characters have migrated, you can disable the loader. Existing Guild Raffles saves take precedence.

## Getting started

Left-click the purple minimap gift to open or close the window, right-click for raffles, or drag it to move it. Use `/guildraffles`, `/raffle` or `/gr` if the button is hidden. The old `/guilddraw` and `/gdraw` commands still work.

New to Guild Raffles? Choose the **Help** bookmark on the list or inside a raffle, or type `/guildraffles help`. It has short pages for players and hosts, a troubleshooting page and a glossary. Help and Settings show the installed version.

Want to see the player side first? `/guildraffles demo` adds three practice raffles from made up hosts on your character only. You can place tickets, browse results and confirm a prize without sending anything. `/guildraffles demo clear` removes them.

Want to try hosting first? `/guildraffles test` opens **New raffle** with **Test raffle: on**, or turn it on there yourself. A test raffle stays on your character: nothing about it is sent to the guild, it never appears for other players, and draws roll inside the addon instead of with a WoW roll in chat. Credit made-up players in **Entries**, place their tickets from **View players** with **Place tickets**, then close entries and draw. Test raffles are marked **Test** in the list. They have no assistant or hosting transfer, never appear in the prizes-to-send mail panel, and a copy of a test raffle is also a test raffle.

Select a raffle on the left page to preview the host, prizes and your ticket balance on the right. Choose **View** to open it, **Resume draft** to continue setup, or **Results** in the Past list. Practice raffles are labeled in the list. **Clear search** keeps the current tab selected. Use the bookmarks down the left edge to switch pages. **More** opens tools for your role, including the rules, history and reports. Long tables and reports use the full sheet.

Drag the book by its header to move the window. Drag the dotted bottom-right corner to resize it. Guild Raffles remembers the size for each character. Right-click the dots to restore the default size and center the window.

Compact windows have an All prizes list and a focused prize view. Larger windows show up to eight prizes per page. Hosts can select **Unused** on the Entries overview to bring unused tickets to the top. Select it again to restore player name order.

Use `/guildraffles help` for the help pages and `/guildraffles settings` for character preferences.

## Character settings

| Setting | Default | What it controls |
| --- | --- | --- |
| Raffle reminders | On | Show local notices for host reminders when you have unused tickets. |
| Minimap gift | On | Show the draggable gift. Its position is saved separately. |
| Guild sync | On | Exchange boards and bids with the current guild. Turn it off to stop sending and receiving updates. |
| Show help on startup (Startup) | Off | Open the help pages the first time you launch from the minimap each login. |

## Place your tickets

1. Open `/guildraffles list`, choose **Taking entries** if the list is long, and check the host and title. Choose the raffle, then **View**. The preview shows how many tickets you still have to place. Use **Refresh** while the host is online if the board is missing.
2. If entries are open and you have tickets left to place, you’ll start on **My tickets**. Otherwise, choose that tab to see your balance. Check the header for the win rule, hand-in method and local pause time. With no timer, the host closes entries manually. If the host hasn’t specified mail or trade, ask before sending anything. Use **Entries → Find me → Breakdown** to check your credits.
3. Select a prize in **Prizes**. **All items** shows the complete list and notes. Hover for tooltips, click to inspect, or Shift-click with a chat input open to insert the link. Links represent base item IDs. Put special variants in the notes. The chance button jumps to your ticket range if you have entries in this draw.
4. For one prize set a total and **Save tickets**. For several, use **My tickets** to edit the whole plan together. If another prize has edits, **Review changes** shows the number of changes and opens the ticket plan. Check the + and − amounts beside new totals across all pages. **Use rest** assigns the remaining tickets to a row. **Clear** sets that prize’s new total to zero. Choose **Save tickets** to submit the change or **Reset edits** to restore the last confirmed plan. Unsaved changes stay on this character during the session while the raffle remains open. A pause, changed player record, guild change or reload can invalidate them.
5. Wait for **Entry confirmed**. The line at the bottom of the window always tells you the next step. Only the host's copy counts. If a submission times out, use **Refresh entries**. Resubmission waits for a response from the host. Verify the confirmed column in **My tickets** before retrying. Pausing or locking invalidates unconfirmed entries. A delayed message from before a pause cannot place a bid after Resume. **Results** shows all winners, winning numbers and delivery status.

## Run several raffles at once

Choose **New raffle** or type `/guildraffles new` while another raffle is live. Give each raffle a distinct name so players can pick the right one. Use **All** to switch between boards, including paused and locked raffles. **Taking entries** shows only raffles accepting tickets.

Each board has its own prizes, ticket balances, entry confirmations, timer, assistant and winners. You can schedule overlapping events and pause, close or transfer one without interrupting the rest. Players can save entries on a second board while the first awaits confirmation. Use **Refresh** on a specific board to catch up on missed results.

Finish the current roll or **Draw all** before drawing on another board. WoW reports the roller and ticket range without the raffle name. If a roll goes missing, resolve it in **Draw controls** before drawing the same range elsewhere.

## Host a live event

**Setup** is a single page. The left side holds the raffle name and materials. The right side holds **Winners** (**Repeat wins** or **One win each**), **Hand-in** (**Ask host**, **Mail**, **Trade** or **Either**) and optional **Timing**. One **Save settings** button saves all of it, and the choices appear in the invitation and on the board. **Prizes** holds everything being given away. **Entries** is where you record items received, check players and manage ticket placement. **More** contains reports, history and other occasional tasks.

1. Run `/guildraffles new`. Choose **Specific materials** or [**Crafting reagents**](#guild-crafting-reagents). For specific materials, enter the name, entry item and units per ticket, then **Create draft**. The draft opens on **Prizes**. To change the rules, go to **Setup**. You can set up to six different rates. Use **+ Add material** for each material, then **Save settings** once. Check the effect on existing ticket totals before confirming. A material with credits cannot be replaced. Save or reset unfinished rules before opening or scheduling. To use exact in-game item names, drag the item from your bags onto a material box, or click the box and Shift-click the item, to fill in its name. If **Not in bags: check spelling** appears, check the name before saving. This warning can also appear for a correct name if the item is absent from your bags and the game has no cached details.
2. In **Prizes**, choose **Add prize** for one item or stack. Set the quantity, then use **Search bags**, drag the item onto **Item ID**, Shift-click a bag item with the field focused, or type its ID. Leave the name blank to use the item name. Choose **Save prize**. For two winners of the same item, save two separate prizes or use **Reorder or duplicate**.
3. Choose **Add prize** for several items that go to one winner. Name the bundle, add items or describe a custom reward, and choose **Save prize**. Dropping the same item again adds to its total. Edit **Total** to replace the quantity. **X** removes a row. Use **Preview prizes** to check the list. Switch tabs freely while editing a prize or entry. **Cancel** discards the current prize edits.
4. In **Entries**, record items received as described below. **Start raffle → Confirm** fixes prizes and rates and shares the board. Under **Timing** in Setup, **Opens** can be **When I start** or **At a set time** (Today or Tomorrow, hour, minute, AM/PM, in your local time). **Pauses** can be **Never** or **After a time** in hours and minutes. The host must be online at the opening time. A set opening time needs prizes and no unfinished edits. If a board cannot open at its scheduled time, or the client misses that time by more than five seconds, it stays private. Open it manually or set a new schedule.
5. To place bids for a guest without the addon, choose **Entries → View players → player → Place tickets**, verify **For** and check **Their tickets**. An asterisk identifies host-entered bids. Use **More → Copy report** for a text copy that you can share yourself. Guests without the addon cannot see live updates.
6. **Pause** and **Resume** are on Entries. Use **Entries → Review entries** to see unused balances and empty prizes. **Check sync** requests a receipt from compatible credited players. It cannot prove that everyone is present. **Remind players** sends an addon reminder to clients with unused tickets and reminders enabled. A known pending bid blocks locking. Wait for confirmation or check sync again. Pausing rejects unconfirmed entries and disables reminders. Before locking, check Entries with the players. You may cancel with confirmation or reopen a lock before the first result.
7. In **Results**, click **Draw winner** per eligible prize, or use **Results → Draw all**. The board assigns consecutive ticket ranges alphabetically. With one win each, earlier winners are excluded from subsequent draws. Empty prizes are skipped. A sole ticket wins automatically.
8. Deliver each prize. Open any mailbox and Guild Raffles shows a **Prizes to send** panel beside it: **Fill in** adds the winner's name and a subject, you attach the items and press Send yourself. Guild Raffles adds up what each mail carried and marks the prize delivered once everything in it has gone out, even across several mails. If a mail matches several prizes, check the raffle name and mark the correct prize manually. Use **Mark delivered** for trades, gold or notes-only prizes. The raffle list and Results show how many prizes you still owe, and you get a private chat reminder at login. Guild Raffles never sends mail on its own. **Past** lists saved completed or cancelled boards. **Archive** hides one from the main list and **Restore** brings it back. **Remove** removes only a local participant copy after confirmation. After receiving the entire prize, the winner can choose **Results → Confirm receipt → Received everything** while the host is online. Choose **Cancel** to leave the delivery unchanged. Confirmed deliveries are final. **More → Copy raffle** reuses prizes and rates without players or results. In **Past**, **Ask hosts for older raffles** at the bottom of the list requests retained older boards in order from online hosts. Use **Search** in the raffle list to filter by title, host or status. **More → Copy report** offers Entries & results, Prize list and History. Scroll through the preview, choose **Select all text** and press Ctrl+C. Copy longer reports one page at a time.

### Discard a draft

Open the draft with **View**, then choose **More → Discard draft**. Check the raffle name and choose **Confirm**. This permanently removes that draft, including its prizes and credits. Other raffles are unaffected.

## Entries and mail

**Record donations manually in Entries.** Hosts can still request items by mail or trade. For mail, check the sender and attachments yourself and compare them with History before recording a delivery. This build disables [inbox scanning and mail credits](MAILBOX.md) because a timer refresh can cause duplicate credits. Existing entries and the outgoing prize helper are unchanged.

Select a player in **Entries > View players** and choose **Add entry** to start a new delivery with their name filled in. Use **Entries** to record a first entry. At five cloth per ticket, 42 cloth earns eight tickets with two left over. For three more cloth, enter 3. The result is 45 cloth and nine tickets. Extra tickets also add. For multiple materials, click the material selector to cycle rates. Leftovers carry within each material. Save the current quantity before switching. Click any player row to review placements, correct totals or place tickets on their behalf.

A first name is accepted. Guild Raffles checks Entries and the available guild roster. Shared first names require a surname. If a full name cannot be resolved, the host can place bids until **Entries → View players → Correct totals** links the full name. Check the credited identity.

**Correct totals → Save correction** replaces the totals for that material and extra tickets. It can also correct a name. If the new total is below the tickets placed, click **Adjust entries**, free the indicated number of tickets and confirm. Return to **Correct totals → Save correction** to finish the correction. During a pause, the host can reduce placements for an overallocated correction without reopening entries. Increases are blocked until entries resume.

To fix duplicates, select the duplicate in **Entries → View players → Merge records**, then pick the player to keep. Check both names before confirming. All entry items, extra tickets and ticket placements move to the player you keep.

**Remove player** deletes their credits from this raffle after all their entries have been withdrawn. **More → History & undo** lets the host undo the most recent credit change if no other change intervened.

### Guild crafting reagents

Choose **New raffle → Crafting reagents**, enter a name, then **Create draft**. The default hand-in method is mail. An unscheduled draft with no credits or unfinished edits can also switch entry type in **Setup**. Confirming the switch replaces the previous material rates.

| Eligible reagent | Tickets per item |
| --- | ---: |
| White / Apprentice | 1 |
| Green / Journeyman | 2 |
| Blue / Expert | 5 |
| Scarce, regardless of color | 10 |

Verify the sender belongs to the guild and the materials are eligible. In **Entries**, enter quantities for White, Green, Blue and Scarce. Count Scarce items once, regardless of color. Ten white items, three green items, two blue items and one Scarce item earn 36 tickets. Check the preview and choose **Add entry**. For entries the host records by tier, History includes the counts. An assistant sends the host the calculated points and separate bonus, so only those totals appear in History. **Use points** accepts a previously calculated total. Corrections use total points. Keep bonus tickets separate and count only items you have not already recorded.

## Hosting, trust and recovery

- WoW carries addon messages on the guild channel. Boards are scoped by the guild club ID and saved separately per character. If the ID is unavailable, sync waits. Legacy saves keyed only by guild name are kept separate. Open boards, named credits and bids are visible to the guild. Drafts are private.
- The host's character must be online to validate entries and draw. **More → Host & assistant** authorizes one trusted character to add entries for the primary item and extra tickets while both are online. Check History for acceptance. A concurrent change may invalidate the request.
- A transfer offer freezes the original board. The original host can withdraw and resume while the offer is pending. The named assistant chooses **More → Accept hosting**, which saves an inherited draft and sends acceptance to the original host. Only the original host can finalize the transfer. If interrupted, use **Retry acceptance**. After confirmation the original board closes permanently. Open the inherited draft under its new board ID and have players switch. If the recipient discards the unopened draft, they can accept again from the original board. The new host receives the shared ledger and recent history. Private inbox records stay with the former host.
- Live draws use the host's WoW roll. Group with observers to witness system rolls. If you are viewing a locked board when the host rolls, Guild Raffles can flag a matching number and range from your system chat. This is supporting evidence only. A missed roll blocks further draws on its board and survives normal reloads. In **Draw controls**, enter the witnessed number or explicitly choose **Retry missing roll** after checking system chat. Manual results are labeled. Resetting an undelivered result logs the previous winner and ticket. With one win each only the latest draw can be reset. Archived results are final. The host and their record of entries and rolls are trusted.
- Capacity is 24 prizes, 12 item types per prize, 200 players and 100,000 tickets per raffle. Up to 30 boards are retained per character and guild. The host retains up to 400 recent events and shares the latest 16. The hand-in method and reagent policy each use one shared slot when present so older clients can read them in History. Use an updated client for hosting reagent raffles. Offline copies may be stale.
