#!/usr/bin/env Rscript
# Table:  infantevarela_2026_araucania_comm
# Source: figshare doi:10.6084/m9.figshare.35213959 (version 1, published 2026-12-04). Licence
#         CC BY 4.0, as figshare's own OAI-PMH record states (dc:rights "CC BY 4.0") and as
#         figshare registered it with DataCite (rightsList: Creative Commons Attribution 4.0
#         International). The figshare JSON API returns an empty licence object for this item
#         and the HTML page refuses scripted requests (403), so those two records are what was
#         read (2026-12-23).
#   Infante-Varela, J. D., Silva-Rodriguez, E. A. & Galvez, N. (2026). Native carnivores with
#   limited diel plasticity decline over time in dog-dominated landscapes undergoing exurban
#   development. figshare. Dataset.
# Paper:  Infante-Varela, Silva-Rodriguez & Galvez. Native carnivores with limited diel
#         plasticity decline over time in dog-dominated landscapes undergoing exurban
#         development. Biological Conservation, doi:10.1016/j.biocon.2026.112260 (not read:
#         everything below is from the deposit's files and its figshare description).
# Data:   eleven csv files, no readme. All per-deployment files have the same 1,183 rows in the
#         same order; a deployment is one camera station in one sampling season
#         (deploymentID = <locationID>_<season>).
#   covariates.csv: deploymentID, locationID (camera station, 474), landscapeID (4-km2
#         sampling unit, 199), season (1..5), year (2012, 2013, 2013, 2014, 2019),
#         time_passed (years since the start of the study), settlement_cover, native_forest,
#         number_of_patches, shape_index, forest_edge (landscape metrics, one value per
#         landscape x season), dog_rate, cat_rate (domestic dog and cat capture rates at the
#         camera), effort_days (the deployment's total trap-days, 30,523 in all).
#   <Genus_species>.csv x 7: deploymentID x occasion1..occasion7, 0/1/blank, one file per
#         carnivore. occasion_effort_days.csv: trap-days in each 10-day occasion, blank where
#         the occasion was not surveyed. occasion_start_day_of_year.csv: the day of year on
#         which each occasion starts, filled for all seven occasions whether surveyed or not.
#   diurnality_detections.csv: 7,376 independent detections (species, datetime, sunrise,
#         sunset, is_day, image) used for the diel analysis.
#         The description also mentions a Camtrap DP package (deployments, 375,120 images);
#         it is not among the deposited files, so there are no coordinates.
#         Checked: the blank pattern of all seven histories equals that of the effort file
#         (5,336 of 8,281 deployment-occasions, trailing only); effort is 5.01 to 10 days, so
#         a trailing occasion of under 5 days is not in the histories (which is why the
#         occasion efforts sum to 28,472 days and effort_days to 30,523). Seasons 1 to 4 have
#         two cameras in most landscapes (stations ending A / B; three C and one S), season 5
#         one camera per landscape (locationID = landscapeID).
# Relation to galvez_2021_araucania_comm (Dryad doi:10.5061/dryad.5qfttdz3h): season 5 here is
#         that table's survey (180 landscapes, January to April 2019, the same cameras), cut
#         differently: 10-day occasions (up to 7) instead of 5-night occasions (up to 14),
#         culpeo and chilla as two species instead of one genus-level FOX, plus the lesser
#         grison; 54 of the 180 season-5 landscape ids equal the Galvez unit ids, the other 126
#         carry the letter codes of the 2012-2014 grid. Seasons 1 to 4 (2012-2014, 1,003
#         deployments) are in no other table. Both ship as deposited (standard, overlapping
#         deposits, ruled 2026-11-06); the notes of this table name the other.
#
# Mapping (community occupancy over five seasons): unit = camera station (locationID),
#   cluster_id = landscape (landscapeID), period = season 1..5, occasion = 10-day occasion
#   1..7, taxon = the seven carnivores, y = 0/1. A survey exists where the occasion has effort
#   (surveyEvidence = effort_table); obs_effort_days is that effort. date = the occasion's
#   first day, rebuilt exactly from the deposited day of year: 1 January of the deployment's
#   `year` + occasion1's day of year - 1 + 10 * (occasion - 1). Asserted: the seven deposited
#   day-of-year columns follow that rule (wrapping at 365 for season 3, September 2013 to
#   January 2014), and no deposited detection precedes its deployment's first day.
#   period_ (constant within station x season): time_passed_years, settlement_cover,
#   native_forest, number_of_patches, shape_index, forest_edge, deployment_effort_days. The
#   units of the landscape metrics are not documented in the deposit.
#   Not shipped: dog_rate and cat_rate (capture rates computed from the same cameras' dog and
#   cat detections, which are taxa of this table; ruled 2026-11-06); diurnality_detections.csv
#   (per-detection day/night classification; used here only to check the dates).
#   E7: the deposit has no coordinates, and landscape and station ids are grid codes, not
#   place names. GBIF's IUCN endpoint returns LC for all seven taxa (asserted), so none is
#   flagged under E7(b) as the pipeline checks it.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "infantevarela_2026_araucania_comm"
files <- c(covariates.csv = 72203338, diurnality_detections.csv = 72203335, occasion_effort_days.csv = 72203332,
           occasion_start_day_of_year.csv = 72203341, Canis_familiaris.csv = 72203344, Conepatus_chinga.csv = 72203347,
           Felis_catus.csv = 72203350, Galictis_cuja.csv = 72203353, Leopardus_guigna.csv = 72203356,
           Lycalopex_culpaeus.csv = 72203359, Lycalopex_griseus.csv = 72203362)
