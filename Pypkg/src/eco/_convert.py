"""Reshape a table in the eco long format: arrays, capture histories, the IRW view.

Ports of `eco_to_array()`, `eco_to_ch()`, `order_eco()` and `eco_to_irw()` in the
R package (`Rpkg/R/convert.R`), which is the reference: a change there is made
here too. The `unmarked` converters are R-only.
"""
from __future__ import annotations

import numpy as np
import pandas as pd

from ._version import say

CORE_FIXED = ["unit", "taxon", "y", "y_raw", "trap", "period", "occasion", "date", "observer",
              "treat", "cluster_id"]


def order_eco(long: pd.DataFrame) -> pd.DataFrame:
    """Put a table in the standard's column and row order.

    Fixed columns first, then `unit_*`, `period_*`, `obs_*`, `taxon_*`; rows
    sorted by taxon, trap, period, occasion, unit.
    """
    cols = list(long.columns)
    first = [c for c in CORE_FIXED if c in cols]
    rest = [c for p in ("unit_", "period_", "obs_", "taxon_") for c in cols if c.startswith(p)]
    other = [c for c in cols if c not in first and c not in rest]
    keys = [c for c in ("taxon", "trap", "period", "occasion", "unit") if c in cols]
    return long[first + rest + other].sort_values(keys, kind="stable").reset_index(drop=True)


def _unique(x) -> list:
    return list(dict.fromkeys(x))


def to_array(long: pd.DataFrame, site_ids=None, taxa=None, drop_species: bool = True,
             full_grid: bool = False) -> dict:
    """The long table as a unit x survey [x taxon] array, `NaN` where no survey happened.

    Returns a dict:

    - `y`: float array, units x columns x taxa (units x columns when there is
      one taxon and `drop_species`). A column is one `(period, occasion)` pair.
    - `site_ids`, `taxa`: the labels of the first and third dimensions.
    - `period`, `occasion`: the period and occasion of each column.
    - `obs_covs`: dict of units x columns arrays, one per `obs_*` column.
    - `site_covs`: DataFrame, one row per unit, from the `unit_*` columns (or None).
    - `period_covs`: dict of units x periods arrays from `period_*` (or None).
    - `taxon_covs`: DataFrame, one row per taxon, from `taxon_*` (or None).

    Prefixes are dropped from the covariate names.

    site_ids, taxa : the order wanted on the first and third dimensions
        (default: order of first appearance).
    full_grid : lay the columns out on the full grid, periods `1..max(period)`
        by every `occasion` value in the table, so column
        `(p - 1) * n_occasions + j` is always period `p`, occasion `j`. The
        default makes one column per `(period, occasion)` pair present.

    A table with a `trap` column has several rows per unit and survey; it does
    not fit this array, and `to_array` says so instead of keeping one row.
    """
    d = long.copy()
    if "period" not in d.columns:
        d["period"] = 1
    if "occasion" not in d.columns:
        d["occasion"] = 1
    if site_ids is None:
        site_ids = _unique(d["unit"])
    if taxa is None:
        taxa = _unique(d["taxon"])
    site_ids, taxa = list(site_ids), list(taxa)
    if d.duplicated(["unit", "taxon", "period", "occasion"]).any():
        raise ValueError("to_array(): more than one row per unit x taxon x period x occasion"
                         + (" (the table has a `trap` column: pick one trap, or sum over traps, first)"
                            if "trap" in d.columns else ""))
    if full_grid:
        if d["period"].min() < 1:
            raise ValueError("full_grid needs period >= 1 (standard: integers ordered in time)")
        occs = sorted(_unique(d["occasion"]))
        cols = pd.DataFrame([(p, o) for p in range(1, int(d["period"].max()) + 1) for o in occs],
                            columns=["period", "occasion"])
    else:
        cols = (d[["period", "occasion"]].drop_duplicates()
                .sort_values(["period", "occasion"], kind="stable").reset_index(drop=True))
    cols["_col"] = np.arange(len(cols))
    d = d.merge(cols, on=["period", "occasion"], how="inner")
    site_pos = {s: i for i, s in enumerate(site_ids)}
    taxon_pos = {t: i for i, t in enumerate(taxa)}
    d["_site"] = d["unit"].map(site_pos)
    d["_k"] = d["taxon"].map(taxon_pos)
    d = d[d["_site"].notna() & d["_k"].notna()]
    si, ci, ki = d["_site"].astype(int).to_numpy(), d["_col"].to_numpy(), d["_k"].astype(int).to_numpy()
    M, J, K = len(site_ids), len(cols), len(taxa)
    y = np.full((M, J, K), np.nan)
    y[si, ci, ki] = pd.to_numeric(d["y"]).to_numpy(dtype=float)

    def matrix(col, rows, columns, ncol):
        v = d[col]
        numeric = pd.api.types.is_numeric_dtype(v) and not pd.api.types.is_bool_dtype(v)
        m = np.full((M, ncol), np.nan) if numeric else np.full((M, ncol), None, dtype=object)
        m[rows, columns] = v.to_numpy(dtype=float) if numeric else v.astype(object).to_numpy()
        return m

    obs_covs = {c[4:]: matrix(c, si, ci, J) for c in d.columns if c.startswith("obs_")}

    unit_cols = [c for c in d.columns if c.startswith("unit_")]
    site_covs = None
    if unit_cols:
        u = d[["_site"] + unit_cols].drop_duplicates()
        if u["_site"].duplicated().any():
            raise ValueError("to_array(): a unit_ column varies within a unit (standard E5)")
        site_covs = (u.set_index("_site")[unit_cols].reindex(range(M)).reset_index(drop=True)
                     .rename(columns=lambda c: c[5:]))

    period_cols = [c for c in d.columns if c.startswith("period_")]
    period_covs = None
    if period_cols:
        if d["period"].min() < 1:
            raise ValueError("period_ covariates need period >= 1 (standard: integers ordered in time)")
        pi = d["period"].astype(int).to_numpy() - 1
        period_covs = {c[7:]: matrix(c, si, pi, int(cols["period"].max())) for c in period_cols}

    taxon_cols = [c for c in d.columns if c.startswith("taxon_")]
    taxon_covs = None
    if taxon_cols:
        t = d[["_k"] + taxon_cols].drop_duplicates().sort_values("_k", kind="stable")
        taxon_covs = t[taxon_cols].reset_index(drop=True).rename(columns=lambda c: c[6:])

    if drop_species and K == 1:
        y = y[:, :, 0]
    return {"y": y, "site_ids": site_ids, "taxa": taxa,
            "period": cols["period"].to_numpy(), "occasion": cols["occasion"].to_numpy(),
            "obs_covs": obs_covs, "site_covs": site_covs, "period_covs": period_covs,
            "taxon_covs": taxon_covs}


