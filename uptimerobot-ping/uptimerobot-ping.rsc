# UptimeRobot ping allowlist for RouterOS 7
# Import: /import file-name=uptimerobot-ping.rsc
# Needs an interface list named WAN that holds every Internet-facing interface.
# Safe to import again: it replaces only its own rule, script and schedules.

:if ([:len [/interface list find name=WAN]] = 0) do={ :error "Create interface list WAN first" }

/ip firewall filter remove [find comment~"^UPTIME:"]
/system scheduler remove [find name="UPTIME-daily"]
/system scheduler remove [find name="UPTIME-boot"]
/system script remove [find name="uptimerobot-update"]

# Allow rule, placed above every other input rule
/ip firewall filter add chain=input action=accept in-interface-list=WAN src-address-list=UPTIMEROBOT protocol=icmp icmp-options=8:0 limit=50/1s,100:packet comment="UPTIME: ping from UptimeRobot"
:do { /ip firewall filter move [find comment="UPTIME: ping from UptimeRobot"] destination=[:pick [find chain=input] 0] } on-error={ :log warning "UPTIMEROBOT: move the UPTIME rule above your input drop rules by hand" }

/system script add name=uptimerobot-update policy=ftp,read,write,policy,test comment="UptimeRobot addresses -> list UPTIMEROBOT" source="# SCRIPT uptimerobot-update | UptimeRobot monitor addresses -> address list UPTIMEROBOT\r\
    \n# Used by the firewall rules whose comment starts with UPTIME. Ping only, nothing else is opened.\r\
    \n# Runs: daily and 75 s after boot (scheduler UPTIME-*). Manual: /system script run uptimerobot-update\r\
    \n# SEE:      /ip firewall address-list print where list=UPTIMEROBOT\r\
    \n# HISTORY:  /log print where message~\"UPTIMEROBOT\"\r\
    \n# ADD BY HAND: add a normal entry to list UPTIMEROBOT with your own comment; this script only touches entries with its own comment.\r\
    \n# Entries are permanent: only differences are written, and a failed download changes nothing.\r\
    \n\r\
    \n# --- settings ---\r\
    \n:local url \"https://cdn.uptimerobot.com/api/IPv4.txt\"\r\
    \n:local cert \"yes-without-crl\"\r\
    \n:local minCount 20\r\
    \n# --- end settings ---\r\
    \n\r\
    \n:local tag \"UPTIME: UptimeRobot monitor\"\r\
    \n:local body \"\"\r\
    \n:local ok true\r\
    \n:do {\r\
    \n  :set body ([/tool fetch url=\$url check-certificate=\$cert output=user as-value]->\"data\")\r\
    \n} on-error={ :set ok false }\r\
    \n\r\
    \n# read the file: one IPv4 address per line; skip anything that is not a public address\r\
    \n:local fresh [:toarray \"\"]\r\
    \n:local size [:len \$body]\r\
    \n:local pos 0\r\
    \n:while (\$pos < \$size) do={\r\
    \n  :local nl [:find \$body \"\\n\" (\$pos - 1)]\r\
    \n  :if ([:typeof \$nl] != \"num\") do={ :set nl \$size }\r\
    \n  :local row \"\"\r\
    \n  :if (\$nl > \$pos) do={\r\
    \n    :for i from=\$pos to=(\$nl - 1) do={\r\
    \n      :local ch [:pick \$body \$i (\$i + 1)]\r\
    \n      :if (\$ch ~ \"[0-9./]\") do={ :set row (\$row . \$ch) }\r\
    \n    }\r\
    \n  }\r\
    \n  :set pos (\$nl + 1)\r\
    \n  :if (([:len \$row] > 6) and ([:typeof [:find \$row \"/\"]] != \"num\")) do={\r\
    \n    :local ip [:toip \$row]\r\
    \n    :if ([:typeof \$ip] = \"ip\") do={\r\
    \n      :if (!((\$ip in 0.0.0.0/8) or (\$ip in 10.0.0.0/8) or (\$ip in 100.64.0.0/10) or (\$ip in 127.0.0.0/8) or (\$ip in 169.254.0.0/16) or (\$ip in 172.16.0.0/12) or (\$ip in 192.168.0.0/16) or (\$ip in 224.0.0.0/3))) do={\r\
    \n        :local s [:tostr \$ip]\r\
    \n        :if ([:typeof [:find \$fresh \$s]] != \"num\") do={ :set fresh (\$fresh , \$s) }\r\
    \n      }\r\
    \n    }\r\
    \n  }\r\
    \n}\r\
    \n\r\
    \n:local total [:len \$fresh]\r\
    \n:local old [:len [/ip firewall address-list find list=UPTIMEROBOT comment=\$tag]]\r\
    \n:if (\$ok and (\$total >= \$minCount) and ((\$total * 2) >= \$old)) do={\r\
    \n  :local added 0\r\
    \n  :local gone 0\r\
    \n  :local have [:toarray \"\"]\r\
    \n  :foreach e in=[/ip firewall address-list find list=UPTIMEROBOT comment=\$tag] do={\r\
    \n    :local a [:tostr [/ip firewall address-list get \$e address]]\r\
    \n    :if ([:typeof [:find \$fresh \$a]] = \"num\") do={\r\
    \n      :set have (\$have , \$a)\r\
    \n    } else={\r\
    \n      /ip firewall address-list remove \$e\r\
    \n      :set gone (\$gone + 1)\r\
    \n    }\r\
    \n  }\r\
    \n  :foreach a in=\$fresh do={\r\
    \n    :if ([:typeof [:find \$have \$a]] != \"num\") do={\r\
    \n      :do {\r\
    \n        /ip firewall address-list add list=UPTIMEROBOT address=\$a comment=\$tag\r\
    \n        :set added (\$added + 1)\r\
    \n      } on-error={}\r\
    \n    }\r\
    \n  }\r\
    \n  :log info (\"UPTIMEROBOT: \" . \$total . \" addresses (\" . \$added . \" added, \" . \$gone . \" removed)\")\r\
    \n} else={\r\
    \n  :log error (\"UPTIMEROBOT: update failed, got \" . \$total . \" addresses - kept the previous \" . \$old)\r\
    \n}"

/system scheduler add name=UPTIME-daily start-time=05:11:00 interval=1d policy=ftp,read,write,policy,test on-event="/system script run uptimerobot-update" comment="UptimeRobot addresses, daily"
/system scheduler add name=UPTIME-boot start-time=startup policy=ftp,read,write,policy,test on-event=":delay 75s; /system script run uptimerobot-update" comment="UptimeRobot addresses, after boot"

:log info "UPTIMEROBOT: installed. Now run: /system script run uptimerobot-update"
