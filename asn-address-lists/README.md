# ASN address lists for RouterOS

Downloads the IPv4 and IPv6 prefixes announced by chosen AS numbers and keeps
them in firewall address lists for block, allow and routing rules.

Written for RouterOS 7.25.3.

## Credits

- Prefix data: [ipverse/as-ip-blocks](https://github.com/ipverse/as-ip-blocks),
  released under [CC0 1.0](https://github.com/ipverse/as-ip-blocks/blob/master/LICENSE).
  All the work of collecting and aggregating the routes is theirs.
- The data is downloaded from their repository at run time. No copy is kept here.
- Pre-publish command check: [tikoci/restraml](https://github.com/tikoci/restraml).

Found a problem? Open an issue in this repo. These scripts are maintained here,
not by ipverse. If it turns out the prefix data itself is wrong, ipverse accepts
reports at https://github.com/ipverse/feedback.

## Files

| File | Purpose |
|---|---|
| `ipverse-asn.rsc` | Installs the `ipverse-update` script and a daily scheduler |
| `ipverse-rules.rsc` | Example firewall and routing rules, all added disabled |

## Install

Try it on a CHR or spare router first, and back up before you start.

1. Run `/system/device-mode/print`. `fetch` and `scheduler` must be `yes`.
2. Edit the lists under `SETTINGS` in `ipverse-asn.rsc`, then upload both files.
3. `/import file-name=ipverse-asn.rsc`
4. `/system/script/run ipverse-update`
5. `/log/print where message~"ipverse"`
6. `/import file-name=ipverse-rules.rsc`, set your second WAN gateway, then
   enable only the rules you need, in Safe Mode.

## Behaviour

- A failed download leaves that list unchanged.
- A list that would shrink below 50% of its size is kept (`minKeepPct`).
- Only entries with the comment `ipverse` are changed.
- A list removed from `SETTINGS` stays on the router until you delete it.
- The source data is updated daily, so please don't schedule runs more often.

## Caveats

- The default AS numbers are examples. Check them for your own network.
- An organisation can use several AS numbers, and services hosted on a cloud
  provider are announced under the provider's AS number.
- For policy routing, adjust FastTrack as noted in the rules file.

## Uninstall

```
/system/scheduler/remove [find where name="ipverse-daily"]
/system/script/remove [find where name="ipverse-update"]
/ip/firewall/address-list/remove [find where comment="ipverse"]
/ipv6/firewall/address-list/remove [find where comment="ipverse"]
```

Remove the example rules first: their comments start with `ipverse`.
