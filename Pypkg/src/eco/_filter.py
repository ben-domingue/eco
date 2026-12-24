"""Choose tables by what they are."""
from __future__ import annotations

import pandas as pd

from . import _http as H
from . import _meta as M


def _vals(v) -> list:
    return [v] if isinstance(v, (str, bool)) or not hasattr(v, "__iter__") else list(v)


def licence_ok(spdx: pd.Series, licence) -> pd.Series:
    """Which SPDX ids pass a licence filter: the shortcuts "permissive" and
    "public-domain", else exact SPDX ids (case-insensitive). Missing never passes.

    "permissive": public domain, CC BY (any version, no NC/SA/ND), ODC-By, the
    UK Open Government Licence. An allow-list, so a licence eco has not
    classified is excluded, not let through.
    """
    x = spdx.fillna("").astype(str).str.strip().str.upper()
    pd_ = x.isin(["CC0-1.0", "PDDL-1.0", "CC-PDDC"])
    attribution = ((x.str.match(r"^CC-BY-[0-9.]+(-[A-Z]+)?$") & ~x.str.contains(r"-(?:NC|SA|ND)", regex=True))
                   | x.str.match(r"^(?:ODC-BY-|OGL-)"))
    ok = pd.Series(False, index=x.index)
    for v in _vals(licence):
        key = str(v).lower()
        if key == "public-domain":
            ok |= pd_
        elif key == "permissive":
            ok |= pd_ | attribution
        else:
            ok |= x == str(v).upper()
    return ok


def filter(model_family=None, response_type=None, taxon_group=None, protocol=None,
           unit_kind=None, realm=None, country=None,
           min_units=None, min_occasions=None, min_periods=None, min_taxa=None,
           multi_species=None, sample_floor=None, licence=None,
           temporal_structure=None, occasion_kind=None, multinomial_type=None,
           coordinates=None, taxon_inclusion=None, has_trap=None,
           has_distance_bins=None, is_edna=None, has_obs_covariates=None,
           detection_certainty=None, effort_declared=None,
           period_kind=None, state_kind=None, collection=None) -> pd.DataFrame:
    """Choose tables by what they are.

    Joins `metadata()` and `tags()` and keeps the tables matching every
    argument given. The result goes straight into `fetch`.

    model_family, response_type, taxon_group, protocol, unit_kind, realm, country
        A string or a list of them. A table matches if the tag contains the
        value, ignoring case (`model_family="occupancy"` matches every
        occupancy family), or any of several values. `protocol` is the tags
        column `sampling_protocol`.
    min_units, min_occasions, min_periods, min_taxa
        Lower bounds on the computed counts.
    multi_species
        True keeps tables with more than one taxon, False single-taxon tables.
    sample_floor
        True keeps only tables meeting the standard's sample floor.
    licence
        The licence a table is redistributed under (`spdx` in `biblio()`). SPDX
        ids, or `"permissive"` (commercial use allowed, attribution at most) or
        `"public-domain"`. A table with no recorded licence is never kept.
    temporal_structure, occasion_kind, multinomial_type, coordinates,
    taxon_inclusion, period_kind, state_kind
        Design attributes, matched exactly, not by substring. `occasion_kind`
        and `state_kind` also match a table whose value crosses the kind with
        another (`"spatial"` matches `method+spatial`).
    has_trap, has_distance_bins, is_edna, has_obs_covariates,
    detection_certainty, effort_declared
        True or False to keep tables with or without the attribute.
        `effort_declared=False` means no effort column is declared, not that
        effort was unrecorded.
    collection
        Keep tables in any of these collections (see `collections`).

    Returns a DataFrame of the matching tables with their metadata and tags
    columns and `licence`, sorted by `table`; zero rows when nothing matches.
    """
    m = M.metadata()
    t = M.tags()
    t = t[[c for c in t.columns if c == "table" or c not in m.columns]]
    d = m.merge(t, on="table", how="left").sort_values("table", kind="stable").reset_index(drop=True)
    b = M.biblio()
    lic = b.set_index("table")["spdx"] if "spdx" in b.columns else pd.Series(dtype=object)
    d["licence"] = d["table"].map(lic)
    keep = pd.Series(True, index=d.index)

    def like(col, vals):
        if vals is None:
            return True
        if col not in d.columns:
            return False
        x = d[col].fillna("").astype(str).str.lower()
        hit = pd.Series(False, index=d.index)
        for v in _vals(vals):
            hit |= x.str.contains(str(v).lower(), regex=False)
        return hit

    for col, vals in (("model_family", model_family), ("response_type", response_type),
                      ("taxon_group", taxon_group), ("sampling_protocol", protocol),
                      ("unit_kind", unit_kind), ("realm", realm), ("country", country)):
        keep &= like(col, vals)
    for col, lo in (("n_units", min_units), ("n_occasions", min_occasions),
                    ("n_periods", min_periods), ("n_taxa", min_taxa)):
        if lo is not None:
            keep &= (pd.to_numeric(d[col], errors="coerce") >= lo).fillna(False)
    if multi_species is not None:
        keep &= (d["n_taxa"] > 1) if multi_species else (d["n_taxa"] == 1)
    if sample_floor is True:
        keep &= d["sample_floor"] == "meets"
    if licence is not None:
        keep &= licence_ok(d["licence"], licence)

    # Design attributes (#234): exact matches, read from metadata(), never recomputed here.
    def need(col):
        if col not in d.columns:
            raise H.EcoError(f"eco.filter(): this eco_meta has no `{col}` column; the design "
                             "attributes arrive with the eco_meta release after #234")
        return d[col]

    def exact(col, vals):
        if vals is None:
            return True
        return need(col).astype(str).isin([str(v) for v in _vals(vals)]) & need(col).notna()

    def flag(col, val):
        if val is None:
            return True
        x = need(col).astype(str).str.upper().isin(["TRUE", "T", "1"])
        return x if val else ~x

    def crossing(col, vals):
        if vals is None:
            return True
        want = {str(v) for v in _vals(vals)}
        x = need(col)
        return x.map(lambda s: pd.notna(s) and bool(want & set(str(s).split("+"))))

    keep &= exact("temporal_structure", temporal_structure)
    keep &= exact("multinomial_type", multinomial_type)
    keep &= exact("coordinates", coordinates)
    keep &= exact("taxon_inclusion", taxon_inclusion)
    keep &= exact("period_kind", period_kind)
    keep &= flag("has_trap", has_trap)
    keep &= flag("has_distance_bins", has_distance_bins)
    keep &= flag("is_edna", is_edna)
    keep &= flag("has_obs_covariates", has_obs_covariates)
    keep &= flag("detection_certainty", detection_certainty)
    keep &= crossing("occasion_kind", occasion_kind)
    keep &= crossing("state_kind", state_kind)
    if effort_declared is not None:
        e = need("effort_column").fillna("").astype(str) != ""
        keep &= e if effort_declared else ~e
    if collection is not None:
        from ._collections import collection as _one
        members = set()
        for c in _vals(collection):
            members |= set(_one(c, quiet=True))
        keep &= d["table"].isin(members)
    return d[keep].reset_index(drop=True)
