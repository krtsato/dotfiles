#!/usr/bin/env python3
"""Read the moomoo account's fills and their fees into the private store. Read-only.

Usage: fetch_moomoo.py [START]     START (YYYY-MM-DD) is only needed the first time;
                                   later runs continue a week before the newest fill.

Prints counts only: never a price, a quantity or an account number. Goes through
trade-moomoo's own wrapper, and only to its two scripts that query.
"""
import datetime as dt
import fcntl
import json
import os
import pathlib
import subprocess
import sys
import time

HOME = pathlib.Path.home()
TM = pathlib.Path(os.environ.get("REVIEW_TM", HOME / "dev/me/trade-moomoo"))
STORE = pathlib.Path(os.environ.get("TRADE_PERFORMANCE_DIR", HOME / ".local/share/trade-performance"))
RAW = STORE / "raw" / "moomoo"
DEALS = RAW / "deals.json"
FEES = RAW / "fees.json"
WINDOW_DAYS = 180   # one query may span 360 days at most
ORDERS_PER_QUERY = 20
SPACING = 3.2       # at most 10 queries in 30 seconds


def call(script, *args):
    env = dict(os.environ, MOOMOO_ALLOW_REAL="1", FUTU_TRD_ENV="REAL", FUTU_SECURITY_FIRM="FUTUJP")
    p = subprocess.run([str(TM / "bin/moomoo"), f"scripts/trade/{script}", *args, "--json"],
                       cwd=TM, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True)
    lines = [line for line in p.stdout.splitlines() if line.startswith("{")]
    if not lines:
        sys.exit(f"error: {script} gave no answer (is OpenD running and logged in?)")
    doc = json.loads(lines[-1])
    if doc.get("error") or doc.get("ret", 0) != 0:
        # The message can quote the account number, so it is not repeated.
        sys.exit(f"error: {script} was refused by moomoo")
    return doc


def save(path, doc):
    tmp = path.with_suffix(".tmp")
    fd = os.open(tmp, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(doc, f, ensure_ascii=False)
    tmp.replace(path)


def main():
    os.umask(0o077)
    store = STORE.resolve()
    if any((d / ".git").exists() for d in (store, *store.parents)):
        sys.exit("error: TRADE_PERFORMANCE_DIR is inside a git working tree; keep it outside")
    RAW.mkdir(parents=True, exist_ok=True)
    lock = open(STORE / ".lock", "a", encoding="utf-8")  # the one trade-performance takes
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        sys.exit("error: another run is using the store")
    deals = json.loads(DEALS.read_text())["deals"] if DEALS.exists() else []
    if len(sys.argv) > 1:
        start = dt.date.fromisoformat(sys.argv[1])
    elif deals:
        start = dt.date.fromisoformat(max(d["create_time"] for d in deals)[:10]) - dt.timedelta(days=7)
    else:
        sys.exit("error: the first run needs a start date, a year before the period you want to measure")

    real = [a for a in call("get_accounts.py")["accounts"] if a["trd_env"] == "REAL" and a["acc_type"] == "CASH"]
    if len(real) != 1:
        sys.exit(f"error: expected one real cash account, found {len(real)}")
    account = ["--acc-id", str(real[0]["acc_id"]), "--trd-env", "REAL", "--security-firm", "FUTUJP"]

    known = {str(d["deal_id"]) for d in deals}
    fresh, first, today = [], str(start), dt.date.today()
    while start <= today:
        end = min(start + dt.timedelta(days=WINDOW_DAYS - 1), today)
        # One market is enough: the answer holds the whole account's fills.
        fresh += call("get_history_order_fill_list.py", *account, "--market", "JP", "--start", str(start), "--end", str(end))["deals"]
        start = end + dt.timedelta(days=1)
        time.sleep(SPACING)
    # What was read replaces everything stored from its first day on, so a correction or a
    # cancellation shows. The import stops when a fill it knew is gone.
    got = {str(d["deal_id"]) for d in fresh}
    before = deals
    deals = [d for d in before if d["create_time"][:10] < first and str(d["deal_id"]) not in got] + fresh

    # Fees of the orders read again are dropped before anything else is saved: if this
    # stops half way they are missing, which the import refuses, and not silently old.
    fees = {str(r["order_id"]): r for r in json.loads(FEES.read_text())["data"]} if FEES.exists() else {}
    kept = {str(d["deal_id"]) for d in deals}
    for d in fresh + [d for d in before if str(d["deal_id"]) not in kept]:
        fees.pop(str(d["order_id"]), None)
    save(FEES, {"data": list(fees.values())})
    save(DEALS, {"deals": deals})
    missing = sorted({(d["code"].split(".")[0], str(d["order_id"])) for d in deals if str(d["order_id"]) not in fees})
    for market in ("JP", "US"):
        orders = [o for m, o in missing if m == market]
        for i in range(0, len(orders), ORDERS_PER_QUERY):
            for r in call("get_order_fee.py", *orders[i:i + ORDERS_PER_QUERY], *account, "--market", market)["data"]:
                fees[str(r["order_id"])] = r
            save(FEES, {"data": list(fees.values())})  # kept as it goes, so the next run continues
            time.sleep(SPACING)
    left = [o for _, o in missing if o not in fees]
    if left:
        sys.exit(f"error: moomoo gave no fee for {len(left)} of {len(missing)} orders; run this again")
    added = len(got - known)
    print(f"moomoo: 新しい約定 {added} 件、手数料を読んだ注文 {len(missing)} 件", file=sys.stderr)


if __name__ == "__main__":
    main()
