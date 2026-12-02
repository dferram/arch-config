#!/usr/bin/env python3
"""
wifi-details.py: Returns comprehensive Wi-Fi telemetry and nearby networks as JSON.
Used by Quickshell's WifiWidget and LockSurface.
"""
import json
import re
import subprocess


def split_nmcli_row(line):
    """Split an `nmcli -t` line on unescaped colons and unescape values."""
    parts = re.split(r"(?<!\\):", line)
    return [p.replace("\\:", ":").replace("\\\\", "\\") for p in parts]


def band_from_freq(freq_str, chan_str):
    match = re.search(r"(\d+)", freq_str or "")
    if match:
        mhz = int(match.group(1))
        if mhz >= 5925:
            return "6 GHz"
        if mhz >= 4900:
            return "5 GHz"
        if mhz > 0:
            return "2.4 GHz"
    if chan_str and chan_str.isdigit() and int(chan_str) > 14:
        return "5 GHz"
    return "2.4 GHz"


def get_wifi_telemetry():
    result = {
        "connected": False,
        "connecting": False,
        "radioOn": True,
        "ssid": "Disconnected",
        "activeConnection": "",
        "deviceState": "disconnected",
        "bssid": "",
        "channel": "",
        "freq": "",
        "band": "",
        "rate": "",
        "signal": 0,
        "security": "",
        "device": "wlp0s20f3",
        "ip": "No IP",
        "gateway": "",
        "dns": "",
        "nearby": [],
    }

    # 1. Radio status
    try:
        radio = subprocess.check_output(
            ["nmcli", "radio", "wifi"], timeout=2
        ).decode().strip()
        result["radioOn"] = (radio == "enabled")
    except Exception:
        pass

    if not result["radioOn"]:
        result["ssid"] = "Wi-Fi Off"
        result["deviceState"] = "disabled"
        return result

    # 2. Device state & active connection name (fast, never blocks on scan)
    try:
        dev_raw = subprocess.check_output(
            ["nmcli", "-t", "-f", "DEVICE,TYPE,STATE,CONNECTION", "dev"],
            timeout=2,
        ).decode()
        for line in dev_raw.splitlines():
            if not line.strip():
                continue
            parts = split_nmcli_row(line)
            if len(parts) >= 4 and parts[1] == "wifi":
                result["device"] = parts[0] or result["device"]
                state = parts[2]
                conn_name = parts[3]
                result["deviceState"] = state
                result["activeConnection"] = conn_name
                if state == "connected":
                    result["connected"] = True
                    if conn_name:
                        result["ssid"] = conn_name
                elif state.startswith("connecting"):
                    result["connecting"] = True
                    if conn_name:
                        result["ssid"] = conn_name
                break
    except Exception:
        pass

    # 3. Saved Wi-Fi profile names (fast lookup)
    saved_profiles = set()
    try:
        conn_raw = subprocess.check_output(
            ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"],
            timeout=2,
        ).decode()
        for line in conn_raw.splitlines():
            if not line.strip():
                continue
            parts = split_nmcli_row(line)
            if len(parts) >= 2 and parts[1] == "802-11-wireless" and parts[0]:
                saved_profiles.add(parts[0])
    except Exception:
        pass

    # 4. Cached AP list (--rescan no returns immediately without blocking on a scan)
    nearby_by_ssid = {}
    try:
        raw = subprocess.check_output(
            [
                "nmcli",
                "-t",
                "-f",
                "ACTIVE,SSID,SIGNAL,FREQ,RATE,SECURITY,CHAN,DEVICE,BSSID",
                "dev",
                "wifi",
                "list",
                "--rescan",
                "no",
            ],
            timeout=2,
        ).decode()

        for line in raw.splitlines():
            if not line.strip():
                continue
            parts = split_nmcli_row(line)
            if len(parts) < 8:
                continue

            active = parts[0] == "yes"
            ssid = parts[1]
            sig_str = parts[2]
            freq = parts[3]
            rate = parts[4]
            sec = parts[5]
            chan = parts[6]
            dev = parts[7]
            bssid = ":".join(parts[8:]) if len(parts) > 8 else ""

            signal = int(sig_str) if sig_str.isdigit() else 0
            band_label = band_from_freq(freq, chan)

            if active:
                result["connected"] = True
                result["connecting"] = False
                result["ssid"] = ssid if ssid else (result["activeConnection"] or "Hidden Network")
                result["bssid"] = bssid
                result["channel"] = chan
                result["freq"] = freq
                result["band"] = band_label
                result["rate"] = rate
                result["signal"] = signal
                result["security"] = sec if sec else "Open"
                if dev:
                    result["device"] = dev

            if ssid and ssid != "--":
                entry = {
                    "ssid": ssid,
                    "signal": signal,
                    "band": band_label,
                    "rate": rate,
                    "security": sec if sec else "Open",
                    "active": active,
                    "saved": active or (ssid in saved_profiles),
                }
                existing = nearby_by_ssid.get(ssid)
                if existing is None:
                    nearby_by_ssid[ssid] = entry
                elif active and not existing["active"]:
                    nearby_by_ssid[ssid] = entry
                elif not existing["active"] and signal > existing["signal"]:
                    nearby_by_ssid[ssid] = entry

    except Exception:
        pass

    nearby = list(nearby_by_ssid.values())
    nearby.sort(key=lambda x: (not x["active"], -x["signal"]))
    result["nearby"] = nearby[:15]

    # 5. IP address for wireless device
    try:
        ip_out = subprocess.check_output(
            ["ip", "-4", "-o", "addr", "show", result["device"], "scope", "global"],
            timeout=1,
        ).decode()
        for l in ip_out.strip().split("\n"):
            p = l.split()
            if len(p) >= 4:
                result["ip"] = p[3].split("/")[0]
                break
    except Exception:
        pass

    # 6. Gateway IP (prefer wireless device default route)
    try:
        gw_out = subprocess.check_output(
            ["ip", "route", "show", "default", "dev", result["device"]], timeout=1
        ).decode().strip()
        if not gw_out:
            gw_out = subprocess.check_output(
                ["ip", "route", "show", "default"], timeout=1
            ).decode().strip()
        p = gw_out.split()
        if len(p) >= 3 and p[0] == "default" and p[1] == "via":
            result["gateway"] = p[2]
    except Exception:
        pass

    # 7. DNS
    try:
        with open("/etc/resolv.conf", "r") as f:
            for l in f:
                if l.startswith("nameserver"):
                    ns = l.split()[1]
                    if ns != "127.0.0.53":
                        result["dns"] = ns
                        break
                    else:
                        result["dns"] = "Local (systemd)"
    except Exception:
        pass

    return result


if __name__ == "__main__":
    print(json.dumps(get_wifi_telemetry()))
