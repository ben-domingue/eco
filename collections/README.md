# collections/

Collections are labelled groupings of tables (#15): camera-trap tables, repeat
detection surveys of sites, capture histories with trap locations, the datasets
that ship with R packages. A table belongs to as many as apply, so membership is
stored long, one row per table and collection.

**Adding a collection is a data change**: one line in `registry.csv`, and one
file in `curated/` if it has hand-picked members. Nothing changes in
`metadata/10_collections.R`, the R package or the site. Do not add a
per-collection branch anywhere.

| File | What |
|---|---|
| `registry.csv` | one row per collection: `collection` (slug), `label`, `kind`, `definition`, `rule`, `maintainer`, `added` |
| `curated/<slug>.csv` | hand-picked members: `table`, `basis`, `note`. Required when the rule is `curated`; otherwise unioned with the rule's members. `note` is for the reviewer and is not published |
| `../metadata/collections.csv` | written by stage 10: the registry plus `coverage`, `basis`, `n_tables` |
| `../metadata/collection_members.csv` | written by stage 10: `table`, `collection`, `basis` |

`coverage`, `basis` and `n_tables` are computed, never authored: stage 10
refuses a registry that carries them.

## Kinds

- `design`: the structure of the data (units, response, periods and occasions).
- `protocol`: the field method.
- `source`: where the data came from (a monitoring programme, an R package).
- `taxon`: reserved; `taxon_group` in the tags already filters the eight groups.

## Rules

A rule is one clause, or several joined by ` & ` (all must hold). A rule names a
column the pipeline already publishes and never recomputes one, so a collection
and `eco_filter()` cannot disagree. Design facts come from the design
attributes in `metadata/design_attributes.md`.

| Clause | Keeps a table when |
|---|---|
| `meta:has_trap` | that TRUE/FALSE column of `metadata.csv` is TRUE |
| `meta:unit_kind=site` | the column equals the value; `a\|b` is either. A crossing such as `method+spatial` matches each of its kinds |
| `meta:effort_column=*` | the column is not empty |
| `meta:n_periods>=10` | the numeric column is at least that |
| `var:treat` | the table has that column |
| `var_prefix:obs_` | the table has a column starting so |
| `tag:sampling_protocol=camera_trap` | that column of `tags.csv` equals the value (`a\|b` is either), case and separators folded |
| `biblio:source_via~NEON` | that column of `biblio.csv` matches the regular expression |
| `curated` | never by rule: members come only from `curated/<slug>.csv` |

Every rule but `curated` reads columns that every table has
(`tools/check_coverage.py` guarantees the rows), so its coverage is
`all-tables`. A table whose tags `status` is `do_not_publish` joins no
collection.

## Naming

Name a collection for the data or the field method, not for a model
(`repeated_counts`, not `n_mixture`), as the design attributes are. Say in the
definition which model the layout suits. The model the authors fitted is the
free-text tag `model_family`.

## Adding one

1. Add the line to `registry.csv`. Write the definition as the inclusion
   criterion.
2. `metadata/run_pipeline.sh 10` and read the counts it prints. The stage stops
   on an empty collection, an unknown column, or a curated file naming a table
   that is not in `metadata.csv`.
3. Commit `registry.csv` with `metadata/collections.csv` and
   `metadata/collection_members.csv`. CI reruns the stage and fails if the
   committed files differ.

Withdrawing a table that a curated file names stops stage 10: remove it from
`curated/*.csv` in the same PR.
