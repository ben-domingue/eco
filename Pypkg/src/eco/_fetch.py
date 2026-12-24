"""Fetch core tables and their side tables; describe a table or the corpus."""
from __future__ import annotations

import re

import pandas as pd

from . import _cache as K
from . import _config as C
from . import _http as H
from . import _meta as M
from . import _state as S
from . import _version as V
from ._version import say

_SIDE_SUFFIX = re.compile(r"__(taxa|periods|units|traps|survey_taxa)$")


def table_names(x) -> list:
    """Table names from a name, an iterable of names, or a DataFrame with a `table` column."""
    if isinstance(x, pd.DataFrame):
        if "table" not in x.columns:
            raise H.EcoError("a DataFrame passed here needs a `table` column (eco.filter() gives one)")
        x = x["table"]
    if isinstance(x, str):
        x = [x]
    out = list(dict.fromkeys(str(v) for v in x))
    if not out:
        raise H.EcoError("no tables to fetch")
    return out


def name_of(x):
    if isinstance(x, pd.DataFrame) and x.attrs.get("eco_table"):
        return x.attrs["eco_table"]
    return x


def _fetch_one(table: str) -> pd.DataFrame:
    shard = M.locate(table)
    tag = V.resolved_tag(shard)
    d = K.read_table(shard, table, tag)
    d.attrs.update(eco_table=table, eco_redivis_version=tag, eco_redivis_dataset=shard.name)
    return d


def cite_reminder() -> None:
    if S.cite_reminded:
        return
    S.cite_reminded = True
    say("eco tables rest on other people's fieldwork: please cite the original deposits "
        "(eco.cite(tables)).")


def fetch(x):
    """Download tables.

    Reads a core table from the eco version in force (see `version`) over
    Redivis' public CSV endpoint. Nothing to log in to. Downloads are cached on
    disk (see `cache_dir`).

    `x` is a table name, an iterable of names, or the DataFrame returned by
    `filter` or `list_tables`. One name (a `str`) returns a DataFrame in the eco
    format (`unit`, `taxon`, `y`, ...), with `df.attrs` naming the table
    (`eco_table`), its Redivis shard (`eco_redivis_dataset`) and version
    (`eco_redivis_version`). Anything else returns a dict of them by name.

    A few tables are over the 100 MB Redivis serves without a login
    (`needs_login` in `list_tables`). Those are read with the `redivis` client:
    `pip install redivis`, then log in once or set `REDIVIS_API_TOKEN`. Without
    a login `fetch` stops and says what to do; it never opens a browser itself.

    The first fetch in a session prints a one-line reminder to cite the original
    deposits (`cite`).
    """
    single = isinstance(x, str)
    tables = table_names(x)
    out = _fetch_one(tables[0]) if single else {t: _fetch_one(t) for t in tables}
    cite_reminder()
    return out


def _sort_side(d: pd.DataFrame, suffix: str) -> pd.DataFrame:
    # Redivis returns rows in no fixed order: sort each side table by its key.
    key = C.SIDE_KEYS.get(suffix)
    if key is None or key not in d.columns or len(d) < 2:
        return d
    return d.sort_values(key, kind="stable").reset_index(drop=True)


def _side(table, suffix: str):
    names = table_names(name_of(table))
    if len(names) != 1:
        raise H.EcoError("one table at a time")
    core = _SIDE_SUFFIX.sub("", names[0])
    name = core + suffix
    shard = M.shard_of(name)
    if shard is None:
        M.locate(core)          # raises when the core table is not there either
        return None
    return _sort_side(K.read_table(shard, name, V.resolved_tag(shard)), suffix)


def taxa(table):
    """The `__taxa` side table: taxon code to scientific name, GBIF key, rank and any `taxon_` traits.

    `table` is a table name, or the DataFrame from `fetch`. Sorted by `taxon`.
    """
    return _side(table, "__taxa")


def periods(table):
    """The `__periods` side table (period index to calendar), or None when the table has none."""
    return _side(table, "__periods")


