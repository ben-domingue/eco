# The eco data standard, v1.1-draft

*2026-11-01; v1.1-draft 2026-11-03 (see the changelog). Supersedes `standard_draft.md` (v0.1–v0.3.1), which is kept as the
record of how the clauses were arrived at and still holds the per-family mapping
tables and the discussion of alternatives. This file is the normative text: ten
numbered clauses, `E1`–`E10`, which the validator cites, followed by the intake
policy and the metadata contract. Where this file and the draft disagree, this file
governs.*

*The standard is written against the IRW Data Standard v1.0 (clauses C1–C7) and the
data structures of `unmarked`, `AHMbook`, `nimbleEcology`, `spOccupancy` and
`marked`. It was frozen after twelve public deposits across five model families had
been through the pipeline (`BATCH_LOG.md`), and the six textbook datasets had been
round-tripped (`roundtrip_report.md`).*

---

## The one-paragraph version

One CSV per table, long format, one row per **survey observation** of one unit for
one taxon. `unit` is the thing that carries the latent ecological state (a site, or an
individual animal); `taxon` is the species probed for, always, even when there is one;
`y` is the numeric observation. `period` (primary period, across which the state may
change) and `occasion` (replicate survey within a period, across which closure is
assumed) make the key unique; spatial capture–recapture adds `trap`. Covariates are
prefixed by the level at which they are constant: `unit_`, `period_`, `obs_`,
`taxon_`. **A row exists if and only if a survey happened; a missing row is not a
zero.** Taxa, periods, units and traps have side tables; licence, protocol, response
type and the evidence for the survey set are in a `__dataset.json`. `eco_to_irw()`
renames the columns to IRW's `id`/`item`/`resp` and the table validates under IRW v1.0.

---

## E1. Core columns

A core table MUST have `unit`, `taxon` and `y`, in that order, as its first three
columns. It MAY have the optional columns below and no others (E5 governs prefixed
columns).

