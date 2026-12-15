# SPDX-License-Identifier: MIT
# Example rules for the ipverse lists. EVERY rule is added DISABLED.
# Assumes interface lists "WAN" and "LAN" (default MikroTik config).

:foreach n in={"WAN";"LAN"} do={
  :if ([:len [/interface/list/find where name=$n]] = 0) do={ /interface/list/add name=$n }
}

# ---- BLOCK (both directions) ----
/ip/firewall/raw/add chain=prerouting action=drop in-interface-list=WAN src-address-list=asn-block comment="ipverse block in" disabled=yes
/ip/firewall/raw/add chain=prerouting action=drop in-interface-list=LAN dst-address-list=asn-block comment="ipverse block out" disabled=yes
/ipv6/firewall/raw/add chain=prerouting action=drop in-interface-list=WAN src-address-list=asn-block comment="ipverse block in" disabled=yes
/ipv6/firewall/raw/add chain=prerouting action=drop in-interface-list=LAN dst-address-list=asn-block comment="ipverse block out" disabled=yes

# ---- ALLOW: example, WireGuard reachable only from the listed ISPs ----
# Placed above the first input drop rule. It only restricts if a later rule drops everyone else.
{
  :local d [/ip/firewall/filter/find where chain=input and action=drop]
  :if ([:len $d] > 0) do={
    /ip/firewall/filter/add chain=input action=accept protocol=udp dst-port=13231 src-address-list=asn-allow comment="ipverse allow WireGuard" disabled=yes place-before=($d->0)
  } else={
    /ip/firewall/filter/add chain=input action=accept protocol=udp dst-port=13231 src-address-list=asn-allow comment="ipverse allow WireGuard" disabled=yes
  }
}

# ---- ROUTE: send asn-route destinations out a second WAN ----
/routing/table/add name=to-isp2 fib
# CHANGE 192.0.2.1 to your ISP2 gateway
/ip/route/add dst-address=0.0.0.0/0 gateway=192.0.2.1 routing-table=to-isp2 comment="ipverse isp2" disabled=yes
/ip/firewall/mangle/add chain=prerouting action=mark-connection connection-state=new in-interface-list=LAN dst-address-list=asn-route new-connection-mark=asn-isp2 passthrough=yes comment="ipverse mark conn" disabled=yes
/ip/firewall/mangle/add chain=prerouting action=mark-routing connection-mark=asn-isp2 in-interface-list=LAN new-routing-mark=to-isp2 passthrough=no comment="ipverse mark route" disabled=yes
# When enabling routing, also stop FastTrack from skipping these connections:
# /ip/firewall/filter/set [find where action=fasttrack-connection and !dynamic] connection-mark=no-mark
# ISP2 interface must be in the WAN list and covered by masquerade.
