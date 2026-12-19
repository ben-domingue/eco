# Hand pass for `periodKind` and `stateKind` (#234)

2026-12-19. A reading and recording pass. It changes no table, script, `__dataset.json`, standard or validator. The rows are in `234_hand_pass_states.csv` (57 tables) and `234_hand_pass_periods.csv` (211 tables).

**Method.**
- Sources: each table's `__dataset.json` (as committed on `origin/main` at 2456143), the header and period-building code of its `data/` script, and the full script where those did not settle it. No `__periods` table was fetched and no paper was needed: the scripts settled every table.
- Describe first, classify second. Every description was written before any draft value was assigned, and all descriptions in a set were finished before classification began. The state tables were read in this session. The period sample was split between two subagents, each given the rule verbatim. One read stratum a; the other read b and c, and opened issue B2 only after its pass-1 file was complete.
- Sample:
  - a: all 72 tables where `visit` is plausible (site tables with `occasionKind` other than `time`, plus 4 individual tables with `cell` or `method`).
  - b: the 19 flagged tables not already in a. Burgstahler and the two Sandercock tables are in a.
  - c1 to c4: `random.Random(234 + i).sample(pool, 20)`, where the pool is the sorted stratum minus tables already in a or b (pools of 193, 125, 46, 42).
  - c2 and c3 were mixed (three or more kinds of period in the 20), so 20 more were read from each with `random.Random(1234 + i)` from the remaining pool. Those rows say "[escalation draw]" in `evidence`; c3 is now 40 of its 46. c1 and c4 each had one dominant kind (annual) plus at most two borderline tables, so they were not escalated; calling c1 unmixed is a judgement.

## Findings, Part 1: the 57 `state` tables

All 57 were read, with full `stateCodes` and the script header (and the mapping section of the script where the header left the codes unclear). Each description was written before any value was assigned. Rows: `234_hand_pass_states.csv`.

**1. Fit under the draft six.** 54 clean, 3 forced, 0 none.

| draft value | tables |
|---|---|
| `biological_state` | 35 |
| `location` | 5 |
| `encounter_type` | 4 |
| `identity_code` | 3 |
| `detection_class` | 3 |
| `mark_status` | 2 |
| `biological_state+location` | 3 (Tsuboi x2, McCrea) |
| `biological_state+mark_status` | 1 (Lloyd) |
| `mark_status+encounter_type` | 1 (Letourneux) |

Forced:
- `ruff_2025_piwo_state` as `detection_class`: the code is a binned count of detection-days, not the detection's certainty or timing (see 3).
- `paquet_2015_weaver_helpers_ms` as `biological_state`: the number of helpers at the nest describes the social group, not the bird.
- `mellado_2021_carollia_injury_ms` as `biological_state`: the injury is caused by the mark. It is a condition of the animal, but its subject is mark effects, and the companion table is `mark_status`.

None of the three needs a new value. Two departures from the first-pass assignment in the issue:
- The three Rivera tables move from `detection_class` to `biological_state` (see 3).
- McCrea is not a fixed ringing colony (see 4).

Fourteen tables carry a "detected, state not determined" code (`unobserved_code = yes`), all of them `biological_state` (some crossed): Chauvenet x2, Culina x2, Deprenger-Levin msrd, DiRenzo, Hollanders rdms, Levy x2, Lloyd, Marescot x2, Paquet, Warret Rodrigues. B3's allowance for such a code is used, and no other kind needs one.

Every table has `can_change = yes`. No table in the 57 has a code fixed for the unit's life.

**2. Is `location` distinct from `biological_state`?** Yes. Five tables code only where the animal was encountered:
- `barrile_2022_bridgerteton_toad_msrd` (primary vs alternative breeding site, relative to each toad);
- `chabanne_2017_perth_dolphin_msrd` (three areas);
- `hastings_2018_forrester_philopatry_ms` (six pupping areas, plus a natal-release code);
- `hastings_2018_seak_philopatry_ms` (five rookeries);
- `sossover_2026_outerbanks_coyote_ms` (seven islands).

Three cross location with a biological axis: `tsuboi_2020_japan_charr_ms` and `tsuboi_2020_japan_masu_ms` (age class x stream section) and `mccrea_2010_kattegat_cormorant_ms` (age class at the record x colony). These are multi-site models (movement, philopatry, dispersal). A user who wants movement data would otherwise have to dig them out of 35 `biological_state` tables, and the codes name places, not conditions. Folding them into `biological_state` would also turn the two Tsuboi tables and McCrea from crossings into single values, losing exactly the distinction they encode.

