#!/usr/bin/env Rscript
# Table:  meyhoff_2026_ghost_grazers_count
# Source: Dryad, doi:10.5061/dryad.vhhmgqp8k, version 475885 (version 6, published 2026-11-19), licence CC0 1.0 as
#         shown on the Dryad dataset page (asserted from the dataset JSON; the deposited README also says CC0 1.0).
#         Meyhoff, S., Martinez-Lanfranco, J. A., Lebeuf-Taylor, I., Knight, E. & Bayne, E. (2026). Data from:
#         Spatiotemporal dynamics in scale of effect: multi-scale habitat associations of three large grazers across
#         the growing season. Code: github.com/SMeyhoff/multi-scale-habitat-associations-manuscript-repo
#         (Zenodo 10.5281/zenodo.24143960; not used).
# Paper:  Meyhoff et al. (2026), Journal of Animal Ecology (accepted; no DOI in the deposit; not read). Design from the
#         Dryad abstract and README: motion-triggered trail cameras at 276 locations chosen by a stratified random
#         design (strata Forest, Open, Harvest, Riparian, Linear) in and around the Ghost Public Land Use Zone,
#         Rocky Mountain Forest Reserve, Alberta, run year-round 2022-2025; the analyses use camera-months of the
#         May-October growing season with at least seven operating days, and model the monthly count of independent
#         detections (30-min threshold) of free-roaming horses, cattle and elk with a negative binomial GLM and a
#         log(camera-days) offset, against seven landscape predictors in 16 nested buffers (40 m to 7,223 m).
# Data:   analysis_ready_multiscale.csv (85,152 rows = 1,774 camera-months x 3 species x 16 radii, asserted):
#           location, latitude, longitude (WGS84, 5 decimals), strata, strata_code, year (2022-2025),
#           deployment_year, month (5-10), month_name, camera_days (operating days in the camera-month, 7-31),
#           log_effort (= log(camera_days), asserted), species (Horse, Cattle, Elk), n_det (independent detections in
#           the camera-month), extent_radius_m (16 radii), buffer_completeness, p_herb, NDVI_herb (NA where the
#           buffer has no herbaceous pixels), p_shrub, p_wetland, p_harvest (cutblocks < 15 years old), tri, hu
#           (human use intensity from monthly inverse-distance-weighted rasters of human and vehicle detections; NA
#           at edge locations). Land-cover proportions vary by year at a location (asserted: constant within
#           location x radius x year); tri and buffer_completeness are constant within location x radius; NDVI_herb
#           and hu within location x radius x year x month.
#         independent_detections_fhp_gt.csv (13,000 rows): one row per independent detection (30-min threshold) of
#           Horse, Cattle, Elk, Human, Vehicle, all months; image_date_time is labelled UTC ("Z") but reads as local
#           clock time (vehicle detections peak at 12:00-15:00 on the stamp); only its year and month are used. Every
#           n_det of the analysis file is reproduced exactly from this file (asserted).
#         gt_deployment_effort.csv (278 rows, one per location): first and last image and camera_days (= last - first,
#           asserted) of one deployment per location. It is not the survey record here: 44 analysed camera-months
#           lie wholly outside their location's first-last span and one horse detection falls after the last image
#           (asserted), so the deployment table does not list every deployment, and it carries no gaps.
#         exclosure_*.csv, all_exclosure_data_by_year.csv: grazing-exclosure biomass and PlanetScope NDVI at 20-28
#           validation sites (a separate vegetation study; not camera data). README.md.
# Mapping (community counts by camera-month; responseType count, unitKind site): unit = camera location (276);
#   taxon = EQUCAB (free-roaming horse), BOSTAU (cattle), CERCAN (elk), the three focal species the deposit kept;
#   period = calendar year (2022..2025 as 1..4; __periods); occasion = month of the growing season (1 = May ...
#   6 = October); y = n_det, the number of independent detections in the camera-month (the paper's response);
#   obs_camera_days = operating camera-days in the camera-month (the paper's offset; effortColumn).
#   surveyEvidence = effort_table: a survey is a camera-month in analysis_ready_multiscale.csv, all with camera_days
#   >= 7 (asserted); every survey has a row for each of the three species (the file is a full rectangle, asserted).
#   Covariates: unit_stratum (the stratum at deployment), unit_deployment_year, unit_decimalLatitude /
#   unit_decimalLongitude; per radius r (metres) unit_tri_r<r>, unit_buffer_completeness_r<r>;
#   period_p_herb_r<r>, period_p_shrub_r<r>, period_p_wetland_r<r>, period_p_harvest_r<r> (yearly land cover);
#   obs_ndvi_herb_r<r> (monthly herbaceous NDVI, NA as deposited where the buffer has no herbaceous pixels),
#   obs_hu_r<r> (human use, NA as deposited at edge locations); obs_n_human and obs_n_vehicle = independent human and
#   vehicle detections at the camera in that camera-month, counted from the detections file (the raw source of hu).
#   These are GIS extractions and the authors' human-use surface, none fitted to the grazer detections; the paper
#   estimates the scale of effect from all 16 radii, and every radius is shipped, not a selected one.
#   Coordinates (E7): no taxon is flagged. Equus ferus caballus and Bos taurus are not assessed (Equus ferus, EN,
#   covers wild horses; these feral domestic horses are outside its native range, non-native ruling 2026-11-02);
#   Cervus canadensis is LC. The README describes public land (Ghost PLUZ, Rocky Mountain Forest Reserve)
#   and says nothing of private land: kept as deposited.
# Not shipped: camera-months outside May-October and those with fewer than seven operating days (no monthly effort
#   deposited for them; the deployment table cannot stand in, see above), with the grazer detections they hold;
#   log_effort, month_name, strata_code (recodes); the deployment table; the exclosure files.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "meyhoff_2026_ghost_grazers_count"
dir <- download_dryad("10.5061/dryad.vhhmgqp8k", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(dir, "version"), "475885"))
f <- function(x) { p <- list.files(dir, pattern = paste0("^", x, "$"), recursive = TRUE, full.names = TRUE); stopifnot(length(p) == 1L); p }
a <- fread(f("analysis_ready_multiscale.csv"))
d <- fread(f("independent_detections_fhp_gt.csv"), colClasses = list(character = "image_date_time"))
e <- fread(f("gt_deployment_effort.csv"), colClasses = list(character = c("first_img", "last_img")))

