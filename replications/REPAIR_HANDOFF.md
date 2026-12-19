# Handoff: repairing eco tables flagged by the replication series

For a session or person repairing tables. It is self-contained: read it, then the issues it links.
Written 2026-12-19, from the 17-paper replication pilot (#218).

## Background in three lines

The pilot refit published analyses from eco tables and traced every difference to a cause. Twelve
issues came out of it. Some are build errors, some are documentation errors, one is an R package bug,
and some are judgement calls that need Ben. This note sorts them, says what to change and how to check
it, and lists the release steps. The replication scripts live on branch `replications`
(`replications/<table>/replicate.R`); each one is the check for its table.

## How to work

- **Follow CLAUDE.md.** A worktree off `origin/main` for the batch (fetch first; no stacking), one PR,
  commit only your own files, reference the issue in each commit (`#230`).
- **The script is the processing record.** Change `data/<table>.R`, including its header text where
  that is wrong, and add an assertion for the fact you fixed, so a regression fails loudly.
- **Rebuild, validate, upload in one sitting:** `Rscript data/<table>.R`, then
  `python3 -m eco_validate.cli output/<table>.csv -v --irw`, then the uploader (`upload/README.md`).
  `red_up_eco.py` writes a draft; Ben publishes.
- **Every change to a published table is a correction:** after Ben publishes, a row in
  `releases/table_changes.csv` (kind `correction`, the issue number, the new `eco_version`). A note that
  changes no data goes in `releases/data_notes.csv`, or in the table's `notes`.
- **Close each issue** with the PR and a one-line result of the check below.
- **Then tell the replication series,** on #218 or to the coordinating session: the replications pin
  eco v27 (`eco_set_version(27L)`), so each affected paper is rerun on the new version and its page
  updated.

## Group A: build errors (change the data; rebuild)

### #230 `moinet_2024_nz_mouse_scr`: spring 2017 ships 10 nights, the survey ran 12
- **Cause:** the build maps the authors' `noccasions = c(10,10,10,10,12,12,12,12)` grid-major. The
  authors' script orders sessions session-major (`session2 <- rep(c("s1","s2","s3","s4"), times = rep(2,4))`),
  so the deposit's sessions 1, 3, 4, 5 have 10, 10, 12, 12 nights, not 10, 10, 10, 12.
- **Fix:** nights per session `c(10, 10, 12, 12)`. Period 3 gains `y = 0` rows for nights 11-12 at every
  trap operated (no captures fall on those nights). Correct the header line "10 nights in sessions 1,
  3, 4 and 12 in session 5". Add an assertion: 432 trap nights per grid in period 3 (the paper's Table 1).
- **Check:** the paper's model a1 (secr, conditional likelihood, half-normal) on the rebuilt table
  gives logLik -1362.1162, AIC 2746.232, AICc 2747.443 (paper: -1362.12, 2746.23, 2747.44).
  `replications/moinet_2024_nz_mouse_scr/replicate.R` does this; its fits are cached, so a rerun takes
  minutes.

### #220 `chandler_2009_alfl_removal`: ships survey 1 of 3
- **Cause:** the build ships survey 1 only ("as in the vignette"); `unmarked`'s `alfl.csv` and
  `alflCovs.csv` hold all three surveys, with time and date for each.
- **Fix:** ship all three surveys. Proposal: `period` = survey, removal intervals as occasions (what
  `gmultmix` expects), and `obs_time` and `obs_date` per survey. Check the table name and design tag
  still fit, and check E9's removal form (`multinomial_cell`, `multinomialType = removal`).
- **Note:** the paper has 89 plots over 2005-2006; the package has the 50 plots of 2005. No rebuild
  recovers the rest, so the replication will still stop at the data gate on the plot count. Say so in
  `notes`.
- **Check:** detection effects from all three surveys near t -0.49, d -0.78, t×d -0.28 (the replication's
  side check).

### #221 `hamm_2013_satyr_ds`: one site under two `cluster_id` labels
- **Cause:** `cluster_id` copies the spreadsheets: "Liberty" on 4 July, "JCC" on 6, 7, 8 and 12 July.
  The paper and the author's script treat them as one site, JCC (A = 8.321 ha).
- **Fix:** one label for the site (JCC), with the deposited label kept in notes. Also add to `notes`:
  the author's script read csv files (`ds_Lib_4a/6a/7b/8b/12b_Jul.csv`) that are not deposited, and on
  7, 8 and 12 July the deposited data differ from the paper's Fig. 3.
- **Check:** `uniqueN(cluster_id)` for the satyr site is 1.

### #219 `kery_2005_mallard_count`: covariates of never-surveyed quadrats
- **Cause:** 4 of the 239 quadrats were never surveyed, so under E4 they have no rows, and their
  covariates (elev, length, forest) are dropped (listed in `notShipped`). The paper's abundance totals
  run over all 239.
- **Fix:** a `__units` side table with the `unit_*` covariates of all 239 quadrats. The core table stays
  survey-only. The standard already allows this: `__units` is "the sampling frame: `unit_*`,
  coordinates, including units never surveyed" (standard.md, side-table list). Worth a sweep later:
  other tables built from a matrix with all-NA rows may have dropped such units the same way.
- **Check:** N_total for the four Table 1 models: 91.0, 102.7, 82.7, 112.5, against the paper's 91.0,
  103.7, 82.7, 112.5. The second model stays 1 off for other reasons.

## Group B: documentation (no data change)

### #227 `kery_2008_willowtit_occ`: covariates described as standardised
- `unit_length` is log route length in km (mean 1.6, SD 0.28), and `obs_date_doy_std` has SD 1.6. The
  values are faithful to `unmarked`'s `widewt.csv`; the header, `covariateNote` and dictionary are wrong.
- Also fix the abstract: the willow tit analysis is Royle & Dorazio (2008) ch. 3, not AHM1 ch. 10.

### #223 `croose_2019_michigan_mustelid_dynocc`: `unit_dea_std` is a proportion
- Values 0.007-0.86, not a z-score. Either rename it (`unit_dea_prop`: a column rename breaks users'
  code and is a correction) or document it in the dictionary and notes. **Lean: document now; rename
  only with other changes to this table.**
- Optional note: the paper's colext AICs need `unmarked` < 1.5.1 (1.5.1 changed how missing sessions
  are handled; this table has 18 unsurveyed cell-sessions).