**3. Graded detections.**
- `ruff_2025_piwo_state` (detections on 3 or fewer vs 4 or more days of the week) reads as **an ordinal index that should have been `responseType = ordinal`**. It is an ordered binning of a count (detection-days, 0 to 7) within the occasion. It is not a grading of the detection's certainty or time, and not a latent state of the site: the authors read high-frequency weeks as more intensive use, but the code itself is an activity index. standard.md E2 defines `ordinal` as "an ordered index that is neither a count nor a latent state", with an anuran calling index as the example; calling indices are also routinely fitted with multi-state occupancy, so the authors' model does not decide the type. Recorded as `detection_class` (forced); a retype is for Ben (not done here).
- The three Rivera tables (day only, night only, both) read as **a state of the site**. The authors' latent state is diel use (a site used by day, by night, or both), and the observed codes map one to one onto it. The codes are not ordered, so they cannot be `ordinal`, and they do not grade how good or how frequent the detection was. Recorded as `biological_state`, with the caveat that "biological" is a stretch for a behavioural use pattern. `use_state`, or a broadened `biological_state` definition ("a condition or use of the animal or site"), would read more naturally.
- Ferguson and Molinari-Jobin (certain vs uncertain records) are the clean `detection_class` members: the code grades the reliability of the detection, which is what false-positive occupancy models need.

So `detection_class` really means *detection certainty*: after Ruff and Rivera move out, its only members are the two certainty tables.

**4. McCrea.** `mccrea_2010_kattegat_cormorant_ms` is not a ringing-colony code. Codes 1 to 3 (ringed as a nestling at V, M, S) occur only in the ringing year. Codes 4 to 6 (seen breeding at V, M, S) can occur in any later year and can differ from the natal colony and from year to year: this is the McCrea et al. (2010) multi-site model of natal and breeding dispersal. It is `biological_state+location` (age class at the record x colony). No table in the 57 has a code that cannot change; the nearest are the release and marking codes folded into a live state (`hastings_2018_forrester_philopatry_ms` code 7, Gelle and McKnight pre-breeder codes that include the ringing event, Letourneux and Schaub codes that include marking). Each is a one-off code on the first row, not a fixed state.

**5. The four named tables.**
- `letourneux_2022_snowgoose_ms`: a **crossing**, `mark_status+encounter_type`. Live encounters are split by marks carried (ring only, ring plus collar; collar loss moves a bird from 2 to 1), and code 3 is a dead recovery from hunting whatever the marks. The crossing is incomplete: dead recoveries are not split by marks, and code 2 merges recapture with resighting.
- `lloyd_2020_marion_elephantseal_ms`: **crossing**, `biological_state+mark_status` (pre-breeder, subordinate, dominant or unknown, x two tags or one).
- `mellado_2021_carollia_tagloss_ms`: **mark status** (arm band only, collar only, both).
- `pakanen_2020_dunlin_ms`: **mark status** (no geolocator, carrying one, removed). "Removed" is a history of the device, still about marks.

**6. Tables that may not be `state` tables.** `ruff_2025_piwo_state` (an ordinal index, above). `paquet_2015_weaver_helpers_ms` is a count of helpers coded as states with an "unknown" code. It is legitimately multi-event as the authors fit it, but the number of helpers could equally have been shipped as an `obs_` covariate of the capture. Recorded only. No other table looks mistyped.

**Out of scope, listed:** the five tables the authors treat as multi-state but which ship `responseType = detection`, with states, if any, as covariates:
- `arsocivil_2019_scotland_dolphin_rd` (`unit_sex`, `unit_sexed_period`);
- `arsocivil_2019_scotland_dolphincalf_cjs` (`unit_mark_group`);
- `oosthuizen_2019_marion_seal_rd` (no state-like covariate in `columns`);
- `volzke_2021_macquarie_seal1950s_cjs` and `volzke_2021_macquarie_seal1990s_cjs` (`unit_tag_type`, `unit_first_age_class`).

## Findings, Part 2: `period` in 211 of the 504 tables

**1. Tally of `draft_value` x `fit` by stratum.**

| stratum | n | year_or_season clean / forced | session clean / forced | visit clean / forced | other |
|---|---|---|---|---|---|
| a | 72 | 42 / 13 | 8 / 4 | 2 / 2 | 1 |
| b | 19 | 7 / 2 | 10 / 0 | 0 / 0 | 0 |
| c1 | 20 | 18 / 2 | 0 / 0 | 0 / 0 | 0 |
| c2 | 40 | 30 / 0 | 3 / 7 | 0 / 0 | 0 |
| c3 | 40 | 21 / 5 | 12 / 2 | 0 / 0 | 0 |
| c4 | 20 | 19 / 1 | 0 / 0 | 0 / 0 | 0 |
| all | 211 | 137 / 23 | 33 / 13 | 2 / 2 | 1 (fit none) |

