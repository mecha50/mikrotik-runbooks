# ipverse ASN -> MikroTik address lists (IPv4 + IPv6)
# Written for RouterOS 7.25.3. NOT YET TESTED on a real router or CHR.
# Needs a recent 7.x (/file/read, :onerror)
# Data:   ipverse/as-ip-blocks (CC0 1.0) https://github.com/ipverse/as-ip-blocks
#         Fetched at run time. Not affiliated with or endorsed by ipverse.
# SPDX-License-Identifier: MIT
# Install: upload to the router, then  /import file-name=ipverse-asn.rsc
# Run:     /system/script/run ipverse-update

/system/scheduler/remove [find where name="ipverse-daily"]
/system/script/remove [find where name="ipverse-update"]

/system/script/add name="ipverse-update" policy=ftp,read,write,test source={
# ===== SETTINGS =====
# "address-list name"={ASN;ASN;...}
:local cfg {
  "asn-allow"={9299;4775;132199;17639};
  "asn-block"={396986};
  "asn-route"={32590;6507;57976}
}
:local doV6 true
# keep the old list if the new one is smaller than this % of it (0 = off)
:local minKeepPct 50
# ====================

:local base "https://raw.githubusercontent.com/ipverse/as-ip-blocks/master/as/"
:local tag "ipverse"

:if ([:len [/system/script/job/find where script="ipverse-update"]] > 1) do={
  :log warning "ipverse: previous run still active, exiting"
  :error "already running"
}

:local families {"ipv4"}
:if ($doV6) do={ :set families {"ipv4";"ipv6"} }
:local failed 0

:foreach listName,asns in=$cfg do={
  :foreach fam in=$families do={
    :local want [:toarray ""]
    :local wantCount 0
    :local ok true

    # ---- 1. download and parse every ASN in this list ----
    :foreach asn in=$asns do={
      :if ($ok) do={
        :local file ("ipverse-" . $asn . "-" . $fam . ".txt")
        :onerror err in={
          /tool/fetch url=($base . $asn . "/" . $fam . "-aggregated.txt") dst-path=$file check-certificate=yes-without-crl as-value
          :delay 1s

          :local size [/file/get [find where name=$file] size]
          :local offset 0
          :local carry ""
          :local headerOk false
          :local expect ("# AS" . $asn)

          :while ($offset < $size) do={
            :local chunk ([/file/read file=$file offset=$offset chunk-size=32768 as-value]->"data")
            :if ([:len $chunk] = 0) do={ :error "short read" }
            :set offset ($offset + [:len $chunk])
            :local buf ($carry . $chunk)
            # make sure the last line is terminated
            :if ($offset >= $size) do={ :set buf ($buf . "\n") }
            :local pos 0
            :local nl [:find $buf "\n" -1]

            :while ([:typeof $nl] = "num") do={
              :local line [:pick $buf $pos $nl]
              :set pos ($nl + 1)

              :if ([:len $line] > 0) do={
                :if ([:pick $line 0 1] = "#") do={
                  :if ([:pick $line 0 [:len $expect]] = $expect) do={ :set headerOk true }
                } else={
                  :local slash [:find $line "/"]
                  :if ([:typeof $slash] = "num") do={
                    :local addr [:pick $line 0 $slash]
                    :local mask [:tonum [:pick $line ($slash + 1) [:len $line]]]
                    :local key ""

                    :if ($fam = "ipv4") do={
                      :local ip [:toip $addr]
                      :if (([:typeof $ip] = "ip") and ($mask >= 8) and ($mask <= 32)) do={
                        # never accept private / loopback / CGNAT / multicast space
                        :if (!(($ip in 0.0.0.0/8) or ($ip in 10.0.0.0/8) or ($ip in 100.64.0.0/10) or ($ip in 127.0.0.0/8) or ($ip in 169.254.0.0/16) or ($ip in 172.16.0.0/12) or ($ip in 192.168.0.0/16) or ($ip in 224.0.0.0/3))) do={
                          :if ($mask = 32) do={ :set key $addr } else={ :set key $line }
                        }
                      }
                    } else={
                      :local ip6 [:toip6 $addr]
                      :local first [:pick $addr 0 1]
                      # global unicast (2000::/3) only
                      :if (([:typeof $ip6] = "ip6") and ($mask >= 16) and ($mask <= 128) and (($first = "2") or ($first = "3"))) do={
                        :set key ([:tostr $ip6] . "/" . $mask)
                      }
                    }

                    :if ([:len $key] > 0) do={
                      :if (($want->$key) != true) do={
                        :set ($want->$key) true
                        :set wantCount ($wantCount + 1)
                      }
                    }
                  }
                }
              }
              :set nl [:find $buf "\n" $nl]
            }
            :set carry [:pick $buf $pos [:len $buf]]
          }
          :if (!$headerOk) do={ :error "unexpected file content" }
        } do={
          :set ok false
          :log error ("ipverse: AS" . $asn . " " . $fam . " failed: " . $err)
        }
        /file/remove [find where name=$file]
      }
    }

    # ---- 2. sync the address list (add first, then remove stale) ----
    :if ($ok) do={
      :local ids
      :if ($fam = "ipv4") do={
        :set ids [/ip/firewall/address-list/find where list=$listName and comment=$tag]
      } else={
        :set ids [/ipv6/firewall/address-list/find where list=$listName and comment=$tag]
      }
      :local oldCount [:len $ids]

      :if (($minKeepPct > 0) and ($oldCount > 0) and (($wantCount * 100) < ($oldCount * $minKeepPct))) do={
        :set failed ($failed + 1)
        :log error ("ipverse: " . $listName . " " . $fam . " kept old list, new " . $wantCount . " vs old " . $oldCount)
      } else={
        :local have [:toarray ""]
        :local stale [:toarray ""]
        :foreach id in=$ids do={
          :local a
          :if ($fam = "ipv4") do={
            :set a [:tostr [/ip/firewall/address-list/get $id address]]
          } else={
            :set a [:tostr [/ipv6/firewall/address-list/get $id address]]
          }
          :if (($want->$a) = true) do={ :set ($have->$a) true } else={ :set stale ($stale , $id) }
        }

        :local added 0
        :local skipped 0
        :foreach prefix,v in=$want do={
          :if (($have->$prefix) != true) do={
            :onerror err in={
              :if ($fam = "ipv4") do={
                /ip/firewall/address-list/add list=$listName address=$prefix comment=$tag
              } else={
                /ipv6/firewall/address-list/add list=$listName address=$prefix comment=$tag
              }
              :set added ($added + 1)
            } do={ :set skipped ($skipped + 1) }
          }
        }

        :foreach id in=$stale do={
          :if ($fam = "ipv4") do={
            /ip/firewall/address-list/remove $id
          } else={
            /ipv6/firewall/address-list/remove $id
          }
        }

        :log info ("ipverse: " . $listName . " " . $fam . " total=" . $wantCount . " added=" . $added . " removed=" . [:len $stale] . " skipped=" . $skipped)
      }
    } else={
      :set failed ($failed + 1)
      :log warning ("ipverse: " . $listName . " " . $fam . " left unchanged")
    }
  }
}

:if ($failed > 0) do={
  :log warning ("ipverse: finished with " . $failed . " list(s) not updated")
} else={
  :log info "ipverse: update complete"
}
}

/system/scheduler/add name="ipverse-daily" interval=1d start-time=04:17:00 \
    policy=ftp,read,write,test on-event="/system/script/run ipverse-update"
