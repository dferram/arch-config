#!/usr/bin/env python3
"""Stocks & FX feed for DesktopStocksWidget.
Sources (no API key): Yahoo Finance chart API (stocks), Coinbase Exchange (crypto),
frankfurter.app (FX, ECB rates).
"""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta

UA = {"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) quickshell-widgets"}

STOCKS = [
    ("CL",    "Colgate",   "CP"),
    ("^GSPC", "S&P 500",   "SPX"),
    ("AAPL",  "Apple",     "AAPL"),
    ("MSFT",  "Microsoft", "MSFT"),
    ("NVDA",  "NVIDIA",    "NVDA"),
    ("TSLA",  "Tesla",     "TSLA"),
]
# symbol -> (file in icons/, chip color behind the white mark)
LOGOS = {"CL": ("cp.svg", "#dc2626")}
CRYPTO = ["BTC-USD", "ETH-USD"]
FX_BASES = ["USD", "EUR", "GBP"]
FX_QUOTE = "MXN"


def http_get(url, timeout=10):
    req = urllib.request.Request(url, headers=UA)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8", "replace")


def fetch_stock(symbol, name, label):
    try:
        url = f"https://query1.finance.yahoo.com/v8/finance/chart/{symbol}?range=5d&interval=1d"
        data = json.loads(http_get(url))
        meta = data["chart"]["result"][0]["meta"]
        price = meta.get("regularMarketPrice")
        prev = meta.get("chartPreviousClose") or meta.get("previousClose")
        if price is None:
            return None
        chg = ((price - prev) / prev * 100.0) if prev else 0.0
        row = {"sym": label, "name": name, "price": round(price, 2), "chg": round(chg, 2)}
        if symbol in LOGOS:
            row["logo"], row["logoBg"] = LOGOS[symbol]
        return row
    except Exception:
        return None


def fetch_crypto(pair):
    try:
        stats = json.loads(http_get(f"https://api.exchange.coinbase.com/products/{pair}/stats"))
        price = float(stats.get("last", 0) or 0)
        opn = float(stats.get("open", 0) or 0)
        if price <= 0:
            return None
        chg = ((price - opn) / opn * 100.0) if opn else 0.0
        return {"sym": pair.split("-")[0], "name": "Bitcoin" if pair.startswith("BTC") else "Ethereum",
                "price": round(price, 2), "chg": round(chg, 2)}
    except Exception:
        return None


def fetch_fx(base):
    """Frankfurter time range → latest BASE/MXN rate + daily change."""
    try:
        d1 = (datetime.now() - timedelta(days=8)).strftime("%Y-%m-%d")
        data = json.loads(http_get(f"https://api.frankfurter.app/{d1}..?from={base}&to={FX_QUOTE}"))
        rates = data.get("rates", {})
        vals = [rates[d][FX_QUOTE] for d in sorted(rates.keys()) if rates[d].get(FX_QUOTE) is not None]
        if len(vals) < 2:
            return None
        last, prev = vals[-1], vals[-2]
        chg = ((last - prev) / prev * 100.0) if prev else 0.0
        return {"sym": f"{base}/{FX_QUOTE}", "name": base, "price": round(last, 4), "chg": round(chg, 2)}
    except Exception:
        return None


def main():
    out = {"stocks": [], "fx": [], "ts": datetime.now().strftime("%H:%M")}
    with ThreadPoolExecutor(max_workers=10) as ex:
        stock_futs = [ex.submit(fetch_stock, s, n, l) for s, n, l in STOCKS]
        crypto_futs = [ex.submit(fetch_crypto, p) for p in CRYPTO]
        fx_futs = [ex.submit(fetch_fx, b) for b in FX_BASES]
        for fut in stock_futs:
            r = fut.result()
            if r:
                out["stocks"].append(r)
        for fut in fx_futs:
            r = fut.result()
            if r:
                out["fx"].append(r)
        for fut in crypto_futs:
            r = fut.result()
            if r:
                out["fx"].append(r)
    print(json.dumps(out))


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print(json.dumps({"stocks": [], "fx": [], "error": str(e)}))
        sys.exit(0)
