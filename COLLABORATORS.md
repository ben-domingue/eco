# Getting oriented in eco

A short guide for collaborators joining the project. It says what eco is, where each part lives, how
to look at the data and the replications yourself, and where to send feedback.

## What eco is

eco is a warehouse of ecological survey data: occupancy, repeated counts, capture histories and
community surveys, harmonised into **one long table per source deposit**. The columns are
`unit`, `taxon` and `y`, plus `period` and `occasion`. It is modelled on the Item Response Warehouse
(IRW): a site or a marked individual "answers" each taxon, as a respondent answers items. There are
674 tables at release v27. They are built from public deposits (Dryad, Zenodo, USGS, GBIF, NEON, R
packages, ...), one R script per deposit, and served from Redivis.

What eco should and should not hold is under discussion in
[#233](https://github.com/ben-domingue/eco/issues/233), which also lists the current scope and the
model families with table counts.

## Where things live

| What | Where |
|---|---|
| The rules: what a table must look like, what is in scope | [`standard.md`](standard.md) (clauses E1-E10) |
| How the repo fits together, and which document wins | [`ARCHITECTURE.md`](ARCHITECTURE.md) |
| How a table is built from a deposit | [`processing_guide.md`](processing_guide.md); each `data/<table>.R` script header records the source, licence, paper, mapping and what was left out |
| Per-table metadata | `output/<table>__dataset.json`; corpus-wide in `metadata/metadata.csv`, `metadata/biblio.csv` (papers and DOIs), `metadata/tags.csv` (model family, taxon group) |
| The data | Redivis, read with the R package (below); tables are not stored in git |
| The website | <https://ben-domingue.github.io/eco/>: table pages and vignettes |
| The replication series | branch [`replications`](https://github.com/ben-domingue/eco/tree/replications), folder `replications/`; summary page <https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM> |

## Reading the data

```r
remotes::install_github("ben-domingue/eco", subdir = "Rpkg")
library(eco)
eco_set_version(27L)                        # pin a release, as the replications do
d <- eco_fetch("lebreton_1992_dipper_cjs")  # the long table
eco_taxa("lebreton_1992_dipper_cjs")        # side tables: eco_periods(), eco_units(), eco_traps()
eco_list_tables()                           # everything, with metadata to filter on
```

Reading is anonymous: no Redivis account is needed. Converters such as `eco_to_unmarked()` turn a
table back into the frame a model package expects. See [`Rpkg/README.md`](Rpkg/README.md).

## The replication series

17 published analyses were refit from eco tables (December 2026 pilot). Each folder
`replications/<table>/` holds:
- `replicate.R`: fetches from eco at a pinned version, fits, and scores;
- `published.csv`: the paper's numbers, typed from the paper, with page and table references;
- `result.json`: every scored row, published value next to ours, with a verdict;
- `gaps.json`: a cause for every difference;
- `excluded.csv`, `unscored.csv`: what was left out, and why.

The method and its open questions are in `replications/CORPUS_PLAN.md`. The verdict rules are in
`replications/compare.R` and are under revision after the first round of feedback (#218).

To rerun one, from the repo root on the `replications` branch:

```bash
Rscript replications/lebreton_1992_dipper_cjs/replicate.R
```

Some scripts need extra packages (unmarked, marked, secr, RMark, TMB), and a few need fitted-model
caches that are not committed; the slow ones (the SCR papers) take hours from scratch. Paper PDFs are
not in the repo.

The replications were carried out by AI (Claude) agents. A coordinating session checked their main
claims and every data problem they reported, but no person has yet checked individual rows. That
kind of check is among the most useful things a collaborator can do.

## Using Claude (or another agent) on the repo

[`CLAUDE.md`](CLAUDE.md) orients a coding agent: commands, conventions and which document wins.
Cloning the repo and pointing Claude Code at it is the quickest way to ask questions such as "how was
table X built?", "which tables fit a robust-design model?", or "rerun the Moinet replication with 12
nights".

## Feedback

- Replications, the method or any result: [#218](https://github.com/ben-domingue/eco/issues/218).
- Scope (what eco should hold): [#233](https://github.com/ben-domingue/eco/issues/233).
- A problem in a specific table: open an issue naming the table. Data errors get the `data fix`
  label.
- Pull requests are welcome. Nothing in the repo publishes data: releases are a manual step on
  Redivis.
