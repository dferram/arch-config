#!/usr/bin/env python3
"""
disk-partitions.py: Returns rich disk, drive hardware, swap, and partition telemetry as JSON.
Used by Quickshell's StorageWidget.
"""
import json
import shutil
import subprocess
from pathlib import Path


def read_proc_mounts():
    """Map real block device paths to their mountpoints and filesystem types."""
    by_dev = {}
    root_fs = ""
    try:
        for line in Path("/proc/mounts").read_text(errors="ignore").splitlines():
            parts = line.split()
            if len(parts) < 3:
                continue
            dev, mnt, fstype = parts[0], parts[1].replace("\\040", " "), parts[2]
            if mnt == "/" and not root_fs:
                root_fs = fstype
            if not dev.startswith("/dev/"):
                continue
            entry = by_dev.setdefault(dev, {"mounts": [], "fstype": fstype})
            if mnt not in entry["mounts"]:
                entry["mounts"].append(mnt)
            if not entry["fstype"] and fstype:
                entry["fstype"] = fstype
    except Exception:
        pass
    return by_dev, root_fs


def get_nvme_temp():
    """Read primary NVMe/SSD temperature from hwmon if exposed."""
    try:
        for hw in Path("/sys/class/hwmon").glob("hwmon*"):
            name_file = hw / "name"
            if name_file.exists() and name_file.read_text().strip() in ("nvme", "drivetemp"):
                t1 = hw / "temp1_input"
                if t1.exists():
                    val = int(t1.read_text().strip())
                    if 0 < val < 120000:
                        return round(val / 1000)
    except Exception:
        pass
    return 0


def get_swap_info():
    try:
        mem = {}
        for line in Path("/proc/meminfo").read_text(errors="ignore").splitlines():
            if ":" in line:
                k, v = line.split(":", 1)
                mem[k.strip()] = int(v.split()[0])
        total_kb = mem.get("SwapTotal", 0)
        free_kb = mem.get("SwapFree", 0)
        used_kb = max(0, total_kb - free_kb)
        if total_kb <= 0:
            return {"total_gb": 0.0, "used_gb": 0.0, "pct": 0}
        return {
            "total_gb": round(total_kb / 1048576, 1),
            "used_gb": round(used_kb / 1048576, 1),
            "pct": round(100.0 * used_kb / total_kb),
        }
    except Exception:
        return {"total_gb": 0.0, "used_gb": 0.0, "pct": 0}


def choose_primary_mount(mounts):
    if not mounts:
        return ""
    if "/" in mounts:
        return "/"
    for pref in ("/home", "/boot/efi", "/boot"):
        if pref in mounts:
            return pref
    for m in mounts:
        if m.startswith(("/run/media/", "/media/", "/mnt/")):
            return m
    return mounts[0]


