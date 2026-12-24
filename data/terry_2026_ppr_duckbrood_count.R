#!/usr/bin/env Rscript
# Table:  terry_2026_ppr_duckbrood_count
# Source: figshare doi:10.6084/m9.figshare.33910009 (version 1, published 2026-12-11). Licence
#         CC BY 4.0, as figshare's own OAI-PMH record states (dc:rights "CC BY 4.0") and as
#         figshare registered it with DataCite (Creative Commons Attribution 4.0 International).
#         The figshare JSON API returns an empty licence object for this item and the HTML page
#         refuses scripted requests (403), so those two records are what was read (2026-12-23).
#   Terry, C. (2026). Duck Brood Abundance in Crop-Dominated Landscapes in the Prairie Pothole
#   Region. figshare. Dataset.
# Paper:  the deposit accompanies a manuscript of the same title (README authors: Terry CV,
#         Mitchell BJ, Janke AK, Kemink KM, Anteau MJ, Nicolai CA, Ringelman KM); no article
#         DOI is given and Crossref has none (searched 2026-12-23). A thesis by the depositor
#         with a near-identical title is doi:10.31390/gradschool_theses.5460 (not read).
# Data:   BroodData.csv, 412 rows: "Each row presents a wetland surveyed per round, per year"
#         (README). v1, v2 = number of unique broods observed during the first and the second
#         survey; site = "the central location that wetlands within the site were surveyed" (45
#         sites); state (ND, SD, MN, IA); observer = "the pilot conducting the brood survey" (BM,
#         CT); year (19, 20); sampling_round (1, 2); time1/time2 (clock time, HHMM), temp1/temp2
#         (ambient temperature; units not stated, 6 to 95), wind1/wind2 (kph), humid1/humid2
#         (% relative humidity) of the two surveys; emergent (% emergent vegetation cover),
#         wet_area_ha, total_ab (invertebrate abundance in the wetland at the time of the survey),
#         grass (% grass in a 50 m buffer), emergcattail, emergother (% cattail and other
#         emergent cover), depth_average (cm). Three unnamed trailing columns are empty but for
#         one cell ("wa", row 5).
#         README.md describes the columns. Models.R, described as the N-mixture model code, is
#         the code of another study (nest attendance and nest survival; it reads
#         RecessEventsData.csv and never BroodData.csv), so the authors' model is not deposited.
#         There is no wetland identifier: a wetland cannot be followed between rounds or years
#         (site x wet_area_ha repeats for some rows only, and wet area changes between rounds).
#         No dates, no coordinates.
#
# Mapping (repeated counts, N-mixture): unit = the deposited row, a wetland in one round of one
#   year (W001..W412 in file order, file md5 asserted), cluster_id = site, occasion 1 = first
#   survey, 2 = second survey, taxon = DUCK (duck broods, species not separated), y = number of
#   unique broods observed. A survey is a deposited count: every row has both v1 and v2
#   (surveyEvidence = deposited_matrix, no blank). observer = the pilot. obs_: start_hour (from
#   HHMM), temp, wind_kph, humidity_pct of the survey. unit_ (constant within the row): state,
#   year, sampling_round and the seven wetland covariates. Because wetlands carry no id, the
#   same wetland in round 1 and round 2, or in 2019 and 2020, is two units; notes say so.
#   Not shipped: Models.R (another study's code), the stray "wa" cell.
#   E7: no coordinates; site values are codes.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "terry_2026_ppr_duckbrood_count"
f <- download_cached("https://ndownloader.figshare.com/files/68821426", TABLE, "BroodData.csv")
f_readme <- download_cached("https://ndownloader.figshare.com/files/68821429", TABLE, "README.md")
f_model <- download_cached("https://ndownloader.figshare.com/files/68821423", TABLE, "Models.R")
stopifnot(unname(tools::md5sum(f)) == "2b48e79ae19ad0be3846d63b6a88a580")       # unit ids are file-order row numbers
readme <- paste(readLines(f_readme, warn = FALSE), collapse = "\n"); model <- paste(readLines(f_model, warn = FALSE), collapse = "\n")
stopifnot(grepl("Each row presents a wetland surveyed per round, per year", readme, fixed = TRUE),
          grepl("number of unique broods observed during the first survey", readme, fixed = TRUE),
          !grepl("licen[sc]e", readme, ignore.case = TRUE),
          !grepl("BroodData", model, fixed = TRUE), grepl("RecessEventsData.csv", model, fixed = TRUE))   # the deposited code is not this study's

