# Vice Life · Alpha 20 playtest

Server operator guide for version **0.23.0-alpha.20**. This is a community mod for trusted friends using FasterMP Free Roam. The first jobs are designed around a pair. Suncoast also has a solo option.

## A courier run without opening a menu

Enable City Guide 0.8.0 and Co-op Deliveries 1.5.0 with Online 1.3. Meet on foot in Free Roam between activities and stand still within four metres. Face your partner and hold **Left Alt** or **LB + Y**. Choose with **F**, **Enter** or **A**.

1. Choose **Invite to deliver together**. Your partner faces you and chooses **Join delivery crew** within 60 seconds. If you are already paired, choose **Check next delivery** when available.
2. Both players get the same pickup, destination and rate per person. The partner can repeat the quote with **Review delivery**. Only the leader can choose **Take delivery**. Accepting an invitation forms the crew and leaves the job waiting for the leader.
3. Follow the pickup and drop-off pins. Stay together within 25 metres for four seconds at each. Each player earns the quoted amount once. Compare your receipts and Online wallets. After the cooldown, either player can check the next route. The existing board and phone remain available.

If the option is missing, finish your current outing, put the phone away and make sure both players are on foot with no wanted stars. Wait for an active shop scene to clear. Use **/deliveries** to check for a pending receipt or cooldown. An ordinary courier run requires no yard setup.

## In the street

In Free Roam, stand still on foot within four metres of a friend. Face them, hold Left Alt or LB + Y and choose with F, Enter or A. Invite them to bowl or go to dinner. They target you to accept. Reopen the interaction list for the next choice. Private throws, clues, passing the ball, accepting the Club invitation, the return shot and the clipping vote all use the existing server rules. Use City Guide for a full card, for solo play and to manage a memory or a paused outing. Street choices disappear while using a Sunset menu, on an active delivery, when either player has stars or while a native shop robbery is nearby. No bind or custom overlay is required.

