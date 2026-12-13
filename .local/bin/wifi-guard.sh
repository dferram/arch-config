#!/usr/bin/env bash
# Keeps WiFi on the best 5 GHz AP for whatever network is currently active.
# Roams only when a same-SSID AP has clearly better signal (>= +10) and the
# current link is degraded (high gateway RTT). Runs as wifi-guard.service.
fails=0

link_bad() {
  # No default route = nothing to compare against; treat as healthy so a
  # disconnected/limitado state doesn't trigger pointless roams.
  gw=$(ip route 2>/dev/null | awk '/default/{print $3; exit}')
  [ -z "$gw" ] && return 1
  avg=$(ping -c4 -i0.3 -W1 "$gw" 2>/dev/null | awk -F/ '/rtt/{print int($5)}')
  [ -n "$avg" ] && [ "$avg" -gt 150 ]
}

while sleep 30; do
  con=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2=="802-11-wireless"{print $1; exit}')
  ssid=$(nmcli -t -f IN-USE,SSID device wifi list 2>/dev/null | awk -F: '$1=="*"{print $2; exit}')
  if [ -z "$con" ] || [ -z "$ssid" ]; then fails=0; continue; fi

  if link_bad; then fails=$((fails+1)); else fails=0; fi
  [ "$fails" -lt 4 ] && continue
  fails=0

  nmcli device wifi rescan >/dev/null 2>&1; sleep 4
  list=$(nmcli -t -f IN-USE,BSSID,SSID,FREQ,SIGNAL device wifi list 2>/dev/null | sed 's/\\:/-/g')
  cur_sig=$(echo "$list" | awk -F: '$1=="*"{print $5+0}')
  best=$(echo "$list" | awk -F: -v s="$ssid" '$3==s && $4+0>5000 && $1!="*" {print $5+0, $2}' | sort -rn | head -1)
  bsig=${best%% *}; bmac=$(echo "${best##* }" | tr '-' ':')
  if [ -n "$bmac" ] && [ -n "$bsig" ] && [ "$bsig" -ge $((cur_sig+10)) ]; then
    nmcli connection modify "$con" 802-11-wireless.bssid "$bmac" \
      && nmcli -w 20 connection up "$con"
  fi
done
