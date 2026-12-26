# Vice Life releases

## 0.36.0-alpha.33 · City Guide

25 December 2026 · FasterMP server build 198 · Public testing release

- Return to the same shortcut after the showroom, wardrobe or recovery menu. Retry a missing Places list without losing your place.
- Refresh an expired stop before changing GPS. A late reply cannot route you to a different stop.
- Keep browsing when a fitting-room invitation arrives. Review a replacement before saving it. A queued job start is blocked during an active delivery.
- Four client-side resource files changed. Server logic, wallet rules, surveys and storage are unchanged. Paid meals and boutique checkout remain disabled.
- Offline UI checks covered keyboard and controller input. In-game testing on two PCs is still pending.

## 0.35.0-alpha.32 · City Guide

24 December 2026 · FasterMP build 198 · Public testing release

- Open work, places or personal activities from one Vice Life page in F3. Compare ten café and market specials for two without replacing either player's GPS.
- Carry forward the after-hours activities, shared outings, Suncoast recovery updates and new delivery markers since Alpha 27.
- Offer free coffee and save an optional fitting-room destination. Meal prices are examples. The checkout code requires a service with durable itemized receipts. No payment adapter or simulated bank is included.
- Include the optional Lunch for six walk with no public coordinates. It stays closed until the operator prepares a site. This replaces the earlier local practice setup.
- Tested with disposable players on build 198. Physical locations, native controls and two-PC play still need an in-game check.

## 0.30.0-alpha.27 · Pick me up

City Guide 0.11.0 adds a lift for two off-duty delivery partners. A rider chooses a public stop and shares one pickup point. The driver can decline or accept. After both sit in the same stopped car, the driver’s route changes to the chosen destination. Existing meetup arrivals finish the trip on foot. No fare, car spawning or saved location history.

A request expires after one minute. An accepted pickup expires after five. Both players can cancel. A new route, job, wanted level or lost crew connection ends a pending pickup. The game phone refreshes Places & crew on Back and keeps actions available when the list fills up.

[Try the ride together](docs/PICKUP-TEST.md) · [Upgrade guide](VICE-LIFE.md). Direct patches from Alphas 16 through 26 are in [downloads](downloads/). The previous public build was Alpha 20. The milestones below from 21 through 26 are included in this release. Two-client gameplay verification is pending.

## 0.29.0-alpha.26 · Coffee break

- City Guide 0.10.0 lets friends share coffee at a food stop, share an existing packed order in the world or hand over a second key at Room 8. Offers are addressed to one person and expire. A served packed meal uses one saved order. Sharing never charges either player. The short poses are cosmetic.
- Co-op Deliveries 1.8.0 shows the next route and pay after a completed standard run once the crew is eligible. The leader still accepts the work.
- Dealership 1.1.4 opens the matching live listing when City Guide identifies a nearby shared car. Wardrobe 0.4.2 opens fitting visits on clothing when supported and keeps preview controls out of the way until needed.
- Suncoast 0.13.2 adds nearby crew joining, dispatch at the approved bay and on-car story actions for the lunch box, damage record, pickup and route. Terms, signature, withdrawal and transaction checks stay in place.
- [Two-player playtest](docs/BREAK-TEST.md). No new database schema or story wallet changes. Direct upgrades cover Alpha 16 through 25.

## 0.28.0-alpha.25 · Meet back here

City Guide 0.9.0 adds a two-person getaway around the game’s shared shop scene. Both players opt in at a private regroup spot. The driver can signal with the horn. Pickup, departure, waiting out the highest reported wanted level, navigation home and the final recap happen in the world. A manual fallback is labelled. Suncoast 0.13.1 reports active crew membership to City Guide so it can avoid overlapping a recovery. No payout, balance writes, wanted changes or permanent records.

Delivery partners between runs can share a public City Guide stop and accept directions by facing each other. Changing destinations invalidates an old choice. Home and parking locations remain private. Street prompts return when the crew finishes or cancels.

## 0.27.0-alpha.24 · Roadside assistance