f <- sapply(names(files), function(n) download_cached(paste0("https://ndownloader.figshare.com/files/", files[[n]]), TABLE, n))
stopifnot(unname(tools::md5sum(f[["covariates.csv"]])) == "f1338dd5d7105454eeaa73d0f290870c",
          unname(tools::md5sum(f[["occasion_effort_days.csv"]])) == "b4d7a15e1cc3856ea1fe263893a1d736",
          unname(tools::md5sum(f[["Leopardus_guigna.csv"]])) == "8decd7bbe3d9e1ea05b006bf4c2f0682")

cv <- fread(f[["covariates.csv"]])
stopifnot(nrow(cv) == 1183, !anyDuplicated(cv$deploymentID), uniqueN(cv$locationID) == 474, uniqueN(cv$landscapeID) == 199,
          all(cv$deploymentID == paste0(cv$locationID, "_", cv$season)),
          identical(cv[, .N, keyby = .(season, year)]$N, c(143L, 288L, 287L, 285L, 180L)),
          identical(cv[, .N, keyby = .(season, year)]$year, c(2012L, 2013L, 2013L, 2014L, 2019L)),
          cv[season == 5, all(locationID == landscapeID)], cv[season < 5, all(locationID != landscapeID)],
          uniqueN(cv[, .(locationID, landscapeID)]) == 474,            # a station belongs to one landscape
          abs(sum(cv$effort_days) - 30523) < 1, !anyNA(cv))
land <- c("settlement_cover", "native_forest", "number_of_patches", "shape_index", "forest_edge")
stopifnot(cv[, lapply(.SD, uniqueN), by = .(landscapeID, season), .SDcols = land][, all(unlist(.SD) == 1), .SDcols = land])

read_m <- function(n) { x <- fread(f[[n]]); stopifnot(identical(x$deploymentID, cv$deploymentID), identical(names(x)[-1], paste0("occasion", 1:7))); as.matrix(x[, -1]) }
E <- read_m("occasion_effort_days.csv"); D <- read_m("occasion_start_day_of_year.csv")
stopifnot(sum(is.na(E)) == 5336, !anyNA(E[, 1]), min(E, na.rm = TRUE) > 5, max(E, na.rm = TRUE) <= 10,
          !any(apply(is.na(E), 1, function(r) any(diff(as.integer(r)) < 0))),       # blanks are trailing only
          abs(sum(E, na.rm = TRUE) - 28472) < 1,
          all(cv$effort_days - rowSums(E, na.rm = TRUE) > -0.01), all(cv$effort_days - rowSums(E, na.rm = TRUE) < 5),
          !anyNA(D), all(sapply(1:7, function(k) all(D[, k] == ((D[, 1] + 10 * (k - 1) - 1) %% 365) + 1))))

species <- c(DOG = "Canis familiaris", SKUNK = "Conepatus chinga", CAT = "Felis catus", GRISON = "Galictis cuja",
             GUIGNA = "Leopardus guigna", CULPEO = "Lycalopex culpaeus", CHILLA = "Lycalopex griseus")
vern <- c("Domestic dog", "Molina's hog-nosed skunk", "Domestic cat", "Lesser grison", "Guigna (kodkod)", "Culpeo", "Chilla (South American grey fox)")
y <- array(NA_integer_, c(1183, 7, 7), dimnames = list(cv$deploymentID, NULL, names(species)))
for (s in names(species)) y[, , s] <- read_m(paste0(gsub(" ", "_", species[[s]]), ".csv"))
stopifnot(all(y %in% c(0L, 1L, NA)), all(apply(is.na(y), 3, function(m) all(m == is.na(E)))),   # surveyed iff the occasion has effort
          identical(unname(apply(y, 3, sum, na.rm = TRUE)), c(821L, 467L, 274L, 49L, 703L, 542L, 369L)))

