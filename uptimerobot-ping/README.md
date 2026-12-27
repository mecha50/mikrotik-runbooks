# UptimeRobot ping allowlist for RouterOS

Lets UptimeRobot ping the router on every WAN, and refreshes its published
address list every day. Only ICMP echo is allowed. Nothing else is opened.

Written for RouterOS 7.25.x. **Status:** checked in simulation, not yet confirmed
on hardware.

## Credits

- Address data: [UptimeRobot IPv4 list](https://cdn.uptimerobot.com/api/IPv4.txt),
  downloaded at run time. No copy is kept here.

## Files

| File | Purpose |
|---|---|
| `uptimerobot-ping.rsc` | Adds the allow rule, the `uptimerobot-update` script and its schedules |

## Before you start

1. Back up the router.
2. Run `/system/device-mode/print`. `fetch` and `scheduler` must be `yes`.
3. Every Internet-facing interface must be in an interface list named `WAN`.
4. The download checks the server certificate. If the router has no trusted CA
   store, run `/certificate/settings/set builtin-trust-store=fetch`.

## Install

1. Upload `uptimerobot-ping.rsc`, then `/import file-name=uptimerobot-ping.rsc`
2. `/system/script/run uptimerobot-update`
3. `/log/print where message~"UPTIMEROBOT"` should show the number of addresses.
4. `/ip/firewall/filter/print where chain=input` and check that the `UPTIME:`
   rule sits above your drop rules.
5. In UptimeRobot, create one **Ping** monitor per WAN address.

## Behaviour

- A failed download, or a list under 20 addresses, changes nothing.
- A new list that is less than half the size of the old one is refused.
- Private and invalid addresses are skipped.
- Only entries with the comment `UPTIME: UptimeRobot monitor` are changed, so you
  can add your own addresses to the same list with another comment.
- Entries are stored permanently, and only differences are written.

## If you drop traffic in the raw table

Blocklist or bogon rules in `/ip/firewall/raw` run before the filter table and can
drop these pings. Add this rule and move it above them:

```
/ip/firewall/raw/add chain=prerouting action=accept in-interface-list=WAN protocol=icmp icmp-options=8:0 src-address-list=UPTIMEROBOT comment="UPTIME: ping from UptimeRobot, before the blocklists"
```

## Multi-WAN

The reply must leave through the WAN that the ping came in on. Mark connections
in `prerouting` by incoming WAN, then set the routing mark for them in `output`.
Without this, the second WAN can look down while it is fine.

## Caveats

- If a WAN address is dynamic, monitor a dynamic DNS name instead of the IP.
- A WAN behind carrier-grade NAT cannot be pinged from outside.
- An existing "accept ICMP" rule still lets other people ping you. Disable it if
  only UptimeRobot should get replies.

## Uninstall

```
/ip/firewall/filter/remove [find where comment~"^UPTIME:"]
/ip/firewall/raw/remove [find where comment~"^UPTIME:"]
/system/scheduler/remove [find where name="UPTIME-daily"]
/system/scheduler/remove [find where name="UPTIME-boot"]
/system/script/remove [find where name="uptimerobot-update"]
/ip/firewall/address-list/remove [find where list="UPTIMEROBOT"]
```
