# Incoming mail credits are disabled for V1

Guild Raffles can award the same donation twice after a mailbox timer refresh. That changes ticket balances and can affect the draw. **Record donations manually in Entries.** Check the sender, materials and quantities against History and your own records before entering the uncredited amount. For crafting reagents, enter the quantities per tier or select **Use points** to enter a weighted total.

The build flag `G.features.mailCredits` in [Raffle.lua](Raffle.lua) defaults to `false`. It hides Mail preview, Entries → Mail and More → Import mail. It also blocks scans, individual credits, reviewed credits and Credit all even if a character previously enabled Mail preview. Saved preferences, receipts and balances remain intact. Disabling the feature does not repair earlier overcredits. Check totals before drawing and use **Entries → View players → Correct totals** if needed.

Hosts can still request donations by mail. The outgoing prize helper in [Delivery.lua](Delivery.lua) remains enabled. It prepares outgoing messages and tracks items the host sends.

## Reproducing the duplicate credit

The following offline scenario produced **60 cloth credited for 40 received** in the released 0.4.2 ZIP and the development build with mail credits enabled. No letter arrived or left during the test.

1. Load two letters from the same sender. Each contains one stack of 20 Linen Cloth. The newer letter has 86,400 seconds left and the older one has 86,395.
2. Advance the mock clock five seconds while holding both countdowns fixed. Scan and credit the newer letter. The ledger now shows 20.
3. Advance another five seconds. Refresh both countdowns to reflect all ten elapsed seconds. They now read 86,390 and 86,385.
4. Scan again. Both rows offer Credit. Confirm **Credit all 2**. The ledger reaches 60. Selecting only the newer letter also credits it twice.

With a continuously running countdown or a countdown that stayed frozen throughout, the two-row batch was unavailable. The failure occurred on refresh. A live Forever observation showed a 272-second drop over 205 elapsed seconds. That observation does not establish when timers refresh or whether every letter refreshes together. The two-letter reproduction uses simulated timing. The frequency in game is unknown.

## Why the safeguards miss it

- **No stable letter identifier.** The inbox slot can change. [Workflows.lua](Workflows.lua) groups receipts by sender and material and compares stack sizes, quantities and estimated expiry. It computes expiry from server time plus the reported time left. Cached countdowns move that estimate.
- **A neighboring letter can hide a receipt.** In the example the newer letter's estimated expiry moves back five seconds, exactly onto its neighbor's previous estimate. Within the ten-second tolerance, `candidate` can discard the real receipt as a better match for the neighbor without requiring review. The fresh scan before confirmation sees the same misleading values.
- **Review can also hold genuine donations.** A new delivery can resemble an earlier one, especially after collection or a partial withdrawal. Tightening the matching rules can increase manual review. Matching on sender and contents alone cannot resolve identical letters.
- **Receipts do not cover every entry.** Manual entries have no inbox receipt. The cross-raffle check runs only on reagent scans and requires a saved item ID. A subsequent named-material scan misses a reagent credit. A reagent scan misses old receipts without item IDs. A clean scan cannot prove that a delivery has never been credited.
- **Bulk undo is limited.** Credit all posts material rows separately. Undo reverses only the last eligible change. A host may need to reconcile several totals manually.

## Before reconsidering the flag

Keep the flag off in distributed builds while evaluating changes. The offline mail fixtures in [tests/raffle.lua](tests/raffle.lua) and [tests/reagent_core.lua](tests/reagent_core.lua) opt in explicitly. The default-build test also checks an upgrade with an old enabled preference and a saved receipt.

- Verify live timer behavior during an open mailbox session and after reopening. Compare server time and time left for multiple letters.
- Check both directions between named-material and reagent raffles. For older receipts, use the saved material rule. Show the original raffle, credited quantity and award alongside any possible match so the host can verify it against the correct history.
- Show item identity and quality during review, include a tooltip and preserve the previous rate as a suggestion for repeated unlisted reagents. Review eligibility on each delivery.
- Test the reproduction above, identical replacement letters, partial withdrawals, mixed materials, reordered slots, reloads, legacy receipts and multiple raffles. Ambiguous rows must stay out of automatic bulk credit. Genuine new deliveries must remain reviewable.
- Subject tags could help updated donors, but missing, edited or reused tags still need handling. Preserve a separate receipt for each material.
- Collecting attachments during credit would change the host's workflow. It would need confirmed transfer results, recovery after interruptions, safe handling of previously credited mail, and a plan for failed ledger updates. Undo cannot return items to a letter. Neither proposal is implemented.
