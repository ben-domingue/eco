# Replications

One published analysis refit from one eco table per folder. Each folder holds
`replicate.R` (fetch from Redivis at a pinned eco version, then fit), `fit.json`
(our estimates), and `published.csv` (the paper's numbers, typed from the PDF
with page and table references). Each replication becomes one private artifact.
Plan: ~/.claude/plans/i-want-to-map-moonlit-llama-*.md.

Targets come from the paper itself, never from package vignettes or memory
(Ben, 2026-12-17). PDFs go in `replications/papers/` (gitignored; the folder lives in the main Dropbox checkout and is symlinked into worktrees).

## Papers needed

Paywalled (Ben to supply):

| # | table | paper |
|---|---|---|
| 1 | lebreton_1992_dipper_cjs | Lebreton et al. 1992 Ecol Monogr 62:67, doi:10.2307/2937171 |
| 2 | kery_2005_mallard_count | Kéry, Royle & Schmid 2005 Ecol Appl, doi:10.1890/04-1120 |
| 3 | kery_2008_willowtit_occ | Kéry & Royle 2016 AHM1 ch. 10 (or Kéry 2008 Auk 125) |
| 4 | kery_2010_crossbill_dynocc | Kéry & Royle 2021 AHM2 ch. 4 (MHB crossbill) |
| 5 | chandler_2009_alfl_removal | Chandler, King & DeStefano 2009 Auk 126, doi:10.1525/auk.2009.08083 |
| 6 | hamm_2013_satyr_ds | Hamm 2013 Insect Conserv Divers, doi:10.1111/icad.12017 |
| 8 | smith_2024_florida_tegu_dynocc | Smith et al. 2024 Southeast Nat 23(4), doi:10.1656/058.023.0402 |
| 16 | moinet_2024_nz_mouse_scr | Moinet et al. 2024 J Appl Ecol, doi:10.1111/1365-2664.14714 (check OA) |

Open access (fetch directly): 7 betancur (10.59517/oc.e383), 9 hastings
(10.1098/rsos.170665), 10 blount (10.1371/journal.pone.0320768), 11 lyngdoh
(10.1002/ece3.10040), 12 smith 2019 (in queue/papers/), 13 leith
(10.1002/ece3.9255), 14 arsocivil (10.1002/ece3.4772), 15 hinneberg
(10.1002/ece3.9140), 17 mattioli (10.1186/s12983-018-0281-x).

## Status

| # | table | fit | target | verdict |
|---|---|---|---|---|
| 1 | lebreton_1992_dipper_cjs | done (marked) | Tables 10-12, pp. 87-88 | partial, 22/23 match; CJS AIC off by 2 (parameter count, software default). Artifact 8a540247-cbde-45e0-be8d-719d6972b630 |

## Building a page

    Rscript replications/<table>/replicate.R      # writes result.json (via compare.R)
    python3 replications/render.py <table>        # writes index.html (gitignored)

Copy index.html into the session scratchpad before publish_files (the artifact
client cannot attach files under ~/eco-repl).

## Artifacts (private)

- Series summary: slug 53e6f9ab-4e51-4ab0-8af9-f3b19c07a816 (render_index.py; links live in registry.json)
- 1 dipper: 8a540247-cbde-45e0-be8d-719d6972b630 (22/23)
- 2 mallard: 0a8b92fd-51ae-4ea9-ab4d-4d62f689a7e2 (24/33; all fit inputs from eco; N_total gap = eco lacks the 4 unsurveyed quadrats' covariates)

## Rules learned

- Every number entering a fit or a scored row comes from eco_fetch(). Authors' files only check eco.
- Never execute downloaded code (authors' .R): read data out of it as text.
- predict() row order is not time order (marked): select by occasion.

## Feedback

All feedback on the series and on individual replications: https://github.com/ben-domingue/eco/issues/218 (linked from every page).