# dates: the first day of each occasion, from the deposited day of year (1 = 1 January)
start <- as.Date(paste0(cv$year, "-01-01")) + D[, 1] - 1
date_m <- sapply(1:7, function(k) format(start + 10 * (k - 1)))
dd <- fread(f[["diurnality_detections.csv"]])
dd[, i := match(deploymentID, cv$deploymentID)]
dd[, off := as.numeric(difftime(datetime, as.POSIXct(start[i], tz = "UTC"), units = "days"))]
dd[, k := floor(off / 10) + 1L]
sci <- unname(species)
dd[, cell := y[cbind(i, pmin(k, 7L), match(species, sci))]]
stopifnot(nrow(dd) == 7376, !anyNA(dd$i), setequal(dd$species, sci), all(dd$off >= 0), all(dd$k <= 7),
          # 6,951 detections fall in an occasion with y = 1 for their species, 423 in a trailing occasion of
          # under 5 days that the histories leave out, and 2 at an occasion boundary recorded as 0
          identical(as.integer(table(dd$cell, useNA = "always")), c(2L, 6951L, 423L)))

long <- array_to_eco(y, site_ids = cv$deploymentID, obs_covs = list(effort_days = E, date = date_m))
setnames(long, c("unit", "obs_date"), c("dep", "date"))
pc <- cv[, .(dep = deploymentID, unit = locationID, cluster_id = landscapeID, period = season,
             period_time_passed_years = time_passed, period_settlement_cover = settlement_cover,
             period_native_forest = native_forest, period_number_of_patches = number_of_patches,
             period_shape_index = shape_index, period_forest_edge = forest_edge,
             period_deployment_effort_days = effort_days)]
long <- merge(long, pc, by = "dep", sort = FALSE)[, dep := NULL]
long <- order_eco(long)
stopifnot(nrow(long) == 7 * sum(!is.na(E)), nrow(long) == 20615, !anyNA(long), uniqueN(long$unit) == 474,
          uniqueN(long$cluster_id) == 199, sum(long$y) == 3225)
cat("  skipped dog_rate, cat_rate (capture rates from the same cameras; DOG and CAT are taxa here)\n")

taxa <- make_taxa(names(species), unname(species), vernacularName = vern)
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
# GBIF's backbone files Lycalopex griseus under L. gymnocercus, so iucn_category() declines to answer; the IUCN record
# GBIF returns for the key is the assessment of L. griseus itself (LC), which is the source's species
stopifnot(taxa[taxon == "CHILLA", is.na(taxon_iucnCategory) & gbifAcceptedName == "Lycalopex gymnocercus"])
taxa[taxon == "CHILLA", taxon_iucnCategory := "LC"]
taxa[, taxonRemarks := ifelse(taxon == "CHILLA", "Lycalopex griseus as the source names it; the GBIF backbone treats the name as a synonym of L. gymnocercus. IUCN category is that of L. griseus.", NA_character_)]
stopifnot(!anyNA(taxa$taxon_iucnCategory), !any(taxa$taxon_iucnCategory %in% c("CR", "EN", "VU")))   # no flagged taxon by E7(b); no coordinates either
periods <- cv[, .(year = year[1], n_deployments = .N, n_landscapes = uniqueN(landscapeID),
                  first_occasion_start = format(min(start[.I])), last_occasion_start = format(max(start[.I] + 10 * (rowSums(!is.na(E))[.I] - 1)))), keyby = .(period = season)]
periods[, season_label := c("February-May 2012", "February-May 2013", "September 2013-January 2014", "January-April 2014", "January-April 2019")]
print(periods)

