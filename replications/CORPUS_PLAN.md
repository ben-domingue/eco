# Replicating the eco corpus: draft plan

Draft, 2026-12-17, after the 17-paper pilot (summary: https://claude.ai/artifact/BMv5ndEDsanq3eCgibm3JM).
For Ben to think through; nothing here is decided. Open decisions are marked **D1**, **D2**, ...

## 1. What "the corpus" is

From `metadata/` at eco v27 (674 tables):

| | Tables | Papers |
|---|---|---|
| Linked to a paper (`doi_paper` in biblio.csv) | 419 | 312 distinct DOIs (73 papers feed more than one table; max 13) |
| No paper (agency monitoring, data papers, deposits without an analysis) | 255 | none; 74 of these are partitions (BBS by BCR etc.) |

A replication needs published numbers to match, so the unit of work is the **paper**, not the table:
312 papers. A paper with several eco tables is one replication that fetches all of them.

The 255 tables without a linked paper are not one group:

| Group | Tables | What they have |
|---|---|---|
| BBS partitions (USGS) | 74 | One national survey by BCR; only the BBS methods paper (Sauer et al., Condor), whose trend analyses are Bayesian and corpus-wide |
| GBIF sampling-event datasets | 41 | Monitoring networks and institutional surveys published as data; no analysis attached |
| Other USGS ScienceBase releases | 39 | Agency data releases, mostly 2024-2026; usually have a "related publication" not yet linked |
| NEON | 29 | Standardised monitoring; no paper by design |
| Other deposits (Zenodo, Dryad, Dataverse, EIDC, figshare, VLIZ) | 59 | 30 of the 59 dated 2025-2026: many likely in press or published after the build |
| R package datasets (CRAN) | 13 | Textbook data (Efford skinks, Royle ovenbird, MacKenzie weta, Stokes bunting, Kery MHB, ...), each from a book or paper |

**D1 (proposal):** CRAN datasets join the main list (replicable against the book or paper, like the
willow tit); the 98 recent deposits and ScienceBase releases get a search for a linked paper first
(Crossref/OpenAlex citations of the data DOI; ScienceBase related-publication field), which also fills
`doi_paper` in eco; BBS, NEON and GBIF (144) get at most a light check against the source's own
published summaries, which tests the build but not a model.

## 2. What the pilot taught us (and how the plan uses it)

1. **The method works and finds real problems.** 17 papers surfaced 12 eco issues (#219-#230), 9 of
   them real build or documentation errors (covariates on the wrong rows, a survey shipped short by two
   nights, two of three surveys dropped, covariates described as standardised that are not). That is
   the main payoff: replication is the strongest test of an eco build we have.
2. **Cost is roughly 120k agent tokens and 15-20 minutes per paper** (range 92k-278k; 8-95 minutes),
   plus coordinator review. Hard papers (MARK models, mixtures, 100-model tables) cost 2-5 times the
   median. Agents run in parallel; the pilot ran 5 at once on this machine without strain.
3. **Review is the bottleneck, not fitting.** Every agent page needed its headline claims re-derived
   (one agent's 'data problem' must be checked before it becomes an eco issue). That took the
   coordinator 5-15 minutes a paper and is where errors were caught (a miscounted coding gate, a wrong
   tier, a cached file committed).
4. **Some papers cannot be fit as published:** Bayesian-only analyses (Blount: raw summaries only),
   Program MARK (unavailable here; agents wrote the likelihoods, and checked them on simulated data),
   old package versions (tegu needed unmarked 1.2.5; Croose's AICs depend on unmarked < 1.5.1).
5. **Papers have errors too** (Lebreton CIs, Kéry SEs off by sqrt(2), weights summing to 1.03, MARK
   local optima that flip a paper's top model). The series reports these; it does not adjudicate them.
6. **Screen before replicating.** Blount cost a full agent run to learn it was Bayesian. A cheap
   screening pass would have caught it.

## 3. Pipeline

### Stage 0: screen every paper (cheap, ~10-15k tokens each)
One agent per batch of ~10 papers reads abstract + methods (not the whole paper) and records, per
paper, in `replications/corpus/screen.csv`:

- access: open access URL found (Unpaywall / PMC / Europe PMC) or paywalled
- engine: ML in R (unmarked, marked, secr, ...), Program MARK / PRESENCE / Distance, Bayesian
  (JAGS / NIMBLE / Stan / WinBUGS), other / none (a data paper)
- targets: rough count of printed model numbers about the eco tables (tables, appendices)
- fit: does eco support the analysis (the needed covariates and design are shipped)? A 'no' here is
  itself a finding (e.g. Lyngdoh's prey covariates), filed as a data-fix candidate
- tier: easy / hard / Bayesian / not replicable, with one line of reason
- est. cost: from the pilot's cost model (targets x engine)

Output: a ranked worklist and a budget, before any fitting. ~312 x 12k = ~4M tokens.

### Stage 1: replicate, in batches
- Batches of ~10 papers, 5 agents at a time, two papers per agent (as in the pilot).
- Order: the screen's easy tier first (cheap, high yield for eco fixes), then hard, then Bayesian.
- Each agent gets the same brief as the pilot (now written down: `README.md`, `compare.R`, the
  inclusion rule, the coding rule, never execute downloaded code, eco-only inputs).
- Each paper produces the same files and one page, as now.

### Stage 2: review (coordinator, then people)
- Coordinator: re-derive every claimed eco problem and every 'paper error' before it goes on a page
  or into an issue; screenshot every page; validate every result.json. As in the pilot.
- **D2: human review.** Proposal: a person checks a random 10% of scored rows per paper against the
  PDF (the table lists page and table for each), plus every row labelled `paper_error`. The pilot has no
  human-checked rows yet; this is the honest gap in it.

### Stage 3: feed back into eco
- Every eco problem becomes a `data fix` issue (as now), batched into the regular build batches.
- After a fix ships, rerun that paper's `replicate.R` (minutes, cached fits) and update its page: the
  series then documents the fix working (e.g. Smith eDNA should go from 18/50 to near-complete if eco
  ships the .inp histories).

## 4. Scale and cost (pilot rates; to revise after Stage 0)

| | Papers | Agent tokens | Wall-clock at 5 agents |
|---|---|---|---|
| Screen | 312 | ~4M | ~1 day |
| Replicate (easy + hard, ML) | ~200 (guess) | ~25-30M | ~1-1.5 weeks of agent time |
| Bayesian round | ~60-80 (guess) | unknown: MCMC runs are hours each | weeks of compute |
| Coordinator review | all | ~1M output + large cached context per batch | the real limit: ~20-30 papers a day |

The 312 includes papers that are data papers or whose analysis is not about the eco table; the
screen will cut the number. Bayesian share in the pilot: 1 of 17 fully Bayesian (plus the crossbill
deferred), but the pilot was selected for ML; the corpus share is surely higher.

## 5. Papers we cannot get

About 96 of the 312 DOIs are in fully open-access journals (Ecology and Evolution alone is 56); many
others have an open copy (PMC, author versions). **D3:** for the rest, does Ben fetch PDFs as in the
pilot (about 100-150 papers by guess: too many to do by hand), use library access some other way, or
do we score only what the open abstract, supplements and deposits print?

## 6. Engines

- **Program MARK.** Unreachable here (phidot.org times out). Pilot workaround: agents write the
  likelihood, check it on simulated data, and check it against the authors' MARK output when deposited.
  That worked (Hinneberg 34/36; Arso Civil survival matches) but costs more. **D4:** get MARK installed
  (someone downloads it by hand; it is free), which would make MARK papers cheap.
- **Old package versions.** Keep a library per version under `~/R/lib-<pkg>-<version>` (unmarked 1.2.5
  is there now) and record it in the engine line.
- **Bayesian.** **D5:** scope of the Bayesian round: rerun the authors' models (MCMC, long), or match
  posterior summaries to a tolerance tied to Monte Carlo error. Needs its own verdict rule.

## 7. Outputs

- One page per paper and the summary, as now. At 300 papers the summary needs filters (family,
  tier, verdict, eco-issue) and a table view instead of cards.
- **D6:** do the pages stay as Claude artifacts, or move to the eco Quarto site (`site/replications/`),
  built from the same `result.json` files? The site would make them part of eco's public record, with
  a link from each table's landing page to its replication.
- A paper-level `replication` field in each table's `__dataset.json` (verdict, match share, link)
  would let users see at fetch time whether a table reproduces its paper.

## 8. Contacting authors

The pilot found errors in papers and deposits (wrong file deposited, row orders scrambled, local
optima). **D7:** policy on telling authors. Proposal: only for problems that affect the deposit's use
(e.g. Blount row order, Smith .inp vs CSV), using the existing outreach rules (check SENDS ledger;
Thunderbird drafts; Ben sends).

## 9. Before starting

1. Ben's rulings on D1-D7.
2. Merge the `replications` branch (or keep it separate: **D8**).
3. Settle the pilot's open decisions (#222 #225 #226, vignette #224) so the rules are fixed before
   scale.
4. A human check of a sample of pilot rows (D2), to know the agents' error rate before trusting 300
   papers of it.
5. Write Stage 0's screening brief and run it on 20 papers to calibrate.

## 10. To ponder: does the agent model matter?

Idea (Ben, 2026-12-17; not decided). The pilot agents all ran on Opus 5.5. Before scaling, re-run a
few papers with the most capable model (Fable) to see whether model choice changes findings, error
rate, or cost per correct finding.

- **Papers:** ones where the answer is known and non-obvious: Blount (row-order mismatch), Moinet
  (10 vs 12 nights), Arso Civil (MARK local optima), Smith eDNA (CSV vs .inp), Croose or tegu (unmarked
  version dependence), plus one easy paper as a baseline.
- **Blind:** same brief as the pilot, no hint of what was found, output to a separate folder.
- **Score:** known finding surfaced? row-by-row agreement with the pilot (and who is right where they
  differ)? new true findings? claims that fail the coordinator's re-derivation? tokens and minutes.
- **Ideally 2 runs per model** per paper, to separate model from run-to-run variation.
- **Cost:** ~5 papers x 2 models x ~150k tokens = ~1.5M tokens (more if replicated; Fable costs more per token).
- **Caveat:** the papers are chosen for surprises, so the test leans to hard cases, which is where a
  stronger model would matter.

## 11. Proposed eco extensions (from the series)

A running list of things the replication series would need eco to hold that the standard (E9 scope)
does not cover today. Each entry: what it is, which papers asked for it, what it would unlock, and the
decision it needs. None is decided; each is an open decision for Ben, numbered **X1, X2, ...** so they
do not collide with D1-D8. Started 2026-12-18.

### X1. Trunk diameters (repeat measurements of marked trees)
- **Asked for by:** Katz et al. 2026, *Ecol Appl*, doi:10.1002/eap.70391 (tree growth after thinning
  and burning; 18,400 trees, 7 Sierra Nevada sites, 30 years). Not replicable now: no eco table.
- **What it is:** a continuous `y` (diameter, cm) per tagged tree per remeasurement. No current
  `responseType` fits, and none of E9's core likelihoods applies; it fails the E9 admission test
  (likelihood from key + `y` + one metadata field).
- **Options:**
  - (a) out of scope: log against `design_landscape.md` table C, as E9 says for held designs;
  - (b) admit what already fits: alive/dead at each remeasurement as a marked-plant
    capture-history table (in scope since the 2026-11-02 plants ruling), diameter as an `obs_` or
    `unit_` covariate. Unlocks survival and mortality papers, not growth papers;
  - (c) widen the standard: a new `responseType` (e.g. `measurement`) and a growth family in E9.
    Opens a large new domain (forest inventory, body-size series, biomass) that has its own homes,
    and dilutes eco's focus on imperfect detection.
- **Recommendation:** (a) for growth, (b) where a deposit has tagged-tree histories.

### X2. Phylogenies (a tree per taxon set)
- **Asked for by:** Frishkoff et al. 2014, *Science* 345:1343 (table `frishkoff_2014_costarica_birds_binom`):
  18 of the 20 Table S5 rows (PD, MPD, MNTD, evolutionary distinctiveness, diversification rates)
  need the bird phylogeny (medians over 500 trees from the Jetz et al. 2012 posterior). Frishkoff,
  de Valpine & M'Gonigle 2017 (*Ecology*, the phylogenetic occupancy model) is simulation-only, so it
  asks for nothing.
- **What it is:** taxon-level information, not survey data: it would sit beside `__taxa` (which already
  carries GBIF keys), like the trait joins of #35.
- **Options:**
  - (a) a corpus-level side resource keyed on `__taxa`, e.g. a tip-name crosswalk to
    published trees (Jetz birds, Upham mammals, Smith & Brown plants), with the trees fetched at use time
    (the #35 pattern: joined at use time, not stored);
  - (b) ship a tree per table (heavy, duplicates published trees, licence per source);
  - (c) leave it out: such rows stay excluded.
- **Caveat for replication:** papers that sample many posterior trees cannot be refit exactly unless the
  authors' own tree set is deposited; those rows would be unscored (simulation-based) even with (a).
- **Recommendation:** (a), a crosswalk plus a helper, following #35.

### How much data is out there (quick survey, 2026-12-18)
Orders of magnitude only: repository counts come from DataCite title and description searches (datasets
only), which over- and under-count; external figures are from the projects' own pages or papers.

**X1 and its relatives: repeated measurements of marked individuals**
| Source | Scale | Access | Note |
|---|---|---|---|
| eco itself | 24 capture-recapture tables already carry a size at each capture (`obs_length_mm`, `obs_weight_g`, `obs_svl_mm`, plant `obs_height_cm`): trout, toads, salamanders, NEON small mammals (12), two rare plants | shipped | growth of marked animals and plants is already in eco as covariates: a growth replication could run today without changing the standard |
| NEON vegetation structure (DP1.10098) | tagged trees remeasured for DBH at every NEON terrestrial site | open, CC BY, same API and token as eco's 29 NEON tables | the natural trunk-diameter pilot if X1(b) or (c) is ever taken |
| US Forest Inventory and Analysis (FIA) | national grid of permanent plots, every tree remeasured on a 5-10 year cycle | open, public domain | very large; one deposit by itself would dwarf eco |
| ForestGEO | 71 plots in 27 countries, ~7.3M trees, every stem 1 cm DBH and up, recensused about every 5 years (84 sites listed now) | by request per plot | not an open deposit |
| Dryad/Zenodo/figshare deposits | ~40 titled tree-diameter remeasurement datasets; ~110 whose description mentions DBH with remeasurement or permanent plots | open | the scale of a normal eco batch |
| Marked-animal growth deposits | ~70 capture-recapture datasets with growth, size or length in the title | open | mostly fits eco now (size as `obs_`) |
| Plant demography censuses (raw) | ~140 deposits titled plant demography or vital rates | open | size + survival of tagged plants (IPM data); eco holds two (Astragalus, Sclerocactus). COMPADRE/COMADRE hold matrices, i.e. model outputs: out of scope |
| Tree rings and dendrometers | ~54,000 DataCite records (mostly NOAA ITRDB series, one DOI each) | open | continuous growth of cores, no survey: a different kind of data altogether |

**X2 and its relatives: taxon-level information**
| Source | Scale | Note |
|---|---|---|
| Open Tree of Life synthesis | ~2.4M tips, ~113k of them placed by a published phylogeny (v14.7) | covers every eco taxon, but most invertebrate placements are taxonomy only |
| VertLife posterior trees | birds (Jetz et al. 2012), mammals (Upham et al. 2019), amphibians, squamates, sharks: thousands of species each, with posterior samples | covers eco's birds (253 tables) and mammals (207) almost entirely; this is what Frishkoff 2014 used |
| Fish Tree of Life (Rabosky et al. 2018); plant megatrees (Smith & Brown 2018, V.PhyloMaker) | most fish species; ~350k seed plants | covers eco's fish (36 tables) and plants (21) |
| Repositories | ~11,000 Dryad/Zenodo/figshare datasets with phylogeny in the title; ~60 explicitly dated species-level trees | study-specific trees: the source for invertebrate groups the megatrees miss |
| Traits (#35: AVONET, COMBINE, EltonTraits) | birds and mammals complete | the same join-at-use-time pattern, so one crosswalk serves both |

**Coverage of eco by group** (tables): birds 253, mammals 207, invertebrates 71, amphibians 55,
fish 36, plants 21, reptiles 18, multiple 13. A crosswalk to VertLife, the Fish Tree and a plant megatree
would cover about 9 tables in 10. Invertebrates (71 tables, but 15,000 taxon-table pairs, mostly
community surveys) are the gap.

**What the survey suggests**
- X1 is mostly already here for animals and rare plants (size at capture). What is missing is trees, and
  NEON vegetation structure would be the low-cost way in, through a pipeline eco already runs.
- X2 is a join, not a data build: the trees exist and are open; the work is a name crosswalk from
  `__taxa` (GBIF keys) to tip labels, plus a helper. It would serve both phylogenies and traits.
- New entries for this list: **X3 growth of marked animals** (no standard change needed: a vignette or
  replication on the 24 tables); **X4 plant demography censuses** (size + fate of tagged plants, ~140
  deposits; in scope as marked-plant capture histories with size covariates).

### Rows these would unlock in the pilot
| Extension | Paper | Rows excluded today |
|---|---|---|
| X1 (option b only) | Katz 2026 | none scorable (growth is the target) |
| X2 | Frishkoff 2014 | 18 of 20 Table S5 rows (Tables S2, S3, S6 also need the Bayesian habitat-affinity scores) |
