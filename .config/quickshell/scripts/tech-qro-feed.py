#!/usr/bin/env python3
"""
tech-qro-feed.py:
Fetches upcoming in-person tech events in Querétaro (QRO) & Ciudad de México (CDMX)
plus top Hacker News stories as JSON for DesktopTechQroWidget.qml.
"""

import json
import os
import re
import sys
import tempfile
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

CACHE = Path.home() / ".cache" / "quickshell-tech-qro.json"
CACHE_TTL = 900

HEADERS = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) QuickshellTechWidget/1.0"}

TECH_KEYWORDS = (
    "ai", "ia", "inteligencia artificial", "tech", "dev", "code", "coding", "software",
    "python", "javascript", "node", "react", "rust", "go", "cloud", "aws", "google", "gdg",
    "data", "cyber", "security", "seguridad", "startup", "founder", "hackathon", "figma",
    "ux", "ui", "design", "claude", "openai", "llm", "agent", "linux", "open source", "web3",
)


def pick_icon_key(text: str, url: str = "") -> str:
    t = f"{text} {url}".lower()
    if "figma" in t or "fof" in t:
        return "community-fof-qro.svg"
    if "gdg" in t or "google developer" in t or "devfest" in t:
        return "community-gdg.svg"
    if "claude" in t or "anthropic" in t:
        return "claude.png"
    if "gemini" in t:
        return "gemini.svg"
    if "openai" in t or "chatgpt" in t or "inteligencia artificial" in t or " ai" in t or "ia " in t:
        return "chatgpt.svg"
    if "copilot" in t:
        return "copilot.svg"
    if "ollama" in t:
        return "ollama.svg"
    if "deepseek" in t:
        return "deepseek.svg"
    if "codex" in t:
        return "codex.svg"
    if "vscode" in t or "visual studio" in t:
        return "vscode.svg"
    if "leetcode" in t or "competitive" in t:
        return "leetcode.svg"
    if "github" in t or "git" in t:
        return "github.svg"
    if "docker" in t or "kubernetes" in t or "cloud" in t:
        return "docker.svg"
    if "swagger" in t or "openapi" in t or "api" in t:
        return "swagger.svg"
    if "node" in t or "javascript" in t or "js" in t:
        return "node.svg"
    if "arch" in t or "linux" in t:
        return "arch.svg"
    if "postgres" in t or "sql" in t or "data" in t:
        return "postgresql.svg"
    if "google" in t:
        return "google.svg"
    if "reddit" in t:
        return "reddit.svg"
    if "youtube" in t:
        return "youtube-glass.svg"
    return "code.svg"


def short_date(iso_str: str) -> str:
    if not iso_str:
        return "Upcoming"
    s = iso_str[:10]
    try:
        dt = datetime.strptime(s, "%Y-%m-%d")
        months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        return f"{dt.day} {months[dt.month - 1]}"
    except Exception:
        return s


def fetch_json(url: str, timeout: float = 4.0):
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        return json.loads(resp.read().decode("utf-8", errors="ignore"))


def fetch_hn_item(item_id: int):
    try:
        d = fetch_json(f"https://hacker-news.firebaseio.com/v0/item/{item_id}.json", timeout=3.5)
        if not d or not d.get("title"):
            return None
        url = d.get("url") or f"https://news.ycombinator.com/item?id={item_id}"
        domain = ""
        m = re.match(r"https?://(?:www\.)?([^/]+)", url)
        if m:
            domain = m.group(1)
        title = d["title"]
        return {
            "title": title,
            "score": int(d.get("score", 0)),
            "comments": int(d.get("descendants", 0)),
            "domain": domain,
            "icon": pick_icon_key(title, domain),
            "url": url,
        }
    except Exception:
        return None


def get_hacker_news(limit: int = 10):
    try:
        ids = fetch_json("https://hacker-news.firebaseio.com/v0/topstories.json", timeout=4.0)
        top_ids = [int(i) for i in (ids or [])[:14]]
        with ThreadPoolExecutor(max_workers=6) as ex:
            items = list(ex.map(fetch_hn_item, top_ids))
        return [x for x in items if x][:limit]
    except Exception:
        return []


