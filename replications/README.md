# Replications

Published analyses refit from eco tables, one paper per folder. Start with
[`../COLLABORATORS.md`](../COLLABORATORS.md) for orientation, then [`CORPUS_PLAN.md`](CORPUS_PLAN.md)
for the method, the pilot's lessons and the plan for the whole corpus.

Summary page: <https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM> (one page per paper, linked from it).
Feedback: [#218](https://github.com/ben-domingue/eco/issues/218).

## Rules (pilot, December 2026)

- **Data from eco alone.** Every number that enters a fit or a scored row comes from `eco_fetch()` at a
  pinned eco version (v27). Authors' files are used only to check the eco table, never to fill it in.
  Authors' code is read, never executed.
- **Targets from the paper alone**, typed into `published.csv` with page and table references.
- **Every printed deterministic number about the dataset is scored**; simulation-based numbers go to
  `unscored.csv`, and anything else left out goes to `excluded.csv` with a reason.
- **Every difference gets a cause** in `gaps.json`: `eco_build`, `paper_error`, `unstated_choice`,
  `software_default`, `data_subset` or `other`. An `eco_build` cause becomes an issue labelled
  `data fix`, listed in the folder's `issues.csv`.
- **Data gate first** (`data_gate.R`): eco against the deposit, then the deposit against the paper.
  eco differing from the deposit, or a material deposit-vs-paper difference, stops the replication
  (`gate.json` says why). Run it again if a data problem surfaces mid-fit.
- **Maximum likelihood only** in the pilot, for speed; a Bayesian round comes later.
- Verdicts are set by `compare.R` and are under revision after feedback (#218).

## Files

| File | What |
|---|---|
| `<table>/replicate.R` | fetch, fit, score; run from the repo root |
| `<table>/published.csv`, `result.json`, `gaps.json`, `excluded.csv`, `unscored.csv`, `coding.csv`, `issues.csv` | targets, scored rows, causes, exclusions, eco issues |
| `data_gate.R` | `data_gate()`, `gate_check()`: the data check before scoring; writes `gate.json` |
| `compare.R` | `write_result()`: verdicts and `result.json` (refuses to write after a gate stop) |
| `schema.json` | the `result.json` schema |
| `render.py`, `render_index.py` | the per-paper pages and the summary page |
| `registry.json`, `costs.json`, `decisions.json` | the paper list, agent cost per paper, open decisions |
| `REPAIR_HANDOFF.md` | the eco fixes the pilot found, sorted, with checks |
| `CORPUS_PLAN.md` | the plan for replicating the whole corpus, and proposed eco extensions |

Paper PDFs live in `replications/papers/`, which is gitignored. Cached model fits (`*.rds`) are
gitignored too.