## the analysis file: 1,774 camera-months x 3 species x 16 radii
radii <- c(40L, 56L, 80L, 113L, 160L, 226L, 319L, 451L, 638L, 903L, 1277L, 1806L, 2554L, 3612L, 5108L, 7223L)
stopifnot(identical(names(a), c("location", "latitude", "longitude", "strata", "strata_code", "year", "deployment_year",
                                 "month", "month_name", "camera_days", "log_effort", "species", "n_det", "extent_radius_m",
                                 "buffer_completeness", "p_herb", "NDVI_herb", "p_shrub", "p_wetland", "p_harvest", "tri", "hu")),
          nrow(a) == 85152L, uniqueN(a$location) == 276L, setequal(a$species, c("Horse", "Cattle", "Elk")),
          setequal(a$extent_radius_m, radii), all(a$month %in% 5:10), all(a$year %in% 2022:2025),
          !anyDuplicated(a[, .(location, year, month, species, extent_radius_m)]),
          a[, .N, by = .(location, year, month)][, all(N == 48L)], uniqueN(a[, .(location, year, month)]) == 1774L,
          all(a$camera_days >= 7 & a$camera_days <= 31), max(abs(a$log_effort - log(a$camera_days))) < 1e-9,
          all(a$n_det >= 0 & a$n_det == round(a$n_det)), setequal(a$strata, c("Forest", "Open", "Harvest", "Riparian", "Linear")),
          !anyNA(a[, !c("NDVI_herb", "hu")]), sum(is.na(a$NDVI_herb)) == 27453L, sum(is.na(a$hu)) == 297L)
const <- function(cols, by) a[, lapply(.SD, uniqueN), by = by, .SDcols = cols][, all(sapply(.SD, function(v) all(v == 1L))), .SDcols = cols]
stopifnot(const(c("latitude", "longitude", "strata", "deployment_year"), "location"),
          const(c("tri", "buffer_completeness"), c("location", "extent_radius_m")),
          const(c("p_herb", "p_shrub", "p_wetland", "p_harvest"), c("location", "extent_radius_m", "year")),
          const(c("NDVI_herb", "hu", "camera_days", "n_det"), c("location", "extent_radius_m", "year", "month", "species")),
          const(c("camera_days", "NDVI_herb", "hu"), c("location", "extent_radius_m", "year", "month")),
          const("n_det", c("location", "year", "month", "species")))

## detections: every n_det reproduced from the event file
stopifnot(identical(names(d), c("detection", "project_id", "location", "latitude", "longitude", "species_group",
                                "image_date_time", "year", "deployment_year", "month", "season")),
          nrow(d) == 13000L, all(d$project_id == 1954L), all(d$location %in% e$location),
          identical(as.integer(substr(d$image_date_time, 1, 4)), d$year), identical(as.integer(substr(d$image_date_time, 6, 7)), d$month))
