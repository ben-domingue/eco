"""The per-table tables of eco_meta (metadata, biblio, tags), and the listings.

eco_meta describes every table the pipeline has built, which can run ahead of
what Redivis has released; the readers here keep only rows for tables in the
eco version being read, so filter() never offers a table fetch() cannot get.
"""
from __future__ import annotations

import re

import pandas as pd

from . import _cache as K
from . import _config as C
from . import _http as H
from . import _state as S
from . import _version as V

_SIDE_RE = re.compile("(" + "|".join(C.SIDE_KEYS) + ")$")


def is_side(name: str) -> bool:
    return bool(_SIDE_RE.search(name))


def core_listing() -> pd.DataFrame:
    """Every table in every core shard of the version being read, with its
    shard (`dataset`). Shards are searched newest-first and the first match wins."""
    if "core_listing" not in S.memo:
        parts = []
        for d in V.cores_in_force():
            part = H.table_listing(d, V.tag_for(d)).copy()
            part["dataset"] = d.name
            parts.append(part)
        cols = ["name", "rows", "bytes", "hash", "updated", "dataset"]
        both = pd.concat(parts, ignore_index=True) if parts else pd.DataFrame(columns=cols)
        both = both.drop_duplicates("name", keep="first").sort_values("name", kind="stable")
        S.memo["core_listing"] = both.reset_index(drop=True)
    return S.memo["core_listing"]


def core_names() -> list:
    return [n for n in core_listing()["name"] if not is_side(n)]


def shard_of(table: str):
    """The core shard holding `table`, or None."""
    lst = core_listing()
    hit = lst.loc[lst["name"] == table, "dataset"]
    if hit.empty:
        return None
    return next(d for d in C.CORES if d.name == hit.iloc[0])


def locate(table: str) -> C.Dataset:
    shard = shard_of(table)
    if shard is None:
        raise H.EcoError(f"no table `{table}` in this eco version; eco.list_tables() shows what it holds")
    return shard


def meta_raw(name: str) -> pd.DataFrame:
    """A table of eco_meta as shipped, every row."""
    key = "meta_full:" + name
    if key not in S.memo:
        S.memo[key] = K.read_table(C.META, name, V.resolved_tag(C.META))
    return S.memo[key]


def meta_table(name: str) -> pd.DataFrame:
    key = "meta:" + name
    if key not in S.memo:
        d = meta_raw(name)
        released = set(core_names())
        extra = sorted(set(d["table"]) - released)
        d = d[d["table"].isin(released)].sort_values("table", kind="stable").reset_index(drop=True)
        d.attrs["unreleased"] = extra
        S.memo[key] = d
    out = S.memo[key].copy()
    out.attrs = dict(S.memo[key].attrs)
    return out


def metadata() -> pd.DataFrame:
    """What the pipeline computes from each table, one row per table.

    Counts (`n_rows`, `n_units`, `n_taxa`, `n_periods`, `n_occasions`,
    `n_surveys`), density, the proportion of zeros, naive occupancy,
    `response_type`, `unit_kind`, `survey_evidence`, `sample_floor`, the design
    attributes, the columns, and the standard version it was built under.

    Rows are limited to tables in the eco version being read; tables built but
    not yet released on Redivis are named in `df.attrs["unreleased"]`.
    """
    return meta_table("metadata")


def biblio() -> pd.DataFrame:
    """The citation side of each table: title, creator, DOIs, the licence shown
    on the source page and the licence the table ships under (`spdx`)."""
    return meta_table("biblio")


def tags() -> pd.DataFrame:
    """The hand-checked classification of each table: `taxon_group`,
    `model_family`, `sampling_protocol`, `design`, `realm`, `country`."""
    return meta_table("tags")