def get_disk_info():
    proc_mounts, root_fs = read_proc_mounts()

    try:
        raw = subprocess.check_output(
            [
                "lsblk", "-J", "-b", "-o",
                "NAME,PATH,MOUNTPOINTS,SIZE,FSTYPE,LABEL,PARTLABEL,MODEL,TRAN,ROTA,TYPE",
            ],
            timeout=2.5,
        ).decode()
        data = json.loads(raw)
    except Exception as e:
        return {
            "error": f"lsblk failed: {e}",
            "partitions": [],
            "root": None,
            "total_disk_gb": 0,
            "drive_model": "",
            "drive_type": "SSD",
            "drive_temp_c": get_nvme_temp(),
            "swap": get_swap_info(),
        }

    partitions = []
    root_part = None
    total_disk_bytes = 0
    primary_model = ""
    primary_type = "SSD"

    def parse_device(dev, parent_tran="", parent_rota=False):
        nonlocal total_disk_bytes, root_part, primary_model, primary_type
        size_bytes = int(dev.get("size") or 0)
        dev_type = (dev.get("type") or "").lower()

        if dev_type in ("loop", "rom"):
            return

        if "children" in dev and dev["children"]:
            if dev_type == "disk":
                total_disk_bytes += size_bytes
                model = (dev.get("model") or "").strip()
                tran = (dev.get("tran") or "").strip().lower()
                rota = bool(dev.get("rota"))
                if model and not primary_model:
                    primary_model = model
                    if tran == "nvme":
                        primary_type = "NVMe SSD"
                    elif tran == "usb":
                        primary_type = "USB"
                    elif rota:
                        primary_type = "HDD"
                    else:
                        primary_type = "SSD"
            for child in dev["children"]:
                parse_device(child, dev.get("tran") or parent_tran, bool(dev.get("rota")) or parent_rota)
            return

        name = dev.get("name") or ""
        path = dev.get("path") or f"/dev/{name}"

        raw_mounts = [m for m in (dev.get("mountpoints") or []) if m]
        if not raw_mounts and dev.get("mountpoint"):
            raw_mounts.append(dev.get("mountpoint"))

        # Merge mounts and fstype from /proc/mounts (fixes sandbox/udev missing FSTYPE)
        pm = proc_mounts.get(path)
        if pm:
            for m in pm["mounts"]:
                if m not in raw_mounts:
                    raw_mounts.append(m)

        # Skip swap partitions (reported cleanly in swap telemetry)
        fstype = (dev.get("fstype") or (pm["fstype"] if pm else "") or "").strip()
        if fstype.lower() == "swap" or any(m == "[SWAP]" for m in raw_mounts):
            return

        mounts = [m for m in raw_mounts if m and not m.startswith("[")]
        is_mounted = len(mounts) > 0
        mount_point = choose_primary_mount(mounts)

        # Ignore tiny hidden/recovery partitions under 200MB unless mounted as /boot*
        if size_bytes < 200 * 1024 * 1024 and not mount_point.startswith("/boot"):
            return

        label = (dev.get("label") or "").strip()
        partlabel = (dev.get("partlabel") or "").strip()

        total_gb = round(size_bytes / (1024**3), 1)
        used_gb = 0.0
        free_gb = 0.0
        pct = 0

        if is_mounted:
            try:
                usage = shutil.disk_usage(mount_point)
                total_gb = round(usage.total / (1024**3), 1)
                used_gb = round(usage.used / (1024**3), 1)
                free_gb = round(usage.free / (1024**3), 1)
                pct = round((usage.used / usage.total) * 100) if usage.total > 0 else 0
            except Exception:
                pass

        if mount_point == "/":
            display_label = "Arch Linux (Root)"
        elif mount_point == "/home":
            display_label = "Home"
        elif mount_point in ("/boot/efi", "/efi"):
            display_label = "EFI Boot"
        elif mount_point == "/boot":
            display_label = "Boot"
        elif label:
            display_label = label
        elif mount_point.startswith(("/run/media/", "/media/", "/mnt/")):
            display_label = Path(mount_point).name or "External Drive"
        elif partlabel:
            display_label = partlabel
        else:
            display_label = name

        part_info = {
            "name": name,
            "path": path,
            "mount": mount_point,
            "label": display_label,
            "fstype": fstype.upper() if fstype else "UNMOUNTED",
            "total_gb": total_gb,
            "used_gb": used_gb,
            "free_gb": free_gb,
            "pct": pct,
            "is_mounted": is_mounted,
        }

        if mount_point == "/":
            root_part = part_info

        partitions.append(part_info)

    for dev in data.get("blockdevices", []):
        parse_device(dev)

    # Guarantee a root entry via statvfs("/") if lsblk didn't expose "/"
    if root_part is None:
        try:
            usage = shutil.disk_usage("/")
            total_gb = round(usage.total / (1024**3), 1)
            used_gb = round(usage.used / (1024**3), 1)
            free_gb = round(usage.free / (1024**3), 1)
            pct = round((usage.used / usage.total) * 100) if usage.total > 0 else 0
            root_part = {
                "name": "root",
                "path": "/",
                "mount": "/",
                "label": "Arch Linux (Root)",
                "fstype": root_fs.upper() if root_fs else "LINUX",
                "total_gb": total_gb,
                "used_gb": used_gb,
                "free_gb": free_gb,
                "pct": pct,
                "is_mounted": True,
            }
            partitions.insert(0, root_part)
        except Exception:
            pass

    partitions.sort(key=lambda p: (
        0 if p["mount"] == "/" else (1 if p["is_mounted"] else 2),
        -p["total_gb"],
    ))

    return {
        "total_disk_gb": round(total_disk_bytes / (1024**3), 1),
        "drive_model": primary_model,
        "drive_type": primary_type,
        "drive_temp_c": get_nvme_temp(),
        "swap": get_swap_info(),
        "root": root_part,
        "partitions": partitions,
    }


if __name__ == "__main__":
    print(json.dumps(get_disk_info()))
