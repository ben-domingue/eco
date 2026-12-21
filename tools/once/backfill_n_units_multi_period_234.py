"""One-off backfill for #234 PR C: summary.n_units_multi_period in every published
table's __dataset.json, without a rebuild.

n_units_multi_period is the number of units with a row in two or more periods (out of
summary.n_units), recorded exactly when the table has a `period` column. write_table()
computes it for new builds (lib/eco_common.R); this script gives the tables already on
Redivis the same value.

No table CSV is read from a checkout (#88). For each table with a `period` column the
count comes from one query run on Redivis against the table itself (the draft of its
shard when one exists, otherwise the latest release), so nothing is downloaded and the
size of a table does not matter. The query also returns the table's unit and period
counts; a table whose counts differ from the committed `summary` is reported and left
alone, because the JSON would then describe another build.

  fetch   one query per table not yet in notes/decisions/234_n_units_multi_period.csv,
          which is both the provenance record and the cache: a rerun refetches nothing.
  apply   inserts the line after "n_periods" in the summary of output/<table>__dataset.json,
          as text (jsonlite's layout does not round-trip through json.dumps); nothing
          else changes, so coreMd5, buildDate, standardVersion and the rest of the
          summary stay as built.

Run from the repo root (needs a Redivis login):
    nice -n 15 python3 tools/once/backfill_n_units_multi_period_234.py [fetch|apply|check]
With no argument: fetch, apply, check.
"""
import csv, json, sys, threading, warnings
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

sys.path.insert(0, ".")
import redivis_config as rc  # noqa: E402

CSV = Path("notes/decisions/234_n_units_multi_period.csv")
FIELDS = ["table", "n_units", "n_units_multi_period", "source"]
SQL = ("SELECT COUNT(*) AS n_units, COUNTIF(np >= 2) AS n_multi, "
       "(SELECT COUNT(DISTINCT period) FROM `{t}`) AS n_periods "
       "FROM (SELECT unit, COUNT(DISTINCT period) AS np FROM `{t}` GROUP BY unit)")
warnings.filterwarnings("ignore")


def period_tables():
    out = {}
    for f in sorted(Path("output").glob("*__dataset.json")):
        ds = json.loads(f.read_text())
        if "period" in ds["columns"]:
            out[ds["table"]] = ds
    return out


def done():
    return {r["table"]: r for r in csv.DictReader(CSV.open())} if CSV.exists() else {}


def shards():
    """{table: (dataset, label)}: per shard the draft if there is one, else the latest release."""
    import redivis
    org = redivis.organization(rc.OWNER)
    where = {}
    for s in rc.CORE_SHARDS:
        try:
            ds = org.dataset(s.qualified, version="next"); ds.get()
            label = f"{s.name} next (draft)"
        except Exception:
            ds = org.dataset(s.qualified); ds.get()
            label = f"{s.name} {ds.properties['version']['tag']}"
        for t in ds.list_tables():
            where.setdefault(t.name, (ds, label))
        print(f"  {label}: listed", flush=True)
    return where


def fetch():
    tabs, have = period_tables(), done()
    todo = [t for t in tabs if t not in have]
    print(f"fetch: {len(tabs)} period tables, {len(have)} cached, {len(todo)} to query", flush=True)
    if not todo:
        return
    where = shards()
    lock = threading.Lock()
    new = not CSV.exists()
    fh = CSV.open("a", newline="")
    w = csv.DictWriter(fh, FIELDS, lineterminator="\n")
    if new:
        w.writeheader()
    bad = []

    def one(t):
        if t not in where:
            return t, "not on Redivis"
        ds, label = where[t]
        for attempt in range(3):
            try:
                r = ds.query(SQL.format(t=t)).to_pandas_dataframe(progress=False).iloc[0]
                break
            except Exception as e:  # a transient API error: retry, then report
                if attempt == 2:
                    return t, f"query failed: {str(e)[:120]}"
        s = tabs[t]["summary"]
        if int(r.n_units) != s["n_units"] or int(r.n_periods) != s["n_periods"]:
            return t, (f"Redivis has {int(r.n_units)} units, {int(r.n_periods)} periods; "
                       f"summary says {s['n_units']}, {s['n_periods']} ({label})")
        with lock:
            w.writerow(dict(table=t, n_units=int(r.n_units), n_units_multi_period=int(r.n_multi), source=label))
            fh.flush()
        return t, None

    with ThreadPoolExecutor(4) as ex:
        for i, (t, err) in enumerate(ex.map(one, todo), 1):
            if err:
                bad.append((t, err)); print(f"  PROBLEM {t}: {err}", flush=True)
            if i % 50 == 0:
                print(f"  {i}/{len(todo)}", flush=True)
    fh.close()
    rows = sorted(done().values(), key=lambda r: r["table"])   # stable order for the diff
    with CSV.open("w", newline="") as f:
        w = csv.DictWriter(f, FIELDS, lineterminator="\n"); w.writeheader(); w.writerows(rows)
    print(f"fetch: {len(rows)} recorded, {len(bad)} problem(s)")


def apply():
    have, n = done(), 0
    for t, ds in period_tables().items():
        if t not in have or "n_units_multi_period" in ds["summary"]:
            continue
        v = int(have[t]["n_units_multi_period"])
        assert int(have[t]["n_units"]) == ds["summary"]["n_units"] and 0 <= v <= ds["summary"]["n_units"], t
        p = Path(f"output/{t}__dataset.json")
        lines = p.read_text().split("\n")
        i = [k for k, l in enumerate(lines) if l.startswith('    "n_periods": ')]
        assert len(i) == 1 and lines[i[0]].endswith(","), (t, i)
        lines.insert(i[0] + 1, f'    "n_units_multi_period": {v},')
        p.write_text("\n".join(lines))
        got = json.loads(p.read_text())
        assert list(got["summary"])[list(got["summary"]).index("n_periods") + 1] == "n_units_multi_period", t
        assert got["summary"].pop("n_units_multi_period") == v and got == ds, t   # nothing else changed
        n += 1
    print(f"apply: {n} __dataset.json patched")


def check():
    have, bad, n_p, n_np = done(), [], 0, 0
    for f in sorted(Path("output").glob("*__dataset.json")):
        ds = json.loads(f.read_text()); s = ds["summary"]; t = ds["table"]
        if "period" in ds["columns"]:
            n_p += 1
            if "n_units_multi_period" not in s:
                bad.append(f"{t}: period table without the field")
            elif not 0 <= s["n_units_multi_period"] <= s["n_units"]:
                bad.append(f"{t}: {s['n_units_multi_period']} outside 0..{s['n_units']}")
            elif t in have and int(have[t]["n_units_multi_period"]) != s["n_units_multi_period"]:
                bad.append(f"{t}: JSON {s['n_units_multi_period']} != record {have[t]['n_units_multi_period']}")
        else:
            n_np += 1
            if "n_units_multi_period" in s:
                bad.append(f"{t}: no period column but has the field")
    for b in bad:
        print("  " + b)
    print(f"check: {n_p} period tables, {n_np} without a period column, {len(bad)} problem(s)")
    return 1 if bad else 0


if __name__ == "__main__":
    what = sys.argv[1:] or ["fetch", "apply", "check"]
    rcode = 0
    for w_ in what:
        rcode = {"fetch": fetch, "apply": apply, "check": check}[w_]() or rcode
    sys.exit(rcode)