`visit` almost never occurs. Of the 72 tables picked because `visit` was plausible, only `chandler_2009_wmnf_cswa_removal` and `kery_2016_flevoland_wagtail_ds` are clean visits (repeat point counts within one season; occasions are removal intervals or distance bins). `raman_2024_nilgiris_birds_ds` and its `_exact` twin are a per-transect visit index across November 1995 to May 1996, which the script calls two field seasons: forced. Most tables with `cell`, `spatial` or `method` occasions have annual periods.

**2. Is `session` coherent?** No: it holds four things.
- *Multi-night trapping sessions, closed within* (the meaning the draft intended): the NEON small-mammal bouts (9 `_rd` tables and `neon_2026_smallmammals_count`), Fouchet, Husemann x2, Efford skinks x2, Nichols, Hollanders x2, Ergon, Valenzuela, Jordan, Rivest, Lazenby x2, Macario, Gardner (forced: roughly annual but undated).
- *Survey rounds or trips, several per year, one survey each*: Bedwell, Laramie, Glorioso and Ruiz (monthly), Goldingay (censuses 5 to 7 months apart), Allen (two autumn eDNA rounds, forced), and the eDNA sampling events of Morrison and Sepulveda x2.
- *A single capture occasion of an open model, with no occasion column*: Fabritius x2 and Arango (one search day), Messerman x2 (one half-monthly search) and Glorioso 2026 (one refuge survey per month). All forced: "session" reads as a closed multi-occasion block, and these are not.
- *Indexes that are not a shared time*:
  - `rees_2023_victoria_cat_smr`: grid x deployment, numbered by start date;
  - `vandeweyer_2024_australia_mouse_scr`: the k-th session of each grid;
  - `azzurro_2022_med_climatefish_count`: a calendar-month index with irregular, mostly annual revisits;
  - `faria_2026_azores_plates_count`: a monthly settlement-plate exposure window, not a survey;
  - `neon_2026_landbirds_ds`: year x bout flattened into one index, closed within a year and open between.

**3. A round that is clearly not a visit.**
- `allen_2021_nj_lanternfly_edna`: the authors' "round"; occupancy changes between the two autumn rounds.
- `cove_2018_lowerkeys_exact_dynocc`: period 1 is each site's first survey (2013 or 2014), period 2 the 2015 resurvey. A per-site round, not a calendar year.
- The six single-occasion open-model tables in 2, and Bedwell (monthly, occupancy may change).

Merging `survey_round` into `visit` would put Allen in `visit` by name. Only the "state constant" condition keeps it out.

**4. Where `year_or_season` precedence gave a wrong or doubtful answer.** Sixteen tables, in three groups.
- *Sampling bouts named after a season.* Seven NEON aquatic tables marked forced (`aqplants_occ`, `fish_removal` x2, `macroinverts_count` x2, `zooplankton_count` x2) and `faria_2026_azores_mpa_patella_count` (May and September campaigns). NEON labels each bout spring, summer or fall, about three a year, one day each, so precedence makes them `year_or_season`. The NEON small-mammal bouts, which carry no season label, came out `session`. The two NEON programmes now get different values for the same design. The four NEON macroinvertebrate and zooplankton DNA occupancy tables, the same bouts, were marked `year_or_season` clean, so even within the hand pass the NEON aquatic tables are not consistent. The NEON fish tables reach `year_or_season` through a `season` column.
- *Sessions with a season column.* `malachowski_2026_koloa_rd` (primary occasions about six months apart; season is a covariate) and `moinet_2024_nz_mouse_scr` (removal sessions) are wrong: both are sessions. `broekhuis_2020_mara_cheetah_scr` (two 90-day sessions a year, tied to the migration) and `nicolau_2021_porsanger_vole_ccr` (spring and autumn sessions) could go either way.
- *Other forced cases.*
  - `steinmetz_2025_maewong_tiger_rd`: biennial sessions.
  - `armstrong_2024_hydrilla_dynocc`: the source treats each survey as a primary period; the year is the processor's grouping.
  - `kleiven_2020_varanger_dynocc`: seasons with no calendar bounds in the deposit.
  - `cove_2018_lowerkeys_exact_dynocc`: see 3.

**5. `other`.** One table: `kery_2021_swiss_mspwoodpecker_binom`, where the period is a calendar day (4,207 dates of opportunistic checklists, 1990 to 2015). Together with `azzurro_2022_med_climatefish_count` (calendar month) and `faria_2026_azores_plates_count` (monthly exposure window), both forced into `session`, it forms a small cluster: a fixed calendar bin used to group records, not a designed survey. That is 3 of 211.