b <- fread(f)
cols <- c("v1", "v2", "site", "state", "observer", "year", "sampling_round", "time1", "time2", "temp1", "temp2", "wind1", "wind2",
          "humid1", "humid2", "emergent", "wet_area_ha", "total_ab", "grass", "emergcattail", "emergother", "depth_average")
stopifnot(nrow(b) == 412, identical(names(b)[1:22], cols), ncol(b) == 25, all(is.na(b[[23]])), all(is.na(b[[24]])),
          sum(b[[25]] != "") == 1, b[[25]][5] == "wa")
b <- b[, ..cols]
stopifnot(!anyNA(b), all(b$v1 %in% 0:6), all(b$v2 %in% 0:6), sum(b$v1) == 201, sum(b$v2) == 231,
          uniqueN(b$site) == 45, setequal(b$state, c("ND", "SD", "MN", "IA")), setequal(b$observer, c("BM", "CT")),
          setequal(b$year, 19:20), setequal(b$sampling_round, 1:2), all(substr(b$site, 1, 2) == b$state),
          identical(b[, .N, keyby = .(year, sampling_round)]$N, c(148L, 94L, 95L, 75L)),
          b[, uniqueN(observer), by = .(site, year)][, all(V1 == 1)],
          !anyDuplicated(b[, .(site, year, sampling_round, wet_area_ha)]),      # distinct wetlands within a site-round
          all(b$time1 %% 100 < 60), all(b$time2 %% 100 < 60), all(b$time1 %/% 100 %in% 5:20), all(b$time2 %/% 100 %in% 5:20))
n_pair <- b[, .N, by = .(site, wet_area_ha)][N > 1, .N]
cat(sprintf("  %d of %d site x wet-area values occur in more than one row: wetlands cannot be followed by area\n", n_pair, uniqueN(b[, .(site, wet_area_ha)])))
b[, unit := sprintf("W%03d", .I)]
hr <- function(x) round(x %/% 100 + (x %% 100) / 60, 3)
long <- rbind(
  b[, .(unit, occasion = 1L, y = v1, obs_start_hour = hr(time1), obs_temp = temp1, obs_wind_kph = wind1, obs_humidity_pct = humid1)],
  b[, .(unit, occasion = 2L, y = v2, obs_start_hour = hr(time2), obs_temp = temp2, obs_wind_kph = wind2, obs_humidity_pct = humid2)])
long <- merge(long, b[, .(unit, taxon = "DUCK", observer, cluster_id = site, unit_state = state, unit_year = 2000L + year,
                          unit_sampling_round = sampling_round, unit_emergent_pct = emergent, unit_wet_area_ha = wet_area_ha,
                          unit_invertebrate_abundance = total_ab, unit_grass_pct_50m = grass, unit_emergent_cattail_pct = emergcattail,
                          unit_emergent_other_pct = emergother, unit_depth_cm = depth_average)], by = "unit")
long <- order_eco(long)
stopifnot(nrow(long) == 824, sum(long$y) == 432, !anyNA(long), uniqueN(long$cluster_id) == 45)

taxa <- make_taxa("DUCK", "Anatidae", vernacularName = "Ducks (broods)", taxonRank = "family",
                  taxonRemarks = "Duck broods of all species pooled, as the source records them; the species are not given. y counts broods, not individual birds.")
