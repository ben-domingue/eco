#!/usr/bin/env python3
"""Recompute the design attributes from output/*__dataset.json and compare (#234).

The contract is metadata/design_attributes.md; metadata/01_metadata.R writes the
attributes into metadata/metadata.csv. This script is a second, independent
implementation of the same contract: it fails if metadata.csv disagrees with it
(either side wrong, or metadata.csv stale), and it asserts the cross-checks the
contract states as invariants. It reads only tracked files: no table CSV (#88).

    python3 tools/check_design_attributes.py            # from the repo root
    python3 tools/check_design_attributes.py --counts   # also print the baseline counts

Exit 0 when everything agrees, 1 otherwise.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# Keep in step with COORD_RX, TRAP_COORD_RX and EDNA_CODES in metadata/01_metadata.R.
COORD_RX = re.compile(
    r"^(unit_|obs_|period_)?((cell_)?(decimal)?(lat|latitude|lon|long|longitude)|"
    r"(utm[0-9]*_|ces_|rt90_)(x|y)|(utm[0-9]*_|ces_|rt90_)?(easting|northing)(_m)?)$|"
    r"^(unit_|obs_|period_)[xy](_m|_km|_unspecified_crs)?$",
    re.IGNORECASE,
)
TRAP_COORD_RX = re.compile(r"^[xy](_m|_km)?$", re.IGNORECASE)   # bare x/y in __traps
EDNA_CODES = {"eDNA"}

ATTRS = [
    "unit_kind", "response_type", "occasion_kind", "temporal_structure", "multinomial_type",
    "has_distance_bins", "has_trap", "is_edna", "multi_species", "taxon_inclusion",
    "effort_column", "coordinates", "has_obs_covariates", "detection_certainty", "has_coordinates",
    "period_kind", "state_kind", "n_units_multi_period",
]
BOOL = {"has_distance_bins", "has_trap", "is_edna", "multi_species", "has_obs_covariates",
        "detection_certainty", "has_coordinates"}


def attributes(ds: dict) -> dict:
    cols = list(ds.get("columns") or [])
    side = ds.get("sideTables") or {}
    unit_cols = list((side.get("units") or {}).get("columns") or [])
    trap_cols = list((side.get("traps") or {}).get("columns") or [])
    has_p, has_o = "period" in cols, "occasion" in cols
    ok = ds.get("occasionKind")
    ok = "+".join(ok) if isinstance(ok, list) else (ok or "")
    coord_cols = ([c for c in cols + unit_cols + trap_cols if COORD_RX.search(c)] +
                  [c for c in trap_cols if TRAP_COORD_RX.search(c)])
    cc = ds.get("coordinatesCoarsened")
    ccv = cc.get("value") if isinstance(cc, dict) else None
    if not coord_cols:
        coordinates = "none"
    elif ccv is None:
        coordinates = "not_declared"
    else:
        coordinates = "coarsened" if ccv is True else "as_published"
    exempt = {ds.get("effortColumn"), "obs_trials", ds.get("subsampleColumn"), "obs_date_doy"}
    return {
        "unit_kind": ds.get("unitKind") or "",
        "response_type": ds.get("responseType") or "",
        "occasion_kind": ok,
        "temporal_structure": ("periods_and_occasions" if has_p and has_o else
                               "periods" if has_p else "occasions" if has_o else "none"),
        "multinomial_type": ds.get("multinomialType") or "",
        "has_distance_bins": ds.get("distanceBreaks") is not None,
        "has_trap": "trap" in cols,
        "is_edna": ds.get("samplingProtocolCode") in EDNA_CODES,
        "multi_species": (ds.get("summary") or {}).get("n_taxa", 0) > 1,
        "taxon_inclusion": ds.get("taxonInclusion") or "",
        "effort_column": ds.get("effortColumn") or "",
        "coordinates": coordinates,
        "has_obs_covariates": any(c.startswith("obs_") for c in cols if c not in exempt),
        "detection_certainty": ds.get("detectionCertainty") is not None,
        "has_coordinates": coordinates != "none",   # alias kept for eco_meta readers
        "period_kind": ds.get("periodKind") or "",
        "state_kind": "+".join(ds["stateKind"]) if isinstance(ds.get("stateKind"), list) else (ds.get("stateKind") or ""),
        # a count, not a flag (#234 PR C): absent from summary exactly when there is no period column
        "n_units_multi_period": (ds.get("summary") or {}).get("n_units_multi_period", ""),
    }


def invariants(t: str, ds: dict, a: dict) -> list[str]:
    bad = []
    side = ds.get("sideTables") or {}
    if a["response_type"] == "multinomial_cell" and not (a["multinomial_type"] or a["has_distance_bins"]):
        bad.append("multinomial_cell without multinomial_type or has_distance_bins")
    if a["has_trap"] != ("traps" in side):
        bad.append(f"has_trap={a['has_trap']} but __traps {'present' if 'traps' in side else 'absent'}")
    if (a["occasion_kind"] == "none") != (a["temporal_structure"] in ("none", "periods")):
        bad.append(f"occasion_kind={a['occasion_kind']} vs temporal_structure={a['temporal_structure']}")
    if (a["period_kind"] != "") != ("period" in (ds.get("columns") or [])):
        bad.append(f"period_kind={a['period_kind']!r} but period column {'present' if 'period' in (ds.get('columns') or []) else 'absent'}")
    if (a["state_kind"] != "") != (a["response_type"] == "state"):
        bad.append(f"state_kind={a['state_kind']!r} with response_type={a['response_type']}")
    m = a["n_units_multi_period"]
    if (m != "") != ("period" in (ds.get("columns") or [])):
        bad.append(f"n_units_multi_period={m!r} but period column {'present' if 'period' in (ds.get('columns') or []) else 'absent'}")
    elif m != "" and not (isinstance(m, int) and 0 <= m <= (ds.get("summary") or {}).get("n_units", -1)):
        bad.append(f"n_units_multi_period={m!r} is not an integer in 0..n_units")
    if a["effort_column"] and a["effort_column"] not in (ds.get("columns") or []):
        bad.append(f"effortColumn {a['effort_column']} is not a column")
    return bad


def norm(attr: str, v) -> str:
    if attr in BOOL:
        return "TRUE" if str(v).strip().lower() in ("true", "1") else "FALSE"
    return "" if v is None else str(v)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--counts", action="store_true", help="print the baseline counts per attribute")
    args = ap.parse_args()
    meta = {r["table"]: r for r in csv.DictReader(open(ROOT / "metadata" / "metadata.csv", newline=""))}
    problems, computed = [], {}
    files = sorted((ROOT / "output").glob("*__dataset.json"))
    for f in files:
        ds = json.loads(f.read_text())
        t = ds["table"]
        a = attributes(ds)
        computed[t] = a
        problems += [f"{t}: {m}" for m in invariants(t, ds, a)]
        row = meta.get(t)
        if row is None:
            problems.append(f"{t}: no row in metadata/metadata.csv (run metadata/run_pipeline.sh 01)")
            continue
        for k in ATTRS:
            if k not in row:
                problems.append(f"metadata.csv has no column {k} (run metadata/run_pipeline.sh 01)")
                break
            if norm(k, a[k]) != norm(k, row[k]):
                problems.append(f"{t}: {k} is {row[k]!r} in metadata.csv, contract gives {norm(k, a[k])!r}")
    for t in set(meta) - set(computed):
        problems.append(f"{t}: in metadata.csv but has no output/{t}__dataset.json")
    if args.counts:
        for k in ATTRS:
            c = Counter(norm(k, a[k]) for a in computed.values())
            print(f"{k}: " + ", ".join(f"{v or '(empty)'} {n}" for v, n in c.most_common()))
    for p in problems:
        print(p)
    print(f"check_design_attributes: {len(files)} tables, {len(problems)} problem(s)")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
