# Design attributes: the contract (#234)

These columns of `metadata/metadata.csv` describe a table's design. Users combine them to
filter, and the site, `eco_filter()` and the collection rules of #15 read them.
`metadata/01_metadata.R` writes them, and nothing else computes them.
`tools/check_design_attributes.py` (CI) is a second implementation of this page. It fails
if `metadata.csv` disagrees with it, and it asserts the invariants below. Change this
page, `01_metadata.R` and the check together.

Rules for every attribute:

1. **A pure function of `__dataset.json`**: its declared fields, `columns`, `sideTables`
   and `summary`. Nothing reads a table CSV (#88), and nothing inspects values to
   second-guess a declared level: a column's prefix (`unit_`, `obs_`) is its level (E5).
2. **Named for the data, never for a model.** `temporal_structure = periods_and_occasions`,
   not "robust design". The model the authors fitted stays in the free-text tag
   `model_family`.
3. **"Not declared" is never written as false.** Where the source field can be silent,
   the attribute says so (`effort_column` empty, `coordinates = not_declared`).
4. **Independent facets, no single design label.**

## The contract

All attributes are table-level. "Positive" and "negative" name one table that has the
value and one that doesn't. The negative is a near miss where possible.

| Column | Values | Rule | Positive | Negative |
|---|---|---|---|---|
| `unit_kind` | `site`, `individual` | `unitKind` | `addis_2026_rmap_amph_dynocc` (site) | `ademola_2021_ukaguru_praomys_cjs` (individual) |
| `response_type` | E2 vocabulary | `responseType` | `amir_2022_seasia_coabundance_count` (`count`) | `addis_2026_rmap_amph_dynocc` (`detection`) |
| `occasion_kind` | E8 vocabulary; a crossing is the two kinds joined by `+`, outer first | `occasionKind` verbatim (a list in 14 tables). A filter on one kind must also match the crossings that contain it | `allen_2021_nj_lanternfly_edna` (`method+spatial`) | `ademola_2021_ukaguru_praomys_cjs` (`none`) |
| `temporal_structure` | `none`, `occasions`, `periods`, `periods_and_occasions` | Whether `period` and `occasion` appear in `columns`. Applies to every table, site or individual. Says nothing about what a period is (a year, a visit, a session: #234 PR B) | `arsocivil_2019_scotland_dolphin_rd` (`periods_and_occasions`) | `bradferlawrence_2025_ukwood_plant_comm` (`none`) |
| `multinomial_type` | `removal`, `double_observer`, `dep_double_observer`, empty | `multinomialType`; empty when absent | `chandler_2009_alfl_removal` (`removal`) | `bedson_2021_holmemoss_hare_cam_ds` (a `multinomial_cell` table with distance bins: empty) |
| `has_distance_bins` | TRUE, FALSE | `distanceBreaks` present | `bedson_2021_holmemoss_hare_cam_ds` | `chandler_2009_alfl_removal` (`multinomial_cell`, no bins) |
| `has_trap` | TRUE, FALSE | `trap` in `columns` | `augustine_2018_bobcat_scr` | `ademola_2021_ukaguru_praomys_cjs` (individuals, no trap key) |
| `is_edna` | TRUE, FALSE | `samplingProtocolCode` is `eDNA` (the only DNA code in use; metabarcoding and qPCR deposits both carry it) | `allen_2021_nj_lanternfly_edna` | `addis_2026_rmap_amph_dynocc` (visual and call surveys) |
| `multi_species` | TRUE, FALSE | `summary.n_taxa > 1` | `addis_2026_rmap_amph_dynocc` | `ademola_2021_ukaguru_praomys_cjs` |
| `taxon_inclusion` | `recorded`, `target`, `single` | `taxonInclusion` | `addis_2026_rmap_amph_dynocc` (`target`) | `barea_2021_sierran_butterfly_exact_count` (`recorded`) |
| `effort_column` | a column name, or empty | `effortColumn`. Empty means **not declared**, not "no effort recorded": see the audit below | `bedwell_2020_sierranevada_edna_binom` (`obs_trials`) | `doyle_2025_chinalake_tortoise_scr` (has `obs_effort`, a usage category, declares none: empty) |
| `coordinates` | `none`, `as_published`, `coarsened`, `not_declared` | No coordinate column in `columns`, the `__units` header or the `__traps` header → `none`. Otherwise `coordinatesCoarsened.value`: false → `as_published`, true → `coarsened`, null → `not_declared` | `azzurro_2022_med_climatefish_count` (`coarsened`) | `kery_2016_swiss_squirrel_occ` (coordinates present, `coordinatesCoarsened` null: `not_declared`) |
| `has_obs_covariates` | TRUE, FALSE | Some `obs_` column in `columns` other than the `effortColumn`, `obs_trials`, the `subsampleColumn` and `obs_date_doy` (the stand-in for `date`, E8). `obs_removed` counts: losses on capture are an observation-level fact. This is the covariate level as declared by the prefix, for every table (for individuals: values that vary between captures) | `bedson_2021_holmemoss_hare_cam_ds` | `bedwell_2020_sierranevada_edna_binom` (its only `obs_` column is `obs_trials`) |
| `period_kind` | `year_or_season`, `session`, `visit`, `other`, empty | `periodKind` (E8); empty exactly when there is no `period` column. Says what one step of `period` is | `kery_2010_crossbill_dynocc` (`year_or_season`) | `chandler_2009_wmnf_cswa_removal` (`visit`, not a season) |
| `n_units_multi_period` | an integer from 0 to `n_units`, or empty | `summary.n_units_multi_period`: the number of units with a row in two or more periods; empty exactly when there is no `period` column. The denominator is `n_units`. A count and nothing else: no multi-season flag is derived from it. `n_periods > 1` does not say that any unit recurs, and this does. For tables whose units are individuals with at-risk rows (E4.4) it is close to `n_units` by construction | `kery_2010_crossbill_dynocc` (267 of 267 quadrats, 9 years) | `fiss_2024_pennsylvania_birds_count` (two years stacked, each of 573 points surveyed in one: 0) |
| `state_kind` | E2 `stateKind` vocabulary; a crossing is the two kinds joined by `+`; empty | `stateKind` (E2); empty exactly when `responseType` is not `state` | `mccrea_2010_kattegat_cormorant_ms` (`biological_state+location`) | `glorioso_2025_atchafalaya_calls` (`ordinal`: empty) |
| `detection_certainty` | TRUE, FALSE | `detectionCertainty` present (a confirmation survey by a second method, E9) | `chambert_2018_plethodon_fpocc` | `ferguson_2015_macon_bawa_fpocc` (false-positive states coded in `y`, no declared confirmation method) |

**A coordinate column** is a column of the core table, `__units` or `__traps` whose name
matches this pattern, case ignored:

```
^(unit_|obs_|period_)?((cell_)?(decimal)?(lat|latitude|lon|long|longitude)
  | (utm[0-9]*_|ces_|rt90_)(x|y) | (utm[0-9]*_|ces_|rt90_)?(easting|northing)(_m)?)$
or  ^(unit_|obs_|period_)[xy](_m|_km|_unspecified_crs)?$
```

A bare `x` or `y` needs its level prefix, because the core column `y` is the response.
In `__traps` a bare `x`, `y`, `x_m` or `y_m` is the trap position (`^[xy](_m|_km)?$`), as
in every SCR table in the corpus.

`has_coordinates` is kept as an alias, TRUE exactly when `coordinates` is not `none`
(`not_declared` counts as having coordinates), because `eco_meta` readers know it by
name; its older, narrower name pattern is retired. `status.json`'s `n_with_coordinates`
counts the same tables. Kept alongside and outside this contract: `has_effort` (true when
`effortColumn` is declared **or** a column's name looks like effort) and
`coordinates_coarsened`.

## Effort audit (2026-12-19, #234)

Tables with an effort-looking column that declare no `effortColumn`, and why, as ruled:
- `doyle_2025_chinalake_tortoise_scr`: `obs_effort` is a usage category, not a quantity.
- `howe_2022_ontario_bear_scr`: `obs_effort_days` is NA in 26 sessions, so it cannot stand
  as the table's effort.

Declared after the audit: `fraticelli_2026_zakouma_carniv_occ` (`obs_effort_days`),
`mizel_2018_alaska_sparrows_count` (`obs_effort`), `cortes_2023_sabor_fish_count`
(`obs_effort`, the source's `samplingEffort`).

## Invariants (asserted in CI)

- Every `multinomial_cell` table has `multinomial_type` or `has_distance_bins`.
- `has_trap` is TRUE exactly when `__traps` is in `sideTables`.
- `occasion_kind = none` exactly when `temporal_structure` is `none` or `periods`.
- A declared `effort_column` is a column of the table.
- `period_kind` is non-empty exactly when the table has a `period` column.
- `state_kind` is non-empty exactly when `response_type = state`.
- `n_units_multi_period` is non-empty exactly when the table has a `period` column, and then `0 <= n_units_multi_period <= n_units`.

## Baseline (2026-12-19, 678 tables, published plus the eco_2 draft, after the #235 repairs)

These counts move with every batch, so they are a record here, not an assertion.
`python3 tools/check_design_attributes.py --counts` prints the current ones.

| Column | Counts |
|---|---|
| `unit_kind` | site 455, individual 223 |
| `response_type` | detection 349, count 222, state 57, binomial_count 24, multinomial_cell 21, ordinal 5 |
| `occasion_kind` | time 426, none 167, spatial 45, cell 21, method 7, observer 4; crossings: method+spatial 4, spatial+method 4, time+method 4, time+observer 2, observer+time 2 |
| `temporal_structure` | site: none 14, occasions 125, periods 24, periods_and_occasions 292; individual: none 4, occasions 30, periods 125, periods_and_occasions 64 |
| `multinomial_type` | removal 7, double_observer 3, dep_double_observer 1 |
| `has_distance_bins` | 13 |
| `has_trap` | 46 |
| `is_edna` | 26 |
| `multi_species` | 331 |
| `taxon_inclusion` | single 347, recorded 226, target 105 |
| `effort_column` | declared in 102 (`obs_trials` 24) |
| `coordinates` | none 348, as_published 198, coarsened 123, not_declared 9 |
| `has_obs_covariates` | 392 |
| `detection_certainty` | 4 |
