# eco for Python

Reads the [eco warehouse](https://ben-domingue.github.io/eco/) of ecological
detection data from Python with **no account or token**: occupancy surveys,
repeated counts, capture histories and community surveys, one long table per
deposit. It is the Python twin of the R package in [`Rpkg/`](../Rpkg): the same
anonymous Redivis CSV route, the same functions without the `eco_` prefix.

```bash
pip install "git+https://github.com/ben-domingue/eco#subdirectory=Pypkg"
```

Needs Python 3.9 or later, `pandas` and `numpy`. The import name is `eco`.

## Thirty seconds

```python
import eco

eco.list_tables()                                   # what is there
eco.filter(model_family="occupancy", min_units=30)
eco.info("schank_2015_tapir_occ")                   # dims, family, licence, citation

d = eco.fetch("schank_2015_tapir_occ")              # a pandas DataFrame: unit, taxon, y, ...
a = eco.to_array(d)
a["y"]                                              # 22 sites x 72 days; NaN = not surveyed
a["site_covs"]                                      # one row per site, from the unit_* columns
```

**A row exists exactly when a survey happened.** `y = 0` is surveyed and not
detected; a missing row (a `NaN` in the array) is not surveyed. Do not fill the
`NaN`s with zeros.

`a["y"]` is what PyMC, NumPyro or a hand-written likelihood wants: units by
surveys, with a third dimension for taxa in a community table.

## Functions

| | |
|---|---|
| `list_tables()`, `list_deposits()`, `metadata()`, `biblio()`, `tags()`, `tag_options()` | the corpus and its descriptions, from the `eco_meta` dataset |
| `filter(model_family=, response_type=, taxon_group=, protocol=, min_units=, multi_species=, licence=, collection=, ...)` | choose tables; the result goes into `fetch()` |
| `collections()`, `collection(name)`, `collection_members()` | named sets of tables that share a design, a field method or a source |
| `fetch(x)`; `taxa()`, `periods()`, `units()`, `traps()`, `survey_taxa()` | a table (one name: a DataFrame; several: a dict of them) and its side tables |
| `info(table)` | one table, or the corpus totals |
| `to_array()`, `to_ch()`, `order_eco()` | units x surveys [x taxa] arrays with covariates; capture-history strings; the standard's column order |
| `to_irw()` | the Item Response Warehouse view (`id`, `item`, `resp`, `cov_*`) |
| `cite(tables, format="text" or "bibtex", file=)`, `save_bibtex()` | cite the original deposits and papers, and eco |
| `version()`, `set_version(n)`, `reset_version()`, `manifest()` | pin a release, so a script reproduces what it read |
| `cache_dir()`, `cache_info()`, `clear_cache()`, `use_cache()` | the disk cache (`ECO_CACHE_DIR` moves it, `ECO_CACHE=0` bypasses it) |

A fetched DataFrame names its table and the Redivis version it came from in
`df.attrs`. Problems you can act on (no such table, no network, a table that
needs a login) raise `eco.EcoError`.

## Cite the people who collected the data

```python
tabs = eco.filter(taxon_group="Amphibians", min_units=30)
eco.cite(tabs)                                  # a reference list
eco.cite(tabs, "bibtex", file="eco_sources.bib")
```

One entry per source deposit and one per paper, then eco at the version read.
A paper that cites only eco gives the credit for the data to the warehouse.

## Large tables

Redivis serves at most 100 MB without a login, and some tables are bigger
(`needs_login` in `list_tables()`). For those `fetch()` uses the `redivis`
client and a free Redivis account:

```bash
pip install redivis
python -c "import redivis; redivis.authenticate()"   # once; or set REDIVIS_API_TOKEN
```

Without a login `fetch()` stops and says this; it never opens a browser itself.

## What differs from the R package

- No `unmarked` converters (`eco_to_unmarked()` and its inverses are R-only),
  no `eco_check()` (the validator is the separate `eco-validate` package, also
  Python), and no `eco_traits()`, `eco_stack()` or inverse converters yet.
- `to_array()` raises on a table with several rows per unit and survey (a
  `trap` column) instead of keeping one of them.
- Lists are sorted by code point, where R sorts by the session's locale, so
  `list_tables()` can order names with `_` and digits differently.
- Missing values are `""` and `NA` only, as in R; a unit called `None` or
  `null` stays a string.

## Tests

```bash
pip install -e "Pypkg[test]"
python -m pytest Pypkg/tests -q            # offline: Redivis is a dict of URLs
ECO_LIVE=1 python -m pytest Pypkg/tests -q # also reads Redivis
```

The Redivis dataset names live in `src/eco/_config.py`; the repository's
`tools/check_config_parity.py` keeps them equal to `redivis_config.py` and
`Rpkg/R/config.R`.