**Stacked and cohort periods.** The period is the year or deployment in which a unit had its only survey, and no unit is in two periods:
- Fiss x2, Roberts 2025 Arkansas x2, Perea, Dutta, Dyck (disjoint, renumbered station sets per season);
- Burgstahler: one ~30-day deployment per site, 2021 to 2024, so the single-season tag is correct;
- Sandercock x2: one visit or one Malaise season per plot, with the protocol changing by year;
- Szewczyk x2.

The same pattern occurs where identities are not linked across sessions: Howe, Mattioli, Broekhuis, Nicolau, and Buhl in part.

**Correction to the issue:** `roberts_2019_sierranevada_birds_count` and `roberts_2019_sierrane_birds_exact_count` are *not* stacked. Points are revisited across years (1,288 point-years at 184 points); their periods are ordinary years.

**6. Mechanical rules.** One ordered rule set, run over the `__periods` columns in `sideTables` (prefix `period_` dropped) and `temporalCoverage`, against the 211 hand values. The rule code is in the PR description.

| rule | test | covers | disagrees with hand | agrees but hand marked forced |
|---|---|---|---|---|
| U0 | a `visit` column | 2 | 0 | 0 |
| U1 | a year column (`year`, `seal_year`, `year_start`, `winter`) and `n_periods` no more than the calendar years spanned by `temporalCoverage` | 119 | 0 | 8 (the stacked or cohort tables, Cove, Steinmetz, Armstrong) |
| U2 | else a `season` column | 20 | 0 | 8 (NEON fish x2, Dutta, Dyck, Broekhuis, Malachowski, Moinet, Nicolau) |
| U3 | else a session, bout, month or dates column (`eventID`, `session`, `sampling_period`, `month`, `dates`, `bout`, `bout_start`, `days_to_next`, `first_night_*`, ...) | 43 | 10 (9 NEON aquatic: aqplants, macroinverts and zooplankton count and DNA tables; Faria patella) | 5 |
| hand | none of these | 27 | | |

U3's ten disagreements are exactly the precedence cases in 4. The rule says `session`, the hand pass said `year_or_season` by precedence, and the rule is arguably right.

The 27 left to hand fall into three groups:
- Annual CJS tables whose `__periods` carry no year column: Martínez-Villegas x4, Morganti, Paquet, Teitsworth (year NA).
- The open single-occasion tables.
- Odd cases: Allen, Kéry woodpecker, Koester x2, Morrison, Raman x2, Sepulveda, Kleiven, McTigue, Fouchet, Gardner, Macario, Valenzuela, Vandeweyer.

U1 is safe as stated (0 wrong in 119) but needs PR C's `n_units_multi_period` beside it to separate stacked tables; that count, not the period kind, is what says they are not multi-season.

**Estimate for the 504.**
- Stratum a (72 tables) is read in full here and must be audited by hand anyway.
- In the other 432, the rules leave about 14% to hand (19 of 139 in b and c), plus the precedence cases if the ruling keeps precedence.
- So about 60 to 90 tables by hand beyond stratum a, or 130 to 160 tables read in all.

## Findings on the way

- `haas_2025_sweden_waterbird_exact_count` and `haas_2025_sweden_waterbirdse_exact_count` name scripts in `__dataset.json` (`data/haas_2025_sweden_waterbird_exact_count.R`, `data/haas_2025_sweden_waterbirdse_exact_count.R`) that do not exist. They appear to be built by their non-exact siblings (`data/haas_2025_sweden_waterbird_count.R` builds the first). The table-to-script map in `metadata.csv` is wrong for them, and the B5 backfill, which patches scripts per table, would not find them. Not fixed here.
- `burgstahler_2026_wa_shrubsteppe_mamm_occ`: the single-season tag is right (each site had one deployment); its 4 periods are cohort years.
- `molinarijobin_2012_alps_lynx_fpocc`: `responseType = state` is right; the states are record certainty (false-positive occupancy). The tag's silence on multi-state is a tag gap only.

## Recommendations

These are recommendations for rulings 2 and 3. Nothing here is settled.

### `stateKind`

Keep six values, with these changes from B3:

