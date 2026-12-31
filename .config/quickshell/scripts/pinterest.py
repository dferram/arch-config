#!/usr/bin/env python3
"""
pinterest.py
Keeps public Pinterest boards as photo albums for the desktop photo widgets.

There is no account or key involved: it reads what pinterest.com shows to anyone, so secret boards
are out of reach. If that stops answering, the feed of the board embed still has the 50 newest pins.

  pinterest.py add <board link>      download a board, or refresh it
  pinterest.py sync                  refresh the boards older than SYNC_MINUTES
  pinterest.py remove <album name>   forget a board and its images
"""

import fcntl
import json
import re
import shutil
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from pathlib import Path
from urllib.parse import quote, unquote, urlencode, urlparse

DATA_DIR = Path.home() / ".local" / "share" / "desktop-widgets"
BOARDS_DIR = DATA_DIR / "pinterest"
LOCK_FILE = DATA_DIR / "pinterest.lock"
META = ".board.json"

FEED = "https://widgets.pinterest.com/v3/pidgets/boards/{}/{}/pins/"
PAGES = "https://www.pinterest.com/resource/BoardFeedResource/get/?"
MAX_PINS = 1000
SYNC_MINUTES = 30
SIZES = ("1200x", "736x", "564x")    # the originals answer 403
MAX_BYTES = 15_000_000
# First parts of links that are not a user
NOT_USERS = {"pin", "ideas", "search", "today", "settings", "business", "topics", "_"}


class BoardError(Exception):
    pass


def fetch(url, **headers):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64)", **headers})
    with urllib.request.urlopen(request, timeout=20) as response:
        return response.geturl(), response.headers.get_content_type(), response.read(MAX_BYTES + 1)


def parse_link(link):
    """(user, board) of a board link."""
    link = link.strip()
    parts = urlparse(link if "://" in link else "https://" + link)
    host = (parts.hostname or "").lower()
    if host == "pin.it":
        parts = urlparse(fetch("https://pin.it" + parts.path)[0])
        host = (parts.hostname or "").lower()
    if not re.fullmatch(r"([a-z-]+\.)?pinterest\.[a-z]{2,3}(\.[a-z]{2})?", host):
        raise BoardError("That is not a Pinterest link")
    path = [unquote(p) for p in parts.path.split("/") if p]
    if len(path) < 2 or path[0].lower() in NOT_USERS or path[1].startswith("_"):
        raise BoardError("Open the board and copy its link")
    return path[0], path[1]


def read_board(user, board):
    try:
        data = json.loads(fetch(FEED.format(quote(user, safe=""), quote(board, safe="")))[2]).get("data")
    except urllib.error.HTTPError as error:
        if error.code == 404:
            raise BoardError("Board not found. Is it secret?") from error
        raise
    if not data or not data.get("board"):
        raise BoardError("Board not found. Is it secret?")
    pins = data.get("pins") or []
    count = data["board"].get("pin_count")
    whole = count is not None and count <= len(pins)
    if not whole:
        try:
            pins, whole = read_pages(user, board, data["board"]["id"]), True
        except (OSError, ValueError, LookupError, TypeError) as error:
            print(f"{board}: only the newest pins ({error})", file=sys.stderr)
    return data["board"], pins, whole


def read_pages(user, board, board_id):
    """Every pin of the board, the way pinterest.com loads it while scrolling."""
    pins, options = [], {"board_id": board_id, "page_size": 100}
    while True:
        query = urlencode({"source_url": f"/{user}/{board}/", "data": json.dumps({"options": options, "context": {}})})
        answer = json.loads(fetch(PAGES + query, **{"X-Requested-With": "XMLHttpRequest", "X-Pinterest-PWS-Handler": "www/[username]/[slug].js"})[2])
        page = answer["resource_response"]["data"]
        pins += [p for p in page if p.get("type") == "pin"]
        options["bookmarks"] = answer["resource"]["options"]["bookmarks"]
        if options["bookmarks"] == ["-end-"]:
            return pins
        if not page or len(pins) >= MAX_PINS:
            raise ValueError(f"no end after {len(pins)} pins")


