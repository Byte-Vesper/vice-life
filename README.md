# Suncoast Recovery Services

**Two of a Kind** is a short co-op recovery job for a private FasterMP server. One of you checks two reports that disagree about the last two digits of a plate. The other gets the right car back to the yard. You can swap starting roles, call the turns without voice chat and compare individual credits on one shared receipt.

[**Download Suncoast 0.3.0 for servers**](https://github.com/Byte-Vesper/suncoast-recovery/releases/download/v0.3.0/Suncoast-Recovery-0.3.0.zip) · [Release notes and checksums](https://github.com/Byte-Vesper/suncoast-recovery/releases/tag/v0.3.0)

**Experimental preview for one or two players.** One active crew per server. All fees are simulated. The resource never pays a wallet or changes reputation. It includes scripts and a local browser interface. Supply your own compatible game, FasterMP client and server.

| Dispatch board | Crew receipt |
| --- | --- |
| ![Choose a partner and check the fee](docs/dispatch.jpg) | ![Itemized sample slip for two crew members](docs/receipt.jpg) |

*Interface previews use fictional players and sample data. Live two-player acceptance of this version is pending.*

## Install on the server

1. Use a compatible FasterMP server and clients. This preview targets build 196 (p11.201), including the resource database, shared car handoff, F3 pages, markers and NUI. Keep chat and the standard F3 menu available. A server admin leads the job. Other crew members can stay ordinary players.
2. Check `players` and `objects` in the server console. Wait until the server is empty and account for any mission vehicle. Back up an existing `resources/coop-repo` before upgrading. Preserve the server's data directory.
3. Extract the **release ZIP at the server root**. Verify the path is `resources/coop-repo/resource.toml` with `ui/` beside it. The automatic GitHub source archive has an extra wrapper directory. If using source, copy just `resources/coop-repo`.
4. For a fresh install, run `refresh` then `start coop-repo`. For an upgrade run `restart coop-repo`. Check for the **Two of a Kind ready** message and five server scripts plus one client script. A bare `restart` restarts the entire server.
5. Join Free Roam and type `/recovery` in chat. The server distributes the client script and UI. No manual client files, DLLs, extra ports or economy integrations are required.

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
- The database under `data/db/coop-repo.db` keeps the separate paper cases and simulated recovery slips. A slip holds crew keys, display names, roles, credits, surveyed game coordinates and timing. Keep this database private. The board uses the latest matching slip from up to 64 recent records. An uncertain write pauses the job for review. Do not delete the database or retry a release.
- The illustrated board uses FasterMP's browser helper. With a missing overlay, try native F3 actions or `/recovery status`. Use `/recovery close` or F9 → `nui release` for stuck focus. The older `/suncoast` paper exercise and `/suncoastfield` vehicle test remain separate. Do not mix them with a recovery run.
- Positions and occupied seats are cooperative client reports. Keep this preview on trusted servers. The host can roll back while the server is empty by restoring the previous resource folder and restarting only that resource.

## Development

Run `node check.mjs` with Node.js and the Luau CLI (`luau` and `luau-compile`) on PATH. The six offline suites use fake players and a simulated database. They do not launch a game or contact a server. Run `node tests/preview.mjs` for a localhost UI preview with fictional names. Add `?stage=survey`, `?stage=search` or `?stage=complete` to its printed URL. Stop with Ctrl+C.

For issues, include the server and client builds, both roles, the stage, and the last message on each screen. Remove addresses, join codes, player keys and private logs before posting. This independent community mod is unaffiliated with the game publisher and FasterMP.