stopifnot(identical(d[, .N, keyby = species_group][, setNames(N, species_group)],
                    c(Cattle = 1757L, Elk = 442L, Horse = 3166L, Human = 1249L, Vehicle = 6386L)))
nd <- d[, .(nd = .N), by = .(location, year, month, species_group)]
cm <- unique(a[, .(location, year, month, camera_days)])
grz <- merge(unique(a[, .(location, year, month, species, n_det)]), nd, by.x = c("location", "year", "month", "species"),
             by.y = c("location", "year", "month", "species_group"), all.x = TRUE)
stopifnot(grz[, all(n_det == fifelse(is.na(nd), 0L, nd))])
grz_out <- d[species_group %in% c("Horse", "Cattle", "Elk")][!cm, on = .(location, year, month)]
stopifnot(nrow(grz_out) == 5365L - sum(a[extent_radius_m == 40L, n_det]), sum(a[extent_radius_m == 40L, n_det]) == 4351L)

## the deployment table disagrees with the monthly effort (why it is not the survey record)
stopifnot(identical(names(e), c("location", "year", "first_img", "last_img", "camera_days", "n_t_images")),
          nrow(e) == 278L, !anyDuplicated(e$location), all(a$location %in% e$location))
e[, `:=`(fi = as.POSIXct(first_img, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"), la = as.POSIXct(last_img, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC"))]
stopifnot(!anyNA(e$fi), !anyNA(e$la), max(abs(as.numeric(difftime(e$la, e$fi, units = "days")) - e$camera_days)) < 1e-6)
span_days <- unique(e[, .(day = seq(as.IDate(fi), as.IDate(la), by = 1L)), by = location][, .(location, year = year(day), month = month(day))])
stopifnot(nrow(cm[!span_days, on = .(location, year, month)]) == 44L)
dt <- merge(d, e[, .(location, fi, la)], by = "location")[, t := as.POSIXct(image_date_time, format = "%Y-%m-%dT%H:%M:%SZ", tz = "UTC")]
stopifnot(nrow(dt[t < fi | t > la]) == 1L)

## human and vehicle detections per camera-month
hv <- dcast(nd[species_group %in% c("Human", "Vehicle")], location + year + month ~ species_group, value.var = "nd", fill = 0L)
cm <- merge(cm, hv, by = c("location", "year", "month"), all.x = TRUE)
cm[is.na(Human), Human := 0L][is.na(Vehicle), Vehicle := 0L]

## wide covariates by radius
wide <- function(v, by, prefix) {
  w <- dcast(unique(a[, c(by, "extent_radius_m", v), with = FALSE]), as.formula(paste(paste(by, collapse = "+"), "~ extent_radius_m")), value.var = v)
  setnames(w, as.character(radii), paste0(prefix, "_r", radii)); w
}
ucov <- unique(a[, .(location, unit_stratum = strata, unit_deployment_year = deployment_year,
                     unit_decimalLatitude = latitude, unit_decimalLongitude = longitude)])
ucov <- Reduce(function(x, y) merge(x, y, by = "location"),
               list(ucov, wide("tri", "location", "unit_tri"), wide("buffer_completeness", "location", "unit_buffer_completeness")))
pcov <- Reduce(function(x, y) merge(x, y, by = c("location", "year")),
               list(wide("p_herb", c("location", "year"), "period_p_herb"), wide("p_shrub", c("location", "year"), "period_p_shrub"),
                    wide("p_wetland", c("location", "year"), "period_p_wetland"), wide("p_harvest", c("location", "year"), "period_p_harvest")))
ocov <- merge(wide("NDVI_herb", c("location", "year", "month"), "obs_ndvi_herb"), wide("hu", c("location", "year", "month"), "obs_hu"),
              by = c("location", "year", "month"))

codes <- c(Horse = "EQUCAB", Cattle = "BOSTAU", Elk = "CERCAN")
years <- 2022:2025
long <- unique(a[, .(location, year, month, species, n_det)])
long <- merge(long, cm, by = c("location", "year", "month"))
long <- merge(long, ucov, by = "location")
long <- merge(long, pcov, by = c("location", "year"))
long <- merge(long, ocov, by = c("location", "year", "month"))
long[, `:=`(unit = location, taxon = unname(codes[species]), y = as.integer(n_det), period = match(year, years),
            occasion = month - 4L, obs_camera_days = as.integer(camera_days), obs_n_human = as.integer(Human),
            obs_n_vehicle = as.integer(Vehicle))]