_FILL = {"before": "0", "gap": ".", "after": "."}


def _cell(v: float) -> str:
    return str(int(v)) if float(v).is_integer() else str(v)


def to_ch(long: pd.DataFrame, collapse_freq: bool = True, by_period: bool = False,
          drop_zero_sessions: bool = True, fill=_FILL) -> pd.DataFrame:
    """Capture histories (`ch` strings such as "0110100") from a capture-recapture table.

    by_period : False gives one history per individual across all periods and
        occasions (CJS, MARK). True gives one per individual x period across
        that period's occasions, with a `period` column, for closed models
        fitted session by session.
    collapse_freq : collapse identical histories (and covariates) to one row
        with a `freq` count.
    fill : what to write in a history cell that has no row because the
        individual was not at risk (standard E4.4): a dict with `before` the
        individual's first row (default "0", which CJS ignores because it
        conditions on first capture), `gap` within the history and `after` its
        last row (default ".", MARK's code for "could not be encountered"; a "0"
        there would be read as a missed detection and bias survival low). A
        single string is used for all three. `None` raises on any absent cell.
    drop_zero_sessions : with `by_period`, drop the individual x period
        histories with no capture (the table keeps them; a closed model
        conditioned on capture cannot use them). A message says how many.

    Returns a DataFrame: `ch`, the `unit_*` covariates without their prefix,
    and `freq` when collapsed (`period` first when `by_period`).
    """
    d = long.copy()
    if by_period and "period" in d.columns:
        out = []
        for p in sorted(_unique(d["period"])):
            sub = d[d["period"] == p].drop(columns="period")
            if drop_zero_sessions:
                hit = sub.groupby("unit", sort=False)["y"].transform(lambda v: (v > 0).any())
                sub = sub[hit]
            if sub.empty:
                continue
            h = to_ch(sub, collapse_freq=collapse_freq, fill=fill)
            h.insert(0, "period", p)
            out.append(h)
        if drop_zero_sessions:
            n_all = len(d[["unit", "period"]].drop_duplicates())
            n_hit = len(d.loc[d["y"] > 0, ["unit", "period"]].drop_duplicates())
            if n_all > n_hit:
                say(f"eco.to_ch(): dropped {n_all - n_hit} of {n_all} individual x period "
                    "histories with no capture (drop_zero_sessions=True)")
        return pd.concat(out, ignore_index=True) if out else pd.DataFrame(columns=["period", "ch"])
    if "occasion" not in d.columns:
        d["occasion"] = 1
    a = to_array(d)
    CH = a["y"] if a["y"].ndim == 2 else a["y"][:, :, 0]
    if np.isnan(CH).any():
        if fill is None:
            raise ValueError("capture history has cells with no row (not at risk, E4.4); "
                             "pass `fill` to write them")
        f = dict(_FILL)
        if isinstance(fill, str):
            f = {k: fill for k in f}
        else:
            f.update({k: str(v) for k, v in dict(fill).items() if k in f})
    ch = []
    for r in CH:
        have = np.flatnonzero(~np.isnan(r))
        if not len(have):
            ch.append(f["before"] * len(r))
            continue
        lo, hi = have[0], have[-1]
        ch.append("".join(_cell(v) if not np.isnan(v) else
                          f["before"] if j < lo else f["after"] if j > hi else f["gap"]
                          for j, v in enumerate(r)))
    out = pd.DataFrame({"ch": ch})
    if a["site_covs"] is not None:
        out = pd.concat([out, a["site_covs"]], axis=1)
    if collapse_freq:
        out = (out.groupby(list(out.columns), sort=False, dropna=False).size()
               .reset_index(name="freq"))
    return out


