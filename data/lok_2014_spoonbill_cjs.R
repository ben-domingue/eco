#!/usr/bin/env Rscript
# Table:  lok_2014_spoonbill_cjs
# Source: Dryad doi:10.5061/dryad.kt845, version 16541 (published 2014-12-15), licence CC0 1.0 (asserted).
# Paper:  Lok, T., Overdijk, O. & Piersma, T. (2015). The cost of migration: spoonbills suffer higher mortality during
#         trans-Saharan spring migrations only. Biology Letters 11, 20140944. doi:10.1098/rsbl.2014.0944 (open access,
#         PMC4321157; read. The electronic supplement was not opened).
# Data:   Seasonal_resighting_histories_spoonbills_2005_2012.txt: 538 rows `ch group`; ch = 28 characters 0/1, group =
#         wintering region (France 65, Iberia 236, Mauritania 237, as in the paper). Four resighting periods a year,
#         October 2005 to September 2012: Oct-Dec and Jan-Mar in the bird's own wintering area, Apr-Jun and Jul-Sep in
#         the breeding areas of the Netherlands and Germany (Dryad usage notes and paper).
# Mapping (CJS): unit = row ("sb001"..; no ring codes deposited), taxon = PLALEU, period = 1..28, y = the cell.
#   unit_winter_region. Not multistate: a bird's region is fixed (27 birds that switched were excluded by the authors)
#   and the area searched follows from the season.
#   Rows begin at each bird's first 1, not at period 1. The birds were ringed as chicks, not caught as adults of
#   unknown age, and "their encounter histories started with their first winter observation" (paper): a summer sighting
#   before that, or any sighting before the third winter, was left out by the authors, so a 0 before the first 1 is not
#   a recorded non-detection (asserted: every first 1 falls in a winter period).
#   surveyEvidence = deposited_matrix. No coordinates.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "lok_2014_spoonbill_cjs"; DOI <- "10.5061/dryad.kt845"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), attr(dir, "version") == "16541")
s <- fread(file.path(dir, "Seasonal_resighting_histories_spoonbills_2005_2012.txt"), colClasses = "character")
stopifnot(identical(names(s), c("ch", "group")), nrow(s) == 538L, all(nchar(s$ch) == 28L), all(grepl("^[01]+$", s$ch)),
          identical(s[, .N, keyby = group]$N, c(65L, 236L, 237L)), identical(sort(unique(s$group)), c("France", "Iberia", "Mauritania")))
H <- do.call(rbind, lapply(strsplit(s$ch, ""), as.integer))
s[, `:=`(row = .I, first = apply(H, 1, function(r) which(r == 1L)[1]))]
stopifnot(!anyNA(s$first), all((s$first - 1L) %% 4L < 2L))      # first sighting always Oct-Dec or Jan-Mar
long <- s[, .(period = first:28L), by = .(row, group)]
long[, y := H[cbind(row, period)]]
stopifnot(sum(long$y) == sum(H), nrow(long) == sum(29L - s$first))
long <- long[, .(unit = sprintf("sb%03d", row), taxon = "PLALEU", y, period, unit_winter_region = group)]
long <- order_eco(long)
taxa <- make_taxa("PLALEU", "Platalea leucorodia", vernacularName = "Eurasian spoonbill")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "LC"))
q <- (seq_len(28) - 1L) %% 4L; yr0 <- 2005L + (seq_len(28) - 1L) %/% 4L
periods <- data.table(period = 1:28, year = yr0 + as.integer(q > 0L), season = c("Oct-Dec", "Jan-Mar", "Apr-Jun", "Jul-Sep")[q + 1L],
                      area_searched = ifelse(q < 2L, "the bird's wintering area", "breeding areas, Netherlands and Germany"))
periods[, `:=`(start = sprintf("%d-%s", year, c("10-01", "01-01", "04-01", "07-01")[q + 1L]), end = sprintf("%d-%s", year, c("12-31", "03-31", "06-30", "09-30")[q + 1L]))]
stopifnot(periods$start[1] == "2005-10-01", periods$end[28] == "2012-09-30")
dataset <- list(
  title = "Seasonal resighting histories of 538 adult Eurasian spoonbills wintering in France, Iberia or Mauritania, October 2005 to September 2012",
  creator = "Lok, Tamar; Overdijk, Otto; Piersma, Theunis", pubDate = "2014", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Lok, T., Overdijk, O., & Piersma, T. (2014). Data from: The cost of migration: spoonbills suffer higher mortality during trans-Saharan spring migrations only [Dataset]. Dryad. https://doi.org/10.5061/dryad.kt845",
  paperDOI = "10.1098/rsbl.2014.0944",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Four-times-a-year resighting histories of adult Eurasian spoonbills colour-ringed as chicks in the Netherlands, used in Cormack-Jolly-Seber models to compare summer, autumn, winter and spring survival among birds migrating about 1,000 km (France), 2,000 km (Iberia) and 4,500 km (Mauritania).",
  samplingProtocol = "Resightings of colour-ringed birds by a network of amateur and professional observers and by expeditions to the Banc d'Arguin (Mauritania), pooled to four periods a year: Oct-Dec and Jan-Mar in the bird's wintering area, Apr-Jun and Jul-Sep in the breeding areas.",
  samplingProtocolCode = "ring_resight", surveyEvidence = "deposited_matrix",
  responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one pooled record per three-month period; survival is estimated between periods",
  periodKind = "other", periodKindNote = "Three-month bins imposed by the authors on continuous resighting, four a year.",
  occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Breeding areas in the Netherlands and Germany; wintering areas in France, Iberia and Mauritania (no coordinates deposited)",
  temporalCoverage = "2005-10/2012-09",
  covariateNote = "unit_winter_region: the bird's wintering region (France, Iberia, Mauritania).",
  notes = "Rows begin at each bird's first sighting as an adult (third winter or older) in its wintering area: sightings before that were left out by the authors, so earlier zeros in the deposited strings are not surveys. Condition on the first detection. Only birds seen at least once in winter are included, and 27 birds that switched wintering area were excluded by the authors.",
  notShipped = list(cells_before_first = "the deposited 0s before each bird's first sighting (see notes)"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/lok_2014_spoonbill_cjs.R")
stage_dict_row(TABLE,
  description = "Seasonal (four periods a year) CJS resighting histories of 538 adult Eurasian spoonbills (Platalea leucorodia) by wintering region (France, Iberia, Mauritania), October 2005 to September 2012.",
  url = paste0("https://doi.org/", DOI), reference = "Lok, T., Overdijk, O., & Piersma, T. (2015). The cost of migration: spoonbills suffer higher mortality during trans-Saharan spring migrations only. Biology Letters, 11, 20140944.",
  doi_paper = "10.1098/rsbl.2014.0944", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Rows start at the first winter sighting as an adult, the authors' release rule (earlier sightings withheld).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture",
  sampling_protocol = "ring_resight", design = "Multi-session (28 three-month periods, 2005-2012)",
  realm = "Terrestrial", country = "NLD, DEU, FRA, ESP, PRT, MRT", coordinates = "None in source",
  notes = "Seasonal survival by migration distance; search area alternates between wintering and breeding grounds.")
