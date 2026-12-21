![Vice Life — co-op for a small crew](docs/vice-life.svg)

# Vice Life

Invite a friend to deliver packages, follow the pickup pin and earn the full rate each. After work, meet at the diner or play a few frames of bowling. You can do it all by facing each other and using the in-game interaction list.

**Alpha 20 playtest** brings five optional resources together for private FasterMP servers. The jobs focus on two friends playing together. You can try the wardrobe, showroom and Suncoast on your own.

[**Download Alpha 20 for servers**](https://github.com/Byte-Vesper/vice-life/raw/main/downloads/Vice-Life-0.23.0-alpha.20.zip) · [Upgrade ZIPs and checksums](downloads/) · [**Try the in-game controls**](docs/STREET-TEST.md) · [Home and wardrobe](docs/LIFE-TEST.md) · [Meet at the door](docs/CITY-TEST.md) · [Two-player parts run](docs/YARD-TEST.md) · [Install or upgrade](VICE-LIFE.md) · [Release notes](CHANGELOG.md) · [Roadmap](docs/ROADMAP.md) · [Report an issue](https://github.com/Byte-Vesper/vice-life/issues/new/choose)

## Alpha 20 · Take a job together

Stand still on foot within four metres of a friend. Hold **Left Alt** or **LB + Y**, then choose **Invite to deliver together**. Your friend looks back and chooses **Join delivery crew**. Compare the route and rate on both screens. The leader picks **Take delivery**. Follow the two pins and stay together for four seconds at each. [One drive for two](docs/STREET-TEST.md#take-a-paid-delivery).

Use City Guide, Co-op Deliveries and FasterMP Online for this shortcut. Your phone, board and existing receipts still work. Look for the next offer after the cooldown. The new controls passed offline checks and still need a two-PC playtest.

![Driving directions and pickup progress](docs/road-loading.jpg)

## After work

Look at your friend to invite them to dinner or bowling. Try to leave each other an easy spare, or keep a private postcard at the pier. The game’s own clerk handles [shared Free Roam robberies](docs/STREET-TEST.md#try-an-ordinary-shop). Vice Life leaves robbery rewards to the game.

| At the lanes | Back at home | In the fitting room |
| --- | --- | --- |
| ![A frame of Sunset Doubles](docs/sunset-lane.png) | ![Room 8 and its shared key](docs/a16-resident.png) | ![Preview a look before checkout](docs/a16-counter.png) |

[Activity gallery and previous builds](docs/ACTIVITIES.md) · [Two visits to the One Pin Club](docs/SUNSET-TEST.md)

## What can we do tonight?

| Activity | Start here | What carries over |
| --- | --- | --- |
| City Guide | Game phone, `/places` or `/sunset` | Play three frames and share the pier. Visit shops and salons, offer a room key, bring takeout home and call an owned car at your private bay. |
| Character & wardrobe | `/wardrobe` | Preview a character, save My ID and keep up to 12 named looks per player. Everyday clothes are free. Boutique pieces cost Online cash after a separate confirmation. |
| Co-op deliveries | Face a friend, `/deliveries` or `/coop menu` | Travel together between two of 40 stops. Both earn the advertised amount through separate Online wallet requests. Check both balances with `/money`. |
| Showroom | `/showroom` | Check live offers, review your garage and confirm purchases or sales through FasterMP Online. Trades affect your wallet and ownership. |
| Suncoast Recovery | `/recovery` | A host and spotter compare clues, sign for one car and return it together. Each gets a share of the same **simulated** receipt. |

**One download, five choices.** Copy all five folders or just the ones you want. Keep their original names so the server can find existing records. The City Guide connects the other resources and uses Online for dealers, garage service and paid meals. The dealership and deliveries use FasterMP Online. Suncoast, My ID and the free wardrobe work without that wallet. The paid boutique also needs Online and City Guide.

## First call at Suncoast

| Invite your partner | Compare the receipt |
| --- | --- |
| ![Dispatch board showing the crew offer](docs/ui-dispatch.jpg) | ![Shared receipt showing the two roles and sample earnings](docs/receipt.jpg) |

*Interface previews use fictional players and sample data.*

In **Two of a Kind**, the spotter sorts out two reports while the driver brings home the assigned car. In **The Lunch Box**, return a child’s belongings while your partner checks the condition sheet. Look in the locker after handoff. An admin starts each call in Free Roam. [Follow the first recovery](docs/SUNCOAST.md).

**Use one occupant in the recovery car.** A previous test crashed during passenger entry after a reconnect. Have the spotter walk or drive separately. Stop on disconnect, duplicate cars or a Review warning. No recovery payout reaches your wallet in this alpha.

## Hosting

The server ZIP targets **FasterMP build 197 (p11.202) with Online 1.3 for trading**. Players need their own compatible client and game. The server supplies the resource scripts and browser menus. No launchers, game assets, accounts, saves or FasterMP binaries are included.

1. [Check dependencies and back up existing data](VICE-LIFE.md#before-you-install). Wait for an empty server and account for assigned cars.
2. Extract the named release ZIP beside `server.toml`. Confirm paths such as `resources/friends-wardrobe/resource.toml`.
3. Start the chosen modules using the [server instructions](VICE-LIFE.md#install-or-upgrade). Join Free Roam and try the chat commands above or F3.

Upgrading from the old Suncoast preview? The same `coop-repo` folder and database are used. The original [Suncoast 0.3.0 release](https://github.com/Byte-Vesper/vice-life/releases/tag/v0.3.0) remains available.

## Development and testing

Run `node check.mjs` from a source checkout with Node.js 22.10+ and the Luau CLI (`luau` and `luau-compile`) on PATH. Set `LUAU` and `LUAU_COMPILE` for custom binary paths. With PowerShell 7, `./Package.ps1` runs the checks and builds the full server package and direct upgrades from Alphas 16, 17, 18 and 19 in `dist/`. Run `./tests/Verify-Upgrade.ps1` to check the upgrades against the bundled file manifests. A versioned ZIP with different contents is never overwritten.

For an optional browser check, run `node tests/places/sunset-browser.cjs` with Playwright and Chrome available. The illustrated card uses a local browser fixture. In-game focus, controller behavior and the physical venue still need two players. See [the engineering notes](docs/CLUB-NOTES.md) for the tested interfaces and limitations.

The 74 Luau suites, four UI suites and in-memory SQLite checks use local fixtures. They cover crew roles, payouts and retries, appearance records, menus, simulated handoff and recovery after interrupted writes. Last Stop, White Glove, The Last Key, Sundays Off, The Family Offer and showroom typing still need the two-PC playtest. [See the playtest checklist](docs/ROADMAP.md#alpha-playtest).

Run `node tests/menu-preview.mjs` for local menu fixtures. It prints a loopback address. The available paths are `/showroom`, `/trade`, `/garage`, `/characters`, `/clothing`, `/saved`, `/crew`, `/invite`, `/ready`, `/bag`, `/enroute`, `/ellis`, `/loading`, `/drop`, `/route`, `/receipt`, `/start`, `/transfer`, `/placement`, `/drive` and `/handoff`. Fixtures use made-up data. The server closes after 20 minutes. Edit shared controls in `menu-kit/` and run `node menu-kit/sync.mjs --write` before testing.

Run `node tests/preview.mjs` for a local Suncoast UI preview. Add `?stage=dispatch`, `?stage=job`, `?stage=ballot`, `?stage=partners`, `?stage=familyOffer`, `?stage=southside`, `?stage=openingDay`, `?stage=sunday`, `?stage=sundayLedger`, `?stage=concierge`, `?stage=inspection`, `?stage=valet`, `?stage=predict`, `?stage=watch&hud`, `?stage=patch`, `?stage=shelf`, `?stage=paid`, `?stage=evidence`, `?stage=standdown`, `?stage=locker` or `?stage=filed` to the printed URL. Stop with Ctrl+C.

[Catalog and map credits](docs/CREDITS.md) · Independent community project, unaffiliated with FasterMP or the game publisher.
