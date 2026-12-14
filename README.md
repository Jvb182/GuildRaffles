# GuildDraw

One WoW Forever addon for the raffle host and the guild. Extract the ZIP into `World of Warcraft/_forever_/Interface/AddOns` so the file path ends in `GuildDraw/GuildDraw.toc`. Start WoW and look for the purple gift on your minimap.

## Place your tickets

1. **Right-click the gift** for the raffle list. Find your host's raffle marked **Entries open** and click **Open**. If it isn't listed, click **Refresh** while the host is online.
2. Check **tickets left** in the upper right. The host records donations manually. If your balance looks wrong, check your name in **Ledger** with the host.
3. In **Bundles**, choose a prize on the left. Click **All items** to see the full contents, then **Back to entries**. You can see who else entered and their chances.
4. Enter the total tickets you want on that bundle and click **Save entry**. Wait for **Entry confirmed**. For example, with 42 tickets, save 20 on Pets, then choose Professions, click **All** and save the remaining 22.
5. Until the host locks entries, you can change your total and save again. **Clear** followed by **Save entry** withdraws your tickets from that bundle. Edits replace your previous total.

**Left-click** the gift to close or resume GuildDraw. Hover for your current board and ticket balance. Drag the gift along the minimap edge to reposition it for this character. If your UI hides minimap buttons, use `/guilddraw list` or `/gdraw`.

## Try a draw in private

Type `/guilddraw demo`. You have 42 tickets. Try 20 on Feathers & fur and **All** on Enchanting essentials. Click **Save entry** after each choice. Check **Ledger**, then **Organize → Lock entries → Confirm**. Click **Draw winner** on each bundle. Demo draws use local random numbers. **Reset demo** starts over.

## How the guild shares a board

**Use GuildDraw 0.1.4 or later on every character for raffles with first-name-only credits.** Versions 0.1.2 and 0.1.3 can only read boards with full character names. GuildDraw uses WoW's guild club ID to separate saved boards and check every sync message. If WoW hasn't supplied your guild ID yet, live sync waits. You can still practice with `/guilddraw demo`.

Boards from 0.1.0 and 0.1.1 only stored a guild name. GuildDraw keeps those saves separate and never publishes them automatically. If you were testing a raffle on an older version, recreate it on the new version before taking live entries.

Everyone installs the same addon. The character who creates the raffle is its host. The host's copy keeps the official ledger. WoW carries GuildDraw messages through the guild channel without putting them in normal chat. There is no separate website or server to set up.

For example, if you have 42 tickets and save 20 on Pets, your addon requests that total. The host checks your character, balance and last entry change. Once accepted, the host sends the updated board to the guild. Everyone can see your 20 tickets, and you have 22 left. Wait for **Entry confirmed** before treating an entry as final.

If the host disconnects, you can still inspect your last saved copy. When the same host character returns, click **Refresh** and check the ledger before trying again. The host should leave time for everyone to see the results before starting a new raffle. A successful send cannot guarantee that every guildmate received it.

## Run your guild raffle

1. The organizer types `/guilddraw new`, names the raffle, and chooses an item and how many earn one ticket. One host character owns the raffle. Stay online on that character during the event.
2. In **Organize**, name a bundle and choose a category. Click **Add items** to open the item list on the right. Set **Add qty** and drag a bag item onto **Item ID**, or click the field and Shift-click an item. You can also type an ID and click **Add item**. Add any prize notes on the left, then click **Add bundle**.
3. Check donations in your mailbox or trades. Enter the player's **first name or first and last name**, cumulative donated units, and any extra tickets, then **Set totals**. For example, at five cloth per ticket, 42 cloth earns eight tickets. Set the new total to 45 when three more arrive. **Ledger → Edit credit** loads the old totals. GuildDraw never collects mail, transfers items, or delivers prizes.
4. Click **Open entries** and confirm. Guildmates with the addon type `/guilddraw` and select your board. **Refresh** requests a new copy. The ledger and all bids are visible to the guild. For someone without the addon, choose **Ledger → their name → Place entries** and save their choices. An asterisk marks host-entered bids.
5. Each player sets their desired total on each bundle. Save zero to withdraw. Wait for confirmation before moving to another bundle. Everyone can inspect each player's credits, unspent tickets, bids and per-bundle odds.
6. Confirm everyone sees the same revision and totals. Lock entries once. The board assigns consecutive ticket ranges in character-name order. The host clicks **Draw winner** per bundle. A single entry wins automatically. Empty bundles are skipped. Each bundle is independent, so the same player can win twice.
7. Live draws use the host's WoW roll from 1 to the number of tickets. GuildDraw sends the winning number and everyone computes the winner from the ledger. Group up to witness the original system roll in chat. The addon trusts the host's client and the host's donation records. Distribute prizes manually.

## Change an item quantity

While the raffle is a draft, choose **Bundles → select a bundle → Edit**. In the **Total** box beside the item, type the exact amount or click **−** or **+**. To change Liferoot from 1 to 100, type `100` and click **Save bundle**. Dragging Liferoot in again adds more to the current total. The **X** removes that item.

For a new bundle, use the same controls and click **Add bundle**. **Close items** takes you back to donations without saving the bundle. Opening entries locks the prize list.

## Names and donations

Enter `Robin` and GuildDraw looks for a match in this raffle and the available guild roster. If two players share that first name, enter `Robin Vale` to choose one. Check the confirmation for the name credited.

If there's no match, the host can still credit `Robin` and use **Ledger → Place entries**. To let Robin place their own entries, open **Ledger → Edit credit**, add the surname and click **Set totals**. The existing bids carry over.

## Testing notes

The quick preview lists up to four item types. **All items** shows the complete list and notes. Hover for the WoW tooltip, click for details, or Shift-click with a chat input open. Item links use base item IDs. Include any variant or special stats in the prize notes.

This test build supports 24 bundles, 12 item types per bundle, 200 players and 100,000 tickets per raffle. The last 30 boards are saved per character and guild. The host shares the current board. An offline copy may be stale.

The Lua 5.1 tests in `tests/raffle.lua` use the sibling Taskboard workspace's WoW Forever mock. Run them from this folder.
