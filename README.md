# mikrotik-runbooks

A collection of practical runbooks and scripts for MikroTik RouterOS.

## Runbooks

| Runbook | What it does |
|---|---|
| [ASN address lists](asn-address-lists/) | Block, allow or policy-route networks by BGP AS number |
| [UptimeRobot ping allowlist](uptimerobot-ping/) | Let UptimeRobot ping every WAN, with a daily address update |

Each runbook lives in its own folder with a README covering purpose, install
steps, rollback, credits and the RouterOS version it targets.

## Before you use anything here

Read the script first, back up your router, and try it on a CHR or spare device.

## Disclaimer and licence

Unofficial. Not affiliated with or endorsed by MikroTik or any data provider.
Licensed under [MIT](LICENSE) unless a folder says otherwise. Third-party
projects and data keep their own licences and are credited in each runbook.