| Column | Required | Definition |
|---|---|---|
| `unit` | yes | Identifier of the unit carrying the latent state: a site, point, transect, camera station, pond or territory for occupancy, N-mixture and community data; an individual animal for capture–recapture. Unique per unit, not per row. |
| `taxon` | yes | Identifier of the taxon probed for: a short stable code (`CHAFFINCH`, `TAPBAI`, the source's species code), resolved in `__taxa` (E6). Single-species tables have one value. |
| `y` | yes | The observation, numeric, per E2. Never a missing code, never an aggregate across surveys (a total over the sub-units of one survey, as the source defines and publishes it, such as a Breeding Bird Survey run's total over its stops, is that survey's observation). |
| `y_raw` | no | The observation as recorded when `y` is a recode: the uncollapsed count behind a 0/1 `y`, a multinomial cell label, a state letter. |
| `trap` | conditional | Trap identifier in spatial capture–recapture; a key column (E3) with a `__traps` side table. |
| `period` | conditional | Primary period (season, year, session): integer, ordered in time. Required whenever the latent state may change between surveys (dynamic occupancy, capture–recapture, robust design). |
| `occasion` | conditional | Secondary occasion: the replicate survey within a period (visit, trapping night, week, removal pass, distance bin). Integer, ordered in time where time is meaningful. Required whenever a `(unit, taxon, trap, period)` combination has more than one row. |
| `date` | no | Survey date of the row, ISO 8601 (`YYYY-MM-DD`, or `YYYY-MM-DDThh:mm[:ss]Z`). Never a bare year or day-of-year (E8). |
| `observer` | no | Observer identifier for the row. |
| `treat` | no | Experimental manipulation indicator, 1/0, in manipulative field experiments. |
| `cluster_id` | no | A design grouping above `unit`: transect for points on transects, plot for sub-plots, site for samples in multi-scale designs, trapping grid for individuals. |
| `unit_*`, `period_*`, `obs_*`, `taxon_*` | no | Covariates, per E5. |

Column order: `unit, taxon, y, y_raw, trap, period, occasion, date, observer, treat,
cluster_id, unit_*, period_*, obs_*, taxon_*`.

**Ruling (Q1, 2026-11-01).** The species is on `taxon`. Single-species tables have one
`taxon` and many occasions, like IRW's repeated-trial family; community tables are
species-as-items, which is the psychometric payoff of the warehouse. The
visit-as-item view is a derived pivot (`taxon := paste(taxon, period, occasion)`) and
needs no support from the standard.

**Ruling (per-visit series and season total, 2026-11-06).** When a source keeps both a
per-visit series and a season total (territories per visit and territories per
square-year), and the total covers surveys the per-visit series lacks (years or taxa
with no per-visit values), both ship, as two tables: the per-visit table, with
`__survey_taxa` marking the visits at which a taxon was not counted as not surveyed for
it, and the season-total table, a `count` table whose survey is the unit × season
(`period`, no `occasion`). The total is
that table's observation, not an aggregate in the per-visit table. When the per-visit
series covers every survey the total does, only the per-visit table ships.

## E2. Encoding of `y`

`y` MUST be numeric. Its meaning is declared by `responseType` in `__dataset.json`
(E10), which MUST take one of these values:

| `responseType` | `y` | `y_raw` | Notes |
|---|---|---|---|
| `detection` | 0 or 1 | the count, if `y` was collapsed from one | Detection / non-detection, capture histories. Rows before an individual's first capture follow E4 consequence 4. |
| `count` | integer ≥ 0 | — | Repeated counts (N-mixture), removal counts, trap counts. |
| `state` | integer state code, 0 = not detected | the source's label | Multi-state occupancy or capture–recapture: breeding status, disease state, false-positive certainty. `stateCodes` required in metadata. |
| `ordinal` | integer index, 0 = none | the source's label | An ordered index that is neither a count nor a latent state: an anuran calling index 0–3, an abundance class. `stateCodes` required. *Added v1.0 after `glorioso_2025_atchafalaya_calls`.* |
| `multinomial_cell` | count in the cell | the cell label (`"10"`, `"01"`, `"11"`; a removal interval; a distance bin) | `occasion` indexes the cell (E9). `multinomialType` or `distanceBreaks` required. |
| `detection_event` | 1 | — | One row per detection with `obs_*` (distance, classifier score) plus one `y = 0` row per survey with no detections. Experimental (E9). |
| `binomial_count` | number of occasions with a detection, integer 0 to `obs_trials` | — | The source collapsed the occasions: only the count of occasions with a detection and the number surveyed (`obs_trials`, required on every row, integer ≥ 1) are deposited. No `occasion` column; a row is one `(unit, taxon [, trap] [, period])`. Supports constant-`p` models only; a time-varying detection model needs the history, which does not exist. `effortColumn = "obs_trials"`. *Added by ruling #34 (2026-11-01).* |

**Ruling (`stateKind`, 2026-12-19, #234).** Every `state` table declares `stateKind` in
`__dataset.json`: what the non-zero codes of `y` distinguish. It is one value, or a list of two
distinct values for codes that cross two kinds (as `occasionKind` does for occasions). It is not
used for `ordinal`: an ordinal index is already its own response type.

| `stateKind` | The codes distinguish |
|---|---|
| `biological_state` | a condition or use of the animal or site that can change: stage, breeding status, disease, pair or breeding status of a territory, diel use of a site. A code for "detected, state not determined" is allowed |
| `location` | where the individual was encountered |
| `mark_status` | which marks the animal carried |
| `encounter_type` | how it was encountered: alive or recovered dead |
| `identity_code` | which partial identity was recorded |
| `detection_class` | the certainty of the detection |

There is no `other` and no `unknown`: a `state` table whose codes fit none of these is a ruling.
`detection_class` is not `detectionCertainty` (E10, a second, certain method carried in the table).

**Partial identity.** Where some individuals are identified from one side only (one
flank in camera traps, one side of the dorsal fin in photo-ID), so that a left-only and
a right-only record may be the same animal, every unit carries `unit_identity` with one
of `both`, `left`, `right`: the sides from which the individual's identity is known.
`y` stays the detection or state of E2; a design that codes which side was seen on each
encounter (multimark's 0 to 4) is `responseType = state` with those codes in
`stateCodes`.

Counts that were imputed or interpolated MUST be removed. A quantity the source
authors *estimated* from the same observations (a model-based occupancy estimate, a
predicted density) is a model output, not a covariate or a `y`, and MUST NOT be
shipped; the omission is recorded in `notShipped`.

**Ruling (estimated counts, 2026-11-06, rulings 17 and 18).** A count is *estimated* when
the observer or laboratory estimated the number of individuals actually in the sample
(an eyeballed bulk count of fish, a clump of larvae counted by fraction) rather than
counting them; it is still the observation of that survey, unlike an imputed or
interpolated value, which stands for a survey or a count that was not made. An estimated
count is kept as `y`, never dropped:

1. Where the source labels a count as estimated (NEON's fish bulk counts with
   `actualOrEstimated = estimated`), the table carries `obs_count_estimated`, 1 on every
   row whose `y` includes such a count and 0 on every other row.
2. Where the source does not label it, a count is flagged only by an objective rule
   stated here, never by the processor's judgement. The one rule so far: a tick larval
   count that is an exact multiple of 1,000 (NEON's laboratory counts of 10,000, 20,000,
   35,000 larvae) is likely estimated, and the table carries
   `obs_count_likely_estimated`, 1 on every row whose `y` includes such a count and 0
   elsewhere.

**Ruling (detection definition, 2026-11-06).** Where the source records several sign
types (fresh and old scat, fresh and old haypiles), `y` follows the detection definition
of the authors' own model. When the deposit's summary flag also counts sign the authors
treat as ambiguous, `y` is built from the sign types the model uses, not from the flag,
and every sign count still ships as an `obs_` column.

## E3. Uniqueness

The key is `(unit, taxon, trap, period, occasion)`, with absent columns treated as a
single level. A duplicate key is a defect. Two observers' results for one visit are two
`occasion`s with `observer` giving the identity, never duplicate rows.

## E4. The explicit-zero rule

**A row exists if and only if a survey was conducted for that key. A `y` of 0 means
surveyed and not detected. A missing row means not surveyed. No row carries an empty
`y`.**

Consequences:

1. Unbalanced designs are encoded by row count, not by `NA` padding; the converter
   back to the native matrix pads with `NA`.
2. A multi-species table MUST carry a row for every taxon surveyed for at every
   conducted survey, so "surveyed, not detected" is distinguishable from "not
   surveyed". By default every taxon is surveyed for at every survey, and the validator
   checks that every survey has the same set of taxon rows. Where the source states
   that the taxa surveyed for differ between surveys (different species lists by
   region, taxa countable only on some runs), the table carries a `__survey_taxa` side
   table (E6) listing them, and the validator checks each survey's taxon rows against
   it. Which taxa are on the list at all is `taxonInclusion` (E10).
3. A unit never surveyed has no rows; if the sampling frame matters it belongs in
   `__units`.
4. Capture–recapture: a session at which an individual was not at risk has no row.
   Not at risk means removed (a loss on capture is `obs_removed = 1` on the last
   row), outside the trapped area, not yet born or hatched (an individual marked as a
   newborn, chick or seedling has no rows before the period in which it was marked,
whatever release convention the authors' analysis used), or no longer
   identifiable (a lost tag or flag ends the history: no rows after the last period at
   which the mark was known to be present). An individual of unknown age caught in
   the wild was at risk from the first period of the study, so its rows begin there.
   Within the span at risk, a session in which the individual was not caught is a row
   with `y = 0`, including whole primary periods with no capture; converters that
   build per-session histories for a closed model (`eco_to_ch()`) drop all-zero
   unit × period blocks unless asked to keep them (ruling #30). An individual with no
   detection anywhere in the table (a catalogue entry never sighted) is not a unit
   and has no rows. The one exception is a mark-resight table (E9; `markResight: true`
   in `__dataset.json`): an individual whose mark was applied by a capture or
   collaring that is not a row of the table is known to exist and to have been at
   risk without any sighting, so it is a unit with its `y = 0` rows even if it was
   never resighted. `__units` says so with `unit_mark_applied = 1`. An individual
   known only from its sightings (a natural mark, `unit_mark_applied = 0`) is
   still not a unit until it is sighted. The reserved units of such a table
   (`unit_reserved = 1`) may also be all zero: a count of 0 unattributable
   sightings is data. Where the source's individual ids are valid only within a session
   (ids assigned afresh each session), the unit is the id within its session: it has
   rows only in that session and is not linked to any id of another session, and
   `closureNote` says so.

**Ruling (independent sessions, #204, 2026-11-14).** Whether sessions are linked
follows the authors. When the source treats its sessions as independent replicate
populations (separate arrays or array-years, each analysed as its own closed
population and combined as replicates), the unit is the individual within its
session even where the source's ids are global: it is at risk only at that
session's traps and has rows only there, the global id is kept as a `unit_` column,
and `closureNote` says so and how many ids recur across sessions. When the source
treats its sessions as repeated surveys of one population (primary periods of one
study, open between them, whatever the model shares across sessions), the unit is
the individual across sessions under the rule above. First table:
`howe_2022_ontario_bear_scr` (100 array-years, `unit_bear_id`).

**Ruling (#20, 2026-11-01).** Consequence 2 applies to `unitKind = site`. When the
unit is an individual (`cjs`, `scr`, closed captures) the taxon is a property of the
unit, so an individual's surveys can carry only its own taxon's rows. A deposit with
several species of individuals ships as one table per taxon (E9: one table per
survey design × response type); a multi-taxon table with `unitKind = individual` is
rejected.

**Ruling (#31, 2026-11-03).** The site-unit surveys of one deposit under one protocol ×
response type are one table: differences in which taxa were surveyed for, between
regions, units or runs, are carried by `__survey_taxa`, not by splitting the table
(the one exception is size: the partitions ruling below).
Two methods (pitfall and emergence tent, aerial net and dipnet, eDNA and visual
survey) are two protocols when each has its own survey set; when both methods are
applied to the same unit at the same visit (a paired design), the deposit is one table
with `obs_method`, under the multi-method form of E9 (*Experimental*). The ruling is about
taxon lists only, so it does not touch
`unitKind = individual` tables, which split by taxon (ruling #20) and stay separate
where the source deposited separate analysis sets or populations.

**Ruling (partitions, #72, 2026-11-15; an exception to ruling #31 for size).** When the
one table of a deposit × protocol × response type would be over 1 GB as CSV (as
`write_table()` writes it, every part counted, in the form E7 ships under the table's
own name), it ships split by a regional stratum the source itself defines and codes for
every unit (a field of its site or route table, such as a Bird Conservation Region or a
state), one table per value of that stratum. A download of that size needs a login on
Redivis, which serves 100 MB anonymously, and a session that can hold it; a region is the
unit most analyses of such a survey start from. The split is complete and lossless:

1. Each regional table holds every survey of its region and is a table like any other:
   its taxa follow E4.2 and `taxonInclusion` (E10) within the region, so a taxon never
   recorded in a region has no rows there, and no `__survey_taxa` is needed for that.
2. Each declares in `__dataset.json` `partitionOf`, the deposit-level name its table name
   begins with, and `partitionBy`, the `unit_` column (in the core or `__units`) that
   holds the stratum and takes one value in the table. Tables are named
   `<partitionOf>_<stratum><value>_<type>` (`ziolkowski_2026_bbs_bcr15_count`).
3. The whole table is not also shipped: no data twice. Every unit is in exactly one
   regional table, and the script asserts that the regional tables reconcile with the
   whole (every survey once, the detections identical).
4. E7 applies to each regional table on its own: a region whose taxa include a flagged one
   ships coarsened with an `_exact` sibling (E7 scope 3), which declares the same
   `partitionOf` and `partitionBy`; a region with none ships once, at the source's
   precision.
5. The zeros of a taxon outside a region's pool are in no table. A reader may add them
   when reassembling only where every regional table has `taxonInclusion = recorded`
   and no `__survey_taxa`: the protocol then records every taxon at every survey, so a
   taxon recorded elsewhere and not in a region was surveyed for and not detected there.
   The R package's `eco_stack()` does so on request and refuses otherwise.

A table over about five million rows and under the threshold stays one table, stored as
period parts (ruling Q3). First case: the national Breeding Bird Survey count table
(110,127,544 rows, about 9 GB as CSV, 18 GB on Redivis), shipped as 37 tables by Bird
Conservation Region (`partitionOf = ziolkowski_2026_bbs`, `partitionBy = unit_bcr`).

**Ruling (species pool from detections, 2026-11-06, ruling 19).** Where a protocol records
every species present at each survey (a plant presence list) and names no target list,
and the units span regions with different floras, the taxa surveyed for at a unit are
the taxa ever recorded at its site in the table's own surveys (the per-site pool),
carried by `__survey_taxa` with one row per site's survey keys and taxon (E6). A taxon
never recorded at a site has no rows there. The pool is derived from the detections,
so `taxonInclusion = recorded`, and `surveyEvidenceNote` MUST say that the per-site
species pool behind the zeros is derived from detections, not from a list the source
deposited.

**Ruling (shared detector, 2026-11-06).** When one detector surveys all of a table's
taxa at once (a camera, an ARU, a nest box checked for every species) and the source
marks a survey at that detector as not surveyed for one taxon, the survey is not
surveyed for any taxon: it has no rows. The script asserts how many surveys this
removes and records them in `notShipped`.

**Ruling (Q3, 2026-11-01).** Dense explicit zeros are the only canonical form. A sparse
detections-only table is not accepted as a core table. Across twelve deposits the
rule was never ambiguous once the survey set was fixed; its cost is size (a 267 × 3 ×
158 array becomes 118k rows, 95% zeros), which is trivial at the scale seen. A table
that would exceed about five million rows MAY be stored as period parts: the
directory `output/<table>.parts/` holds `part-01.csv`, `part-02.csv`, ..., each with
the same columns and whole periods (no period in two parts), and the table keeps one
`__dataset.json` (whose `parts` lists each file, its periods and its row count) and
one set of side tables beside the directory. It is one table: every clause applies to
the union of the parts, and on Redivis the parts are one table.

**The survey set is evidence, not assumption (Q7).** Because the rows *are* the
record of which surveys happened, the standard requires each table to say what that
record rests on. `surveyEvidence` in `__dataset.json` (E10) MUST be one of:

| `surveyEvidence` | Meaning |
|---|---|
| `sample_table` | The source deposited a list of conducted surveys (a samples or events table). |
| `effort_table` | The source deposited effort per unit × occasion, and a survey exists where effort > 0. |
| `deposited_matrix` | The source deposited a unit × occasion matrix in which not-surveyed (`NA`, blank) and not-detected (0) are distinct. |
| `row_presence` | The source is a record table and a survey exists where it has at least one row, including explicit zero-count rows. |
| `inferred` | The survey set was reconstructed by a rule the script states in `surveyEvidenceNote` (for example, first-to-last detection span per camera-year, or a survey exists wherever any taxon or individual was detected, such as a roost-week with any detection). |

`inferred` is a warning in the validator and a filterable fact for users. A survey
set inferred from detections alone omits every survey at which nothing was detected;
`surveyEvidenceNote` says so (ruling 2026-11-06). A
`__surveys` side table is NOT required: the core table already lists every survey as
`distinct(unit, trap, period, occasion)`. Where the source's own record of surveys
disagrees with its detections (deployment dates that contradict detection dates),
the script MUST say which was believed and why.

**Ruling (protocol-only zeros, 2026-11-06).** A survey the source's protocol schedules but
nothing in the deposit records (no survey record, no detection of any taxon there) is not
shipped: a zero is only as good as the evidence that the survey happened. Such surveys
are counted in `notShipped`. A survey set that is one study-wide occasion while the sites
monitored vary between years keeps, for each year, only the sites with evidence of
monitoring that year.

## E5. Covariates and their levels

A covariate column MUST carry the prefix of the level at which it is constant, and
the validator checks the constancy:

| Prefix | Constant within | `unmarked` analogue | Examples |
|---|---|---|---|
| `unit_` | `unit` | `siteCovs` | elevation, forest cover, coordinates, sex, stratum, treatment arm |
| `period_` | `unit` × `period` | `yearlySiteCovs` | habitat in year t, age class at session t |
| `obs_` | nothing (varies by row) | `obsCovs` | wind, temperature, duration, effort, time of day, trap-dependence, removal flag |
| `taxon_` | `taxon` | — | body mass, guild, IUCN category; prefer the `__taxa` table and copy into the core only when convenient |

An `obs_` column that happens to be constant within a unit is not a defect. An `obs_`
column MAY vary across taxa within one survey (a per-species index recorded at the
survey, such as the calling index outside the plot); that is allowed by the
definition and should be noted in the column's description. IRW's `cov_`,
`itemcov_` and `periodcov_` MUST NOT appear; `eco_to_irw()` produces them. A prefix
appears once: `unit_unit_sex` or `obs_obs_effort` is a processing error.

**Ruling (Q4, 2026-11-01).** Observation covariates live in the core file, repeated
across taxa in community tables. The three-level split is exactly the one `unmarked`,
`spOccupancy` and the AHM code take as separate inputs, and one file that is complete
for modelling is the IRW's position too.

## E6. Side tables

Side tables share the core table's name plus a suffix, and are typed by their key
column, not by the suffix.

| Table | Key | Required | Columns |
|---|---|---|---|
| `__taxa` | `taxon` | yes | `scientificName`, `taxonRank`, `taxonID` (a GBIF species URL or ITIS TSN), `vernacularName` (Darwin Core), `taxon_*` traits, `taxon_iucnCategory` where known. Every `taxon` in the core table MUST appear; every row MUST appear in the core table. |
| `__periods` | `period` | when `period` exists | Calendar bounds and any covariate constant across all units within a period (session effort, year-level climate). |
| `__units` | `unit` | no | The sampling frame: `unit_*`, coordinates, including units never surveyed. |
| `__traps` | `trap` | when `trap` exists | Trap coordinates, `crs`, usage. |
| `__survey_taxa` | `taxon` plus one or more of `unit`, `trap`, `period`, `occasion` | when the taxa surveyed for differ between surveys (E4.2) | One row per taxon surveyed for at the surveys matching the other columns; a survey matched by no row has no taxa surveyed for, which is a defect. |

A taxon is a species, or the lowest unit the source identified (a genus, a species
aggregate the source records as one, such as *Bombus lucorum/terrestris*, with
`taxonRank` and `taxonRemarks` saying so). It is never a composite of a taxon and
something else (a sex, a method, a site), with one exception: where the source records
life stages separately within one survey (adults and larvae counted on the same visit),
`taxon` is the species × stage (`AESCYA_L`) and `__taxa` carries `lifeStage` (Darwin
Core). Records the source identified only to a higher rank are their own taxon, at that
`taxonRank`. Where the source says two taxa were not reliably separated, both are
shipped as recorded and `__taxa` says so in `taxonRemarks`. `taxonID` MAY be empty only
for a group the GBIF backbone does not hold (a pooled group, a subfamily absent from the
backbone), and `taxonRemarks` then says so. A `taxonID` names the taxon at its own `taxonRank`: a match the
backbone resolved to a higher taxon (a genus matched to its kingdom) is not its
`taxonID`.

**Ruling ('sp.' and 'spp.', 2026-11-06, ruling 20).** Where a source gives separate codes
to "*X* sp." and "*X* spp." of the same higher taxon *X* (NEON does), both name records
identified only to *X*, so they are one taxon at that rank; `taxonRemarks` in `__taxa`
lists both source codes.

**Ruling (synonyms, 2026-11-06).** Names the source itself treats as synonyms (both
forms used for one species) are one taxon, and `taxonRemarks` in `__taxa` records the
merged names. A name that does not identify a species is kept at the lowest rank it
does identify (genus, family). Names are never merged on outside authority alone (a
backbone synonymy the source does not use).

## E7. Spatial information

Coordinates go in `unit_decimalLatitude` / `unit_decimalLongitude` (WGS84) with
`unit_coordinateUncertaintyInMeters`; a projected pair `unit_x` / `unit_y` is allowed
when `crs` in `__dataset.json` names the EPSG code. Converters do not reproject.

**Ruling (Q5, 2026-11-01).** Never publish finer than the source did. A taxon is
*flagged* when (a) the source says so, (b) its IUCN category is CR, EN or VU, which is
checkable from the GBIF key the pipeline resolves, or (c) a national red list the
source cites lists it. For a flagged taxon with coordinates finer than 0.1°, generalise
to the 0.1° grid-cell centre, set `unit_coordinateUncertaintyInMeters` to the cell
half-diagonal, set `coordinatesCoarsened` with the method, and say so in the tags.
Coordinates are coarsened, not dropped: spatial occupancy and SCR need them, and a
10 km cell is what GBIF publishes for sensitive taxa. Trap coordinates follow the same
rule.

**Ruling (publisher, 2026-11-06; replaces the agency exception of 2026-11-01).** A flagged
taxon is coarsened whoever published the source, a government agency included. The
exact coordinates stay one link away at the source; eco's job is to not make them
easier to find, filter and combine across hundreds of tables, and 0.1° costs little for
most models. Multi-taxon tables keep the unflagged taxa at full precision in the
`_exact` sibling (E7 scope, 3). For (a), the source says so when it states that
locations are sensitive or withheld, or that the taxon is protected or threatened in
its own text about the data; a word in a paper's title is not enough.

**Ruling (non-native taxa, 2026-11-02).** (b) applies only where the survey is within
the taxon's native range. The IUCN category protects wild populations; an introduced
population (a garden escape, an invasive) is not flagged by its global category, so
its coordinates are kept as the source published them. (a) and (c) still apply, and
`coordinatesCoarsened` says why a listed taxon was not coarsened.

**Ruling (E7 scope, 2026-11-03).**

1. *Projected coordinates.* Coarsening a projected pair snaps it to the centre of the
   10 km cell of the source's grid (`floor(x / 10000) * 10000 + 5000`), with
   uncertainty 7,071 m.
2. *Trap arrays.* Coarsening the traps of an SCR array would destroy the distances the
   model needs, so for a flagged taxon the trap coordinates are centred on the array
   (the mean trap position subtracted, local metres), the array's own location is
   given as a 0.1° cell in `geographicCoverage`, and `crs` says `local`.
3. *Multi-taxon tables.* When some but not all taxa of a site-unit table are flagged,
   two tables ship: the whole table, coarsened, under the table's name; and the table
   without the flagged taxa, at the source's precision, under the same name with
   `_exact` before the type suffix (`stallings_2025_gulfreefs_exact_count`); if that
   exceeds 40 characters, the longest segment between the year and the type suffix
   is cut from its end until it fits. The user chooses; nothing is lost that the source
   published.
4. *Other locators.* In a coarsened table, elevation columns are rounded to the nearest
   100 m, and columns that name a place (locality, site name) are not shipped
   (`notShipped`). A `unit` or `cluster_id` value that names a place is replaced by the
   source's code or a sequential id. The `_exact` sibling keeps them as published.
5. *Displaced coordinates.* Coordinates the source deliberately displaced for privacy
   are shipped as published, and `coordinatesCoarsened.method` says how they were
   displaced.

**Ruling (private land, 2026-11-06, #152).** Coordinates finer than 0.1° are also
coarsened, whatever the taxa, when the source says the sites are on private land, on
community land, or on land reached under a landowner or community agreement, unless
the source says the landowners agreed to the locations being published. The trigger is
the source's own statement about the data (its README, metadata or methods), as for
(a); land tenure is never inferred from a map, a place name or the kind of study.
Where the source marks which units are on such land, only those units are coarsened,
and `coordinatesCoarsened.units` lists them; otherwise the whole table is. Coarsening follows the flagged-taxon rule (the 0.1°
cell, the uncertainty, E7 scope 1, 2 and 4), with no `_exact` sibling, since the reason
is the place, not a taxon. `coordinatesCoarsened` carries `rule`: `private_land` here,
`taxon` for (a) to (c), `taxon, private_land` for both, and `method` names the
source's statement. A source that already withheld or displaced the coordinates for
its landowners needs nothing more (scope 5). Trespass is the harm; the exact
locations stay at the source, and eco does not make them easier to find and combine.

## E8. Time

`period` and `occasion` are integers ordered in time (an `occasion` that indexes a
category rather than a time is E9's stretch). `date` is ISO 8601 per row where known;
when only a day-of-year exists it goes in `obs_date_doy` and `date` is left empty, not
fabricated. A calendar year is a property of a `period` and belongs in `__periods`.
Closure is assumed across `occasion` within a `period`. Robust design is both
columns present.

**Ruling (closure and occasions, 2026-11-03).** `closure` in `__dataset.json` MUST be
one of:

| `closure` | Meaning |
|---|---|
| `closed` | The state is assumed constant across the occasions of a period, and the source gives no reason to doubt it. |
| `open` | The occasions of a period span a time over which the state may change (year-round trapping, a season of weekly walks across emergence), as the source states or its dates show. |
| `dependent` | The occasions are simultaneous or not independent (side-by-side divers, observers who share information), as the source states. |
| `none` | There is one occasion per period, or no `occasion` column. |

Anything further goes in `closureNote`. `occasionKind` MUST be one of:

| `occasionKind` | The occasion indexes |
|---|---|
| `time` | repeat surveys ordered in time (visits, nights, weeks, passes) |
| `observer` | independent observers or surveyors at one survey |
| `method` | methods or sample types applied at one survey (DNA sources, gear types) |
| `spatial` | spatial replicates within the unit at one time (transects, quadrats, samples, PCR replicates) |
| `cell` | the cells of a multinomial design (removal intervals, distance bins, observer cells; E9) |
| `none` | there is no `occasion` column |

**Ruling (`periodKind`, 2026-12-19, #234).** Every table with a `period` column declares
`periodKind` in `__dataset.json`: what one step of `period` is. One value, no crossings.

| `periodKind` | A period is |
|---|---|
| `visit` | a repeat visit within one season, across which the source treats the state as constant. Decided by that condition, never by the source's word ("round", "visit") |
| `year_or_season` | a period that falls within a single year (a calendar year, or the one season surveyed in it), with no year holding more than one period, counted over the table |
| `session` | a survey or trapping round the source designed, one per period (one occasion or several), where some year holds more than one period (counted as for `year_or_season`), or the periods are irregular |
| `other` | anything else; `periodKindNote` is then required and says which case applies |

**Ruling (`periodKind` by count, 2026-12-19, #234 follow-up).** `periodKind` is decided by
count, applying the tests in the order of the table: the first that holds decides.
`year_or_season` is counted over the table: two periods whose surveys fall in the same year
are two periods in that year, whether or not any unit is in both. Only where the period value
is an index kept per unit and not a time shared across units (years since each site's
treatment, each site's first and second survey) is the count taken within the unit. A period
value is a shared time when its surveys at all units fall in the same year, or in the same
season straddling a year boundary; if, for some period value, different units' surveys fall in
different years, the index is per unit. `year_or_season` is tested before the binning case, so annual periods binned from
continuous sampling (an annual CJS built from continuous resighting) are `year_or_season`.
`other` covers a sub-annual bin imposed on continuous sampling (by the source or the
processor), a period spanning more than one year, a table that mixes kinds, and undated
periods whose frequency the source does not state. Whether units recur across periods
(stacked and cohort tables) is not part of `periodKind`. Whether a period is a time shared
across units does not change what a value means, but it decides where the count is taken. There is no `unknown`: a builder who cannot say what a period is has not
finished reading the source.

`occasion` is ordered in time when `occasionKind = time`; for the others its order is
the source's. When each occasion is a crossing of two kinds (a method × a replicate,
a visit × a method), `occasionKind` is the list of both, outer first
(`["method", "spatial"]`), and the components are recoverable from `obs_` columns.

**Ruling (within-visit intervals, 2026-11-06).** When a visit is split into timed
intervals (three intervals within a point count), the occasion is the visit, and the
detection or count in each interval ships as an `obs_` column (`obs_int1`, `obs_int2`,
...). Nothing is lost: a removal or interval model rebuilds the intervals from them.
This holds where a value for the visit exists or follows from the intervals without a
choice (a detection in any interval is a detection at the visit). Where the source deposits
only a count per interval, the same animals counted again in each, no visit count can be
formed without a rule of the processor's (a sum counts them twice, a maximum discards the
replication), so the intervals are the occasions, `occasionKind = time`, and `closureNote`
says they are parts of one visit (`merker_2021_coweeta_cawa_count`; ruled 2026-12-21, #249).

**Ruling (repeated rows within a visit, 2026-11-06).** When a source records one species in
several rows of one visit (by interval, distance band, or both, as in a point count that
notes when and how far each group was first detected), the visit has one row per taxon:
`y` is the total over those rows, and the count in each cell ships as an `obs_` column
named for it (`obs_n_int1_band1`, ...), with every cell present and 0 where nothing was
recorded. The cells and their bounds go in `notes` (and `distanceBreaks` when there are
bands). Nothing is lost: interval, removal and distance models rebuild the cells. A
record whose cell is missing is counted in `y` and in an `obs_n_cell_unknown` column. Rows
that repeat a record exactly (the same visit entered twice) are a source error: drop the
duplicate and say so in `notShipped`.
The same applies to counts a source splits by life stage or sex within a visit, when it
does not deposit them as separate analysis sets (ruling #31): `y` is the total, and each
stage's or sex's count is an `obs_` column.

## E9. Scope

**Ruling (Q6, 2026-11-01).** Three lists. The test for the second is that the
likelihood can still be written from the key and `y` plus one metadata field, and a
converter back to the native frame exists.

**Ruling (plants, 2026-11-02).** Plants are in scope. The lists below are about
designs, not taxa: repeat-visit plant surveys are occupancy, and histories of marked
plants (including dormancy) are capture-recapture, under the same clauses as animals.

**Ruling (#34, 2026-11-01).** Occasions collapsed by the source to "detected on `y` of
`obs_trials` occasions" are `responseType = binomial_count` (E2), not `count` with an
effort column and not a reason to hold. The likelihood is Binomial(`y` | p, `obs_trials`);
the converter expands each row to an exchangeable history (`y` ones, then zeros) for
`unmarked`. The four deposits that raised it (Nagarahole tigers, NE China and Botswana
camera communities, Jhala tiger cells) move together under this type.

**Ruling (#22, #23, 2026-11-01).** A fourth nesting level is a `unit_<group>` covariate,
not a second grouping column or a reuse of `period`. Confirmation surveys by a second
method take one of the two forms stated under *Experimental* and are declared in
`detectionCertainty`.

**Core, unforced semantics:** single-season occupancy (incl. Royle–Nichols),
dynamic occupancy, N-mixture (incl. open), community occupancy and abundance (incl.
dynamic and with interactions), multi-state occupancy (incl. false positives),
ordinal indices, CJS / Jolly–Seber / Pradel, closed-population capture–recapture,
robust design, multi-state and dead-recovery capture–recapture, repeated-count
indices with within-route replication, occasions collapsed to a binomial count
(`binomial_count`, ruling #34).

**Declared stretch, `responseType = multinomial_cell`:** removal and time-removal
sampling (`multinomialType = removal`), double-observer and dependent
double-observer (`multinomialType = double_observer | dep_double_observer`),
binned and hierarchical distance sampling (`distanceBreaks`), camera-trap distance
sampling (`distanceBreaks` and `snapshotInterval`). `occasion` indexes the cell.

**Experimental:** spatial capture–recapture (`trap`, `__traps`), multi-scale
occupancy and eDNA (`cluster_id` = site, `unit` = sample, `occasion` = replicate;
a fourth level above `cluster_id`, such as the watershed of an eDNA site, is a
`unit_<group>` covariate, constant within the unit as E5 requires, so the deposit stays
one table), false-positive designs with a confirmation survey by a second method
(`detectionCertainty` in `__dataset.json` names the certain method and where it sits:
a `unit_` covariate when the certain method is at a coarser level than the rows, or an
`obs_method` value when both methods share a level and each survey has one row set per
method; `y_raw` keeps the method's own code),
per-detection rows with scores (`detection_event`). A table in this list is tagged
`experimental` and may be restructured between versions.

**Ruling (search-encounter SCR, 2026-11-05).** A search-encounter survey (observers
search an area and detect individuals wherever they are, with no fixed detectors) is
spatial capture–recapture under the form above when the source deposited the search
already discretised: a set of detector locations (search pixels, grid cells, track
segments), which of them were searched on each occasion, and optionally the effort per
location × occasion. `trap` is the source's detector unit, `__traps` carries its
location, a survey exists at every detector × occasion the source marks as searched
(`surveyEvidence = effort_table`), and the source's effort goes in an `obs_` column
named by `effortColumn`. Nothing is discretised by the processor. A survey whose
detector is a continuous track or whose detections carry continuous locations without a
deposited discretisation is held until the standard has a form for it.

**Ruling (count-detector SCR, 2026-11-06).** Spatial capture–recapture whose detector
records a count of encounters per individual × trap (independent photographs under a
stated rule, over one deployment) is admitted under the form above: `unitKind =
individual`, `responseType = count` (`y` = the individual's encounters at the trap),
`trap` with `__traps`, the trap's effort in an `obs_` column named by `effortColumn`
(`obs_effort_days`), and no `occasion` column when the source has a single occasion
(`occasionKind = none`). Every individual has a row at every trap operated.

**Ruling (spatial mark-resight, 2026-11-06).** A survey in which some animals carry marks
and detectors (cameras, observers) then record sightings of marked animals, identified
or not, and of unmarked animals is admitted as SCR with `responseType = count` and
`unitKind = individual`. Each marked individual is a unit with a row at every trap ×
occasion it could have been seen (marked, and the trap operated), `y` = its sightings
there. Sightings that cannot be attributed to an individual ship under two reserved
units, `unmarked` and `marked_unidentified` (only when the source records it), with a
row at every trap × occasion operated and `y` = the number of such sightings, 0
included. `__units` says which units are reserved and, for each marked individual,
when it was marked (and lost or removed, when the source says). Trap effort goes in an
`obs_` column named by `effortColumn`, and `notes` say how marks were applied. The
count-detector SCR form above is the special case with no unmarked sightings.

**Ruling (marked individuals never resighted, 2026-12-23, #141).** A mark-resight table
declares `markResight: true` in `__dataset.json`, and its `__units` carries two 0/1
columns: `unit_reserved` (1 for `unmarked` and `marked_unidentified`) and
`unit_mark_applied` (1 when the individual's mark was applied by a capture, collaring
or tagging that is not a row of the table; 0 for a natural mark recognised from the
sightings themselves, and for the reserved units). A marked individual with
`unit_mark_applied = 1` keeps its rows when it was never resighted (E4.4): the number
of marked animals at risk is part of the mark-resight likelihood, and dropping the
ones never seen would bias it. `notes` name them.

**Ruling (eDNA detection call, 2026-11-06).** A detection call the source states for a
qPCR replicate is `y`. When the source gives Ct (Cq) values or quantities but no call,
`y = 1` for a replicate that amplified at all (a Ct value, not "Undetermined", blank or
NA) and `y = 0` otherwise, with the Ct as deposited in `y_raw`. A sampling event whose
field blank amplified ships as recorded, with `obs_blank_positive = 1` on its rows and
0 on every other row.

**Ruling (metabarcoding, 2026-11-13, ruled by Ben).** A metabarcoding result (sequence
reads per taxon in a bulk or eDNA sample) is a detection response: `responseType =
detection`, `y = 1` when the taxon has reads in the sample at or above the source's own
reporting threshold and `y = 0` otherwise, with the read count as deposited in `y_raw`.
The sample's sequencing depth (total reads) is an `obs_` column. The read count is never
treated as abundance and never ships as `y`. The taxa surveyed for are stated honestly
(the taxa the source assigns anywhere in the product, per site or per sequencing run,
through `__survey_taxa`), and `surveyEvidence` says how a 0 arises. Several markers or
primer sets, and PCR replicates, are handled explicitly, as separate occasions or as
`obs_` columns, and the metadata says which.

**Ruling (automated detections, 2026-11-06).** A detection an automated recogniser or
classifier made, under a threshold the source states, is the source's call, as for eDNA:
`y` as the source records it, with the score and the threshold as `obs_` columns when
deposited. A threshold the source applied to an unstated subset of samples is not a
stated call: hold.

**Ruling (time to detection, 2026-11-06).** A survey that records the time to first
detection is `responseType = detection`, `y` = 0/1 per survey; there is no
time-to-detection response type. The time to first detection is an `obs_` column, set
to the survey length where the taxon was not detected, and a 0/1 `obs_` column says
which values are censored (1 = censored at the survey length).

**Out of scope:** presence-only occurrence records, telemetry and movement,
used–available resource selection, aggregated indices without unit-level data, model
outputs. A deposit that fits none of the three lists is logged against the matching
row of `design_landscape.md` table C and held; three deposits on one row open a
family issue.

## E10. Metadata and storage

Every core table has a `__dataset.json`. Required fields: `title`, `creator`,
`pubDate`, `citation`, `sourceURL`, `intellectualRights` (`spdx`, `url`),
`samplingProtocol`, `samplingProtocolCode`, `responseType` (E2), `unitKind` (`site` |
`individual`), `closure`, `surveyEvidence` (E4), `temporalCoverage`,
`geographicCoverage`, `occasionKind` (E8), `taxonInclusion`. Conditional: `stateCodes` (for `state` and `ordinal`),
`stateKind` (for `state` only, E2), `periodKind` (exactly when there is a `period` column, E8),
`periodKindNote` (exactly when `periodKind = other`),
`multinomialType` or `distanceBreaks` (for `multinomial_cell`), `effortColumn =
"obs_trials"` (for `binomial_count`), `markResight: true` (for a mark-resight table, E9; absent otherwise),
`coordinatesCoarsened` (when coordinates exist; `null`, or an object
`{"value": true|false, "method": "..."}` saying how or why not, with optional `rule`
(`taxon`, `private_land`) and, for a partly coarsened private-land table, `units`, E7), `surveyEvidenceNote` (when
`surveyEvidence = inferred`), `taxaWithheld` (taxa the source surveyed for but did not
publish, such as security-class species in a national scheme: a list of names, with no
core rows and no zeros), `crs`, `effortColumn`, `detectionCertainty` (when a
second, certain detection method is carried; E9), `subsampleColumn` (when `y` counts an
identified fraction of a sample, the name of the `obs_` column holding that fraction,
in (0, 1], empty where nothing was subsampled; ruling 21, 2026-11-06), `partitionOf` and
`partitionBy` (together, on each regional table of a deposit split for size: the
deposit-level name the table name begins with, and the `unit_` column holding the
source's regional stratum, one value in the table; E4 partitions ruling, #72). Recommended: `abstract`,
`notShipped` (what was in the source and not shipped, with the reason). The
pipeline adds `summary`, `sampleFloor`, `columns`, `standardVersion`, `script`,
`buildDate`, and in the metadata table `components`: the other core tables built from
the same deposit, and `partition_of` and `partition_by` from the two fields above.

`summary` holds the table's counts as built (`n_rows`, `n_units`, `n_taxa`, `n_periods`,
`n_occasions`, `n_surveys`, ...). In a table with a `period` column it also holds
`n_units_multi_period`: the number of units with at least one row in two or more
periods, out of `n_units`; a table with no `period` column does not carry it. Several
periods do not mean that units recur (single-year surveys stacked into one table have
many periods and no unit in more than one), and this count says whether they do. It is
a count and nothing else: for tables whose units are individuals with at-risk rows
(E4.4) it is close to `n_units` by construction.

`closure`, `occasionKind` and `periodKind` take the values in E8, `stateKind` those in E2. `taxonInclusion` says which taxa are
in the table:

| `taxonInclusion` | The taxa are |
|---|---|
| `recorded` | every taxon of the target group recorded at least once in this table's own surveys (a complete-community protocol; a taxon never recorded is not listed, because the set of possible taxa is open, and one recorded only by another method or outside the counting rule is not recorded here) |
| `target` | the taxa the protocol names as searched for, all of them, including any never detected |
| `single` | the one taxon of a single-species table |

A cut the processor made beyond that (taxa below a record threshold) is stated in
`notShipped`. Records identified only to a higher rank are not cut: they are their own
taxa (E6).

**Ruling (Q8, 2026-11-01; amended 2026-11-05).** Every core table and its side tables
live next to each other in one Redivis dataset. The core datasets are shards with
identical structure, `datapages.eco`, `datapages.eco_2`, ..., because Redivis caps a
dataset at 1000 tables; a table and its side tables are never split across shards,
and a name is in at most one shard. A table's kind is defined by its key
column, not by where it lives. Per-table metadata travels as the Redivis table
description, generated from `__dataset.json`. The pipeline's own tables (metadata,
biblio, tags, collections) go in a second dataset, `eco_meta`, so a `LIKE` query over
a core shard sees only data. Where the shards are listed and how a table is placed
is infrastructure, not format: `ARCHITECTURE.md` section 2.

---

## Intake policy

These rules govern what enters the corpus; they are not part of the format and
`eco-validate` reports them under a separate intake profile.

**Licence.** Verify on the source page before writing a script. CC0, CC BY, CC BY-SA,
ODC-By 1.0 and the UK Open Government Licence v3 (`OGL-UK-3.0`; attribution only), public domain: proceed. CC BY-NC, ODbL, GPL and other
licences with a propagating clause: proceed, and `derived_license` carries the clause so a reuser can exclude the
table. No licence, an unresolvable licence UUID, or "contact the author": stop and ask
by email (IRW's template, `processing_notes/Licensing.txt` in `ben-domingue/irw`);
process only once permission is written. A repository licence that names no licence
text (Zenodo's "Other (Open)"), or a CC0 badge alongside a data-use clause asking users
to consult the PIs, is unclear terms: stop and ask by email. So is a request to discuss
analyses with the dataset authors (PISCO), and a "not-for-profit use only" line on a
record whose licence badge says otherwise. A use-constraint sentence that only
routes questions, such as the USGS default "users direct any questions pertaining to appropriate use
... to the Point of Contact" (or "contact the authors regarding intended use"), is not a restriction:
proceed under the release's licence and name the point of contact in the script header (ruled
2026-11-06). A clause that asks to be contacted *before* use is still unclear terms. If permission is refused or
no reply comes, the deposit may be linked but not reshared: permission to use is not
permission to reshare (IRW's licensing review, adopted 2026-11-06). ND: stop; reshaping
is a derivative.
**Conflicts (ruled 2026-11-01):** when the repository's metadata and the deposited
files disagree (Dryad says CC0, the readme says ODbL), the stricter licence governs
and propagates, because the originator's terms govern over a repository default;
record both in the dictionary row. Scraped or re-uploaded third-party data: do not
host under any licence.

**Sample floor (ruled 2026-11-01, #1).** `sample_floor` is a reported, filterable
attribute, not an admission rule: `meets` at ≥ 30 units and ≥ 2 occasions (or ≥ 2
periods for capture–recapture), otherwise `below (reason)`. Small tables ship when
they come and are not prioritised; for community tables the per-unit count
understates the information, which is one reason the floor is a filter.

**Replication (ruled 2026-11-06).** A site-unit table with `n_occasions = 1` and
`n_periods = 1` (a single-visit community matrix) fits the format but supports none of
the models in E9's core list, so it is generally not eligible. Exceptions are Ben's
call, made case by case and recorded in the table's `notes`; the first is
`bradferlawrence_2025_ukwood_plant_comm` (129 woodlands x 200 plant species, kept
2026-11-06). A `binomial_count` table is not single-visit (its occasions are
`obs_trials`), and neither is an individual-unit table replicated over traps
(count-detector SCR, E9). A visit split into timed intervals the source recorded, or a
time-to-detection record (E8), is replicated within the visit and is not single-visit
(ruled 2026-11-06).

**Overlapping deposits (ruled 2026-11-06).** Two deposits whose surveys partly overlap
(a statewide survey that contains an earlier regional one) both ship as deposited; each
table's `notes` name the other and the overlap.

**All-zero tables (ruled 2026-11-06).** A table in which nothing was detected (every
`y = 0`) is admitted. Its `notes` say that nothing was detected and that detection
probability is not estimable from the table alone. Such a table has site units and
`taxonInclusion` `target` or `single`: an individual never detected is not a unit
(E4.4), and a taxon never recorded is not on a `recorded` list (E10). Within a table
that has detections, all-zero sessions and never-detected target taxa keep their rows
as before (E4.4, ruling #30).

**Naming.** `author_year_taxonOrPlace_type`, lower case, ≤ 40 characters; type
suffixes `occ`, `count` / `nmix`, `cjs`, `dynocc`, `comm`, `removal`, `dobs`, `ds`, `scr`,
`state`, `calls` and the like. One table per survey protocol × response type (E4,
ruling #31), except a table split for size by region, `<partitionOf>_<stratum><value>_<type>`
(E4, partitions ruling); the precise sibling of a coarsened table puts `_exact` before the type
suffix (E7).

**Duplicates.** Search the dictionary by DOI before processing; a deposit mirrored on
two repositories is one table.

**Processing record.** The `data/` script is the record: its header states the source,
licence, files as deposited, the mapping, the survey-evidence rule, and what was not
shipped and why. Facts about the source are assertions, not comments.

---

## Changelog

- **v1.0-draft (2026-11-01).** First frozen version: ten numbered clauses. Rulings on
  all open questions of the v0.3 draft, in the clauses marked *Ruling*. New since
  v0.3.1: `surveyEvidence` required (E4), `ordinal` added to `responseType` (E2), the
  licence-conflict rule and the replication note (intake), `obs_` may vary across taxa
  within a survey (E5), the IUCN trigger for coarsening (E7), the three-list scope with
  `experimental` (E9), `eco_meta` as the second dataset (E10).
- **v1.0-draft, ruling #34 (2026-11-01).** `binomial_count` added to `responseType`
  (E2): occasions collapsed by the source to a count out of `obs_trials`; no `occasion`
  column; core semantics in E9.
- **v1.0-draft, ruling #20 (2026-11-01).** E4.2 applies to site units; individual-unit
  deposits with several species ship as one table per taxon.
- **v1.1-draft (2026-11-03).** Rulings drawn from batches 4 to 20 (`BATCH_LOG.md`),
  under the rule that a clause must be clear, need no judgement, and lose information
  only where protection requires it. `closure` and `occasionKind` enumerated (E8);
  `taxonInclusion` and `taxaWithheld` (E10); `__survey_taxa` and one table per deposit
  × protocol × response type (E4.2, E6, ruling #31); individuals at risk, lost marks,
  never-detected catalogue entries and all-zero sessions (E4.4, ruling #30); partial
  identity (E2); life stage, higher-rank records and empty `taxonID` (E6); E7 for
  projected coordinates, trap arrays, multi-taxon tables (the `_exact` sibling), other
  locators and displaced coordinates; `components` in the metadata table (E10). Every
  table was rebuilt under v1.1-draft.
- **v1.1-draft, ruling #31 clarified (2026-11-04).** Two methods are two protocols
  only when each has its own survey set; a paired design (both methods on the same unit
  at the same visit) is one table with `obs_method` (E9), as the published
  `dougherty_2016_rustycrayfish_edna` and `lafferty_2024_tidewatergoby_edna` already are.
- **v1.1-draft, E1 and E4 (2026-11-04, Breeding Bird Survey, #24).** E1: `y` is never an
  aggregate *across surveys*; a run total over the stops of one survey, as the source
  publishes it, is that survey's observation. E4: the split of a table over about five
  million rows is stated as period parts, `output/<table>.parts/part-NN.csv` with one
  `__dataset.json` and one set of side tables, one table on Redivis.
- **v1.1-draft, search-encounter SCR ruling (2026-11-05).** E9: a search-encounter
  survey the source deposited as detector locations × occasions searched (with effort)
  is spatial capture–recapture under the existing form; one with continuous tracks or
  locations is held. First table: `broekhuis_2020_mara_cheetah_scr`.
- **v1.1-draft, rulings of 2026-11-06** (holds in the review queue through batch 34, #10):
  - E2: with several sign types, `y` follows the authors' model's detection definition; every sign count ships as `obs_`.
  - E4.4: individual ids valid only within a session give units scoped to that session, not linked across sessions.
  - E4: a survey not surveyed for one taxon at a detector shared by all taxa is not surveyed for any (no rows).
  - E4: `inferred` covers a survey set inferred from detections (a survey iff anything was detected there).
  - E6: names the source treats as synonyms are one taxon; no merging on outside authority; a non-species name stays at the rank it identifies.
  - E8: within-visit timed intervals: the occasion is the visit, the intervals are `obs_` columns.
  - E8 (2026-12-21, #249): repeated counts per interval with no visit count deposited keep the intervals as occasions.
  - E9: count-detector SCR admitted (`responseType = count`, `trap`, `__traps`, effort `obs_`, no `occasion` for one occasion).
  - E9: eDNA detection call: the source's call, else y = 1 where the replicate amplified, Ct in `y_raw`; `obs_blank_positive` for a positive field blank.
  - E9: time to detection ships as `detection` 0/1 with the time and a censoring flag as `obs_` columns.
  - Intake: ODC-By 1.0 proceeds; "Other (Open)" and a CC0 badge with a consult-the-PIs clause are unclear terms; refusal or no reply means link, not reshare.
  - Intake: an all-zero table is admitted, with notes saying nothing was detected and p is not estimable from it alone.
  - E1: a source with a per-visit series and a season total that covers surveys the series lacks ships both, as two tables (Swiss MHB).
  - E3 (existing rule applied): an editor's territory delineation from shared field visits is an observation; occasion = visit × editor, `observer` = editor, `closure = dependent`.
  - Intake: a single-visit site-unit table (`n_occasions = 1`, `n_periods = 1`) is generally not eligible; exceptions are Ben's case-by-case call (first: `bradferlawrence_2025_ukwood_plant_comm`, kept).
  - Intake (scale, #24): the Breeding Bird Survey block and stop tables stay regional (BCR 15); national block (about 210M rows) and stop (about 1.26B rows) tables are not built.
  - Intake (`processing_guide.md`): the Dryad intake is anonymous by default and a deposit whose anonymous download fails (404/405) is `blocked`; a short-lived token Ben supplies in `DRYAD_TOKEN` is used when set (amended 2026-11-06, batch 35).
  - Intake: a use constraint that only routes questions on appropriate use to a point of contact (the USGS default wording) is not a restriction; one that asks to be contacted before use is still unclear terms.
  - E7: a flagged taxon is coarsened whoever published it (the agency exception is withdrawn); (a) needs the source's own statement about the data, not a word in a paper's title.
  - E9: spatial mark-resight admitted as count SCR: marked individuals as units, unattributable sightings under the reserved units `unmarked` and `marked_unidentified`.
  - E8: repeated rows of one taxon within a visit (interval × distance band): `y` is the visit total, each cell an `obs_` column; exact duplicate entries are dropped.
  - E4: a survey only the protocol schedules (no record, no detection) is not shipped; a study-wide occasion keeps only the sites monitored that year.
  - Intake: OGL-UK-3.0 proceeds; a request to discuss analyses with the authors, and a not-for-profit line on a record badged otherwise, are unclear terms.
  - Intake: recorded within-visit intervals and time to detection are replication, not single-visit.
  - Intake: partly overlapping deposits both ship; each table's notes name the other.
  - E2: an automated recogniser's thresholded detection is the source's call; a threshold on an unstated subset is held.
  - E8: counts split by life stage or sex within a visit: `y` is the total, each class an `obs_` column.
- **v1.1-draft, rulings 17 to 21 of 2026-11-06** (NEON batch 38, #10):
  - E2: a count the source labels as estimated is kept with `obs_count_estimated` (17); an unlabelled count is flagged only by a rule stated in the standard, the first being tick larval counts in exact multiples of 1,000, `obs_count_likely_estimated` (18).
  - E4.2: a complete-list protocol with no target list may take the per-site pool of taxa recorded in the table as the taxa surveyed for, through `__survey_taxa`, with `surveyEvidenceNote` saying the pool is derived from detections (19).
  - E6: "*X* sp." and "*X* spp." codes of one higher taxon are one taxon; `taxonRemarks` lists both codes (20).
  - E10: optional `subsampleColumn` names the `obs_` column holding the identified fraction; the validator checks it names such a column with values in (0, 1] (21).
- **v1.1-draft, private-land ruling (2026-11-06, #152).** E7: coordinates are coarsened to 0.1° when the source says the sites are on private or community land, or reached under a landowner or community agreement, unless it says the landowners consented to publication; only the units the source marks, when it marks them; no `_exact` sibling. `coordinatesCoarsened.rule` (`taxon`, `private_land`) records the trigger, and the validator checks that a `private_land` table has no coordinate finer than the 0.1° grid. First table: `clipp_2024_wvprivate_comm`.
- **v1.1-draft, metabarcoding ruling (2026-11-13, Ben, batch 58, #10).** E9: metabarcoding
  is a detection response: `y = 1` at or above the source's reporting threshold, the read
  count in `y_raw`, sequencing depth an `obs_` column, the taxa surveyed for through
  `__survey_taxa`, markers and PCR replicates as occasions or `obs_` columns.
- **v1.1-draft, independent-sessions ruling (2026-11-14, #204).** E4.4: whether sessions are linked follows the authors. Sessions the source treats as independent replicate populations give units scoped to the session even with global ids, the global id kept as a `unit_` column; sessions treated as repeated surveys of one population keep the individual across sessions. First table: `howe_2022_ontario_bear_scr`.
- **v1.1-draft, partitions ruling (2026-11-15, Ben, #72).** E4: an exception to ruling #31 for size. A table that would be over 1 GB as CSV ships split by a regional stratum the source codes for every unit, one complete table per region with its own recorded-taxon pool, each declaring `partitionOf` and `partitionBy` (E10, checked by the validator); the whole table is not also shipped; E7 applies per regional table; zeros outside a region's pool may be added on reassembly (`eco_stack()`) only where every regional table is `taxonInclusion = recorded` with no `__survey_taxa`. First case: the national Breeding Bird Survey table, replaced by 37 tables by Bird Conservation Region (`ziolkowski_2026_bbs_bcr<N>_count`) and withdrawn.
- **v1.1-draft, `summary.n_units_multi_period` (2026-12-21, #234 PR C).** E10: a table with a
  `period` column records in `summary` the number of units with a row in two or more periods,
  out of `n_units`. A count, with no flag derived from it. `write_table()` computes it; the
  published tables took it from one query each against the table on Redivis
  (`notes/decisions/234_n_units_multi_period.csv`), written into `__dataset.json` without
  rebuilding the cores, so their `coreMd5`, `standardVersion` and `buildDate` keep the build's
  values.
- **v1.1-draft, `periodKind` decided by count (2026-12-19, Ben, #234 follow-up).** E8: the
  `periodKind` tests apply in a fixed order (visit, then one period per year counted over the
  table, or within the unit where the period is an index kept per unit, then a designed round,
  then `other` with a note), replacing the judgement between a biological
  season and a bout named after a season, and the per-grid-index sentence.
- **v1.1-draft, `periodKind` and `stateKind` (2026-12-19, Ben, #234).** E8: `periodKind`
  (`year_or_season`, `session`, `visit`, `other` with a required `periodKindNote`) says what one
  step of `period` is, required exactly when the table has a `period` column. E2: `stateKind`
  (`biological_state`, `location`, `mark_status`, `encounter_type`, `identity_code`,
  `detection_class`; a list of two for a crossing) says what a `state` table's codes
  distinguish, required exactly when `responseType = state`. Both are conditional fields in E10
  and checked by the validator. The published tables were backfilled in their scripts and
  `__dataset.json` from a hand pass and stated rules (`notes/decisions/234_kinds_backfill.csv`),
  without rebuilding the cores, so their `standardVersion` and `buildDate` keep the build's
  values.
- **v1.1-draft, marked individuals never resighted (2026-12-23, Ben, #141).** E4.4 and E9: a
  mark-resight table declares `markResight: true`, and its `__units` carries `unit_reserved`
  and `unit_mark_applied`. An individual whose mark was applied outside the table
  (`unit_mark_applied = 1`) is a unit even if never resighted; an individual known only by a
  natural mark is not. Checked by `never_detected` and the new `mark_resight`. First table:
  `whittington_2025_banff_grizzly_smr`. `rees_2023_victoria_cat_smr` (natural marks, every
  cat sighted) predates the field and gains it, with `unit_mark_applied = 0`, at its next rebuild.
- **v0.3.1 (2026-11-01)** and earlier: see `standard_draft.md`.