Suncoast 0.13.0 adds an empty-tank transfer, physical service at the hood, optional damage repair and rollover assistance. The escort starts the work. The vehicle holder’s game handles supported native controls. Shared-object checks and a stationary hold protect crew vehicles. Target prompts cover transfer invitations, joining, placing the car and on-foot sign-offs. Older calls retain their board controls. No new fees, payments or databases.

## 0.26.0-alpha.23 · Fuel stop

Suncoast 0.12.0 assigns plates to physical recovery cars, including the file digits for the first two calls. Choose a direct transfer or add a station on eligible routes. The assigned driver can request a company fill with the horn or the board. Both players get the next GPS leg. Ellis’s slip can show body condition at both ends and newly damaged doors and windows. Older receipts still load. Vehicle observations have no effect on simulated fees, rep or release.

Co-op Deliveries 1.7.0 adds a private wallet check in the Vice Life phone tile. It reads the existing Online balance and can compare local game values when available. The check leaves the economy and server configuration untouched. [Playtest and limitations](docs/FLEET-TEST.md).

## 0.25.0-alpha.22 · Picking up parts

Co-op Deliveries 1.6.0 replaces the loose robbery duffel with a stock kit bag. The game handles a brief squat at pickup and a standing inspection at the car and counter. The server retires the pickup prompt at once, allows a short reach before attaching the bag, and keeps driving and payments independent of animation playback. Try `/yard sample` near Mari without a partner. The bag fit and game motions still need a visual check. The Alpha 21 upgrade changes three delivery files.

## 0.24.0-alpha.21 · Showroom offers

Dealership 1.1.3 waits briefly between rapid price checks, shows the remaining offer time and lets you recover a missing or expired price in place. A refreshed offer flags changes in price or sale proceeds. Returning to the catalog restores your position. The review sheet can request a receipt after submission without sending another trade. The four changed runtime files contain only the manifest and browser interface. Server trade rules, wallet code and the game keyboard bridge are unchanged.

## 0.23.0-alpha.20 · Take a job together

City Guide 0.8.0 and Co-op Deliveries 1.5.0 add invitations, matching route quotes, leader dispatch and repeat offers to the in-game player interaction list. Both players can stay out of the delivery menu. Only the existing delivery service can start a run or submit pay. Stale actions clear when the trip begins. The shortcut steps aside during other activities and nearby shared robberies.