keep <- c("unit", "taxon", "y", "period", "occasion", grep("^unit_", names(long), value = TRUE),
          grep("^period_", names(long), value = TRUE), "obs_camera_days", "obs_n_human", "obs_n_vehicle",
          grep("^obs_(ndvi|hu)", names(long), value = TRUE))
long <- order_eco(long[, ..keep])
stopifnot(nrow(long) == 5322L, uniqueN(long[, .(unit, period, occasion)]) == 1774L, uniqueN(long$unit) == 276L,
          sum(long$y) == 4351L, ncol(long) == 5L + 4L + 32L + 64L + 3L + 32L)
cat(sprintf("  %d rows: %d camera-months at %d cameras, %d camera-years; detections %s\n", nrow(long),
            uniqueN(long[, .(unit, period, occasion)]), uniqueN(long$unit), uniqueN(long[, .(unit, period)]),
            paste(long[, sum(y), by = taxon][, paste(taxon, V1)], collapse = ", ")))

taxa <- make_taxa(c("EQUCAB", "BOSTAU", "CERCAN"), c("Equus ferus caballus", "Bos taurus", "Cervus canadensis"),
                  vernacularName = c("free-roaming (feral) horse", "cattle", "Rocky Mountain elk"),
                  taxonRank = c("subspecies", "species", "species"))
taxa[, taxonRemarks := c("Feral domestic horses (the source's 'free-roaming horses'); not assessed by IUCN, and outside the native range of Equus ferus (EN)",
                         "Domestic cattle (the source's 'cattle')", "Source label Elk; the README names the subspecies Rocky Mountain elk, Cervus canadensis nelsoni (shipped at species rank)")]
iucn <- iucn_category(taxa$taxonID, taxa$scientificName)
stopifnot(identical(unname(iucn), c("NE", "NE", NA_character_)))  # elk: the endpoint answers for C. elaphus, not C. canadensis (LC)
periods <- data.table(period = seq_along(years), year = years)[period %in% long$period]
periods <- merge(periods, long[, .(n_units = uniqueN(unit), months = paste(sort(unique(occasion + 4L)), collapse = ",")), by = period], by = "period")