### #228 `leith_2022_africanpenguin_ms`: a note for users
- The paper fixes p(N, 2014) = 0 and psi(P→N) = 0, but 42 histories in the table (= the deposit) have
  probability zero under those fixes (38 birds seen as N in 2014, 4 direct P→N moves). Add a
  `data_notes.csv` row. The table is faithful; no data change.

### #224 occupancy vignette: willow tit citation
- `site/vignettes/occupancy.qmd` cites AHM1 ch. 10-11; the source is Royle & Dorazio (2008) ch. 3.
  Fix the wording, and point to the replication (#3 in the series).

## Group C: R package

### #229 `eco_periods()` returns rows unsorted
- Sort by `period` in `eco_periods()`, and check the other side-table getters (`eco_units()`,
  `eco_traps()`, `eco_taxa()`) for the same. Add a test. Run
  `R CMD INSTALL Rpkg && Rscript -e 'testthat::test_local("Rpkg")'`.

## Group D: waiting on Ben (do not act; listed so nothing is lost)

| Issue | Table | The decision |
|---|---|---|
| #222 | `blount_2025_neturkiye_carniv_count`, `blount_2025_neturkiye_lynx_occ` | The count matrices and the covariate sheet are probably not in the same row order, so `unit_*` and `cluster_id` are likely attached to the wrong histories. Write to the authors? Until then, withdraw or flag the covariates? |
| #225 | `smith_2019_greatbasin_csf_edna` | The paper analysed the `.inp`, which differs from the CSV eco ships in 4 detections. Ship the `.inp` histories, or keep the CSV and say so? Ask the authors? |
| #226 | `lyngdoh_2023_spiti_carniv_occ` | Ship the undocumented prey covariates (Small_prey, Large_prey)? Left out on purpose as possibly derived from the same cameras. |

## Suggested order

1. #230 (clear fix, strong check), #229 (small, package-only), then the Group B notes, which need no
   rebuilds.
2. #221 and #220 (rebuilds with a design choice: show the PR to Ben).
3. #219, then the sweep for other tables that dropped never-surveyed units.
4. Group D when Ben rules.

One PR for Groups A-C is fine.
