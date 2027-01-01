#!/usr/bin/env python3
"""Fetch weather JSON in wttr.in j1 format, falling back to Open-Meteo on failure."""

import datetime
import json
import os
import sys
import tempfile
import time
import urllib.request
from pathlib import Path

GEO_CACHE = Path.home() / ".cache" / "quickshell-weather-geo.json"
WEATHER_CACHE = Path.home() / ".cache" / "quickshell-weather.json"
CACHE_TTL = 600
DEFAULT_GEO = {"city": "Santiago de Queretaro", "lat": 20.5881, "lon": -100.3881}

# WMO weather code -> (wttr.in WWO code string, English description)
WMO_MAP = {
    0: ("113", "Clear"),
    1: ("116", "Mostly Clear"),
    2: ("116", "Partly Cloudy"),
    3: ("122", "Overcast"),
    45: ("143", "Fog"),
    48: ("248", "Freezing Fog"),
    51: ("263", "Light Drizzle"),
    53: ("266", "Drizzle"),
    55: ("266", "Heavy Drizzle"),
    56: ("281", "Freezing Drizzle"),
    57: ("284", "Heavy Freezing Drizzle"),
    61: ("296", "Light Rain"),
    63: ("302", "Moderate Rain"),
    65: ("308", "Heavy Rain"),
    66: ("311", "Freezing Rain"),
    67: ("314", "Heavy Freezing Rain"),
    71: ("326", "Light Snow"),
    73: ("332", "Moderate Snow"),
    75: ("338", "Heavy Snow"),
    77: ("350", "Snow Grains"),
    80: ("353", "Light Rain Showers"),
    81: ("356", "Rain Showers"),
    82: ("359", "Heavy Rain Showers"),
    85: ("368", "Light Snow Showers"),
    86: ("371", "Snow Showers"),
    95: ("389", "Thunderstorm"),
    96: ("392", "Thunderstorm with Hail"),
    99: ("395", "Heavy Thunderstorm"),
}


def _write_json_atomic(path, data):
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=path.name, suffix=".tmp")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(data, f)
            os.replace(tmp, path)
        except Exception:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
    except OSError:
        pass


