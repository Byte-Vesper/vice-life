# The One Pin Club · Alpha 18

**0.21.0-alpha.18 · City Guide 0.6.0 · Local candidate**

[Two visits together](SUNSET-TEST.md) · [Operator guide](../VICE-LIFE.md#the-one-pin-club) · [Release notes](../CHANGELOG.md) · [Current packages](../downloads/SHA256SUMS.txt)

## What changed

[SunsetLane](../resources/vice-places/lane.luau) records the actual return seat on each completed frame. [The outing server](../resources/vice-places/sunset.luau) offers memories only after a regular result commits. [Nell’s booth](../resources/vice-places/one-pin.luau) reads the last frame with one standing pin. After both approvals it maps the seat to the original pair, independent of the order in which they joined. A pass can change the thrower. Missing return data in an old frame is never inferred. A newer two-person game may replace a stub only after a warning and both votes.

The return challenge opens before the first regular ball of a different outing. It matches just one pin against the same reach sets the regular game uses. The original thrower sees the pin in its spot. The friend receives three reach strips and can learn the number by a deliberate point. The bonus has no world clock, GPS, car, chat, wallet or Online dependency. Existing ordinary lane and public-stop rules still apply.

[One private record](../resources/vice-places/pin-book.luau) per ordered pair of stable keys holds a random story ID, original outing and round, rules version, frame, number, original score and which member threw. The story ID ties a single outcome to the later visit. Only a hit or miss, the later outing ID and optional display approval are added. There are no names, text answers, pins from other frames or copied postcards in that record. Votes and pointed clues live in memory. No vote carries from remembering to playing or from playing to hanging a clipping. Closing your card withdraws a pending yes. A drop or restart discards unfinished votes. Both people may choose to play again after an interrupted uncommitted attempt.

Published outcomes follow the database callback. One optional writer serializes changes and refreshes from disk after a lost reply. An invalid or failed Club load closes just the booth. The regular lane has its original independent store. Taking a clipping down removes the shared display. Forgetting deletes the story. When its source visit is still open, a separate table can retain its opaque ID to prevent an old offer resurfacing. Closed visit IDs are pruned on later Club writes. The normal game retains its own score history. There is no search of old scores to recreate a forgotten story.

## Evidence

| Check | Observed locally |
| --- | --- |
| [Automated batch](../check.mjs) | 70 Luau suites, four UI suites and SQLite checks passed. All 729 regular paths still match. New tests cover a 29 with pin 5, a lower total, multiple qualifying frames, pin 2, a passed return, reversed seats, solo and perfect exclusions, different owners reusing a slot, old frames, separate cards, revocation, lost callbacks, stop during a shot, write failure and stale replay. |
| [Browser fixture](../tests/places/sunset-browser.cjs) | Chrome passed keyboard, resize, double submission, single-position pin visibility, concealed bowler view, hit and miss. The main Club cards fit at 1280 × 720. At 360 × 560 a long return card scrolls vertically. The phone test runs against simulated controls. |
| [Upgrade verifier](../tests/Verify-Upgrade.ps1) | The direct patches contained twelve files from 16 or nine from 17, all under City Guide. Both reproduced all 74 runtime files of the full ZIP against pinned baselines. The rebuilt archives matched the staged ones. |
| Isolated FasterMP p11.202 build 197 | Both staged upgrades loaded with Online 1.3 and reloaded while empty. A temporary fixture used the packaged pin store on synthetic records to write an approved memory, result and clipping. These survived resource reload. A separate copy seeded with that clipping reopened without Online, including a complete server process restart. City Guide registered its surveyed host and restored a paused seven-point turn from 17. The two shop rows and Sundial data matched the earlier copies, including a held meal. All checked SQLite copies passed quick checks. The scratch servers were stopped. |

For local verification use `node check.mjs`, then `node tests/places/sunset-browser.cjs` with Playwright and Chrome. PowerShell 7 runs `./Package.ps1` and `./tests/Verify-Upgrade.ps1`. The latter needs the two matching sibling package archives. The loopback tests used temporary server directories outside the distribution. No server binary, database or fixture ships in the runtime packages.

## What still needs two friends

Confirm native phone selection, keyboard focus and release, separate cards, pointer timing, a reconnect, same score on both screens, clipping removal and unchanged balances. Ask whether Nell’s return invitation felt personal. The booth, rubbing and clipping are illustrated City Guide views. There is no physical pin simulation, public newspaper, persistent world prop or real photograph. This build has one memory slot per pair. Unmarked venues work wherever the two friends are together on foot.

[Caller](sunset-club-call.png) · [Bowler](sunset-club-return.png) · [Candle](sunset-club-chronicle.png) · [New hire](sunset-club-miss.png)
