# Vice Life Alpha 33 · Operator guide

Version **0.36.0-alpha.33** for FasterMP build 198 (p11.203), Free Roam. Install server-side. Players receive the resource scripts and menus on connection.

## Before you install

Use compatible clients and a writable private database directory. Keep the standard save, chat, F3 and browser features. The tested combination uses Online 1.6 and Wallet 1.1. Follow your host's Online setup and migration instructions and preserve existing optional resources. Verify `/money` before using trades or paid jobs. Vice Life provides no replacement wallet.

## Install or upgrade

1. Finish active work, account for assigned vehicles, then check `players` and `objects` in the console. Stop the empty server cleanly. Back up the active resources, configuration and private data directory together.
2. Extract **Vice-Life-0.36.0-alpha.33.zip** to staging. For an unmodified Alpha 32 installation, **Vice-Life-Alpha-32-to-33.zip** can instead be overlaid on a copy of your resources. It changes four files in vice-evening and vice-places. Keep the other five folders. For customized servers, compare the full package and carry local settings forward deliberately. Preserve stores, database files and surveyed positions. Never copy test accounts or a sample database.
3. Copy the seven named folders from the staged `resources/` into the server's configured resource directory. Avoid an extra nested `resources/resources`. Keep stock resources intact. Start the host and check each module, storage startup and the Online connection. Keep any held receipt for review if a service fails.
4. For rollback, stop while empty and restore the previous module set and configuration. Use the matching data snapshot only if required and reconcile any newer transactions first. Never replay or clear a pending payment to fix a menu.

| Folder | Where to look | Money and limits |
| --- | --- | --- |
| vice-places | F3 → Vice Life → Places, phone or `/places` | Ten sample menus. Only complimentary coffee can be packed at a confirmed counter. |
| coop-deliveries | `/deliveries` or `/coop menu` | Both partners use their own Online balance. |
| coop-repo | `/recovery` | Suncoast practice fees are simulated. Use one occupant in the recovery car. Stop after a disconnect or duplicate car. |
| dealership | `/showroom` | Confirmed purchases and sales affect Online money and garage ownership. |
| friends-wardrobe | `/wardrobe` | Preview and save looks. Boutique charges are off. |
| vice-change | `/change` | Optional read-only experiment. The trial profile is disabled. |
| vice-evening | `/evening` | Lunch for six practice. The bakery is closed by default. |

## One outing for two

Check both balances and pick an existing destination. Use F3 to compare two specials and back out. Both GPS routes should stay put. Choose a shared stop, walk to a confirmed counter, pack free coffee and offer it to your partner. Check that declining leaves the order with the sender. Accept once and compare balances again. Have one partner share a fitting-room pin while the other browses Places. Check that the selection and GPS stay put until they choose a route. Open the wardrobe, close it and check movement on both screens. Reconnect and check saved looks. Record the first step that needed instructions.

## Limits

This release ships without verified bakery and side-entrance coordinates. A host must independently survey both ends of a clear, level 8–25 metre walk before staging a private route. Do not use guessed coordinates. Meals remain price previews until Online can supply durable, itemized purchase receipts. Do not charge a second time for an in-game transaction. No test banking service, player records or server configuration are packaged.

The release passed automated checks with simulated clients. In-game controller focus, world placement and two-PC acceptance remain open.
