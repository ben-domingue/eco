#!/usr/bin/env Rscript
# Table:  nuijten_2020_bewickswan_cjs
# Source: Dryad doi:10.5061/dryad.g1jwstqpj, version 84615 (published 2020-09-28), licence CC0 1.0 (asserted).
# Paper:  Nuijten, R. J. M., Vriend, S. J. G., Wood, K. A., Haitjema, T., Rees, E. C., Jongejans, E. & Nolet, B. A. (2020).
#         Apparent breeding success drives long-term population dynamics of a migratory swan. Journal of Avian Biology
#         51(11). doi:10.1111/jav.02574 (open access; read. The supplement was not opened).
# Data:   encounter-history.csv: 3,736 birds x 47 winters (1 = 1969 .. 47 = 2015), 1 = resighted at least once that winter
#         (December to February), else 0; no missing cells. counts-jp.csv: census totals (imputed between census years)
#         and juvenile percentages. ipm-output.xlsx: model estimates.
# Mapping (CJS): unit = the deposited id, taxon = CYGCOB, period = 1..47, y = the cell. unit_marker: the deposit does not
#   say which scheme a bird is from, but ids have 6 characters (3,192) or 4 (544), exactly the paper's 830 + 529 + 1,833
#   leg-ringed (WWT) and 79 + 33 + 432 neck-banded (NIOO) birds, and the detections split 13,358 / 2,201 exactly as the
#   paper's bird-winters (all asserted). The authors give the two marker types their own resighting probability.
#   At-risk span: caught in winter at ages the deposit does not give (the paper counts 909 marked as first-winter birds
#   and 562 as yearlings, not identified in the file), so every bird has rows from 1969 (E4.4, unknown age).
#   surveyEvidence = deposited_matrix. No coordinates.
# Not shipped: counts-jp.csv (population totals, not a survey of units; imputed), ipm-output.xlsx (model output).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "nuijten_2020_bewickswan_cjs"; DOI <- "10.5061/dryad.g1jwstqpj"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), attr(dir, "version") == "84615")
s <- fread(file.path(dir, "encounter-history.csv"), header = TRUE)
yi <- fread(file.path(dir, "counts-jp.csv"))
stopifnot(identical(dim(s), c(3736L, 48L)), identical(names(s)[-1], as.character(1:47)), identical(yi$YearIndex, 1:47), identical(yi$Year, 1969:2015))
setnames(s, 1, "id"); H <- as.matrix(s[, -1]); storage.mode(H) <- "integer"
neck <- nchar(s$id) == 4L
stopifnot(!anyNA(H), all(H %in% 0:1), all(rowSums(H) > 0), !anyDuplicated(s$id), all(nchar(s$id) %in% c(4L, 6L)),
          sum(neck) == 79L + 33L + 432L, sum(!neck) == 830L + 529L + 1833L, sum(H[!neck, ]) == 13358L, sum(H[neck, ]) == 2201L)
cat("  first winter with a neck-banded bird:", 1968L + min(which(colSums(H[neck, ]) > 0)), "\n")
long <- data.table(unit = rep(s$id, each = 47L), taxon = "CYGCOB", y = as.vector(t(H)), period = rep(1:47, nrow(s)),
                   unit_marker = rep(ifelse(neck, "neck_band", "leg_ring"), each = 47L))
long <- order_eco(long)
stopifnot(sum(long$y) == 15559L)
taxa <- make_taxa("CYGCOB", "Cygnus columbianus bewickii", vernacularName = "Bewick's swan", taxonRank = "subspecies")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
periods <- data.table(period = 1:47, year = 1969:2015)
dataset <- list(
  title = "Winter resighting histories of 3,736 leg-ringed or neck-banded Bewick's swans, northwest Europe, 1969-2015",
  creator = "Nuijten, Rascha; Vriend, Stefan; Wood, Kevin; Haitjema, Trinus; Rees, Eileen; Jongejans, Eelke; Nolet, Bart",
  pubDate = "2020", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Nuijten, R., Vriend, S., Wood, K., Haitjema, T., Rees, E., Jongejans, E., & Nolet, B. (2020). Apparent breeding success drives long-term population dynamics of a migratory swan [Dataset]. Dryad. https://doi.org/10.5061/dryad.g1jwstqpj",
  paperDOI = "10.1111/jav.02574",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Mark-resighting histories of Bewick's swans from two ringing schemes, the Wildfowl & Wetlands Trust (leg rings) and the Netherlands Institute of Ecology and its predecessor (neck bands, since 1989), over 47 winters. The authors combined them with census totals and juvenile proportions in an integrated population model.",
  samplingProtocol = "Swans caught and marked on the wintering grounds; marked birds reported by volunteer bird watchers across northwest Europe; a bird is recorded for a winter if seen at least once from December to February.",
  samplingProtocolCode = "ring_resight", surveyEvidence = "deposited_matrix",
  responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one pooled record per winter",
  periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Wintering range in northwest Europe, chiefly the United Kingdom and the Netherlands (no coordinates deposited)",
  temporalCoverage = "1969/2015",
  covariateNote = "unit_marker: leg_ring (WWT scheme) or neck_band (Dutch scheme), read from the length of the id (6 or 4 characters) and confirmed by the paper's totals of birds and bird-winters.",
  notShipped = list(`counts-jp.csv` = "population census totals (imputed between census years) and juvenile percentages: aggregates, not surveys of units",
                    `ipm-output.xlsx` = "model estimates", age_at_marking = "used by the authors, not deposited"),
  notes = "Age at marking is not in the deposit, so every bird has rows from 1969 (E4.4); the paper reports 909 birds marked in their first winter and 562 as yearlings, for whom the earliest zeros precede hatching. Condition on the first detection for a survival model. Neck-banding began in 1989. Period labels are the source's Year for each index; the paper's winters run December to February.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/nuijten_2020_bewickswan_cjs.R")
stage_dict_row(TABLE,
  description = "Winter CJS resighting histories of 3,736 Bewick's swans (Cygnus columbianus bewickii) marked with leg rings or neck bands, northwest Europe, 1969-2015.",
  url = paste0("https://doi.org/", DOI), reference = "Nuijten, R. J. M., Vriend, S. J. G., Wood, K. A., Haitjema, T., Rees, E. C., Jongejans, E., & Nolet, B. A. (2020). Apparent breeding success drives long-term population dynamics of a migratory swan. Journal of Avian Biology, 51(11).",
  doi_paper = "10.1111/jav.02574", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Marker type recovered from id length, matching the paper's totals exactly. Age at marking not deposited.", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture", sampling_protocol = "ring_resight",
  design = "Multi-season (47 winters, 1969-2015)", realm = "Terrestrial", country = "GBR, NLD", coordinates = "None in source",
  notes = "Two marker types with different resighting rates (unit_marker).")
