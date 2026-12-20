# Vice Life · Alpha 1

Server operator guide for version **0.4.0-alpha.1**. This is a community mod for trusted friends using FasterMP Free Roam. The first jobs are designed around a pair. Suncoast also has a solo option.

## Before you install

Use compatible FasterMP server and client builds. This alpha targets **build 196 (p11.201)** with the default Free Roam zone 0. Keep chat, the F3 menu and the browser overlay available. Enable private resource databases and check that the server process can write to its data directory. Keep the standard save resource for appearance restoration.

| Folder under `resources/` | In chat | What the host needs |
| --- | --- | --- |
| `friends-wardrobe` | `/wardrobe` | Appearance API, writable database, browser overlay |
| `dealership` | `/showroom` | FasterMP Online for the wallet, browser overlay |
| `coop-deliveries` | `/coop players` | FasterMP Online for both wallets, two distinct players |
| `coop-repo` | `/recovery` | Server admin as host, writable database, shared vehicles, F3 or browser overlay |

**Online is separate from Vice Life.** Check that `/money` works before starting the showroom or deliveries. On a fresh build 196 server, include `"online"` in the top-level `optional` array in `server.toml` before server startup. A new server with no other optional resources can use `optional = ["online"]`. Preserve existing entries. For an existing economy, back up the stores and follow the FasterMP Online migration guide first. Never run a second wallet alongside it. You can leave out the two Online modules.

## Install or upgrade

1. Download **Vice-Life-0.4.0-alpha.1.zip** from the [release page](https://github.com/Byte-Vesper/vice-life/releases/tag/v0.4.0-alpha.1). Use the named asset for installation. GitHub's generated source archives contain an extra project folder.
2. In the server console run `players`, then `objects`. Wait for an empty server, finish active jobs and account for any assigned vehicle. Back up existing module folders and the server data directory, including the databases and stores. For a consistent file backup, stop the server first or use its backup tools.
3. For all four modules extract the ZIP **at the server root**, beside `server.toml`. For selected modules, unpack to a temporary directory and copy only the desired resource folders into the server's `resources/` directory. An example final path is `resources/coop-repo/resource.toml`. Avoid a nested `resources/resources/` folder.
4. Keep the original resource names. An existing Suncoast 0.3.0 installation already uses `coop-repo`. Update in place once and retain its data. Preserve custom configuration and stores when merging. Never copy personal data into the public repository.
5. If stopped, start the server and check the resource list. On a running server enter `refresh`, then use the commands below **only for new, inactive modules**. For an existing active module use `restart <folder>` instead, for example `restart coop-repo`. Always specify the resource name.

```text
start friends-wardrobe
start dealership
start coop-deliveries
start coop-repo
```

Join Free Roam. Players receive the scripts and menus through FasterMP. The package contains no game files, client installers, server binaries or connection credentials. A host can disable one module with `stop <folder>` after finishing its activities. To keep it off across future starts, move its backed-up folder outside the scanned resource directory while stopped. Preserve data, legacy stores and the other modules.

## First evening together

1. **Get dressed.** Stand on foot in a clear space. Open `/wardrobe`, preview a mannequin, inspect it and apply. For a full outfit choose a top, trousers and shoes. Wait for all three pieces to apply. Name a look and refresh the saved list. Clothing is free. A model can load without fitting every garment. Give remote outfits time to update.
2. **Take a delivery.** Use `/coop players`. The leader types `/coop invite Riley` with the partner's actual name or ID. The partner enters `/coop accept` within 60 seconds. Meet within 100 metres and have the leader use `/coop start`. Both stay within 25 metres of each stop for four seconds. Check `/coop status` as needed. Each wallet request is independent. Compare `/money` before and after the trip, then check it again after reconnecting.
3. **Browse cars.** Use `/showroom` to search 200 reference entries and view your Online balance. Check the live dealer price and rules before manually using Online's `/buy`. The showroom cannot spend the balance. Native story funds remain separate.
4. **Take a recovery call.** Finish any other job first. Meet on foot in an open lot. An admin opens `/recovery` and invites a partner, who opens the same board to accept. Mark a pickup and a return bay 15–80 metres apart. Approve together and stand at blue. Compare the reports, inspect on foot, sign, drive back, hold for four seconds and get out. Wait three seconds near the bay before the host files the return. Compare the simulated receipt. See the [full walkthrough](https://github.com/Byte-Vesper/vice-life/blob/v0.4.0-alpha.1/docs/SUNCOAST.md).

## Known limits and recovery

- **Use one occupant in the Suncoast car.** The spotter walks or drives separately. An earlier reconnect test crashed during passenger entry. Stop if a player disconnects, a car disappears or duplicates, or the board shows Review. Stay out. Never spawn a replacement or reload with occupants. The host checks `players`, `objects` and `suncoastfield` on an empty server before any reset. Only one recovery crew can run at a time. Recovery fees and reputation are simulated.
- A delivery pays through Online. Submitted means queued. Use `/coop claim` to check a receipt or retry a confirmed refusal in this session. An uncertain payment after restart requires the host to check both the wallet and receipt. Do not replay an uncertain payment. Use `/coop cancel` or `/coop leave` to end a run.
- Keep each module's databases and stores private. They may contain player keys, names, looks, location data and receipts. Missing saved looks or write failures call for checking storage permissions and free space before retrying.
- For rollback, stop affected modules with the server empty. Restore the backed-up resource code. Verify database compatibility before restoring any older data, which could erase newer progress. Restart only the affected modules and recheck the relevant commands.
- For support, include the module, versions, steps and last message in a [redacted issue](https://github.com/Byte-Vesper/vice-life/issues/new). Omit player IDs, server addresses, account details, join codes, databases and private logs.
