# Suncoast Recovery Services

**Two of a Kind** is a short co-op recovery job for a private FasterMP server. One of you checks two reports that disagree about the last two digits of a plate. The other gets the right car back to the yard. You can swap starting roles, call the turns without voice chat and compare individual credits on one shared receipt.

| Dispatch board | Crew receipt |
| --- | --- |
| ![Choose a partner and check the fee](dispatch.jpg) | ![Itemized sample slip for two crew members](receipt.jpg) |

*Interface previews use fictional players and sample data. Live two-player acceptance of this version is pending.*

## The Family Offer · Southside

Open **/recovery → Southside · Offers & owner’s desk**. A completed Sunday book gives its members an envelope. A practice book works at any rank. For Mari’s chapter, a member from the closed book must have Elite rank and a K slip. The host for the chapter’s Sunday shift needs Professional rank and a White Glove slip. Either original signer can bring the offer to the counter.

**The sale.** Choose a crew name and up to four permanent owners. The original Sunday partners are listed together. Additional nominees come from the online roster and must explicitly sign before receiving a title. Pledges are voluntary in $250 increments. Each proposed owner starts the simulation with $6,000. A short buyer can add another 24 sample deposits of $250 once. These figures are scenario inputs. No actual calls, rank, locker credits or wallet deposits are awarded. Co-owners see each other’s contributions and signatures. Only the individual sees their balance and shortfall.

All owners must sign the same $12,000 proposal, even for a $0 share. A name, roster or split change clears approvals. Pending signatures survive disconnect and do not restrict ordinary calls. A buyer may decline before closing. The last valid signature records the purchase in one journal entry, including the paper debits and title. The named business starts with $0. A member can hold one practice and one chapter title. Existing ownership cannot be sold, split, transferred or dissolved in this build.

**The first shift.** Each owner can work alone or invite one partner for a single order. The lead selects the service, the partner checks the handoff and the lead files both receipts together. Solo owners handle each step themselves. A guest receives a personal paper slip. Only owners see the company ledger. The last three entries show the service, pay per person, helper wage and net yard fee. Regular jobs never credit the business. Written reports stand in for staff and travel.

**Spend together.** Each owner has one vote. The $1,200 second phone line lets you choose the next caller. The $1,200 covered bay unlocks the paired classic files. Each $4,800 branch needs a unanimous vote, a recorded supply leg and a correct entrance report by a different owner in a group. Cancellation frees the hold. The final handoff charges once and adds a destination card, either *Missed Connection* or *Wrong Grove*. No physical building, automatic income or fleet changes are included.

[Play the closing and first shift together](PLAYTEST.md). Keep the server’s private **southside_log** with the Sunday and recovery records. Startup replays the ordered journal in pages of 32. A missing record, invalid step or uncertain write pauses the ownership desk for review. Ordinary recovery remains available. A confirmed closing survives a lost response and reload. No public purchase or live wallet calls are enabled.

## Sundays Off · Mari’s counter

An admin opens **/recovery → Sundays Off · Mari’s desk**. Start on foot in Free Roam and invite one friend or take both seats. The host can choose practice at any rank. A Professional host with a signed White Glove return can also open the chapter. It uses a separate book for the same players. A guest may join at any rank.

[Follow one full shift](SUNDAYS-PLAYTEST.md). The morning recoveries are already complete. The three requests concern a key, a release and a ride. The desk can share the customer’s note by radio, the driver checks the details and both sign. Only dispatch can withdraw an order. The desk and driver trade seats after each signed call. The host can swap them before choosing a service. Leaving before the last signature discards that unfinished call. Reinvite the same crew in the same mode to resume at the next unsigned call.

| Choice | Yard fee | Wage | Added to till |
| --- | ---: | ---: | ---: |
| Work together and match two details | $600 | $0 | $600 |
| Verify help from June, Omar or Kit | $600 | $125 | $475 |
| Use the counter, post or shuttle | $400 | $0 | $400 |

The two clean returns pay $1,500 apiece and Mari’s verified stand-down pays $600. Divide the total by crew size. Service choice affects only the paper till. After call three, anyone on the book may propose a project. The phone line or covered bay costs $1,200. Saving for a branch costs nothing. Changing the proposal cancels prior votes. Each player signs once, even on different evenings. Everyone can reopen the signed book to compare alternatives or try the chosen project’s short preview.