def to_irw(long: pd.DataFrame) -> pd.DataFrame:
    """The same table under the Item Response Warehouse's v1.0 names.

    `unit` becomes `id`, `taxon` `item`, `y` `resp`, `y_raw` `resp_raw`,
    `observer` `rater`; `unit_` becomes `cov_`, `taxon_` `itemcov_`, `period_`
    `periodcov_` (`obs_` is kept); `date` becomes Unix seconds in UTC. IRW has
    no trap key, so in a spatial capture-recapture table `item` is
    `"<taxon>:<trap>"` (traps as items) and `trap` is dropped.
    """
    d = long.copy()
    if "trap" in d.columns:
        d["taxon"] = d["taxon"].astype(str) + ":" + d["trap"].astype(str)
        d = d.drop(columns="trap")
    ren = {"unit": "id", "taxon": "item", "y": "resp", "y_raw": "resp_raw", "observer": "rater"}

    def rename(c):
        if c in ren:
            return ren[c]
        for old, new in (("unit_", "cov_"), ("taxon_", "itemcov_"), ("period_", "periodcov_")):
            if c.startswith(old):
                return new + c[len(old):]
        return c

    d = d.rename(columns=rename)
    if "date" in d.columns:
        # YYYY-MM-DD, YYYY-MM-DDThh:mm[Z], YYYY-MM-DDThh:mm:ss[Z]
        s = d["date"].astype("string").str.replace(r"Z$", "", regex=True)
        s = s.where(s.str.len() != 10, s + "T00:00:00")
        s = s.where(s.str.len() != 16, s + ":00")
        dt = pd.to_datetime(s.str.slice(0, 19), format="%Y-%m-%dT%H:%M:%S", errors="coerce", utc=True)
        secs = (dt - pd.Timestamp("1970-01-01", tz="UTC")) // pd.Timedelta(seconds=1)
        d["date"] = secs.astype("Int64")
    first = [c for c in ("id", "item", "resp", "resp_raw", "period", "occasion", "date", "rater",
                         "treat", "cluster_id") if c in d.columns]
    return d[first + [c for c in d.columns if c not in first]]
