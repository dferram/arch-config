#!/bin/bash
# Mantiene el WiFi en el mejor AP de 5 GHz. Solo cambia si hay un AP con
# señal claramente mejor (>= +10%) y la conexión actual está degradada.
CON="INFINITUM0BE7 1"; SSID="INFINITUM0BE7"; fails=0
bad() {
  gw=$(ip route | awk '/default/{print $3; exit}')
  [ -z "$gw" ] && return 0
  avg=$(ping -c4 -i0.3 -W1 "$gw" 2>/dev/null | awk -F/ '/rtt/{print int($5)}')
  [ -z "$avg" ] || [ "$avg" -gt 150 ]
}
while sleep 30; do
  if ! nmcli -t -f NAME connection show --active 2>/dev/null | grep -Fxq "$CON"; then
    fails=0
    continue
  fi
  if bad; then fails=$((fails+1)); else fails=0; fi
  [ $fails -lt 4 ] && continue
  fails=0
  nmcli device wifi rescan >/dev/null 2>&1; sleep 4
  list=$(nmcli -t -f IN-USE,BSSID,SSID,FREQ,SIGNAL device wifi list | sed 's/\\:/-/g')
  cur_sig=$(echo "$list" | awk -F: '$1=="*"{print $5+0}')
  best=$(echo "$list" | awk -F: -v s="$SSID" '$3==s && $4+0>5000 && $1!="*" {print $5+0, $2}' | sort -rn | head -1)
  bsig=${best%% *}; bmac=$(echo "${best##* }" | tr '-' ':')
  if [ -n "$bmac" ] && [ "$bsig" -ge $((cur_sig+10)) ]; then
    nmcli connection modify "$CON" 802-11-wireless.bssid "$bmac"
    nmcli -w 20 connection up "$CON"
  fi
done
