# Vice Life Alpha 23 · One trip with a fuel stop

Try this after the host has installed Alpha 23. Allow about ten minutes. One person can run the transfer alone first. For the two-player check, one person hosts and drives the Dominator. The other follows in their own car. Keep one occupant in each car. If you see two assigned cars, a disconnect or a review warning, stop and have the host check custody. Never spawn a replacement.

## Before the trip

1. In Free Roam compare your own `/money` with **Phone → Vice Life → Shift & crew → Wallet check**. On build 197 the expected message is **Game wallet API unavailable**. Back out to your shift. No spending is required.
2. In an open lot with room for the car, the admin opens **/recovery → Drive a transfer**. Review the destination and try **Add a fuel stop**. Switch back to direct once, then add the stop again. Look for the station name and distance. If there is no option, try another pickup area, such as an open lot in the Southside district a few blocks from the pump.
3. Face the road and choose **Mark pickup + invite**. The escort accepts from `/recovery` within 90 seconds. Both stand still, on foot, 8–100 m away. Have the host place the Dominator.

## On the road

- Compare the assigned plate with the car on both screens. The plate is a visual aid. The shared object number controls the job. The driver should pause beside the car briefly for the first reading. Enter alone, then wait for GPS. If the car alone requests a cloned key, the driver can try `/recovery keys` while stopped. Do not test that command in traffic.
- Both pins should lead to the station first. Look for approximately a quarter tank at pickup if the gauge is readable. Bring the assigned car to a complete stop within 30 m of the station. The escort parks separately. Wait for the horn prompt and look for a brief hazard flash. Tap the horn once. If the game does not pick it up, use **/recovery → Fill tank · Included**. Leave the game's own paid pumps alone.
- Check the tank in the driver's game, the new destination on both maps and the unchanged escort vehicle. A native fuel request can be accepted before the gauge changes. Use `/recovery gps` to restore a missing waypoint.
- At the second pin, park within 25 m for four full seconds. After arrival, both get out and stand within 20 m of the assigned car. Keep the escort’s car clear. The handoff takes three seconds once everyone is out.

## After the trip

Open `/recovery`. Compare the receipt number, fuel stop and inspection. Only new door and window damage appears in the comparison. The driver supplies both readings. Missing data should show a dash and no damage comparison. There is no need to damage anything deliberately. The fee is simulated. Verify both wallets stayed unchanged. Only after the car disappears, reconnect and check **Crew locker** for the same receipt.

If something looks wrong, note which leg, driver or escort, displayed plate, gauge and whether the horn or button was used. Keep private wallet amounts, keys, addresses and login details out of reports.

## Economy boundary

The released [FasterMP build 197 interface](https://github.com/traidy2222/FasterMP/blob/p11.202/docs/modding/reference.md) supports the vehicle work. The wallet comparison targets the [development wallet interface](https://github.com/traidy2222/FasterMP/blob/af4a51eab5f6289bba510f6e067b6acc4e983a98/apps/sixm-server/resources/wallet/client.luau) and [Online's account format](https://github.com/traidy2222/FasterMP/blob/af4a51eab5f6289bba510f6e067b6acc4e983a98/apps/sixm-server/optional/online/server.luau). The integration is optional. No wallet resource or development binary is bundled.

The phone reads the existing private Online balance. Only on the check screen in Free Roam does it try to read BuckMe, cash and stash locally. It compares cash plus stash against the last private pocket event only if the bank snapshot agrees and the event is at most 30 seconds old. Missing readings, unavailable APIs and stale notifications cannot authorize payments. The phone does not upload game amounts or ask for a balance correction.

Before enabling any future wallet bridge, test the matching released client, server and Online versions on disposable accounts. Include an overlapping purchase and payout, an ATM move, stash changes, failed purchases, reconnects and separate player identities. Require the intended net change exactly once and preserve balances across restart. A simultaneous $100 payout and $10 spend must end $90 above the starting balance. Do not enable game earnings or a second wallet to compensate for a discrepancy.
