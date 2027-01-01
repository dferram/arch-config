#!/usr/bin/env python3
"""
wifi-connect.py: Connect or disconnect Wi-Fi cleanly via NetworkManager.
Outputs a single JSON object to stdout for Quickshell's WifiWidget.
"""
import json
import os
import re
import subprocess
import sys


def split_nmcli_row(line):
    parts = re.split(r"(?<!\\):", line)
    return [p.replace("\\:", ":").replace("\\\\", "\\") for p in parts]


def find_saved_profile(ssid):
    """Return an existing NetworkManager connection name for the given SSID, or None."""
    try:
        raw = subprocess.check_output(
            ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"],
            timeout=3,
        ).decode()
    except Exception:
        return None

    wireless_names = []
    for line in raw.splitlines():
        if not line.strip():
            continue
        parts = split_nmcli_row(line)
        if len(parts) >= 2 and parts[1] == "802-11-wireless":
            wireless_names.append(parts[0])

    if ssid in wireless_names:
        return ssid

    for name in wireless_names:
        try:
            prof_ssid = subprocess.check_output(
                ["nmcli", "-g", "802-11-wireless.ssid", "connection", "show", name],
                timeout=2,
            ).decode().strip()
            if prof_ssid == ssid:
                return name
        except Exception:
            continue
    return None


def get_ap_security(ssid):
    try:
        raw = subprocess.check_output(
            ["nmcli", "-t", "-f", "SSID,SECURITY", "dev", "wifi", "list", "--rescan", "no"],
            timeout=2,
        ).decode()
        for line in raw.splitlines():
            parts = split_nmcli_row(line)
            if len(parts) >= 2 and parts[0] == ssid:
                return parts[1].strip()
    except Exception:
        pass
    return ""


def translate_nm_error(err_text):
    low = err_text.lower()
    if "secrets were required" in low or "no secrets" in low or "802-11-wireless-security" in low:
        return {"ok": False, "needPassword": True, "error": "Password required or incorrect."}
    if "ip configuration could not be reserved" in low or "ip-config-unavailable" in low:
        return {"ok": False, "error": "Could not obtain IP address (DHCP timeout or no available address)."}
    if "no network with ssid" in low:
        return {"ok": False, "error": "Network not found nearby. Try rescanning."}
    if "802-1x" in low or "802.1x" in low:
        return {"ok": False, "needEnterprise": True, "error": "Requires 802.1X enterprise credentials. Use Manage Wi-Fi."}
    lines = [l.strip() for l in err_text.splitlines() if l.strip()]
    msg = lines[-1] if lines else "Failed to connect."
    msg = re.sub(r"^Error:\s*", "", msg)
    return {"ok": False, "error": msg}


def cmd_connect(ssid, password=None):
    profile = find_saved_profile(ssid)
    security = get_ap_security(ssid)

    if password is not None:
        if profile:
            mod = subprocess.run(
                [
                    "nmcli",
                    "connection",
                    "modify",
                    profile,
                    "802-11-wireless-security.key-mgmt",
                    "wpa-psk",
                    "802-11-wireless-security.psk",
                    password,
                ],
                capture_output=True,
                text=True,
                timeout=5,
            )
            if mod.returncode == 0:
                res = subprocess.run(
                    ["nmcli", "-w", "25", "connection", "up", profile],
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
            else:
                res = subprocess.run(
                    ["nmcli", "-w", "25", "dev", "wifi", "connect", ssid, "password", password],
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
        else:
            res = subprocess.run(
                ["nmcli", "-w", "25", "dev", "wifi", "connect", ssid, "password", password],
                capture_output=True,
                text=True,
                timeout=30,
            )
    elif profile:
        res = subprocess.run(
            ["nmcli", "-w", "25", "connection", "up", profile],
            capture_output=True,
            text=True,
            timeout=30,
        )
    else:
        if "802.1X" in security:
            return {
                "ok": False,
                "needEnterprise": True,
                "error": "Requires 802.1X enterprise login. Use Manage Wi-Fi.",
            }
        if security and security.lower() not in ("open", "--"):
            return {"ok": False, "needPassword": True, "error": ""}
        res = subprocess.run(
            ["nmcli", "-w", "25", "dev", "wifi", "connect", ssid],
            capture_output=True,
            text=True,
            timeout=30,
        )

    if res.returncode == 0:
        return {"ok": True}
    return translate_nm_error((res.stderr or "") + "\n" + (res.stdout or ""))


def cmd_disconnect(device):
    res = subprocess.run(
        ["nmcli", "device", "disconnect", device],
        capture_output=True,
        text=True,
        timeout=10,
    )
    if res.returncode == 0:
        return {"ok": True}
    return translate_nm_error((res.stderr or "") + "\n" + (res.stdout or ""))


def main():
    if len(sys.argv) < 3:
        print(json.dumps({"ok": False, "error": "Invalid arguments."}))
        return 1

    action = sys.argv[1]
    target = sys.argv[2]
    password = sys.argv[3] if len(sys.argv) >= 4 else os.environ.get("WIFI_PASSWORD")

    try:
        if action == "connect":
            out = cmd_connect(target, password)
        elif action == "disconnect":
            out = cmd_disconnect(target)
        else:
            out = {"ok": False, "error": f"Unknown action: {action}"}
    except subprocess.TimeoutExpired:
        out = {"ok": False, "error": "Connection timed out while waiting for network."}
    except Exception as exc:
        out = {"ok": False, "error": str(exc)}

    print(json.dumps(out))
    return 0 if out.get("ok") else 1


if __name__ == "__main__":
    sys.exit(main())
