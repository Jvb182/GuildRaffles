# GuildDraw 0.2.0

One WoW Forever addon for a guild raffle, from donations to delivery. This is a test build. All participants who want the live board should use 0.2.0 together. Older versions use a different message format.

Extract the ZIP into `World of Warcraft/_forever_/Interface/AddOns` and check that the file ends in `GuildDraw/GuildDraw.toc`. Restart the client. Left-click the purple minimap gift to open or close, right-click for raffles, or drag it to move it. Use `/guilddraw` or `/gdraw` if the button is hidden.

## Practice privately

- **Try bidding** with `/guilddraw demo`. Open **Tickets**, enter 20 for Feathers & fur and click **Rest** beside Enchanting essentials. Check the remaining balance and choose **Confirm all entries**. Try moving some of the 42 tickets between prizes in one save.
- **Try hosting** with `/guilddraw practice`. Add a bundle and a donor, then **Open entries → Confirm**. Select the donor in **Ledger → Play as** to practice bidding. **Host view** takes you back to organizing. Review, lock and draw. Practice uses local random numbers, skips mail and never shares the practice board. Reset demo replaces the practice session with sample data.
- **Guide** is available through `/guilddraw help`. Use `/guilddraw settings` to set personal preferences. To avoid any live sync while practicing, turn **Guild sync** off before practice. An existing live host still needs to finish or transfer the event first.

## Character settings

| Setting | Default | What it controls |
| --- | --- | --- |
| Mail preview | Off | Enables the host’s manual Scan button. Turning it off prevents mailbox reads. |
| Raffle reminders | On | Show local notices for host reminders when you have unused tickets. |
| Minimap gift | On | Show the draggable gift. Its position is saved separately. |
| Guild sync | On | Exchange boards and bids with the current guild. Turn it off for local use. |
| Show guide on startup | Off | Open the guide the first time you launch from the minimap each login. |

## Place your tickets

1. Open `/guilddraw list`, choose **Active only** and check the host and title. Use **Refresh** while the host is online if the board is missing.
2. Check **tickets left**. Use **Ledger** to search for a name. **Breakdown** shows how each material earned tickets. If you have no credit, ask the host to check your donation and character name.
3. Select a prize in **Bundles**. **All items** shows the complete list and notes. Hover for tooltips, click to inspect, or Shift-click with a chat input open to insert the link. Links represent base item IDs. Put special variants in the notes. **Mine** jumps to your ticket range if you have entries in this draw.
4. For one prize set a total and **Save entry**. For several, use **Tickets** to edit the whole plan together. **Rest** assigns the remaining tickets to a row. Zero withdraws that bid. **Reset edits** restores the last confirmed plan. Unsaved bids are temporary.
5. Wait for **Entry confirmed**. Only the host's ledger counts. If a submission times out, refresh and inspect the ledger before retrying. After a pause or lock, late entries can be rejected. **Results** shows all winners, winning numbers and delivery status.

## Organize a live event