On [FasterMP p11.202](https://github.com/traidy2222/FasterMP/blob/p11.202/docs/players/playing.md#L58-L76) a compatible Free Roam shop uses its own staff and interactions. Both players can enter together. The first player to threaten the clerk starts the shared scene. There is no Vice Life start button or custom robbery mission. Personal wanted levels can spread in a shared car. No new payment is awarded by this build. The optional **/shopcheck** is a local status readout of the recent shared site signal, never a receipt. Counts are changes to shop objects, not dollar amounts.

## A familiar face

Choose **/wardrobe → My ID** in Free Roam. Apply a mannequin, wait for confirmation, name your current look and confirm. The ID is a snapshot independent of the twelve outfit slots. It never renames your account. To update it after changing outfits, replace it explicitly. Automatic return is optional and requires the standard save resource. Joining while driving, opening the wardrobe early or an unreadable model can interrupt restoration. Use **Wear** on foot. Use **Unpin** to remove the snapshot without deleting outfits.

## Cut and cloth

City Guide → Places & crew → Barbers & salons routes to native services. The game handles the chair and any native fee. Check whether your preset supports the service and whether others see the cut. This build does not archive hair separately.

At a fitting room, use Clothing → Boutique. Shorts cost $35, shirts $45 and hoodies $65 per variant. Mix these with free pieces. Preview in private, confirm the fit, check the price, then choose whether to pay. No charge for owned items. Saved pieces remain in My closet when changing body types. Filtering shows only compatible tags.

**Payments.** Quotes expire after 25 seconds. An Online debit is asynchronous. After recording a pending sale the server requests one charge and looks for the exact committed balance change. The balance change is indirect evidence. The two resources have separate databases. Avoid other purchases, payouts and transfers during checkout. Unclear results stay held across restart. Never retry an uncertain charge. In the server console, use `boutiquereview <player-id>` with the customer online. Verify the actual Online ledger and receipt first. Only after verification use `boutiquereview <player-id> <receipt-number> paid` to grant the items or `void` in place of `paid` for a proven non-payment. Neither operation sends money. Preserve all databases if uncertain.

## Two keys, one lamp

In **City Guide → Places & crew → Home & food**, one person saves a level doorstep on foot and offers a spare key to their idle delivery partner. Both stand within six metres. Accept within 90 seconds. Room 8 shares one outdoor address, a porch light and a table. The game world stays in place. There is no custom interior or teleport. The closet and parking pin remain personal. Store only one key per resident.

Choose **Cafes & takeout** or **Convenience stores** for directions. On foot at a shop, take free coffee for two or confirm an Online purchase. Corner pie costs $18 at cafes and a picnic basket costs $12 at markets. Choose **Serve at home** by the door. If the room is shared, your partner keeps one portion until they collect it or the person who served it clears it. Finish or clear it before changing keys. Admins can stand on safe ground at a food stop and use `/places counter` for a coffee point. Cafés can have a host. Convenience stores keep their own game clerk and use a target at the saved spot. Use `/places counter move` or `/places counter remove` there to adjust it.

At the wheel of a stationary shared car within 35 metres of home, mark a private parking bay. Walk back to the empty bay to access **My garage → Call** within five metres. Everyone must be out of vehicles. Keep others and shared objects at least eight metres away. Face open ground. Confirm **Bring** and put the phone away to request Online's own garage command. Online may put the previous car away. Check chat before retrying. Only the stored parking location persists here. Vehicle ownership is still Online's responsibility.

**Storage and payments.** Keep `sundial_state` in `data/db/vice-places.db` alongside the counters. The server stores the pending meal before asking Online to charge. As with boutique purchases, the expected wallet change is indirect evidence. Avoid concurrent transactions. On uncertainty, check the console with `sundial`, then `sundial <player-id>` while the buyer is connected. Verify the ledger first. Only for proven payment use `sundial <player-id> <order-number> paid` to pack the meal. For proven non-payment use `void` instead of `paid`. Neither action retries a debit. Leave an unresolved order held.

## The One Pin Club

Open Sunset on the City Guide phone or use **/sunset**. Finish a regular game with two friends at the lanes, one in each seat. On the pier, look for **Nell · Remember one pin?** when exactly one pin survived a frame. Each player must choose to remember. The most recent qualifying frame counts. The original score may be below 29. Old Alpha 17 frames without a recorded return thrower are ineligible.

End the outing and meet the same friend again. Before the first ordinary throw, both open **Nell · Free one-pin rematch** and opt in. Whoever threw the original return gets the pin number. Point to share it. The other friend chooses one line to knock it down. An ordinary rematch in the same outing stays ordinary. Missing the bonus costs nothing. Your regular score, ball and postcard stay put.

Both players may keep a private Chronicle clipping at the booth. **Take down for both** removes the display. To erase the memory as well, choose **Forget this memory…** and confirm. When apart use **Nell’s booth · My stubs** from the Sunset lobby. Keeping a new memory for the pair replaces their previous one only after both agree. Close the card to withdraw a pending vote. If interrupted, resume the ordinary seat. Reopen Nell’s card and opt in again if a decision was unfinished. When a result has committed, reopen **Nell · Bonus result**. The shot cannot be replayed.

No setup, account link or Online purchase is required. The illustrations are private to City Guide. No articles are broadcast. Keep the two new tables in the existing database. One row in `sunset_club` holds the current memory for a pair. `sunset_club_ends` holds only a visit ID if a memory is forgotten before the visit closes. On a storage fault use regular bowling while investigating the database. Confirm `club=true` in `sunsetspot` after restoring City Guide. For a code rollback, keep current data and restore the complete matching City Guide folder while idle.

## The Second Sunset

Open **City Guide → Places & crew → Sunset** on the game phone, or use **/sunset**. The illustrated card accepts keyboard and mouse. Native phone rows and the **Sunset Doubles** F3 page provide controller access. Use **/sunset status**, **/sunset more** and a numbered choice such as **/sunset 2** for text. Close with Esc or **/sunset close**. The server sends only your card. Point to one line to share that clue. There is no entry fee, payout or Online transaction.

Meet another friend on foot within 12 metres, between jobs. Choose the short game or **Evening with…**. Invitations expire in 60 seconds. Solo practice shows both cards. The evening adds a booth and a menu question, three frames and a stop at the public pier. Flip a menu card or pass. Each line shows what a ball will leave or cover. A pin scores once per rack. The return gets no carryover bonus. A rematch requires another yes and reverses openers. The nine opening layouts are provisional practice data.

Restarting pauses saved turns. Open the card and choose **Resume my seat**. A dropped chair is held for 90 seconds before the remaining player may explicitly continue solo. Close and reopen after a missed reply. No throw is inferred. The public pier offers an illustrated sign after dark, without changing the clock. One saved illustration per player is private. Both people must agree to a shared scorecard and either may withdraw it. No photography, private address or recorded dialogue is involved.

**Optional venue setup.** The cards work on foot without a map survey. While no outing is open, an admin may stand still facing the visitors on checked, level public pavement and use `/sunsetspot diner public`, `/sunsetspot lanes public` or `/sunsetspot pier public`. Keep stops within easy walking distance. Each becomes a public destination and requires both people within eight metres for the activity. Only lanes gets a host and one public target if supported. Use `clear` instead of `public` there to remove a designation. Never register a private doorstep. The optional directions require an idle crew provider. Closing the outing releases its own pin.

The operator console command `sunsetspot` reports storage readiness, open games, a pending write and clerk availability. Five `sunset_` tables inside `vice-places.db` own the outing. They use separate transactions from Sundial. A failed save pauses new moves. Preserve the database and sidecars and check the journal before a reload. Roll back using the previous City Guide folder while stopped, retaining the current data. The prior release ignores the new tables.

## Around town

**City Guide** and **Vice Life** are separate tiles in the game phone. Use D-pad up or Up Arrow. City Guide handles visits and parking. Vice Life handles the delivery crew, work directions and receipts. If you joined with the phone open, put it away and reopen it.

1. Open **City Guide → Places & crew**. Choose **Dealers & garages** or **Fitting rooms**, then a location. The list starts with the nearest. Dealer positions come from this server's Online settings. Unmarked shops use a map pin for the block. There is no ground circle to chase. The service covers up to 60 metres from the original block center. A saved entrance or clerk gives the shop a precise destination.
2. With a delivery partner and no active run, choose **Send to partner** after setting the route. The partner has 90 seconds to open **Places & crew** and select **Meet at …**. They can refresh the list if it was already open. An accepted meetup shares arrival at that venue. Your partner sees when you get there and both of you get a **Both here** notice when you meet on foot. Shared status expires after 15 minutes and ends on a different destination, crew change or delivery. **Leave meetup & clear stop** removes your directions and leaves your partner's pin alone.
3. Step out and stand still on the sidewalk for two seconds. At a saved entrance or clerk, walk within six metres to finish navigation. On an unmarked block, any safe spot within the shop area works. City Guide releases its own waypoint on arrival. Choose **Visit this stop** or the nearby **Try on** or **Browse** row under **Places & crew**, then put the phone away. A marked door also has a target. A clerk offers direct interaction. The existing showroom or wardrobe opens. Everyday clothing stays free. Boutique items require a separate Online confirmation. Showroom transactions still require a live Online quote and confirmation. Close the menu to leave.
4. **My garage** lists your Online cars and paid prices. To update a saved appearance, park the garage car you brought out at a dealer and stay at the wheel. Choose **Save current car style**, then confirm. This requests Online's own `/garage save`. Only its response in chat confirms success. To bring out an owned car at your saved home bay, use **Call** and confirm. Online can remove your previous garage car. Check the area before you close the phone.
5. Park a shared car for a couple of seconds before leaving the driver's seat. **Last parking spot** takes you back to that curb this session. The pin stays where you parked even if the car moves. It clears on disconnect. Target a nearby shared car to check its plate, body and fuel. Dashes indicate missing readings.

**Without the phone** use `/places dealer` or `/places style` for the nearest location, `/places share` and `/places join` for a meetup, `/places visit` on foot and `/places parking` for the saved curb. The original `/showroom`, `/wardrobe` and `/garage` commands remain available. For a missing target use the phone or chat. A delivery takes priority over City Guide directions.

**Optional entrances.** An admin can stand on level pavement beside a door, open **City Guide → Places & crew → Admin · Shop entrance**, check the shop name and choose **Set entrance here → Save my spot for everyone**. Stay still and wait for confirmation. Future routes use this position, and players can target the sign with Left Alt or LB + Y. Use **Move entrance here** or **Clear entrance** from the same block to correct it. A clerk takes precedence while present. The game cannot verify that the spot is accessible, so check both approaches before saving. No shop requires this setup.

**Optional clerks.** Shop blocks work immediately. To give one a permanent clerk, an admin stands still on clear flat ground near its pin, facing the customers, and uses `/places staff`. Step away. Use `/places move` on a better spot within the same block. Use `/places remove` there to retire just that clerk. These actions affect the nearest eligible location and keep a private SQLite record of the position and heading. They never change Online's dealer rules. An old dealer counter goes dormant when that location leaves the live list.

## Southside parts run for two

Open the game phone with **D-pad up** or **Up Arrow**. Choose **Vice Life → Shift & crew** to see your own Online wallet, latest delivery and crew options. The driver invites a partner. The partner chooses **Join** within 60 seconds. Choose **Set work GPS** to find Mari at Southside Xero. If the tile is missing, use `/yard` for directions. The original board and on-foot invitations remain available.

**New servers only.** Have an admin stand on level pavement within 90 m of the pin. Face the parking area with three metres of clear space to the right and enter `/yard open`. Step back. Mari stays here after restarts. If the spot is unsafe, an admin can stand at a better spot nearby and enter `/yard move` between runs.

1. Bring a normal shared car. Meet on foot within 18 m of Mari. The crew leader talks to her to take the job. Without a crew, the driver talks to Mari, the partner talks to her to join and the driver talks to her once more. With several potential partners, form a crew first in the phone or `/deliveries`.
2. The driver parks within 18 m and stays at the wheel. The runner collects the bag beside Mari, walks behind the car and stands still at **Load here** for two seconds. The driver’s game may briefly open and close the trunk. The GPS change confirms loading.
3. Follow the route to Tequesta in the original car. The runner can follow separately. Use the game HUD to recall the driving display or **Toggle driving display** on the phone to keep it visible for this session. **Set work GPS** restores the current pin.
4. Park on open ground within 25 m of the destination. Leave several metres of clear pavement behind the car. Keep the driver at the wheel. Stand at **Unload here** for two seconds, walk to Ellis and hand him the bag. Check `/coop receipt` and `/money` on both PCs.

**If a prompt is missing**, use the car target from beside the car or `/yard use` near the person, bag or vehicle. If you sit down with the bag, step out beside the original parked car at that stop. Wait for your objective to return. All role, distance, timing and vehicle checks still apply. Use `/coop cancel` to abandon a run before handoff. A disconnect cancels unfinished work.

The phone, trunk movement and street names depend on the game build and vehicle. The job leaves the car with its players. A completed run adds one to each player's delivery tally. Suncoast rank, garage ownership and story saves are unchanged.

## Get on the road

**Courier service** pays through Online. Open `/deliveries` together, form a crew and see both stops, the load and the price per player. When the leader takes the job the board closes. Drive together or separately. Both stay within 25 m for four seconds at pickup and again at delivery. The next leg starts automatically. Use `/coop gps` if a pin is lost. Check `/coop receipt` and `/money` once. Submitted means Online accepted a request. The wallet balance confirms payment.

**Suncoast transfers** award company rep and a simulated fee. They never touch Online. An admin selects **Drive a transfer** on `/recovery`. Take the Dominator solo or invite an escort who follows in a separate car. Only the host drives the assigned car.

1. Find a clear, level parking space. The host stands where the car should appear and faces the road. Park other vehicles clear. The escort starts 8–100 m away, still and on foot.
2. Mark pickup. If invited, the escort opens `/recovery` and joins within 90 seconds. The host steps back 8–100 m. Check both views, then the host opens `/recovery` and selects **Place Dominator**.
3. Enter the assigned car alone. Wait for GPS before driving. The map pin shows a named destination 600 m to 4 km away in a straight line. Use `/recovery gps` to replace it. The destination is a map area, with no vehicle spawned or ground marker drawn at its placeholder height.
4. Stop within 25 m for four seconds, staying in the driver’s seat. Once parked, get out. Everyone stands still within 20 m of the car. After three seconds of confirmed vacancy the server releases it and files one slip. Finishing within five minutes adds a simulated $150 to the crew fee. A slower run still counts.
5. Open `/recovery` for the receipt or another transfer. If cancelled after placement, park, exit and have the host choose **Release empty car**. If either player disconnects with a live car, stop and seek host review. Never respawn to fix a missing car.

## Using the Suncoast board

Open **/recovery** and choose **Calls** to browse orders. The selected order shows the crew fee and each partner’s estimated share on paid calls. Choose **Sundays Off**, **Southside** or **Locker** for the other desks. Choose **← Dispatch** to return when offered. Escape closes the order list first. Arrow keys move focus when the game forwards keyboard input to the board. The mouse works independently. Transactions remain simulated within Suncoast.

## Before you install

Use compatible FasterMP server and client builds. This alpha targets **build 197 (p11.202)** with the default Free Roam zone 0. Keep chat, the F3 menu and the browser overlay available. Enable private resource databases and check that the server process can write to its data directory. Keep the standard save resource for appearance restoration.

| Folder under `resources/` | In chat | What the host needs |
| --- | --- | --- |
| `vice-places` | `/places` | Online for dealers and garages, wardrobe and showroom for visits, delivery crew for meetups, SQLite for entrances and clerks |
| `friends-wardrobe` | `/wardrobe` | Appearance API, writable database, browser overlay |
| `dealership` | `/showroom` | FasterMP Online 1.3, writable database, browser overlay |
| `coop-deliveries` | `/yard` or `/deliveries` | FasterMP Online for both wallets, two distinct players |
| `coop-repo` | `/recovery` | Server admin as host, writable database, shared vehicles, F3 or browser overlay |

**Online is separate from Vice Life.** Check that `/money` works before starting the showroom or deliveries. On a fresh build 197 server, include `"online"` in the top-level `optional` array in `server.toml` before server startup. A new server with no other optional resources can use `optional = ["online"]`. Preserve existing entries. For an existing economy, back up the stores and follow the FasterMP Online migration guide first. Never run a second wallet alongside it. Without Online the guide still lists the fitting rooms. Enable the wardrobe to use them.

## Install or upgrade

1. Use **Vice-Life-0.23.0-alpha.20.zip** for a fresh installation. For an existing server, find the current resource versions and use only the matching patches below. All Alpha 20 packages extract at the server root beside `server.toml`.
2. In the server console run `players`, then `objects`. Wait for an empty server, finish active jobs and account for any assigned vehicle. Back up existing module folders and the server data directory, including the databases and stores. For a consistent file backup, stop the server first or use its backup tools.
3. For all five modules extract the ZIP **at the server root**, beside `server.toml`. For selected modules, unpack to a temporary directory and copy only the desired resource folders into the server's `resources/` directory. An example final path is `resources/coop-repo/resource.toml`. Avoid a nested `resources/resources/` folder.
4. Keep the original resource names. An existing Suncoast installation already uses `coop-repo`. Update in place once and retain its data. Preserve custom configuration and stores when merging. Never copy personal data into the public repository.
5. If stopped, start the server and check the resource list. On a running server enter `refresh`, then use the commands below **only for new, inactive modules**. For an existing active module use `restart <folder>` instead, for example `restart coop-repo`. Always specify the resource name.

```text
start friends-wardrobe
start dealership
start coop-deliveries
start coop-repo
start vice-places
```

Join Free Roam. Players receive the scripts and menus through FasterMP. The package contains no game files, client installers, server binaries or connection credentials. A host can disable one module with `stop <folder>` after finishing its activities. To keep it off across future starts, move its backed-up folder outside the scanned resource directory while stopped. Preserve data, legacy stores and the other modules.

## Upgrading an existing server

For a standard Alpha 16, 17, 18 or 19 installation, choose only the matching **Vice-Life-Alpha-N-to-20.zip** and check its SHA-256. For Alpha 1 or another older version, use the full package. Compare your custom config with the new defaults, preserve your data and keep backups of old code outside the scanned resource directory. The old dealership catalog is superseded by Online’s live listings. For a partial installation, copy only the modules you use.

Wait for an empty, idle host. Check players, objects, yard, suncoastfield and places. Wait for writes. Back up all affected folders and the full data directory, including SQLite sidecars. Apply the patch beside `server.toml`. The direct patches update Co-op Deliveries and City Guide. With no one connected, restart `coop-deliveries` first, then `vice-places`. Check `yard`, `places`, `sundial` and `sunsetspot` before opening the server. After rollback restore only the prior code while idle. Keep all data. A previous wardrobe version may discard newer fields on its next save, so retain the latest backup for recovery. Never replay charges.

**Southside storage.** The private **southside_log** table in the same database holds the ordered decisions for each simulated purchase, job, project and opening. Keep it with all its source Sunday books and earlier receipts. Use the server console command `suncoastfield` to check Southside status and the last confirmed sequence before restarting. Wait for pending writes. If storage needs review, preserve a backup and inspect the last recorded sequence before another attempt. An older version ignores the new table. Restore code only on rollback and keep all data. Do not publish the database or logs.

The **sunday_journal** table in the existing private Suncoast database holds player keys, names and the signed steps of each book. Back it up with the database. Earlier versions ignore this table. If a Sunday entry is unconfirmed, keep the current database and inspect its journal before retrying. Leave other receipt tables intact. Make sure the Sunday counter has closed and no write is pending before a restart.

The additional `night_slips` table stores a K return with the latest IDs from the four previous series. Direct upgrades also add `valet_slips` for P returns. Older builds ignore newer series and the rep and keepsakes those provide. Roll back only the code on an empty server and retain current data. Restore the new code to see these receipts again.

## First evening together

1. **Get dressed.** Stand on foot in a clear space. Open `/wardrobe`, preview a mannequin, inspect it and apply. For a full outfit choose a top, trousers and shoes. Wait for all three pieces to apply. Name a look and refresh the saved list. Use the free collection for this test. A model can load without fitting every garment. Give remote outfits time to update.
2. **Take a delivery.** Use `/deliveries`, `/coop menu` or **F3 → Co-op deliveries → Open delivery board**. Invite a partner, accept and meet up. The leader starts the delivery. The panel closes automatically. Reopen it for route progress or **My receipt**. Closing keeps the run active. Only a confirmed cancellation or leaving the crew stops it through the board. For the chat controls use `/coop players`. The leader types `/coop invite Riley` with the partner's actual name or ID. The partner enters `/coop accept` within 60 seconds. Meet within 100 metres and have the leader use `/coop start`. Both stay within 25 metres of each stop for four seconds. Check `/coop status` as needed. Each wallet request is independent. Compare `/money` before and after the trip, then check it again after reconnecting.
3. **Browse cars.** Open `/showroom`, filter by **Within budget**, sort by price and check **My garage**. The wallet projection uses the server quote. Browsing is free. A confirmed purchase or sale actually changes the Online wallet and garage. Review the live offer and wait for a committed receipt. The keyboard button and `/showroom dominator` remain available.
4. **Take a recovery call.** Finish any other job first. Meet on foot in an open lot. An admin opens `/recovery` and invites a partner, who opens the same board to accept. Mark a pickup and a return bay 15–80 metres apart. Approve together and stand at blue. Compare the reports, inspect on foot, sign, drive back, hold for four seconds and get out. Wait three seconds near the bay before the host files the return. Compare the simulated receipt. Use **Another call → Calls → 002 · The Lunch Box** and invite again. At red, check file 46, match the sticker and log the old damage before signing. The last three slips and your first drawing are in **Crew locker**.

5. **Investigate Paid in Full.** Four signed vehicle returns give the host 500 Suncoast rep. Open 003 with a partner of any rank or go solo. Reuse the lot or mark two stops, approve and open the case. At red, report the exact registration. At blue, choose the receipt newer than the order. Each person handles one report on foot within 6 m. Either player can call Mari. Both acknowledge her decision. Compare the same D-number in your lockers. The fee is simulated at $300 each in a pair or $600 solo. No car spawns for 003.

6. **Track Last Stop.** At 1,500 company rep, an admin can invite a partner to 004. Mark two parking spaces and a blue return bay. Allow 15–80 m from each stop to blue and 20–90 m between stops. Both approve, meet at blue and start the radio watch. The driver relays Dani’s report. The spotter pins a stop. Within 75 seconds the driver checks from 8–24 m away on foot. A miss starts a new lead. The host checks the clear space on both screens and places one parked car. The spotter inspects after three empty seconds and the driver signs, drives alone and parks at blue. Use the normal four-second arrival and three-second empty release. Compare the S-number and night shift patch.

7. **Take White Glove.** Open 005. A host below 3,500 rep gets an on-foot walk-through, available at any rank. A Professional admin can choose practice or a full recovery. Mark the red pickup, blue desk and service arch. Both approve at blue. The driver presents the appointment and the spotter matches its time, clears the gate and books an exit. The driver checks the old scrape at red. Practice ends on foot with no changes. In the full call, the host places one Paragon after both check clearance. The driver signs and travels alone. Use the reserved arch if booked. Hold at blue four seconds. Exit and release after three empty seconds. Compare the P-number and $0 deduction. A Professional earns 500 rep, a Specialist 400, a Contractor 250 and a Rookie 125.
8. **Take the night desk.** Open 006. Try Night practice on foot at any rank. Mark red, blue and an off-axis signal post. The driver reads the sign at red. The spotter at blue checks the current address and radios the signed code. Match the envelope at red and book the open approach at blue. The driver stops at the signal for the spotter to clear the last lane. Practice ends at blue with no changes. A full shift requires a 7,500-rep Elite admin host. Confirm a single clear Tempesta before inspecting. Only the driver enters. Hold at blue for four seconds, exit and release after three clear seconds. Compare K receipts, key and display jacket. Keep the spotter outside the car throughout.

9. **Cover for Mari.** On foot, open **/recovery → Sundays Off**. Use practice at any rank or start a separate chapter as a Professional host with a White Glove slip. Invite a friend or work solo. Handle the bakery key together, hire Omar after Mari clears the release, then book the regular shuttle. Sign each call. Expect $1,800 per player in a pair and $1,475 in the yard. Both sign the same $1,200 project to leave $275. The desk shows simulated amounts only. The same crew can resume by invitation or reopen its completed book from the desk. No location survey, vehicle or Online purchase is involved.

10. **Review the family offer.** Open **/recovery → Southside** after closing a Sunday book. Use practice at any rank, or Mari’s chapter with a qualifying Elite K-slip holder from the book. The first person opens the $12,000 offer. The other proposed owners review their copies. For a pair, pledge $6,000 each and sign once each. Compare the S-number and the zero till. Pledges, title, pay and purchases are simulated. A normal job invite cannot grant ownership. Up to four owners sign, even at $0. Control of the named company is permanent within this prototype.

11. **Run a paper shift.** Take one job, invite an optional partner before choosing the service, check the handoff and file once. All owners can propose projects from company funds. Everyone approves the same terms. A branch holds $4,800 through two written delivery steps. A second owner must check the entrance in a group. No physical vehicle, real property or change to Online is involved.

## Known limits and recovery

- **Showroom trades affect Online.** An offer lasts 30 seconds. A pending or unknown result needs a wallet and garage check. Never submit a second trade to resolve uncertainty. The operator can inspect the hold with `showroomreview <player id>` while that player is connected. Preserve `data/db/dealership.db` and its sidecars.

- **Use one occupant in the Suncoast car.** The spotter walks or drives separately. An earlier reconnect test crashed during passenger entry. Stop if a player disconnects, a car disappears or duplicates, or the board shows Review. Stay out. Never spawn a replacement or reload with occupants. The host checks `players`, `objects` and `suncoastfield` on an empty server before any reset. Only one recovery crew can run at a time. Recovery fees are simulated. Suncoast keeps trial company standing using signed slips. Each Rookie recovery grants 125 rep. A verified stand-down grants 250 rep to a Contractor or higher, or 125 to a Rookie. Last Stop grants 400 to a Specialist or higher, 250 to a Contractor and 125 to a Rookie. Fees are simulated.
- A delivery pays through Online. Submitted means queued. Use `/coop receipt` to read the latest status. Use `/coop claim` only for a confirmed amount owed. An uncertain payment after restart requires the host to check both the wallet and receipt. Do not replay an uncertain payment. Use `/coop cancel` or `/coop leave` to end a run.
- Keep each module's databases and stores private. They may contain player keys, names, looks, location data and receipts. Missing saved looks or write failures call for checking storage permissions and free space before retrying.
- For rollback, stop affected modules with the server empty. Restore the backed-up resource code. Verify database compatibility before restoring any older data, which could erase newer progress. Restart only the affected modules and recheck the relevant commands.
- For support, include the module, versions, steps and last message in a [redacted issue](https://github.com/Byte-Vesper/vice-life/issues/new). Omit player IDs, server addresses, account details, join codes, databases and private logs.
