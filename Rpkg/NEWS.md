# eco 0.1.0

`array_to_eco()` (and so `umf_to_eco()` and `mpois_to_eco()`) says when a site
has no non-NA cell: such a site has no rows (E4), and its `site_covs` go with
it unless the caller ships them in a `__units` table (ben-domingue/eco#219).

`eco_taxa()`, `eco_periods()`, `eco_units()` and `eco_traps()` return rows
sorted by their key; Redivis serves them in no fixed order (ben-domingue/eco#229).

`eco_stack(partition, taxa = NULL, fill_zeros = FALSE, exact = FALSE)`
reassembles a deposit shipped split by its regional strata (`partition_of` and
`partition_by` in `eco_metadata()`; ben-domingue/eco#72): one table per region,
the `_exact` siblings with `exact = TRUE`, side tables as attributes, and with
`fill_zeros = TRUE` explicit zeros for taxa absent from a region, allowed only
when every part is a `recorded` complete list with no `__survey_taxa`.

`eco_filter()` gains `licence`: SPDX ids, or `"permissive"` (public domain, CC
BY, ODC-By, UK OGL: commercial use allowed, attribution at most) or
`"public-domain"`. Results carry a `licence` column (ben-domingue/eco#153).

`eco_cite(tables, format = c("text", "bibtex"), file = NULL)` cites the sources
behind a set of tables: one entry per source deposit and one per paper, not one
per table, with stable BibTeX keys (the deposit's first table name), then eco
itself at the version read (ben-domingue/eco#149). `eco_save_bibtex()` is now
`eco_cite(tables, "bibtex", file)`, so its entries are deduplicated and end with
eco's. The first `eco_fetch()` in a session prints a one-line reminder to cite
the original deposits; `options(eco.cite_reminder = FALSE)` silences it.

`eco_list_deposits()` lists the source deposits, one row per DOI or archive
record, with the number of tables built from each and their names, over the
same released tables as `eco_list_tables()`. `eco_info()` with no table now
reports "N tables from M deposits". The package help (`?eco`) defines table,
core, side table, deposit, shard and entry (ben-domingue/eco#10).

The core tables are split across Redivis datasets (`eco`, `eco_2`, ...), since
Redivis caps one at 1000 tables. Every reader searches them newest-first, so
nothing changes for a user; `eco_list_tables()` gains a `dataset` column, a
fetched table an `eco_redivis_dataset` attribute, and `eco_version()` one tag per
shard. A pinned version reads each shard at the tag the manifest records, and a
shard with no tag there was not part of it.

`eco_traits()` fetches body mass from AVONET (birds) and COMBINE (mammals) into
the package cache and joins it onto a table's `__taxa` by scientific name
(ben-domingue/eco#35). Nothing from either source is stored in eco; `readxl` is
needed for AVONET's xlsx.

First release (ben-domingue/eco#7). Reads `datapages.eco` and `datapages.eco_meta`
anonymously over Redivis' CSV endpoint; disk cache; version pinning through the
release manifest; converters moved here from `converters/eco_standard.R`, which
now sources this package's `R/convert.R` so the build scripts and the package
share one implementation.
