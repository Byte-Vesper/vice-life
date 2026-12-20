![Vice Life — co-op for a small crew](docs/vice-life.svg)

# Vice Life

Pick a look, meet a friend and take a delivery together. Compare your paychecks at the showroom, then spend the evening sorting out two nearly identical vehicle reports for Suncoast Recovery.

**Alpha 1** brings four optional resources together for private FasterMP servers. The jobs focus on two friends playing together. You can try the wardrobe, showroom and Suncoast on your own.

[**Download Vice Life Alpha 1**](https://github.com/Byte-Vesper/vice-life/releases/download/v0.4.0-alpha.1/Vice-Life-0.4.0-alpha.1.zip) · [Install or upgrade](VICE-LIFE.md) · [Release notes](CHANGELOG.md) · [Roadmap](docs/ROADMAP.md) · [Report an issue](https://github.com/Byte-Vesper/vice-life/issues/new/choose)

## What can we do tonight?

| Activity | Start here | What carries over |
| --- | --- | --- |
| Character & wardrobe | `/wardrobe` | Preview on a mannequin, put together a three-piece outfit and keep up to 12 named looks per player. Clothing is free. |
| Co-op deliveries | `/coop invite <player>` | Travel together between two of 40 stops. Both earn the advertised amount through separate Online wallet requests. Check both balances with `/money`. |
| Showroom | `/showroom` | Browse 200 reference listings against your Online balance. FasterMP Online handles actual purchases with `/buy`. |
| Suncoast Recovery | `/recovery` | A host and spotter compare clues, sign for one car and return it together. Each gets a share of the same **simulated** receipt. |

**One download, four choices.** Copy all four folders or just the ones you want. Keep their original names so the server can find existing records. The dealership and deliveries use FasterMP Online. The wardrobe and Suncoast can run without that wallet.

## First call at Suncoast

| Invite your partner | Compare the receipt |
| --- | --- |
| ![Dispatch board showing the crew offer](docs/dispatch.jpg) | ![Shared receipt showing the two roles and sample earnings](docs/receipt.jpg) |

*Interface previews use fictional players and sample data.*

In **Two of a Kind**, the spotter sorts out two reports while the driver brings home the assigned car. An admin starts the call in Free Roam. [Follow the first recovery](docs/SUNCOAST.md).

**Use one occupant in the recovery car.** A previous test crashed during passenger entry after a reconnect. Have the spotter walk or drive separately. Stop on disconnect, duplicate cars or a Review warning. No recovery payout reaches your wallet in this alpha.

## Hosting

The server ZIP targets **FasterMP build 196 (p11.201)**. Players need their own compatible client and game. The server supplies the resource scripts and browser menus. No launchers, game assets, accounts, saves or FasterMP binaries are included.

1. [Check dependencies and back up existing data](VICE-LIFE.md#before-you-install). Wait for an empty server and account for assigned cars.
2. Extract the named release ZIP beside `server.toml`. Confirm paths such as `resources/friends-wardrobe/resource.toml`.
3. Start the chosen modules using the [server instructions](VICE-LIFE.md#install-or-upgrade). Join Free Roam and try the chat commands above or F3.

Upgrading from the old Suncoast preview? The same `coop-repo` folder and database are used. The original [Suncoast 0.3.0 release](https://github.com/Byte-Vesper/vice-life/releases/tag/v0.3.0) remains available.

## Development and testing

Run `node check.mjs` from a source checkout with Node.js 22.10+ and the Luau CLI (`luau` and `luau-compile`) on PATH. Set `LUAU` and `LUAU_COMPILE` for custom binary paths. With PowerShell 7, `./Package.ps1` runs the checks and builds the server ZIP in `dist/`. A versioned ZIP with different contents is never overwritten.

The 14 Luau and two UI suites use local fixtures. They cover crew roles, payouts and retries, appearance records, menus, simulated handoff and recovery after interrupted writes. The four modules still need a combined two-PC playtest. [See the playtest checklist](docs/ROADMAP.md#alpha-playtest).

Run `node tests/preview.mjs` for a local Suncoast UI preview. Add `?stage=survey`, `?stage=search` or `?stage=complete` to the printed URL. Stop with Ctrl+C.

[Catalog and map credits](docs/CREDITS.md) · Independent community project, unaffiliated with FasterMP or the game publisher.