def fetch_meetup_city(city_code: str, location_slug: str):
    out = []
    url = f"https://www.meetup.com/find/?location={location_slug}&source=EVENTS&categoryId=546"
    try:
        req = urllib.request.Request(url, headers=HEADERS)
        with urllib.request.urlopen(req, timeout=4.5) as resp:
            html = resp.read().decode("utf-8", errors="ignore")
        for m in re.finditer(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', html, re.S):
            try:
                blob = json.loads(m.group(1).strip())
                items = blob if isinstance(blob, list) else [blob]
                for ev in items:
                    if not isinstance(ev, dict) or ev.get("@type") not in ("Event", "SocialEvent"):
                        continue
                    mode = str(ev.get("eventAttendanceMode", ""))
                    loc = ev.get("location") if isinstance(ev.get("location"), dict) else {}
                    addr = loc.get("address") if isinstance(loc.get("address"), dict) else {}
                    country = str(addr.get("addressCountry", "")).lower()
                    locality = str(addr.get("addressLocality", ""))
                    # Keep only in-person Mexico events (skip random global online Zoom events)
                    if "OnlineEventAttendanceMode" in mode and country != "mx":
                        continue
                    if country and country != "mx":
                        continue
                    name = str(ev.get("name", "")).strip()
                    ev_url = str(ev.get("url", "")).strip()
                    start_iso = str(ev.get("startDate", ""))[:10]
                    org = ev.get("organizer", {})
                    org_name = org.get("name", "") if isinstance(org, dict) else ""
                    venue = loc.get("name") or locality or city_code
                    img = str(ev.get("image", ""))
                    thumb = img if img.startswith("https://") else ""
                    if name and ev_url:
                        out.append({
                            "title": name,
                            "date": short_date(start_iso),
                            "sortDate": start_iso or "9999-99-99",
                            "city": city_code,
                            "place": f"{city_code} · {venue}",
                            "tag": city_code,
                            "icon": pick_icon_key(f"{name} {org_name}", ev_url),
                            "thumb": thumb,
                            "url": ev_url,
                        })
            except Exception:
                continue
    except Exception:
        pass
    return out


def fetch_luma_cdmx():
    out = []
    try:
        req = urllib.request.Request("https://lu.ma/mexico-city", headers=HEADERS)
        with urllib.request.urlopen(req, timeout=4.5) as resp:
            html = resp.read().decode("utf-8", errors="ignore")
        for m in re.finditer(r'<script[^>]*type="application/ld\+json"[^>]*>(.*?)</script>', html, re.S):
            blob = json.loads(m.group(1).strip())
            if not isinstance(blob, dict):
                continue
            for el in blob.get("itemListElement", []):
                ev = el.get("item") if isinstance(el, dict) else None
                if not isinstance(ev, dict):
                    continue
                name = str(ev.get("name", "")).strip()
                desc = str(ev.get("description", "")).lower()
                hay = f"{name.lower()} {desc}"
                if not any(k in hay for k in TECH_KEYWORDS):
                    continue
                ev_url = str(ev.get("url") or ev.get("@id") or "").strip()
                start_iso = str(ev.get("startDate", ""))[:10]
                loc = ev.get("location") if isinstance(ev.get("location"), dict) else {}
                venue = loc.get("name") or "CDMX"
                imgs = ev.get("image")
                thumb = ""
                if isinstance(imgs, list) and imgs and str(imgs[0]).startswith("https://"):
                    thumb = str(imgs[0])
                elif isinstance(imgs, str) and imgs.startswith("https://"):
                    thumb = imgs
                if name and ev_url:
                    out.append({
                        "title": name,
                        "date": short_date(start_iso),
                        "sortDate": start_iso or "9999-99-99",
                        "city": "CDMX",
                        "place": f"CDMX · {venue}",
                        "tag": "CDMX",
                        "icon": pick_icon_key(name, ev_url),
                        "thumb": thumb,
                        "url": ev_url,
                    })
    except Exception:
        pass
    return out


def get_events():
    with ThreadPoolExecutor(max_workers=3) as ex:
        f_qro = ex.submit(fetch_meetup_city, "QRO", "mx--Quer%C3%A9taro")
        f_cdmx = ex.submit(fetch_meetup_city, "CDMX", "mx--Mexico%20City")
        f_luma = ex.submit(fetch_luma_cdmx)
        qro_ev = f_qro.result()
        cdmx_ev = f_cdmx.result()
        luma_ev = f_luma.result()

    combined = qro_ev + luma_ev + cdmx_ev

    # Deduplicate by normalized title
    seen = set()
    unique = []
    for ev in combined:
        key = ev["title"].lower().strip()
        if key in seen:
            continue
        seen.add(key)
        unique.append(ev)

    unique.sort(key=lambda x: (0 if x["city"] == "QRO" else 1, x.get("sortDate", "9999-99-99")))

    curated_hubs = [
        {
            "title": "GDG Querétaro · Google Developer Group",
            "date": "Community",
            "sortDate": "9999-01-01",
            "city": "QRO",
            "place": "QRO · Google Developers",
            "tag": "QRO",
            "icon": "community-gdg.svg",
            "thumb": "",
            "url": "https://gdg.community.dev/gdg-queretaro/",
        },
        {
            "title": "Friends of Figma · Querétaro",
            "date": "Community",
            "sortDate": "9999-01-02",
            "city": "QRO",
            "place": "QRO · Design & Product",
            "tag": "QRO",
            "icon": "community-fof-qro.svg",
            "thumb": "",
            "url": "https://friends.figma.com/queretaro/",
        },
        {
            "title": "Luma Tech & AI Events · CDMX",
            "date": "Events",
            "sortDate": "9999-01-03",
            "city": "CDMX",
            "place": "CDMX · Luma Tech",
            "tag": "CDMX",
            "icon": "claude.png",
            "thumb": "",
            "url": "https://lu.ma/mexico-city",
        },
        {
            "title": "Eventbrite Tech & Startups · QRO & CDMX",
            "date": "Upcoming",
            "sortDate": "9999-01-04",
            "city": "QRO",
            "place": "QRO · Startups & Dev",
            "tag": "QRO",
            "icon": "code.svg",
            "thumb": "",
            "url": "https://www.eventbrite.com.mx/d/mexico--queretaro/science-and-tech--events/",
        },
    ]

    for hub in curated_hubs:
        if len(unique) >= 10:
            break
        if hub["title"].lower() not in seen:
            unique.append(hub)

    return unique[:10]


def load_cache():
    try:
        data = json.loads(CACHE.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else None
    except (OSError, ValueError):
        return None


def save_cache(data):
    try:
        CACHE.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp = tempfile.mkstemp(dir=CACHE.parent, prefix=CACHE.name, suffix=".tmp")
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False)
            os.replace(tmp, CACHE)
        except Exception:
            try:
                os.unlink(tmp)
            except OSError:
                pass
            raise
    except OSError:
        pass


def main():
    force = "--force" in sys.argv
    cached = load_cache()
    cached_data = cached.get("data") if isinstance(cached, dict) and isinstance(cached.get("data"), dict) else None
    fetched_at = cached.get("fetchedAt", 0) if isinstance(cached, dict) else 0
    if not force and cached_data is not None and isinstance(fetched_at, (int, float)) and time.time() - fetched_at < CACHE_TTL:
        print(json.dumps(cached_data, ensure_ascii=False))
        return

    with ThreadPoolExecutor(max_workers=2) as ex:
        f_ev = ex.submit(get_events)
        f_hn = ex.submit(get_hacker_news, 10)
        events = f_ev.result()
        hn = f_hn.result()

    payload = {"events": events, "qro": events, "hn": hn}
    has_live = bool(hn) or any(not str(e.get("sortDate", "")).startswith("9999-") for e in events)
    if has_live:
        save_cache({"fetchedAt": time.time(), "data": payload})
        print(json.dumps(payload, ensure_ascii=False))
    elif cached_data is not None:
        print(json.dumps({**cached_data, "stale": True}, ensure_ascii=False))
    else:
        print(json.dumps(payload, ensure_ascii=False))


if __name__ == "__main__":
    main()