1. Run `/guilddraw new` to create a private draft. Use **Raffle settings** for the name, up to six materials with different rates and either repeat wins or one win per player. Save each rate separately. Changing a rate recalculates everyone's earnings. For mail matching use exact in-game item names. You can prepare multiple drafts and open one live event per host character.
2. In **Organize**, name a bundle, choose a category and use **Add items** or write prize notes. Set **Add qty** and drag an item onto **Item ID**, Shift-click an item with the field focused, or type an ID and click **Add item**. Use **Add bundle** to save. Use **Tools → Manage prizes** to search cached bag items, duplicate and reorder prizes.
3. To change Liferoot from 1 to 100, select **Bundles → Edit**, type 100 in the item's **Total** box, then **Save bundle**. Dropping it again adds to the existing quantity. The X removes an item. **Close items** returns to donations. Unfinished bundle and donation fields on a live host's board are saved per character and guild during normal logout or reload.
4. Record credits as described below. **Open entries → Confirm** fixes prizes and rates and shares the board. A schedule can open the draft after a delay and pause entries after a duration. The host must be online. Zero means manual opening or no cutoff. Finish all edits before scheduling.
5. To place bids for a guest without the addon, choose **Ledger → player → Place entries**, verify **For** and use **Tickets**. An asterisk identifies host-entered bids. Use **Tools → Copy report** for a text copy that you can share yourself. Guests without the addon cannot see live updates.
6. Use **Tools → Review entries** to see unused balances and empty prizes. **Check sync** requests a receipt from compatible credited players. It cannot prove that everyone is present. **Remind players** sends an addon reminder to clients with unused tickets and reminders enabled. Pause and check the ledger before locking. You may cancel with confirmation or reopen a lock before the first result.
7. In **Bundles**, click **Draw winner** per eligible prize, or use **Results → Draw controls → Draw all**. The board assigns consecutive ticket ranges alphabetically. With one win each, earlier winners are excluded from subsequent draws. Empty prizes are skipped. A sole ticket wins automatically.
8. Check results, distribute each prize manually and mark it delivered. **Tools → Copy raffle** reuses prizes and rates without donors or results. **Fetch past raffle** retrieves retained older boards in order from online hosts.

## Donations and mail

**Add donation** adds one delivery. At five cloth per ticket, 42 cloth earns eight tickets with two left over. For three more cloth, enter 3. The result is 45 cloth and nine tickets. Extra tickets also add. Click the material selector to cycle rates. Leftovers carry within each material.

A first name is accepted. GuildDraw checks the ledger and the available guild roster. Shared first names require a surname. If a full name cannot be resolved, the host can place bids until **Ledger → Edit credit** links the full name. Check the credited identity.

**Edit credit → Set totals** replaces the totals for that material and extra tickets. It can also correct a name. Reduce bids before lowering credit below the amount spent. **Tools → Donor tools** merges the selected record into an existing donor or removes an unspent donor. **History & undo** lets the host undo the most recent credit if no other change intervened.

**Mail preview is optional.** Enable it in Settings, open your mailbox, then choose **Organize → Mail → Scan**. Review the sender, item and quantity, then confirm each credit. GuildDraw reads attachment metadata for matching materials, skips COD and returned mail and rechecks before applying a credit. It never collects attachments, reads mail bodies, sends mail or automatically credits on receipt. Duplicate checks use sender, item, stack size and occurrence within the scan. Identical stacks and mailbox changes can be ambiguous. Check History and use manual credit when in doubt. Manual entries cannot be matched automatically.

## Hosting, trust and recovery

- WoW carries addon messages on the guild channel. Boards are scoped by the guild club ID and saved separately per character. If the ID is unavailable, sync waits. Legacy saves keyed only by guild name are kept separate. Open boards, named credits and bids are visible to the guild. Drafts are private.
- The host's character must be online to validate entries and draw. **Tools → Host & assistant** authorizes one trusted character to add primary-material donations and extra tickets while both are online. Check History for acceptance. A concurrent change may invalidate the request.
- A transfer closes the original board permanently. The named assistant chooses **Tools → Accept hosting** and opens the inherited draft under a new board ID. Players must switch boards. Check that the recipient is available first. The new host receives the shared ledger and recent history. Private inbox records stay with the former host.
- Live draws use the host's WoW roll. Group with observers to witness system rolls. A missed roll can be entered after timeout from the witnessed result in **Draw controls**. Manual results are labeled. Resetting an undelivered result logs the previous winner and ticket. With one win each only the latest draw can be reset. Archived results are final. The host and their record of donations and rolls are trusted.
- Capacity is 24 prizes, 12 item types per prize, 200 players and 100,000 tickets per raffle. Up to 30 boards are retained per character and guild. The host retains up to 400 recent events and shares the latest 16. Offline copies may be stale.

## Tests

From this repository run `tests/raffle.lua` under Lua 5.1 with the sibling Taskboard WoW Forever fixture. The suite uses simulated clients and checks widget bounds and collisions. It cannot validate rendered fonts, real mail data, network throttling or live system rolls.