dataset <- list(
  title = "Camera-trap detection histories of seven carnivores in 199 agricultural landscapes of La Araucania, Chile, over five seasons, 2012-2019",
  creator = "Infante-Varela, Jose D.; Silva-Rodriguez, Eduardo A.; Galvez, Nicolas", pubDate = "2026-12-04",
  doi = "10.6084/m9.figshare.35213959", sourceURL = "https://doi.org/10.6084/m9.figshare.35213959",
  citation = "Infante-Varela, J. D., Silva-Rodriguez, E. A., & Galvez, N. (2026). Native carnivores with limited diel plasticity decline over time in dog-dominated landscapes undergoing exurban development [Dataset]. figshare. https://doi.org/10.6084/m9.figshare.35213959.v1",
  paperDOI = "10.1016/j.biocon.2026.112260",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/",
                            note = "As stated in figshare's OAI-PMH record (dc:rights: CC BY 4.0) and its DataCite registration; the figshare JSON API returns no licence for this item."),
  abstract = "Camera-trap survey of 199 landscapes (4-km2 sampling units) in agricultural landscapes of La Araucania, south-central Chile, in five sampling seasons (February-May 2012, February-May 2013, September 2013-January 2014, January-April 2014, January-April 2019): 1,183 deployments at 474 camera stations and 30,523 trap-days, with 10-day detection histories for five native carnivores and domestic dogs and cats, and landscape covariates for each season.",
  samplingProtocol = "Camera traps in 4-km2 landscapes, two stations per landscape in most landscapes in 2012-2014 and one in 2019; detection histories on 10-day occasions (up to seven per deployment), an occasion with under about 5 trap-days left out by the authors; trap-days per occasion is the effort covariate.",
  samplingProtocolCode = "camera_trap", occasionLength = "10 days", effortColumn = "obs_effort_days",
  surveyEvidence = "effort_table",
  responseType = "detection", unitKind = "site", closure = "closed", occasionKind = "time", periodKind = "session",
  taxonInclusion = "target",
  geographicCoverage = "La Araucania Region, south-central Chile (no coordinates deposited)", temporalCoverage = "2012-02/2019-04",
  notShipped = list(`dog_rate, cat_rate` = "capture rates of domestic dogs and cats computed from the same cameras' detections; DOG and CAT are taxa of the table",
                    `diurnality_detections.csv` = "7,376 independent detections classified as day or night for the diel analysis; used only to check the occasion dates",
                    `Camtrap DP package` = "described on the figshare page (deployments with locations, image metadata) but not among the deposited files"),
  notes = "The unit is the camera station; cluster_id is the landscape (the authors' 4-km2 sampling unit). 146 landscapes have stations in seasons 1 to 4, and the 180 landscapes of season 5 (2019) have one new station each, whose unit id is the landscape id; 126 of them are landscapes of seasons 1 to 4. Seasons 2 and 3 both begin in 2013. Season 5 is the survey of galvez_2021_araucania_comm (Dryad doi:10.5061/dryad.5qfttdz3h), cut here into 10-day occasions instead of 5-night ones, with culpeo and chilla separated (one genus-level taxon there) and the lesser grison added; 54 of its 180 unit ids are the same in both tables, the others carry the 2012-2014 landscape codes. Do not combine the two tables as independent data. date is the first day of the occasion. The units of the landscape metrics (period_settlement_cover and the forest metrics) are not documented in the deposit. The deposit carries no coordinates.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/infantevarela_2026_araucania_comm.R")

stage_dict_row(TABLE,
  description = "Camera-trap detection/non-detection of guigna, culpeo, chilla, Molina's hog-nosed skunk, lesser grison, domestic dog and domestic cat at 474 camera stations in 199 landscapes of La Araucania, Chile, in five seasons (2012, 2013, 2013-14, 2014, 2019), on 10-day occasions with trap-days per occasion and landscape covariates per season.",
  url = "https://doi.org/10.6084/m9.figshare.35213959",
  reference = "Infante-Varela, J. D., Silva-Rodriguez, E. A., & Galvez, N. Native carnivores with limited diel plasticity decline over time in dog-dominated landscapes undergoing exurban development. Biological Conservation.",
  doi_paper = "10.1016/j.biocon.2026.112260", doi_data = "10.6084/m9.figshare.35213959",
  original_license = "CC BY 4.0", derived_license = "CC-BY-4.0",
  notes = "Licence read from figshare's OAI-PMH record and DataCite (the figshare JSON API returns none; the page refuses scripts). Season 5 (2019) is the survey of galvez_2021_araucania_comm on a different occasion length and with the foxes split. No readme; paper not read. Files fetched one by one from ndownloader.figshare.com.",
  source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Community occupancy (multi-season)",
  sampling_protocol = "camera_trap", design = "Multi-season (five seasons 2012-2019; stations nested in landscapes)", realm = "Terrestrial", country = "CHL",
  coordinates = "None in source", notes = "Seven taxa incl. domestic dog and cat. Occasion = 10 days. Season 5 overlaps galvez_2021_araucania_comm (same 2019 survey).",
  status = "tagged")