radtxt <- paste(radii, collapse = ", ")
dataset <- list(
  title = "Monthly camera-trap counts of free-roaming horses, cattle and elk at 276 cameras, Ghost Public Land Use Zone, Alberta, 2022-2025",
  creator = "Meyhoff, Sejer; Martinez-Lanfranco, Juan Andres; Lebeuf-Taylor, Isabelle; Knight, Elly; Bayne, Erin",
  pubDate = "2026", sourceURL = "https://doi.org/10.5061/dryad.vhhmgqp8k", dataDOI = "10.5061/dryad.vhhmgqp8k",
  citation = "Meyhoff, S., Martinez-Lanfranco, J. A., Lebeuf-Taylor, I., Knight, E. & Bayne, E. (2026). Data from: Spatiotemporal dynamics in scale of effect: multi-scale habitat associations of three large grazers across the growing season [Dataset]. Dryad. https://doi.org/10.5061/dryad.vhhmgqp8k. Article: Journal of Animal Ecology (2026).",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Trail cameras at 276 locations chosen by a stratified random design (forest, open, harvest, riparian, linear features) in and around the Ghost Public Land Use Zone, Rocky Mountain Forest Reserve, Alberta, Canada, 2022-2025. For each camera-month of the May-October growing season with at least seven operating days, the number of independent detections (30-minute threshold) of free-roaming horses, cattle and Rocky Mountain elk, the operating camera-days, and landscape covariates (herbaceous, shrub and wetland cover, recent cutblocks, terrain ruggedness, herbaceous NDVI, human use) in 16 nested buffers from 40 m to 7,223 m, used in the paper to estimate each species' scale of effect month by month.",
  samplingProtocol = "Motion-triggered trail cameras run year-round at stratified random locations; independent detections are image sequences of a species separated by at least 30 minutes; counts are summed over each camera-month, with the operating camera-days as effort.",
  samplingProtocolCode = "camera_trap", occasionLength = "calendar month (7-31 operating days)", effortColumn = "obs_camera_days",
  surveyEvidence = "effort_table",
  surveyEvidenceNote = "A survey is a camera-month listed in analysis_ready_multiscale.csv with its operating camera-days (all >= 7). The deployment-level table (one first-last image span per location) is not used: 44 analysed camera-months fall outside it, so it does not list every deployment. Camera-months outside May-October or with under seven operating days have no deposited effort and are not in the table.",
  responseType = "count", unitKind = "site", closure = "open", periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "target",
  closureNote = "period = calendar year (2022-2025); occasion = month of the growing season, 1 = May to 6 = October. The occasions span six months over which the paper models change in the grazers' habitat associations, so the state is not assumed closed across the months of a year. Cameras ran across years, so most locations appear in two years.",
  geographicCoverage = "Ghost Public Land Use Zone and adjacent Rocky Mountain Forest Reserve, eastern slopes of the Rocky Mountains west of Calgary, Alberta, Canada (about 51.1-51.6 N, 114.8-115.4 W; 2,460 km2)",
  temporalCoverage = "2022-07/2025-08",
  coordinatesCoarsened = list(value = FALSE, method = "kept as deposited (5 decimals). No taxon is flagged: Equus ferus caballus and Bos taurus are not assessed (Equus ferus, EN, is assessed for wild horses; these are feral domestic horses outside its native range, E7 non-native ruling), Cervus canadensis is LC. The README describes public land (a Public Land Use Zone in a Forest Reserve) and makes no private-land statement."),
  crs = "EPSG:4326",
  covariateNote = sprintf("Radii r (m): %s. unit_tri_r<r> terrain ruggedness index (m, Riley et al. 1999); unit_buffer_completeness_r<r> fraction of the buffer inside the land-cover mask; period_p_herb_r<r>, period_p_shrub_r<r>, period_p_wetland_r<r> proportions of the buffer in each land-cover class, period_p_harvest_r<r> proportion in timber cutblocks under 15 years old (all four by year); obs_ndvi_herb_r<r> mean NDVI of herbaceous pixels in the buffer for the month (PlanetScope monthly composites; NA where the buffer has no herbaceous pixels, which the paper sets to 0); obs_hu_r<r> mean human-use intensity in the buffer, from the authors' monthly inverse-distance-weighted rasters of human and vehicle detections at these cameras (NA at edge locations, dropped in the paper); obs_n_human, obs_n_vehicle independent human and vehicle detections at the camera in the month (the raw input of hu). unit_stratum is the stratum assigned at deployment; unit_deployment_year the year the camera was first deployed.", radtxt),
  notes = "The source's sampling unit is the camera-month and its response the monthly count of independent detections with a log(camera-days) offset; y > 0 gives monthly detection/non-detection. The deposit keeps only the three focal grazers (detections of other species were removed), so taxonInclusion is target. Free-roaming horses and cattle are domestic species. Detection timestamps are labelled UTC but read as local clock time (vehicle detections peak at midday on the stamp); only their calendar month is used here.",
  notShipped = list(
    other_months = sprintf("camera-months outside May-October or with under seven operating days, and the %d grazer detections in them (no monthly effort is deposited for them; the deployment table disagrees with the monthly effort and lists one span per location)", nrow(grz_out)),
    gt_deployment_effort.csv = "one first-last image span per location; 44 analysed camera-months and one horse detection fall outside it, so it is not the survey record",
    `Human, Vehicle` = "not taxa of the table; their counts per camera-month ship as obs_n_human and obs_n_vehicle",
    `log_effort, month_name, strata_code` = "recodes of camera_days, month and strata",
    exclosure_files = "exclosure_sites.csv, exclosure_sites_ndvi.csv, exclosure_ndvi_2023.csv, exclosure_ndvi_2024.csv, all_exclosure_data_by_year.csv: grazing-exclosure biomass and NDVI validation at 20-28 vegetation sites, not camera data",
    other_species = "detections of species other than the three grazers were removed from the deposit by the authors"))

ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE,
  description = "Monthly counts of independent camera-trap detections of free-roaming horses, cattle and elk at 276 stratified random cameras in the Ghost Public Land Use Zone, Alberta, May-October 2022-2025, with camera-days and land-cover, NDVI, ruggedness and human-use covariates in 16 nested buffers.",
  url = "https://doi.org/10.5061/dryad.vhhmgqp8k",
  reference = "Meyhoff, S., Martinez-Lanfranco, J. A., Lebeuf-Taylor, I., Knight, E. & Bayne, E. (2026). Spatiotemporal dynamics in scale of effect: multi-scale habitat associations of three large grazers across the growing season. Journal of Animal Ecology.",
  doi_paper = "", doi_data = "10.5061/dryad.vhhmgqp8k",
  original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Survey = camera-month of the authors' analysis file (>= 7 camera-days, May-October); deployment table not used (inconsistent with the monthly effort). Three focal species only.",
  source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "N-mixture (community counts)",
  sampling_protocol = "camera_trap", design = "Multi-season (4 years x up to 6 monthly occasions, May-October)", realm = "Terrestrial", country = "CAN",
  coordinates = "As published", notes = "Camera-month counts of independent detections with camera-days effort; horses and cattle are domestic/feral; 16-radius multi-scale covariates.")
