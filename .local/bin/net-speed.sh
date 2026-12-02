#!/bin/bash
sum_field() {
  local s=0 v f
  for f in /sys/class/net/[ew]*/statistics/$1; do
    read -r v < "$f" 2>/dev/null && s=$((s + v))
  done
  echo "$s"
}

while true; do
  rx1=$(sum_field rx_bytes)
  tx1=$(sum_field tx_bytes)
  sleep 1
  rx2=$(sum_field rx_bytes)
  tx2=$(sum_field tx_bytes)
  printf '{"rx":%d,"tx":%d}\n' "$(( (rx2 - rx1) / 1024 ))" "$(( (tx2 - tx1) / 1024 ))"
done