def image_path(pin):
    """Path of the image after its size, as in b7/db/d3/<hash>.jpg."""
    for image in (pin.get("images") or {}).values():
        match = re.fullmatch(r"https://i\.pinimg\.com/[^/]+/([\w/]+/(\w+\.(?:jpg|jpeg|png|webp|gif)))", image.get("url", ""))
        if match:
            return match[1], match[2]
    return None


def download(path, target):
    for size in SIZES:
        try:
            _, kind, body = fetch(f"https://i.pinimg.com/{size}/{path}")
        except urllib.error.HTTPError:
            continue
        if kind.startswith("image/") and len(body) <= MAX_BYTES:
            tmp = target.with_name(target.name + ".part")
            tmp.write_bytes(body)
            tmp.replace(target)
            return True
    return False


def saved_boards():
    boards = {}
    for meta in sorted(BOARDS_DIR.glob(f"*/{META}")):
        try:
            board = json.loads(meta.read_text(encoding="utf-8"))
            boards[meta.parent] = {"user": board["user"], "board": board["board"], "synced": board.get("synced", 0)}
        except (ValueError, LookupError, TypeError):
            continue
    return boards


def folder_for(user, board, name):
    for folder, meta in saved_boards().items():
        if (meta["user"], meta["board"]) == (user, board):
            return folder
    clean = re.sub(r"[\s/\x00-\x1f]+", " ", name).strip(" .") or board
    folder = BOARDS_DIR / clean
    return BOARDS_DIR / f"{clean} ({user})" if folder.exists() else folder


def save_meta(folder, user, board, synced):
    (folder / META).write_text(json.dumps({"user": user, "board": board, "synced": synced}), encoding="utf-8")


def update(user, board):
    info, pins, whole = read_board(user, board)
    images = dict(reversed(found) for pin in pins if (found := image_path(pin)))
    if not images:
        raise BoardError("The board has no images")
    folder = folder_for(user, board, info.get("name") or board)
    folder.mkdir(parents=True, exist_ok=True)
    if not (folder / META).exists():    # first, so that a download cut short is picked up later
        save_meta(folder, user, board, 0)
    for workers in (6, 2):    # the second round is for what was refused for going too fast
        missing = [name for name in images if not (folder / name).exists()]
        with ThreadPoolExecutor(workers) as pool:
            list(pool.map(lambda name: download(images[name], folder / name), missing))
    if whole:    # only then a missing pin means that it was taken off the board
        for file in folder.iterdir():
            if file.name != META and file.name not in images:
                file.unlink()
    save_meta(folder, user, board, time.time())
    return {"folder": str(folder), "name": folder.name, "count": sum(f.name != META for f in folder.iterdir())}


@contextmanager
def locked():
    DATA_DIR.mkdir(parents=True, exist_ok=True)
    with open(LOCK_FILE, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def sync():
    updated = []
    for meta in saved_boards().values():
        if time.time() - meta["synced"] < SYNC_MINUTES * 60 - 30:
            continue
        try:
            updated.append(update(meta["user"], meta["board"])["name"])
        except (BoardError, OSError, ValueError) as error:    # offline, or now secret: keep what there is
            print(f"{meta['board']}: {error}", file=sys.stderr)
    return {"updated": updated}


def main(args):
    try:
        with locked():
            if args[:1] == ["add"] and len(args) == 2:
                result = update(*parse_link(args[1]))
            elif args == ["sync"]:
                result = sync()
            elif args[:1] == ["remove"] and len(args) == 2:
                folder = next((f for f in saved_boards() if f.name == args[1]), None)
                if not folder:
                    raise BoardError("No such album")
                shutil.rmtree(folder)
                result = {"removed": args[1]}
            else:
                sys.exit(__doc__)
    except BoardError as error:
        result = {"error": str(error)}
    except (OSError, ValueError) as error:
        print(error, file=sys.stderr)
        result = {"error": "Pinterest did not answer"}
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main(sys.argv[1:])