def tag_options(column: str | None = None):
    """Values a tag column takes, with counts (most frequent first).

    Without `column`, returns the list of tag column names.
    """
    t = tags()
    cols = [c for c in t.columns if c not in ("table", "rater", "notes", "status")]
    if column is None:
        return cols
    if column not in t.columns:
        raise H.EcoError(f"`{column}` is not a column of eco.tags(); one of " + ", ".join(cols))
    v = t[column].dropna().astype(str)
    v = v[v != ""]
    n = v.value_counts(sort=False)
    out = pd.DataFrame({"tag": n.index, "count": n.to_numpy()})
    return out.sort_values(["count", "tag"], ascending=[False, True], kind="stable").reset_index(drop=True)


def list_tables() -> pd.DataFrame:
    """The tables in the corpus, one row per core table in the version being read.

    Columns: `table`, `n_rows`, `bytes`, `needs_login` (over the 100 MB Redivis
    serves without a login; see `fetch`), `taxa`, `periods`, `units`, `traps`,
    `survey_taxa` (bool: the side table exists) and `dataset`, the Redivis core
    shard holding it.
    """
    lst = core_listing()
    names = set(lst["name"])
    core = lst[[not is_side(n) for n in lst["name"]]].reset_index(drop=True)
    out = pd.DataFrame({"table": core["name"], "n_rows": core["rows"], "bytes": core["bytes"],
                        "needs_login": (core["bytes"] > C.ANON_CAP).fillna(False).astype(bool)})
    for s in C.SIDE_KEYS:
        out[s[2:]] = [t + s in names for t in core["name"]]
    out["dataset"] = core["dataset"]
    return out


_DOI_PREFIX = re.compile(r"^(https?://(dx\.)?doi\.org/|doi:)", re.IGNORECASE)


def _col(b: pd.DataFrame, name: str) -> pd.Series:
    """A biblio column as stripped strings, "" where missing or absent."""
    if name not in b.columns:
        return pd.Series("", index=b.index)
    return b[name].fillna("").astype(str).str.strip()


def clean_doi(x: pd.Series) -> pd.Series:
    return x.fillna("").astype(str).map(lambda s: _DOI_PREFIX.sub("", s).strip().lower())


def deposit_id(b: pd.DataFrame) -> pd.Series:
    """The deposit a biblio row's table came from: the pipeline's `deposit`
    column when every row has it, else the data DOI as a lower-case
    https://doi.org/ URL, else the source URL."""
    if "deposit" in b.columns:
        d = _col(b, "deposit")
        if (d != "").all():
            return d
    doi = _col(b, "doi_data")
    url = _col(b, "source_url").str.replace(r"/+$", "", regex=True)
    return ("https://doi.org/" + clean_doi(doi)).where(doi != "", url)


def list_deposits() -> pd.DataFrame:
    """The source deposits, one row per deposit, most tables first.

    A deposit is the source record (one DOI, or one archive record such as an R
    package) that one or more eco tables were built from. Columns: `deposit`
    (the DOI as a https://doi.org/ URL, or the source URL), `doi`,
    `source_via`, `citation`, `creator`, `n_tables`, and `tables` (names
    separated by ", "). Deposits whose tables are built but not yet released
    are in `df.attrs["unreleased"]`.
    """
    b = biblio()
    b["deposit"] = deposit_id(b)

    def first(r, name):
        v = _col(r, name)
        v = v[v != ""]
        return v.iloc[0] if len(v) else None

    rows = []
    for dep, r in b.groupby("deposit", sort=False):
        rows.append({"deposit": dep, "doi": first(r, "doi_data"), "source_via": first(r, "source_via"),
                     "citation": first(r, "citation"), "creator": first(r, "creator"),
                     "n_tables": len(r), "tables": ", ".join(sorted(r["table"]))})
    out = pd.DataFrame(rows, columns=["deposit", "doi", "source_via", "citation", "creator",
                                      "n_tables", "tables"])
    out = out.sort_values(["n_tables", "deposit"], ascending=[False, True], kind="stable").reset_index(drop=True)
    extra = b.attrs.get("unreleased") or []
    full = meta_raw("biblio")
    held = full[full["table"].isin(extra)]
    out.attrs["unreleased"] = sorted(set(deposit_id(held)) - set(b["deposit"])) if len(held) else []
    return out