def units(table):
    """The `__units` side table (the sampling frame, including units never surveyed), or None."""
    return _side(table, "__units")


def traps(table):
    """The `__traps` side table (trap locations of a spatial capture-recapture table), or None."""
    return _side(table, "__traps")


def survey_taxa(table):
    """The `__survey_taxa` side table (which taxa were surveyed for at which surveys), or None."""
    return _side(table, "__survey_taxa")


def info(table=None) -> dict:
    """Describe a table, or the corpus.

    With a table name, prints its title, dimensions, model family, response
    type, licence and citation, and returns its metadata, biblio and tags row
    merged into one dict. Without one, prints and returns the corpus totals.
    """
    m = M.metadata()
    if table is None:
        v = V.version(quiet=True)
        cores = {k: t for k, t in V.core_tags().items() if t is not None}
        out = {"n_tables": len(m), "n_deposits": int(M.deposit_id(M.biblio()).nunique()),
               "n_rows": int(m["n_rows"].sum()), "n_units": int(m["n_units"].sum()),
               **cores, "eco_meta": v["eco_meta"]}
        print(f"eco: {out['n_tables']} tables from {out['n_deposits']} deposits, "
              f"{out['n_rows']:,} rows, {out['n_units']:,} units\n"
              f"Redivis {', '.join(f'{k} {t}' for k, t in cores.items())}, eco_meta {out['eco_meta']}"
              + ("" if v["eco_version"] is None else f" (eco version {v['eco_version']})")
              + f"\nstandard: {C.SITE}standard.html\ndata: "
              + ", ".join("https://redivis.com/datasets/" + d.ref for d in V.cores_in_force()))
        return out
    table = name_of(table)
    row = m[m["table"] == table]
    if row.empty:
        raise H.EcoError(f"no table `{table}` in this eco version; see eco.list_tables()")
    b = M.biblio(); b = b[b["table"] == table]
    t = M.tags(); t = t[t["table"] == table]
    r = row.iloc[0]

    def g(d, col):
        if len(d) and col in d.columns and pd.notna(d[col].iloc[0]) and str(d[col].iloc[0]) != "":
            return str(d[col].iloc[0])
        return "-"

    def n(col):
        v = r.get(col)
        return "-" if v is None or pd.isna(v) else f"{v:g}" if isinstance(v, float) else str(v)

    lst = M.core_listing()
    size = lst.loc[lst["name"] == table, "bytes"]
    login = ""
    if len(size) and pd.notna(size.iloc[0]) and size.iloc[0] > C.ANON_CAP:
        from ._auth import mb
        login = f"\n  size:     {mb(size.iloc[0])} on Redivis; needs a Redivis login (see help(eco.fetch))"
    coarse = str(r.get("coordinates_coarsened")).upper() in ("TRUE", "T", "1")
    print(f"{table}\n  {g(b, 'title')}"
          f"\n  {n('n_units')} units x {n('n_taxa')} taxa x {n('n_periods')} periods x "
          f"{n('n_occasions')} occasions; {int(r['n_rows']):,} rows; y in 0..{n('max_y')}"
          f"\n  model:    {g(t, 'model_family')}\n  response: {r['response_type']} (unit = {r['unit_kind']})"
          f"\n  protocol: {g(t, 'sampling_protocol')}; taxa: {g(t, 'taxon_group')}; {g(t, 'country')}"
          f"\n  floor:    {r['sample_floor']}; surveys rest on: {r['survey_evidence']}"
          + ("\n  coordinates coarsened (sensitive taxon)" if coarse else "") + login +
          f"\n  licence:  {g(b, 'spdx')} (source shows: {g(b, 'original_license')})"
          f"\n  cite:     {g(b, 'citation')}"
          f"\n  columns:  {str(r['variables']).replace('|', ', ')}"
          f"\n  script:   https://github.com/ben-domingue/eco/blob/main/{r['script']}")
    out = r.to_dict()
    for d in (b, t):
        if len(d):
            out.update({k: v for k, v in d.iloc[0].to_dict().items() if k not in out})
    return out
