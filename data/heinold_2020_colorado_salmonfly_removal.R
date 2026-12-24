#!/usr/bin/env Rscript
# Table:  heinold_2020_colorado_salmonfly_removal
# Source: Dryad, doi:10.5061/dryad.v15dv41st, version 58558 (version 2, published 2020-04-02), licence CC0 1.0 as shown on
#         the Dryad dataset page (asserted from the dataset JSON).
#   Kowalski, D. Estimating densities of larval Salmonflies (Pteronarcys californica) through multiple pass removal of
#   post-emergent exuvia in Colorado rivers [Dataset]. Dryad.
# Paper:  Heinold, B. D., Kowalski, D. A. & Nehring, R. B. (2020). PLoS ONE 15(4): e0227088. doi:10.1371/journal.pone.0227088
#         (open access, read).
# Data:   Heinold_et_al_Data.xlsx. Sheet "Three Pass Population Estimates": 19 rows, one per sampling event, with river, site,
#           exuviae collected on passes 1-3, a two-pass and a Huggins population estimate with capture probabilities and AIC
#           weights, and notes ("Extra F.R. site" / "Extra C.R. site" for sites 1A and 4A). Sheet "Larvae vs. Exuvia": ten
#           sites with exuvia and benthic larval densities per m2 (estimates and means).
# Design (paper): exuviae were searched for daily through the June 2010 emergence along two 30.5 m bank transects per site,
#   two or three removal passes with identical effort and personnel per pass, exuviae removed as counted. The paper has
#   "nineteen sampling events when sufficient numbers of exuvia were found" with three passes; those are the 19 rows.
# Mapping (removal, multinomialType = removal, E9): unit = sampling event (E01-E19 in deposited order), because the deposit gives
#   neither the date nor the transect that separates the 2-4 events of a site; cluster_id = site; occasion = pass; y = exuviae
#   collected on the pass; y_raw = the pass. Each event's exuviae are a new cohort (earlier ones were removed), so events are not
#   periods of one population. surveyEvidence = deposited_matrix (all 19 x 3 cells present).
#   The counts are checked against the deposited two-pass estimate, p1^2 / (p1 - p2).
# Not shipped: the estimates (model output); densities per m2 (estimates, and means of three benthic samples per site).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressPackageStartupMessages(library(readxl))
TABLE <- "heinold_2020_colorado_salmonfly_removal"
dir <- download_dryad("10.5061/dryad.v15dv41st", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(dir, "version"), "58558"))
d <- as.data.table(read_excel(file.path(dir, "Heinold_et_al_Data.xlsx"), "Three Pass Population Estimates"))
d <- d[, .(river = River, site = as.character(`Site #`), p1 = `Pass 1 Exuvia`, p2 = `Pass 2 Exuvia`, p3 = `Pass 3 Exuvia`, est2 = `2 Pass Population Estimate`)]
stopifnot(nrow(d) == 19L, !anyNA(d), uniqueN(d$site) == 8L, d[, uniqueN(river), by = site][, all(V1 == 1L)], all(d$river %in% c("Fraser", "Colorado", "Gunnison")),
          all(abs(d$p1^2 / (d$p1 - d$p2) - d$est2)[1:18] < 1e-6))