This public alpha includes the earlier local builds. Hosts on Alpha 1 should read the [upgrade instructions](VICE-LIFE.md#upgrading-an-existing-server) before installing. The [two-player check](docs/STREET-TEST.md) covers the new controls. No change to the underlying shop reward, Online wallet or story missions.

## 0.22.0-alpha.19 · In the street

City Guide 0.7.0 adds face-to-face invitations and contextual choices for dinner, Sunset Doubles, the pier and The One Pin Club. Look at your partner and use the normal targeting controls. Each choice reuses the same seats, consent, storage and private clues as the card. Existing menus still work. During a delivery, in a car or when one of you has wanted stars, the friend actions step aside.

At convenience stores a saved coffee counter becomes an interaction spot. The game keeps its own clerk. A nearby native shop event briefly silences shopping and friend prompts. Optional local **/shopcheck** reads the shared site signal. FasterMP and the game still handle the entire robbery. There is no new reward or change to the police. [Test on two PCs](docs/STREET-TEST.md).

## 0.21.0-alpha.18 · The One Pin Club

City Guide 0.6.0 adds a two-visit story to Sunset Doubles. Keep the last frame with one surviving pin by mutual agreement. Meet again with the same partner. The player who threw the original return, including a passed ball, now calls the pin for their friend. Each story gets one separate shot and one saved outcome. A second vote can hang a private Chronicle clipping. Either friend can take it down or forget the story. The old game and the new rack stay intact.

Requires no new resource, venue survey, client patch or money. Older frames without a recorded return thrower do not create stories. Direct City Guide patches cover Alpha 16 and 17. See the [joint guide](docs/SUNSET-TEST.md) and [verification notes](docs/CLUB-NOTES.md).

## 0.20.0-alpha.17 · The Second Sunset

Sunset Doubles gives two friends separate clues and one saved score. Point out a spare without voice, hand off a ball or play solo. The longer outing adds the diner, a public pier and one private keepsake.

## 0.19.0-alpha.16 · Two keys, one lamp

Share a doorstep in Free Roam. Offer a second key, leave the porch light on and bring coffee or supper home for your partner. Each resident keeps their own closet and parking bay. Bring out an owned car at a clear bay through Online.

## 0.18.0-alpha.15 · Cut and cloth

City Guide adds 18 approximate salon destinations. Use the game’s chair if available. The wardrobe keeps the original 2,347 free choices and adds 623 shirts, hoodies and shorts for Online cash. A purchase is private to one player.

## 0.17.0-alpha.14 · A familiar face

My ID adds a private character to the wardrobe. Preview everyday, nightlife, sport and tailored presets, dress your chosen character, then save a manual or automatic return. Individual face sculpting and custom body assembly are outside this build.

## 0.16.0-alpha.13 · Meet at the door

- Slinger Southside exposed a problem shared by all approximate shop pins. City Guide now uses those coordinates for navigation only. Stand still on the sidewalk to visit from the phone. Only a saved entrance or clerk gets a sign in the world.
- Admins can set, move or retire a shared entrance from the phone. Each spot uses the host's position at confirmation. The server checks location, permission and the current shop, then saves it separately from any clerk.
- Accepted meetups show when a partner arrives and when the pair meet. Walk away from a meetup using **Leave meetup & clear stop**. Arrival releases your City Guide route and preserves a newer personal waypoint.
- The four-file upgrade changes only `vice-places`. See the [two-player check](docs/CITY-TEST.md) and [operator guide](VICE-LIFE.md).

## 0.15.0-alpha.12 · Around town

- City Guide adds an in-game phone directory, live dealer locations, eight approximate fitting-room stops, optional host-placed clerks and an on-foot shortcut to the existing menus.
- A delivery crew between jobs can share a shop. Only the partner's acceptance sets their route. Parking pins remain private and expire on disconnect.
- See your own Online garage, confirm an appearance save for the car you brought out at a dealer and check a nearby shared car's condition. Online still handles saving, trades and retrieval.
- Direct upgrade packages support Alpha 10 and Alpha 11. See [Around town for two](docs/CITY-TEST.md) and the [host guide](VICE-LIFE.md).

## 0.14.0-alpha.11 · Meet me at the trunk

- Use the Vice Life tile on the game phone to find work, invite a partner, accept an invitation, check your current assignment and see your personal Online balance and latest delivery receipt. The phone has no payment controls.
- Stand behind the parked crew car for two seconds to load or unload. The driver’s game can animate a readable, closed trunk. An accidental seat entry pauses the handoff. Step out beside the same parked car to recover the bag.
- The game map and local street names guide the drive. Near the stop the delivery panel returns automatically. Native cards announce route and crew changes. You can still use car targeting and `/yard use`.
- Upgrading Alpha 10 changes eight files in `coop-deliveries` only. Payment logic, settings and storage are unchanged. See the [one-trip test](docs/YARD-TEST.md).

## 0.13.0-alpha.10 · A pump for Ellis

- Courier service 1.3.0 adds a persistent dispatch location, on-foot invitations, a shared bag, dedicated driver and runner tasks, and a customer at Tequesta. The existing board still offers ordinary courier routes.
- Server checks bind the job to the same crew and vehicle through pickup, travel, unloading and delivery. A missed interaction can be retried nearby with `/yard use`. The existing Online payment ledger records one receipt per crew member and carries each player's parts tally.
- The Alpha 9 upgrade changes only six delivery files. See the [two-player parts run](docs/YARD-TEST.md). Native presentation and the drive still need testing on two PCs.

## 0.12.0-alpha.9 · On the road

- **Courier service 1.2.0** adds a shared offer, cargo descriptions, automatic GPS, arrival and loading progress, and personal payment status. Each eligible player still earns the full fee through Online.
- **Suncoast 0.11.0** adds optional solo and escort transfers. A clear parking space starts a point-to-point drive. Automatic pickup, parking and handoff lead to a simulated slip and company rep. The six story cases remain available. The host’s saved story lot stays intact.
- Includes [one shared road test](docs/ROAD-TEST.md). Showroom 1.1.2 and wardrobe 0.2.5 carry forward unchanged. In-game driving, map access and two-PC synchronization await testing.

## 0.11.2-alpha.8 · Vice Life menus · 20 December 2026

- [Review the three menus](docs/MENU-REVIEW.md). Showroom 1.1.2 adds a budget filter, price sort, projected wallet and protection against displaying the prior receipt for a new trade.
- Wardrobe 0.2.5 pages all 1,172 presets, labels the fitting controls and keeps the private collection on its own tab.
- Co-op deliveries 1.1.0 adds a crew and route board, private receipt, claim confirmation and stale action checks. The board reuses the original command handlers, route configuration, receipt storage and Online payout logic. The original F3 shortcuts and chat commands remain available.
- Suncoast 0.10.1 carries forward unchanged. Server activation and the in-game playtest are pending.


## 0.11.1-alpha.8 · Suncoast board update · 20 December 2026

- [See the revised screens](docs/UI-REVIEW.md). Pick a call, compare a two-person split, find the next signature and check reserved funds at the branch desk.
- Open Sunday comparisons from the call rows. Arrow keys follow the control layout. Escape dismisses the call list first. A second click confirms a cancelled job, a cancelled project or leaving unsigned Sunday work.
- Suncoast 0.10.1 changes the three board files and resource version from 0.10.0. The Luau scripts, payment rules, save formats and other modules remain unchanged. In-game checks are pending.


## 0.11.0-alpha.8 · Private playtest candidate · 20 December 2026

- [The Family Offer](docs/PLAYTEST.md) adds the $12,000 paper closing for one to four owners, a named deed, private balances and separate practice and chapter records.
- Start at $0, share a job with another owner or a guest, verify the helper’s report and compare player pay with yard fees. Vote on the second phone, covered bay or either branch. Opening Day saves the first leg.
- Suncoast 0.10.0 ships with direct patches from Alpha 4 through Alpha 7. No real purchase, passive income, vehicle spawn or ownership transfer is enabled by the new desk.

## 0.10.0-alpha.7 · Private playtest candidate · 20 December 2026

- Suncoast 0.9.0 adds [Sundays Off](docs/SUNDAYS-PLAYTEST.md). Take the desk, match customer details, call in help or book regular service across three requests. Swap roles or work solo.
- Resume from each signed call. Compare simulated pay with the net yard till and vote on a second phone line, covered bay or branch savings. Project previews stay on paper.
- Practice is open at any rank. Professional hosts who have finished White Glove get a separate chapter book. All three Suncoast-only upgrade paths preserve the other modules and private data.

## 0.9.0-alpha.6 · Private playtest candidate · 20 December 2026

- Suncoast 0.8.0 adds The Last Key, four rotating night files, two-person radio and route checks, solo play and an on-foot practice shift at any rank.
- A full Elite return earns a simulated K slip, a locker key, a display jacket and shortcuts to earlier calls. Existing saves and earlier receipt tables are preserved.
- Two Suncoast-only patches support upgrades from Alpha 4 or 5. No showroom reload or client installation is needed. See the [playtest guide](docs/LAST-KEY-PLAYTEST.md).

## 0.8.0-alpha.5 · Private playtest candidate · 20 December 2026

- Suncoast 0.7.0 adds **White Glove** with four hotel assignments, two exit choices, a valet inspection and separate driver and spotter responsibilities. Test on foot at any rank. Full collection of the Paragon requires a Professional host.
- New P receipts show the original scrape with a zero deduction. The first successful return earns a brass tag. Existing slips, keepsakes and ranks remain readable. Fees stay simulated.
- The full installation includes the 1.1.0 live garage trade handler and the keyboard changes in Showroom 1.1.1. Online purchases and sales affect the in-game wallet and ownership. No purchase is needed for the playtest.
- Install each upgrade independently at the server root. The separate Alpha 4 compatibility patch preserves newer showroom functionality. See the [operator guide](VICE-LIFE.md).

## 0.7.0-alpha.4 · Private playtest candidate · 20 December 2026

- **Suncoast 0.6.0** adds Last Stop at 1,500 rep. Four radio reports, two possible destinations, a 75-second lookout and an empty-car inspection give each partner a separate job. The target moves in the reports. Only the parked car appears in the game.
- The host can reuse a completed two-stop survey. Committed Specialist jobs add S-number receipts, personal credits, company rep and Dani’s night shift patch. The three latest slips appear beside permanent keepsakes. All recovery fees remain simulated.
- Two of a Kind drops the unread painted-plane prompt after someone confirms the right car.
- **Showroom 1.0.3** tries local keypresses when text input is missing. The on-screen keyboard and chat search remain available. Physical typing needs a two-PC check.
- The combined 13-file patch extracts **at the server root**. Back up both resource folders and the database. Use the [operator guide](VICE-LIFE.md).

## 0.6.0-alpha.3 · Private playtest candidate · 20 December 2026

**Suncoast 0.5.0** adds Paid in Full, a two-stop investigation with four sets of clues. The host needs Contractor standing. Each partner handles one report. Mari verifies the dispute before everyone stands down. A solo path covers both stops. No vehicle is spawned or removed on 003.

The locker shows company rank, progress, a wide-turn stamp and the first successful stand-down. Each signed vehicle return counts for 125 Suncoast rep, including the older receipts. Each signed stand-down grants 250, capped at 125 for a Rookie. All fees remain simulated. The new receipts use a separate table and D-numbers so Alpha 2 can still read its own history.

Delivery 1.0.2, dealership 1.0.2 and wardrobe 0.2.4 are unchanged. [Two-player checklist](docs/PLAYTEST.md).

## 0.5.0-alpha.2 · Private playtest candidate · 20 December 2026

- **Suncoast 0.4.0** adds The Lunch Box, independent browsing, crew proposals, an optional intake check-in and a locker with the latest three signed slips. The first drawing stays linked to the original favor. Existing Order 001 slips remain readable. Recovery fees remain simulated.
- **Dealership 1.0.2** uses local game text input while focused. The keyboard button and chat filter remain available.
- **Co-op deliveries 1.0.2** saves receipts to private SQLite storage, distinguishes pending transfers from confirmed refusals and provides a read-only `/coop receipt` lookup.
- **Wardrobe 0.2.4** is unchanged. The [two-PC playtest](docs/PLAYTEST.md) covers the new recovery shift and physical keyboard. This build has not been published.

## 0.4.0-alpha.1 · 20 December 2026

First combined **Vice Life** release. The previous Suncoast preview remains in this repository's history. The archive has one release number and keeps the established resource folders and their own compatibility versions.

| Module | Included version | Change |
| --- | --- | --- |
| Character & wardrobe | 0.2.4 | Mannequins, clothing workshop, named looks, delete confirmation and equipped look restoration |
| Dealership | 1.0 | Reference catalog, search, wallet display and purchase instructions |
| Co-op deliveries | 1.0.1 | Two-player routes and individual pay requests. Both players must be in Free Roam to start, even if they share the same Story Mode zone. |
| Suncoast Recovery | 0.3.0 | Dispatch, one assigned car, driver and spotter decisions, reusable lots and simulated receipts |

This release adds public setup and upgrade instructions, attribution files, an offline test runner and a verified server-only ZIP. The individual module versions help hosts compare existing installations.

**Limits.** Online handles purchases. Delivery pay requests can settle separately. Suncoast does not credit wallets. The native passenger re-entry crash remains unresolved. [Known limits and recovery](VICE-LIFE.md#known-limits-and-recovery) · [Alpha playtest](docs/ROADMAP.md#alpha-playtest)

## 0.3.0 · 20 December 2026

[Suncoast Recovery preview](https://github.com/Byte-Vesper/vice-life/releases/tag/v0.3.0) introduced Two of a Kind as a single resource. Its original source and ZIP are preserved.