1. **Keep `location`** as its own value: 5 pure tables (Barrile, Chabanne, Hastings x2, Sossover) and 3 crossings (Tsuboi x2, McCrea). The codes name places, the models are movement and dispersal models, and folding them into `biological_state` would erase the three crossings.
2. **Move the three Rivera tables to `biological_state`**, and widen its definition to "a condition or use of the animal or site that can change". The diel code (day, night, both) is the authors' latent state of the site, not a grading of the detection.
3. **Narrow `detection_class` to detection certainty**, and consider renaming it `detection_certainty`. Its clean members are Ferguson and Molinari-Jobin. Its only other member, Ruff, belongs elsewhere (ruling below).
4. **Ruff: retype to `responseType = ordinal`** (a separate ruling; not done here). It is an ordered binning of detection-days within the week, which is what E2's `ordinal` describes. If Ben prefers to leave it `state`, then `detection_class` must keep the wider definition ("the certainty, timing or frequency of the detection itself") and Ruff stays as forced.
5. **McCrea is `biological_state+location`**, not a fixed ringing colony. No table in the 57 has a code fixed for the unit's life, so no `fixed_attribute` value is needed.
6. **Lists of two are needed**, for 5 tables: Tsuboi x2, McCrea, Lloyd, Letourneux. Two is enough. Marescot's three dimensions (age or breeding class, rank, disease) are all one kind.
7. **No new value.** The three forced tables fit without one:
   - Paquet: number of helpers, under `biological_state`;
   - Mellado injury: an injury caused by the mark, under `biological_state`;
   - Ruff, as in 4.

Resulting vocabulary: `biological_state`, `location`, `mark_status`, `encounter_type`, `identity_code`, `detection_certainty` (or `detection_class`, if Ruff stays a state table).

### `periodKind`

The draft's main weakness is the precedence rule and what `session` means. Recommended:

1. **`year_or_season` means at most one period per year, or a biological season**, such as a breeding season or a winter, not a sampling bout named after a calendar season. Drop the precedence of season over session for bouts.
   - NEON aquatic bouts and Faria's campaigns go to `session`.
   - Malachowski, Moinet and Nicolau go to `session`.
   - Broekhuis stays a judgement.

   U3's ten disagreements then disappear. U2 (a `season` column) does not become safe: Malachowski, Moinet and Nicolau have a season column and would be sessions, and NEON fish would move too. U2 would be audited by hand or narrowed (for example, to `n_periods` no more than twice the years spanned, with a biological season named in `__periods`).
2. **Define `session` by dating, not by closure**: "a dated survey or trapping round, several per year or irregular, whether it holds one occasion or several". That takes in the six single-occasion open-model tables (Fabritius, Arango, Messerman, Glorioso 2026) cleanly, instead of adding an `occasion` value whose name would collide with the `occasion` column.
3. **Keep `visit`**, defined only by the state being constant across periods within one season, never by the source's word "round". It is rare (2 clean in 211). Allen and Cove show that "round" does not imply a visit.
4. **Add `calendar_bin`**: "a fixed calendar interval (day, month) used to group records, not a designed survey round". Members: Kéry woodpecker (day), Azzurro (month), Faria plates (exposure month). The case is weak, at 3 of 211 tables; the alternative is `other` with a note, which these three would fill predictably. Ben's call.
5. **No crossing for `periodKind`.** `neon_2026_landbirds_ds` (year x bout flattened) is the only table that wants one; give it `session` with a note.
6. **Stacked and cohort tables stay `year_or_season`.** What a period is does not change because no unit repeats. PR C's `n_units_multi_period = 0` is what marks them, and #15's multi-season rule must use it.
7. **Per-grid session indexes** (Rees, Vandeweyer) are `session`. That a period value is not a time shared across units is a separate fact, like stacking, and not one for `periodKind`.

Resulting vocabulary: `year_or_season`, `session`, `visit`, `calendar_bin` (optional), `other` (with a required note).

### Backfill

- A rule-first backfill is workable for `periodKind`: U1 to U3 plus hand reading for roughly 60 to 90 tables, with stratum a read in full.
- An extra safe rule for annual CJS with undated `__periods` (`unitKind = individual`, `closure = none`, `occasionKind = none`, and a `__periods` note or label saying "annual") would cut about 7 of the hand cases. This is untested beyond this sample.
- `stateKind` is all by hand, and this CSV already holds values for all 57.

### Where I am unsure

- Whether `year_or_season` should include sub-annual biological seasons at all. Rivera Chicago (quarterly) and Dutta (winter and summer) are seasons in the authors' terms. The line between a biological season and a bout named after one is a judgement, and it moves 10 to 20 tables.
- Broekhuis, Gardner, Kleiven and Raman: two values are defensible for each.
- Whether Rivera's diel use is "biological". Calling it a use state of the site is more accurate, which is why the definition should be widened.
- c1 was not escalated; with Cove and Kleiven it has two borderline tables, and a stricter reader might have drawn 20 more.