# the Gunnison event's deposited estimate (5031.5) is not the one its counts give (5141.9); counts shipped as deposited
stopifnot(d$site[19] == "10", round(d$est2[19], 1) == 5031.5, d$p1[19] == 3198, d$p2[19] == 1209)
d[, unit := sprintf("E%02d", .I)]
long <- melt(d, id.vars = c("unit", "river", "site"), measure.vars = c("p1", "p2", "p3"), variable.name = "pass", value.name = "y")
long <- order_eco(long[, .(unit, taxon = "PTECAL", y = as.integer(y), y_raw = paste0("pass", as.integer(pass)), occasion = as.integer(pass), cluster_id = paste0("site_", site), unit_river = river)])
stopifnot(nrow(long) == 57L, sum(long$y) == sum(d$p1 + d$p2 + d$p3))
taxa <- make_taxa("PTECAL", "Pteronarcys californica", vernacularName = "Salmonfly", lifeStage = "exuvia (final larval instar)")
dataset <- list(
  title = "Three-pass removal of salmonfly exuviae in 19 sampling events at eight sites on the Fraser, Colorado and Gunnison Rivers, Colorado, 2010",
  creator = "Kowalski, Dan", pubDate = "2020", doi = "10.5061/dryad.v15dv41st", sourceURL = "https://doi.org/10.5061/dryad.v15dv41st",
  citation = "Kowalski, D. (2020). Estimating densities of larval Salmonflies (Pteronarcys californica) through multiple pass removal of post-emergent exuvia in Colorado rivers [Dataset]. Dryad. https://doi.org/10.5061/dryad.v15dv41st",
  paperDOI = "10.1371/journal.pone.0227088", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Cast skins (exuviae) of the salmonfly were collected from river banks during the June 2010 emergence in repeated removal passes, to estimate larval density without benthic sampling. One row per sampling event and pass, with the exuviae collected, for the events in which three passes were made.",
  samplingProtocol = "Search for exuviae along 30.5 m bank transects within 10 m of the river, two to four people, three passes with identical effort and personnel; exuviae attached to dry substrate counted and removed.",
  samplingProtocolCode = "removal", surveyEvidence = "deposited_matrix", responseType = "multinomial_cell", multinomialType = "removal", unitKind = "site",
  closure = "closed", closureNote = "the three passes of one sampling event are successive removals from one set of exuviae.", occasionKind = "cell", taxonInclusion = "single",
  occasionCodes = list(`1` = "pass 1", `2` = "pass 2", `3` = "pass 3"),
  geographicCoverage = "Fraser, Colorado and Gunnison Rivers, Colorado, USA; no coordinates deposited", temporalCoverage = "2010-06/2010-06",
  covariateNote = "cluster_id: river site as numbered in the source; sites 1A and 4A are the source's extra sites. unit_river: river.",
  notes = "Unit = sampling event in the order deposited; the deposit does not give the date or bank transect that tells the events of a site apart. The paper's nineteen events are those with enough exuviae for three passes, so low-density sites are not represented. For the Gunnison event (E19) the deposited two-pass estimate does not follow from the deposited counts (5,031.5 against 5,141.9); the other 18 agree. Fewer than 30 units.",
  notShipped = list(estimates = "two-pass and Huggins population estimates, capture probabilities and AIC weights (model output)",
                    densities = "exuvia and larval densities per m2 at ten sites (estimates, and means of three benthic samples)"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, script = "data/heinold_2020_colorado_salmonfly_removal.R")
stage_dict_row(TABLE,
  description = "Three-pass removal counts of salmonfly (Pteronarcys californica) exuviae in 19 sampling events at eight sites on three Colorado rivers, June 2010.",
  url = "https://doi.org/10.5061/dryad.v15dv41st",
  reference = "Heinold, B. D., Kowalski, D. A., & Nehring, R. B. (2020). Estimating densities of larval Salmonflies (Pteronarcys californica) through multiple pass removal of post-emergent exuvia in Colorado rivers. PLoS ONE, 15(4), e0227088. https://doi.org/10.1371/journal.pone.0227088",
  doi_paper = "10.1371/journal.pone.0227088", doi_data = "10.5061/dryad.v15dv41st", original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Declared stretch (E9): occasion = removal pass. Unit = sampling event; dates not deposited.", source_via = "Dryad (version zip)")
stage_tag_row(TABLE, ds, taxon_group = "Invertebrates", model_family = "Removal (multinomial N-mixture)", sampling_protocol = "removal",
  design = "Single-season (19 sampling events x 3 passes)", realm = "Freshwater", country = "USA", coordinates = "None in source",
  notes = "Exuviae collected on river banks as an index of larval density.")
