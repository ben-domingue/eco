"""Collections (#15): labelled groupings of tables.

Built by the repository's metadata/10_collections.R from collections/registry.csv
and shipped in eco_meta as `collections` (one row per collection) and
`collection_members` (one row per table and collection). Membership is long, so
a new collection is new rows there and nothing changes here.
"""
from __future__ import annotations

import difflib

import pandas as pd

from . import _http as H
from . import _meta as M
from ._version import say


def _table(name: str) -> pd.DataFrame:
    try:
        return M.meta_table(name) if name == "collection_members" else M.meta_raw(name).copy()
    except H.EcoError as e:
        raise H.EcoError(f"this eco_meta version has no `{name}` table; collections arrive with "
                         f"the eco_meta release after #15 ({e})") from None


def collection_members(tables=None, collection=None) -> pd.DataFrame:
    """The long table behind collections: `table`, `collection`, `basis`
    (`rule:` and the rule that placed the table, or how a hand-picked member
    was chosen), for the tables in the eco version being read.

    `tables` and `collection` keep the memberships of those tables or collections.
    """
    m = _table("collection_members")
    if tables is not None:
        m = m[m["table"].isin([tables] if isinstance(tables, str) else list(tables))]
    if collection is not None:
        m = m[m["collection"].isin([collection] if isinstance(collection, str) else list(collection))]
    return m.sort_values(["collection", "table"], kind="stable").reset_index(drop=True)


def collections(kind=None) -> pd.DataFrame:
    """List the collections, one row per collection.

    A collection answers "give me all the tables of this kind": camera-trap
    tables, repeat detection surveys of sites, capture histories with trap
    locations. A table belongs to as many as apply. Columns: `collection`,
    `label`, `kind`, `definition`, `rule`, `coverage`, `basis`, `n_tables`
    (counted over the eco version being read), `maintainer`, `added`.

    `kind` keeps collections of these kinds: "design", "protocol", "source".
    """
    reg = _table("collections")
    n = collection_members()["collection"].value_counts()
    reg["n_tables"] = reg["collection"].map(n).fillna(0).astype(int)
    if kind is not None:
        kinds = [kind] if isinstance(kind, str) else list(kind)
        bad = [k for k in kinds if k not in set(reg["kind"])]
        if bad:
            raise H.EcoError("no collection of kind " + ", ".join(f'"{k}"' for k in bad)
                             + "; kinds: " + ", ".join(dict.fromkeys(reg["kind"])))
        reg = reg[reg["kind"].isin(kinds)]
    return reg.reset_index(drop=True)


def collection(name: str, quiet: bool = False) -> list:
    """The table names in one collection, sorted, ready for `fetch`."""
    if not isinstance(name, str):
        raise H.EcoError("`name` is one collection name; see eco.collections()")
    reg = _table("collections")
    known = list(reg["collection"])
    if name not in known:
        near = difflib.get_close_matches(name.lower(), known, n=3, cutoff=0.6)
        raise H.EcoError(f'no collection named "{name}". '
                         + ("Did you mean " + ", ".join(f'"{x}"' for x in near) + "?" if near
                            else "See eco.collections()."))
    m = collection_members()
    out = sorted(set(m.loc[m["collection"] == name, "table"]))
    if not quiet:
        definition = reg.loc[reg["collection"] == name, "definition"].iloc[0]
        say(f"{name}: {definition} ({len(out)} tables)")
    return out