These entries are independent of company rank, recovery receipts, wallets and vehicle ownership. No vehicles spawn, no staff accrue wages while idle and no time passes between shifts. Project previews grant no real upgrades. One active crew can use the counter at a time. Close the shift with **Leave counter** to free it before taking another job. Closing only the overlay keeps the call open.

The private `sunday_journal` in the same Suncoast database holds the crew identity and names along with each signed service choice, proposal and vote. The server rebuilds amounts from those events. Duplicate revisions cannot file twice. An unconfirmed write pauses that book for review. If Sunday history cannot be read at startup, Sunday filing stops while ordinary dispatch remains available. Keep the database and check the server log before retrying.

## Order 006 · The Last Key

Dani hands over the night desk. Work through four rotating case files with a partner or read both copies solo. Red is the disputed pickup, blue is the night desk and the third marker is a signal post. A driver reads the sign and checks the release. A spotter corrects the address and selects the open approach, then waits for the driver to stop before opening the last lane. Route names and closures are board reports. No traffic or map geometry is changed.

[Practise on foot](LAST-KEY-PLAYTEST.md) at any rank. Full recovery needs an Elite admin host. Each participant gets a K slip and a permanent key and display jacket on their first successful return. The replay shortcuts open earlier offers with the existing rank and host checks. Guests below Elite gain their current tier award. Elite members collect night returns instead of more rep on 006.

## Order 005 · White Glove

Ellis books a luxury coupé for collection. The driver brings the appointment to the blue desk. The spotter matches the guest’s time to the correct gate and books an exit. Four hotels rotate after completed calls. Read the actual valet card carefully. The driver has to distinguish a bumper, a door and a rear quarter. The report is authored evidence and the physical car may look pristine. New damage scoring is disabled.

The courtyard takes you straight back to the blue desk. The wider exit adds a checkpoint. The host surveys the service arch far enough to add at least 15 m to the trip. The crew sees the extra distance before choosing. Drive through the arch slowly enough to get confirmation. The blue hold requires the designated driver alone in the assigned car.

The [walk-through](WHITE-GLOVE-PLAYTEST.md) is available at every rank and ends on foot. Full recovery requires a Professional admin host. The spotter can be any rank. The first signed P slip adds Ellis’s brass tag to the locker. Existing damage has a $0 deduction. The 500 rep Professional award is personal, with 400, 250 or 125 for guests at the earlier tiers. No Online XP or wallet writes.

![Sample slip with pre-existing scrape and brass tag](valet.jpg)

## Order 004 · Last Stop

Dani sees the car go past. The driver receives her second report and the spotter gets two landmarks. Relay the update, compare both signs and pin one destination. Your 75 seconds start on the pin. The driver stops on foot 8–24 m from red and checks the stop. If the report was wrong or late, the radio moves on to another lead for the same plate.

The landmark names are clues for the two parking spaces the host marked. The car moves in the story through timed reports. No moving vehicle or chase is simulated in the world. Confirm the ground is clear on both screens before placing the single parked car. If blocked, choose a fresh sighting before any placement. Stop if placement is uncertain.

A Specialist admin can invite a partner of any rank. The spotter checks the empty car. The driver signs and delivers it alone. A solo host does both jobs. Compare the S-number and individual credits, then check the night shift patch. Rookie guests earn 125 rep, Contractors earn 250 and Specialists or higher earn 400. [Run the two-player test](LAST-STOP-PLAYTEST.md).

![Last Stop map distance and lookout timer](lookout.jpg)

## Order 003 · Paid in Full

| The two reports | The signed callout |
| --- | --- |
| ![Matching a sighting to the file at red](paid-in-full.jpg) | ![A sample stand-down for two players of different ranks](stand-down.jpg) |

*Browser previews with sample data. Check the [Alpha 4 field guide](LAST-STOP-PLAYTEST.md) for the in-game test.*

Your company standing comes from signed slips. Four vehicle returns at 125 each qualify the host for Contractor. A qualified admin can invite a friend at any rank. Open a case at two marked stops on foot. Match the registration at red and find the newer receipt at blue. Either partner can take either task. Each handles one in a pair. A solo player walks between the stops. Ask Mari to verify both reports, then each person must acknowledge the stand-down.

The company records one D-number. No car is created, claimed or removed on this call. The case uses a written sighting report. The simulated $600 fee splits equally. Contractor and higher participants get 250 Suncoast rep. A Rookie gets 125. The trial rank thresholds are 500, 1,500, 3,500 and 7,500. Contractor unlocks 003, Specialist unlocks 004, Professional unlocks full 005 and Elite unlocks full 006. Neither wallet nor Online XP changes.