dataset <- list(
  title = "Repeated counts of duck broods on wetlands in crop-dominated landscapes of the Prairie Pothole Region (North Dakota, South Dakota, Minnesota, Iowa), 2019-2020",
  creator = "Terry, Catrina", pubDate = "2026-12-11",
  doi = "10.6084/m9.figshare.33910009", sourceURL = "https://doi.org/10.6084/m9.figshare.33910009",
  citation = "Terry, C. (2026). Duck Brood Abundance in Crop-Dominated Landscapes in the Prairie Pothole Region [Dataset]. figshare. https://doi.org/10.6084/m9.figshare.33910009.v1 (README: Terry CV, Mitchell BJ, Janke AK, Kemink KM, Anteau MJ, Nicolai CA, Ringelman KM)",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/",
                            note = "As stated in figshare's OAI-PMH record (dc:rights: CC BY 4.0) and its DataCite registration; the figshare JSON API returns no licence for this item."),
  abstract = "Brood surveys of wetlands at 45 sites in North Dakota, South Dakota, Minnesota and Iowa in 2019 and 2020. Each wetland was surveyed twice in a sampling round, the number of unique duck broods being recorded at each survey, with weather at each survey and wetland covariates (emergent vegetation, wet area, depth, invertebrate abundance, surrounding grass) for use in N-mixture models of brood abundance and detection.",
  samplingProtocol = "Wetlands grouped around 45 site centres; in each sampling round (one or two per year) a wetland was surveyed twice by a pilot and the number of unique duck broods recorded at each survey. The survey method itself (the deposit's keywords include UAV) is described in the manuscript, not in the deposit.",
  samplingProtocolCode = "aerial_survey",
  responseType = "count", unitKind = "site", closure = "closed", occasionKind = "time", taxonInclusion = "single",
  closureNote = "The two surveys of a row are the replicate counts of one wetland within one sampling round; their dates are not deposited, only clock times (one survey is usually in the morning and the other in the evening).",
  surveyEvidence = "deposited_matrix",
  geographicCoverage = "Prairie Pothole Region of North Dakota, South Dakota, Minnesota and Iowa, USA (no coordinates deposited)",
  temporalCoverage = "2019/2020",
  notShipped = list(`Models.R` = "described as the N-mixture model code, but it is the code of another study (nest attendance and survival) and does not read BroodData.csv",
                    `unnamed trailing columns` = "three empty columns holding one stray cell ('wa', row 5)"),
  notes = "A unit is a deposited row: one wetland in one sampling round of one year (unit_year, unit_sampling_round). The deposit has no wetland identifier, so the same wetland surveyed in two rounds or two years appears as different units, and units within a site (cluster_id) are not independent across rounds; a wetland cannot be matched by its wet area, which changes between rounds. y is the number of unique broods seen at the survey, all duck species together. Minnesota and South Dakota were surveyed in 2019 only. obs_temp is as deposited (units not stated; the values look like degrees Fahrenheit). unit_invertebrate_abundance comes from a separate invertebrate sample of the wetland. The authors' model code is not in the deposit (Models.R belongs to another study), and the manuscript is not yet published.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, script = "data/terry_2026_ppr_duckbrood_count.R")

stage_dict_row(TABLE,
  description = "Repeated counts of duck broods (two surveys per wetland per sampling round) on 412 wetland-rounds at 45 sites in the Prairie Pothole Region of North Dakota, South Dakota, Minnesota and Iowa, 2019-2020, with weather per survey and wetland covariates.",
  url = "https://doi.org/10.6084/m9.figshare.33910009",
  reference = "Terry, C. V., Mitchell, B. J., Janke, A. K., Kemink, K. M., Anteau, M. J., Nicolai, C. A., & Ringelman, K. M. Duck brood abundance in crop-dominated landscapes in the Prairie Pothole Region. Manuscript (no DOI at the time of building).",
  doi_paper = "", doi_data = "10.6084/m9.figshare.33910009",
  original_license = "CC BY 4.0", derived_license = "CC-BY-4.0",
  notes = "Licence read from figshare's OAI-PMH record and DataCite (the figshare JSON API returns none; the page refuses scripts). No wetland ids: the unit is the wetland-round row. The deposited Models.R is another study's code. Related thesis: doi:10.31390/gradschool_theses.5460 (not read).",
  source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "N-mixture",
  sampling_protocol = "aerial_survey", design = "Single-season (wetland-rounds of 2019 and 2020 stacked as units; two surveys each)", realm = "Freshwater", country = "USA",
  coordinates = "None in source", notes = "y = duck broods (all species pooled, family-level taxon). Units are wetland x round x year rows; wetlands are not identified across rounds.",
  status = "tagged")
