"""eco: read the warehouse of ecological detection data, without a login.

    import eco
    eco.list_tables()                                  # what is there
    f = eco.filter(model_family="occupancy", min_units=30)
    d = eco.fetch("schank_2015_tapir_occ")             # a pandas DataFrame
    a = eco.to_array(d)                                # a["y"]: units x surveys, NaN = not surveyed
    eco.cite(["schank_2015_tapir_occ"])                # cite the people who collected it

A table is long: one row per survey of a `unit` (site or individual) for a
`taxon`, with the observation in `y`. **A row exists exactly when a survey
happened**: `y = 0` is surveyed and not detected, a missing row is not
surveyed. The standard is at https://ben-domingue.github.io/eco/standard.html.

The R package `eco` has the same functions under `eco_` names
(`eco_fetch()`, `eco_filter()`, ...), plus the `unmarked` converters.
"""
__version__ = "0.1.0"

from ._cache import cache_dir, cache_info, clear_cache, use_cache
from ._cite import cite, save_bibtex
from ._collections import collection, collection_members, collections
from ._convert import order_eco, to_array, to_ch, to_irw
from ._fetch import fetch, info, periods, survey_taxa, taxa, traps, units
from ._filter import filter
from ._http import EcoError
from ._meta import biblio, list_deposits, list_tables, metadata, tag_options, tags
from ._version import manifest, reset_version, set_version, version

__all__ = [
    "EcoError", "biblio", "cache_dir", "cache_info", "cite", "clear_cache", "collection",
    "collection_members", "collections", "fetch", "filter", "info", "list_deposits",
    "list_tables", "manifest", "metadata", "order_eco", "periods", "reset_version",
    "save_bibtex", "set_version", "survey_taxa", "tag_options", "tags", "taxa", "to_array",
    "to_ch", "to_irw", "traps", "units", "use_cache", "version",
]