If someone leaves before the final reply on 003, the unfiled inquiry closes for free. If filing has already started, wait for the result. A storage warning requires host review. The earlier physical jobs still require one occupant and separate disconnect precautions.

## The second shift

After the first return, select **Another call** and choose **002 · The Lunch Box**. The host can invite a partner or work solo. Either member can propose changing orders before dispatch. Both members must reapprove a changed order, lot or role.

At the empty car, check file 46. Match the sticker in the parent’s message and record the pre-existing damage. These are on-screen story interactions. The clock waits until the sheet is signed. The first successful favor leaves a drawing in each participant’s locker. Both orders use the same simulated fee schedule and the same safe release checks. Either crew member can prepare the intake sheet while standing on foot within 8 m of blue.

## Take the first call

- **Meet on foot.** Stand still in an open, walkable lot. Keep your original car accessible and off the markers. Open **F3 → Suncoast Recovery → Open dispatch board** or use `/recovery`. The admin invites a partner or picks solo. The partner opens their board to accept within 90 seconds. Closing the board changes nothing.
- **Walk the lot once.** The host marks a clear pickup while facing the desired heading. Keep the partner at least eight metres away. Walk 15–80 metres and mark a clear return bay. A wide turn is optional. An admin who completed a previous call can reuse the last lot nearby. Recheck the ground on both screens.
- **Agree.** Choose roles. Both approve the same revision while on foot, then stand still at blue. The host dispatches once. If clearance fails, move the pickup or let traffic pass. Never request another car to fix a missing one.
- **Read the reports.** Confirm one car on each screen. Read the painted-plane report, pin the rear lot or ask for a hint. Check the assigned car on foot within eight metres. Read the file digits even if the rendered plate or paint differs. Only the correct lead has a physical car.
- **Sign and drive.** Read the existing-damage note, then sign beside the empty car. The clock starts now. One driver takes the car. The partner calls the route from the board and walks to the bay or uses a separate car. Blue marks the destination. A wide route uses the surveyed turn if present. Replacing the GPS pin is optional.
- **Finish.** Park the assigned car within four metres of blue and stay still for four seconds. Leave early and the hold resets. After the arrival message, everyone gets out and stands still within 20 metres. Wait for three seconds of clear reports. The host chooses **Release empty car & file**. Compare the receipt and check that the original vehicle remains available.

The simulated crew fee is **$1,250** plus **$150** if the successful hold starts by 5:00, inclusive. A pair gets $625 or $700 each. New damage cannot be reliably scored in advance, so the offer omits condition adjustments. Cancelling is free. If a car is assigned, the host must still confirm safe empty release.

## Safety and limitations

**Avoid passenger re-entry after a disconnect.** A client crash was observed during passenger synchronization in an earlier test. Use one occupant for this preview. If anyone disconnects, a duplicate appears, a car briefly vanishes or the board says **Review**, stop. Park and exit normally if possible. Stay out, disconnect and leave the run for admin review. Never try a replacement, forced deletion or an occupied reload. The resource cannot block native seat controls or repair the underlying client issue.

- With the server empty, use `players`, `objects` and `suncoastfield` in the server console. After accounting for the vehicle, an admin can reset the temporary run with `restart coop-repo`. Active physical assignments are deliberately temporary. A reload never reconstructs a car from an old ID.
- The database under `data/db/coop-repo.db` keeps the separate paper cases and simulated recovery slips. A slip holds crew keys, display names, roles, credits, surveyed game coordinates and timing. Keep this database private. The locker shows the three newest matching slips, including D-, S-, P- and K-numbers. The first verified stand-down leaves a commendation. Taking a surveyed wide turn in the assigned car before a successful return earns a route stamp. At startup the resource reads committed receipts in batches of 32 and rebuilds personal history, assigned-role recognition and the first drawing. Each player sees only slips that include them. No separate progression store or wallet is used. An uncertain write pauses the job for review. Do not delete the database or retry a release.
- The illustrated board uses FasterMP's browser helper. With a missing overlay, try native F3 actions or `/recovery status`. Use `/recovery close` or F9 → `nui release` for stuck focus. The older `/suncoast` paper exercise and `/suncoastfield` vehicle test remain separate. Do not mix them with a recovery run.
- Positions and occupied seats are cooperative client reports. Keep this preview on trusted servers. The host can roll back while the server is empty by restoring the previous resource folder and restarting only that resource.