def load_weather_cache():
    try:
        data = json.loads(WEATHER_CACHE.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except (OSError, ValueError):
        return None


def fetch_json(url, timeout=4):
    req = urllib.request.Request(url, headers={"User-Agent": "quickshell-weather/1.0"})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8"))


def get_geo():
    try:
        if GEO_CACHE.exists() and (time.time() - GEO_CACHE.stat().st_mtime) < 21600:
            cached = json.loads(GEO_CACHE.read_text(encoding="utf-8"))
            if "lat" in cached and "lon" in cached:
                return cached
    except Exception:
        pass

    try:
        data = fetch_json("https://ipwho.is/", timeout=4)
        if data.get("success", True) and data.get("latitude") is not None:
            geo = {
                "city": data.get("city") or data.get("region") or DEFAULT_GEO["city"],
                "lat": float(data["latitude"]),
                "lon": float(data["longitude"]),
            }
            _write_json_atomic(GEO_CACHE, geo)
            return geo
    except Exception:
        pass

    return DEFAULT_GEO


def fmt_ampm(iso_str):
    if not iso_str or "T" not in iso_str:
        return ""
    try:
        dt = datetime.datetime.fromisoformat(iso_str)
        return dt.strftime("%I:%M %p")
    except Exception:
        return ""


def map_wmo(code):
    return WMO_MAP.get(int(code) if code is not None else 0, ("116", "Partly Cloudy"))


def fetch_open_meteo():
    geo = get_geo()
    url = (
        f"https://api.open-meteo.com/v1/forecast"
        f"?latitude={geo['lat']}&longitude={geo['lon']}"
        f"&current=temperature_2m,relative_humidity_2m,apparent_temperature,precipitation,weather_code,wind_speed_10m"
        f"&hourly=temperature_2m,weather_code"
        f"&daily=weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max"
        f"&timezone=auto&forecast_days=3"
    )
    om = fetch_json(url, timeout=6)
    cur = om.get("current", {})
    wcode, wdesc = map_wmo(cur.get("weather_code"))

    daily = om.get("daily", {})
    uv_list = daily.get("uv_index_max") or [0]
    uv_val = str(round(uv_list[0])) if uv_list else "0"

    hourly = om.get("hourly", {})
    h_times = hourly.get("time") or []
    h_temps = hourly.get("temperature_2m") or []
    h_codes = hourly.get("weather_code") or []

    days_out = []
    dates = daily.get("time") or []
    t_mins = daily.get("temperature_2m_min") or []
    t_maxs = daily.get("temperature_2m_max") or []
    sunrises = daily.get("sunrise") or []
    sunsets = daily.get("sunset") or []

    for d_idx, d_str in enumerate(dates[:3]):
        slots = []
        for h_idx, t_str in enumerate(h_times):
            if not t_str.startswith(d_str + "T"):
                continue
            hr = int(t_str[11:13])
            if hr % 3 != 0:
                continue
            hc, hd = map_wmo(h_codes[h_idx] if h_idx < len(h_codes) else 0)
            ht = round(h_temps[h_idx]) if h_idx < len(h_temps) else 0
            slots.append({
                "time": str(hr * 100),
                "tempC": str(ht),
                "weatherCode": hc,
                "weatherDesc": [{"value": hd}],
            })

        days_out.append({
            "date": d_str,
            "mintempC": str(round(t_mins[d_idx])) if d_idx < len(t_mins) else "0",
            "maxtempC": str(round(t_maxs[d_idx])) if d_idx < len(t_maxs) else "0",
            "astronomy": [{
                "sunrise": fmt_ampm(sunrises[d_idx] if d_idx < len(sunrises) else ""),
                "sunset": fmt_ampm(sunsets[d_idx] if d_idx < len(sunsets) else ""),
            }],
            "hourly": slots,
        })

    return {
        "current_condition": [{
            "temp_C": str(round(cur.get("temperature_2m", 0))),
            "FeelsLikeC": str(round(cur.get("apparent_temperature", cur.get("temperature_2m", 0)))),
            "humidity": str(round(cur.get("relative_humidity_2m", 0))),
            "windspeedKmph": str(round(cur.get("wind_speed_10m", 0))),
            "precipMM": str(round(cur.get("precipitation", 0), 1)),
            "uvIndex": uv_val,
            "weatherCode": wcode,
            "weatherDesc": [{"value": wdesc}],
        }],
        "nearest_area": [{
            "areaName": [{"value": geo["city"]}],
        }],
        "weather": days_out,
    }


def main():
    force = "--force" in sys.argv
    cached = load_weather_cache()
    cached_data = (
        cached.get("data")
        if isinstance(cached, dict)
        and isinstance(cached.get("data"), dict)
        and cached["data"].get("current_condition")
        else None
    )
    fetched_at = cached.get("fetchedAt", 0) if isinstance(cached, dict) else 0
    if not force and cached_data is not None and isinstance(fetched_at, (int, float)) and time.time() - fetched_at < CACHE_TTL:
        print(json.dumps(cached_data))
        return

    try:
        wttr = fetch_json("https://wttr.in/?format=j1", timeout=4)
        if isinstance(wttr, dict) and wttr.get("current_condition"):
            _write_json_atomic(WEATHER_CACHE, {"fetchedAt": time.time(), "data": wttr})
            print(json.dumps(wttr))
            return
    except Exception:
        pass

    try:
        fallback = fetch_open_meteo()
        if isinstance(fallback, dict) and fallback.get("current_condition"):
            _write_json_atomic(WEATHER_CACHE, {"fetchedAt": time.time(), "data": fallback})
            print(json.dumps(fallback))
            return
    except Exception:
        pass

    if cached_data is not None:
        print(json.dumps(cached_data))


if __name__ == "__main__":
    main()
