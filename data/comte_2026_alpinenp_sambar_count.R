#!/usr/bin/env Rscript
# Table:  comte_2026_alpinenp_sambar_count
# Source: figshare doi:10.6084/m9.figshare.35321488 (version 1, published 2026-12-15). Licence
#         CC BY 4.0, as figshare's own OAI-PMH record states (dc:rights "CC BY 4.0") and as
#         figshare registered it with DataCite (rightsIdentifier cc-by-4.0, asserted below from
#         the DataCite record, which also names the paper). The figshare JSON API returns an
#         empty licence object and the HTML page refuses scripted requests (403); read 2026-12-23.
#   Comte, S., Bengsen, A., Davis, N., Bennett, A., Thomas, A., Thomas, E. & Forsyth, D. M. (2026).
#   Data and R code for the publication: From Experiment to Regional-Scale Management: Variable
#   Recovery of Alpine Peatland Metrics Associated With Culling of Sambar Deer in Alpine
#   National Park, Australia. figshare.
# Paper:  Comte, S. et al. (2026). Ecological Management & Restoration 28(1), e70078,
#         doi:10.1111/emr.70078 (CC BY). NOT READ: the publisher refuses scripted requests (403).
#         What is known here comes from the deposit's files and scripts and the deposit's
#         abstract: "2 grids of 25 camera traps", Phase 1 (2015-2019) ground-based shooting in two
#         of four experimental units, Phase 2 (2019-2025) aerial shooting across all units.
# Data:   two zips, no readme.
#         cam_data_month.csv, 5,800 rows: Station (50 grid cameras), year, month (April 2015 to
#           November 2024, 116 months), site (b / c = the two camera grids, units B and C), nm,
#           nfj, tot. tot = nm + nfj wherever present; the three are NA together on 487
#           station-months and 0 on others. camera_data.R models tot ("Expected monthly deer
#           detection") with a negative binomial GLMM and uses nm for "Group sizes". nm and nfj
#           are not defined anywhere in the deposit.
#         camcov.csv, 55 rows: the 50 grid cameras and 5 wallow cameras (Type), zone (B / C), X, Y
#           (metres; no CRS named; the deposit's deer_killed_total.prj is GDA94 / MGA zone 55 and
#           the values fall in Alpine National Park under it), Start, Finish (the Phase 1
#           deployment, 2015 to 2017-2019), Problem1_from / Problem1_to (a failure window, three
#           cameras), Hunting (Yes in B, No in C: Phase 1 ground shooting), camera model, habitat
#           type and description, dem, slope, aspect, tri, veg_wood, veg_herb, distance to water,
#           road and peatland.
#         timecov.csv: one row per calendar month (tmax, tmin, rain, snow with standard errors);
#           the authors join snow by month.
#         fpi_2015-2025.csv: faecal pellet counts on 114 transects in three sessions (a, b, c).
#         veg_, pool_, wallow_, peat_2015-2025.csv: vegetation and peatland impact scores.
#         deer_killed_total.* : location and date of each deer culled.
#
# Mapping (repeated counts at camera stations): unit = Station; taxon = RUSUNI; period = year
#   (1 = 2015 ... 10 = 2024); occasion = calendar month; y = tot, the deposited monthly total;
#   obs_nm and obs_nfj are its two deposited components (undefined in the deposit, see notes).
#   Survey evidence (deposited_matrix): the file is a complete station x month rectangle in
#   which NA and 0 are distinct; a station-month with NA has no row. Checked against camcov.csv
#   for Phase 1: every month wholly inside a camera's failure window or after its Finish month is
#   NA, and every NA month up to March 2019 touches such a window (asserted). After Phase 1 the
#   deposit has no deployment dates and the NA pattern is the only record.
#   unit_: grid, x / y (EPSG:28355), Phase 1 start and finish, hunting, camera model, habitat
#   type and the nine terrain and distance covariates. obs_: monthly climate normals
#   (tmax, tmin, snow; the same each year). __units is the camera table of the source, 55
#   cameras: the five wallow cameras have covariates and no deposited data.
#   Not shipped: the faecal pellet counts (a count of sign on transects visited once per
#   session: the standard's sign ruling covers detection from sign, not sign counts, and no table
#   in the corpus has them), the impact scores (not detection data), the cull records, rain in
#   timecov.csv (one value in all twelve rows), the habitat free-text description.
#   E7: sambar is IUCN Vulnerable in its native range; in Australia it is introduced (the deposit:
#   "Invasive deer"), so it is not flagged (ruling of 2026-11-02) and coordinates stay as published.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "comte_2026_alpinenp_sambar_count"
dc <- fromJSON(download_cached("https://api.datacite.org/dois/10.6084/m9.figshare.35321488", TABLE, "datacite.json"))$data$attributes
stopifnot(identical(dc$rightsList$rightsIdentifier, "cc-by-4.0"), "10.1111/emr.70078" %in% dc$relatedIdentifiers$relatedIdentifier)
zd <- download_cached("https://ndownloader.figshare.com/files/72589108", TABLE, "data_files.zip")
zs <- download_cached("https://ndownloader.figshare.com/files/72589111", TABLE, "R_scripts.zip")
D <- file.path(dirname(zd), "data"); S <- file.path(dirname(zd), "scripts")
if (!dir.exists(D)) unzip(zd, exdir = D); if (!dir.exists(S)) unzip(zs, exdir = S)
scr <- paste(readLines(file.path(S, "camera_data.R"), warn = FALSE), collapse = "\n")
stopifnot(grepl("brm(tot ~ road.distance", scr, fixed = TRUE), grepl("family = negbinomial", scr, fixed = TRUE),
          grepl("Expected monthly deer detection", scr, fixed = TRUE), grepl("left_join(camdata,timecov[,c(1,9)])", scr, fixed = TRUE),
          grepl("GDA_1994_MGA_Zone_55", paste(readLines(file.path(D, "deer_killed_total.prj"), warn = FALSE), collapse = ""), fixed = TRUE))

d <- fread(file.path(D, "cam_data_month.csv")); cc <- fread(file.path(D, "camcov.csv")); tc <- fread(file.path(D, "timecov.csv"))
stopifnot(nrow(d) == 5800, identical(names(d), c("Station", "year", "month", "site", "nm", "nfj", "tot")), uniqueN(d$Station) == 50,
          !anyDuplicated(d[, .(Station, year, month)]), d[, .N, by = Station][, all(N == 116)],       # a full rectangle: April 2015 to November 2024
          d[, min(year * 100 + month)] == 201504, d[, max(year * 100 + month)] == 202411, setequal(d$site, c("b", "c")),
          identical(is.na(d$nm), is.na(d$tot)), identical(is.na(d$nfj), is.na(d$tot)), sum(is.na(d$tot)) == 487,
          d[!is.na(tot), all(tot == nm + nfj)], d[!is.na(tot), all(tot >= 0 & nm >= 0 & nfj >= 0)],
          d[, sum(tot, na.rm = TRUE)] == 16477, d[, sum(nm, na.rm = TRUE)] == 10055, d[, sum(tot == 0, na.rm = TRUE)] == 2051)
stopifnot(nrow(cc) == 55, !anyDuplicated(cc$Station), all(d$Station %in% cc$Station),
          identical(sort(setdiff(cc$Station, d$Station)), c("CAMW02", "CAMW03", "CAMW11", "CAMW12", "CAMW13")),
          cc[, all((Type == "wallow") == grepl("^CAMW", Station))], cc[, all((zone == "B") == (Hunting == "Yes"))], setequal(cc$zone, c("B", "C")),
          all(toupper(d$site) == cc$zone[match(d$Station, cc$Station)]),
          all(cc$X > 520000 & cc$X < 545000), all(cc$Y > 5905000 & cc$Y < 5925000),                  # MGA zone 55: Bogong High Plains
          !anyNA(cc[, .(X, Y, dem, slope, aspect, tri, veg_wood, veg_herb, water.distance, road.distance, peat.distance)]))
dmy <- function(x) as.IDate(x, "%d/%m/%Y")
cc[, `:=`(s = dmy(Start), f = dmy(Finish), p1 = dmy(Problem1_from), p2 = dmy(Problem1_to))]
stopifnot(!anyNA(cc$s), !anyNA(cc$f), sum(!is.na(cc$p1)) == 3, all(year(cc$s) == 2015), all(cc$f <= as.IDate("2019-05-24")))
# Phase 1: the NA months against the deployment and failure windows of camcov.csv
x <- merge(d, cc[, .(Station, s, f, p1, p2)], by = "Station")
x[, `:=`(m1 = as.IDate(sprintf("%d-%02d-01", year, month)))][, m2 := as.IDate(seq(as.Date(m1[1]), by = "month", length.out = 2)[2] - 1), by = m1]
x[, `:=`(out_whole = (!is.na(p1) & m1 >= p1 & m2 <= p2) | (m1 > f & f < as.IDate("2019-03-01")),
         out_part = (!is.na(p1) & m2 >= p1 & m1 <= p2) | (m2 > f))]
p1x <- x[m1 < as.IDate("2019-04-01")]; N_NA_P1 <- 52L
stopifnot(p1x[out_whole == TRUE, all(is.na(tot))], p1x[is.na(tot), all(out_part)], p1x[, sum(is.na(tot))] == N_NA_P1)
stopifnot(nrow(tc) == 12, identical(tc$month, 1:12), uniqueN(round(tc$rain, 3)) == 1)

d <- d[!is.na(tot)]
i <- match(d$Station, cc$Station); j <- match(d$month, tc$month)
long <- d[, .(unit = Station, taxon = "RUSUNI", y = tot, period = year - 2014L, occasion = month)]
long[, `:=`(unit_grid = cc$zone[i], unit_x = cc$X[i], unit_y = cc$Y[i], unit_phase1_start = format(cc$s[i]), unit_phase1_finish = format(cc$f[i]),
            unit_hunting = cc$Hunting[i], unit_camera_model = cc$ct_model[i], unit_habitat_type = cc$Habitat_Type[i],
            unit_dem = cc$dem[i], unit_slope = cc$slope[i], unit_aspect = cc$aspect[i], unit_tri = cc$tri[i],
            unit_veg_wood = cc$veg_wood[i], unit_veg_herb = cc$veg_herb[i], unit_water_distance = cc$water.distance[i],
            unit_road_distance = cc$road.distance[i], unit_peat_distance = cc$peat.distance[i],
            obs_nm = d$nm, obs_nfj = d$nfj, obs_tmax = round(tc$tmax[j], 3), obs_tmin = round(tc$tmin[j], 3), obs_snow = round(tc$snow[j], 4))]
long <- order_eco(long)
stopifnot(nrow(long) == 5313, sum(long$y) == 16477, uniqueN(long$unit) == 50, setequal(long$period, 1:10), all(long$occasion %in% 1:12),
          long[, all(y == obs_nm + obs_nfj)])

periods <- long[, .(year = period[1] + 2014L, first_month = min(occasion), last_month = max(occasion), n_units = uniqueN(unit), n_station_months = .N), keyby = period]
periods[, model_phase := ifelse(year <= 2018, 0L, 1L)]            # the authors' t: 0 = 2015-2018, 1 = 2019 onwards (camera_data.R)
units <- cc[order(Station), .(unit = Station, unit_grid = zone, unit_x = X, unit_y = Y, unit_phase1_start = format(s), unit_phase1_finish = format(f),
                              unit_hunting = Hunting, unit_camera_model = ct_model, unit_habitat_type = Habitat_Type,
                              unit_dem = dem, unit_slope = slope, unit_aspect = aspect, unit_tri = tri, unit_veg_wood = veg_wood, unit_veg_herb = veg_herb,
                              unit_water_distance = water.distance, unit_road_distance = road.distance, unit_peat_distance = peat.distance,
                              unit_camera_type = Type)]
ucols <- setdiff(names(units), "unit_camera_type")
stopifnot(nrow(units) == 55, sum(!units$unit %in% long$unit) == 5, all(units[!unit %in% long$unit, unit_camera_type] == "wallow"),
          isTRUE(all.equal(unique(long[, ..ucols])[order(unit)], units[unit %in% long$unit, ..ucols], check.attributes = FALSE)))

taxa <- make_taxa("RUSUNI", "Rusa unicolor", vernacularName = "Sambar deer",
                  taxonRemarks = "The deposit names the species Cervus unicolor (sambar deer); Rusa unicolor is the same species under its current name.")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "VU"))               # in its native Asian range; introduced in Australia

dataset <- list(
  title = "Monthly camera-trap counts of introduced sambar deer at 50 stations in two grids, Alpine National Park, Victoria, Australia, April 2015 to November 2024",
  creator = "Comte, Sebastien; Bengsen, Andrew; Davis, Naomi; Bennett, Ami; Thomas, Anthony; Thomas, Elaine; Forsyth, David M.", pubDate = "2026-12-15",
  doi = "10.6084/m9.figshare.35321488", sourceURL = "https://doi.org/10.6084/m9.figshare.35321488",
  citation = "Comte, S., Bengsen, A., Davis, N., Bennett, A., Thomas, A., Thomas, E., & Forsyth, D. M. (2026). Data and R code for the publication: From Experiment to Regional-Scale Management: Variable Recovery of Alpine Peatland Metrics Associated With Culling of Sambar Deer in Alpine National Park, Australia [Dataset]. figshare. https://doi.org/10.6084/m9.figshare.35321488.v1",
  paperDOI = "10.1111/emr.70078",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/",
                            note = "As stated in figshare's OAI-PMH record (dc:rights: CC BY 4.0) and its DataCite registration (asserted in the script); the figshare JSON API returns no licence for this item."),
  abstract = "Monitoring of a ten-year sambar deer culling programme on alpine peatlands in Alpine National Park, Victoria: a Before-After Control-Impact experiment with ground-based shooting in two of four units (Phase 1, 2015-2019), then annual helicopter-based shooting across all units (Phase 2, 2019-2025). Deer were monitored with two grids of 25 camera traps (units B and C); this table holds the deposited monthly deer totals per camera station, with station covariates.",
  samplingProtocol = "Two grids of 25 camera traps (unit B, ground-shot in Phase 1, and unit C, not shot in Phase 1) operated from April 2015 to November 2024; the deposit gives the monthly total of sambar deer detections per station, split into two classes.",
  samplingProtocolCode = "camera_trap",
  responseType = "count", unitKind = "site", closure = "open", occasionKind = "time", taxonInclusion = "single",
  closureNote = "Occasions are the calendar months of a year (period); cameras ran year-round while deer were being culled, so abundance changes within and between years. The authors model the monthly totals with a negative binomial GLMM, not an N-mixture model.",
  periodKind = "year_or_season", occasionLength = "1 calendar month",
  surveyEvidence = "deposited_matrix",
  geographicCoverage = list(description = "Bogong High Plains, Alpine National Park, Victoria, Australia: two camera grids of about 4,300 ha (experimental units B and C)",
                            westBoundingCoordinate = 147.2, eastBoundingCoordinate = 147.6, southBoundingCoordinate = -37.0, northBoundingCoordinate = -36.8),
  temporalCoverage = "2015-04/2024-11",
  crs = "EPSG:28355 (GDA94 / MGA zone 55): camcov.csv names no CRS; this is the CRS of the deposit's deer_killed_total shapefile, and the camera coordinates fall in the study area under it",
  coordinatesCoarsened = list(value = FALSE, method = "Kept as published. Sambar (Rusa unicolor) is IUCN Vulnerable in its native Asian range but introduced and invasive in Australia, so it is not flagged (E7, non-native ruling of 2026-11-02); the stations are in a national park."),
  notShipped = list(`faecal pellet counts` = "fpi_2015-2025.csv: pellet counts on 114 transects in three sessions (342 rows, 243 zeros), one count per transect-session; a count of sign, which the standard does not cover as a response, with no dates in the deposit",
                    `impact metrics` = "veg_, pool_, wallow_ and peat_2015-2025.csv: vegetation degradation, pool, wallow and peatland condition scores; not detection data",
                    `cull records` = "deer_killed_total (csv and shapefile): location, date, sex and age of 3,302 deer culled",
                    `wallow cameras` = "five cameras at wallows listed in camcov.csv have no data in cam_data_month.csv; their covariates are in __units",
                    rain = "timecov.csv rain is one value (109.91) in all twelve months",
                    `Habitat_Description` = "free-text description of each station; the habitat type is shipped",
                    `climate standard errors` = "tmax.se, tmin.se, rain.se, snow.se"),
  notes = "y is the deposited monthly total (tot) of sambar deer detections at a station; the authors' script labels it 'monthly deer detection'. The deposit has no readme and the paper could not be read by script, so the detection rule behind a count (independence interval, or individuals summed) and the two classes obs_nm and obs_nfj (y = obs_nm + obs_nfj; the authors' script uses nm for 'group sizes'; the names suggest males, and females with juveniles) are not defined here: check doi:10.1111/emr.70078 before using them. A station-month with NA in the deposit has no row (487 of 5,800); days of operation within a month are not deposited, so months of deployment, failure or retrieval are partial months of unknown length (unit_phase1_start, unit_phase1_finish; April 2015 is the deployment month). After Phase 1 the deposit gives no deployment dates. Grid B (unit_hunting = Yes) was ground-shot in Phase 1 and grid C was the unculled control; from 2019 both were subject to aerial shooting (deposit abstract); __periods model_phase is the authors' phase term (0 = 2015-2018, 1 = 2019-2024). obs_tmax, obs_tmin and obs_snow are monthly climate values from timecov.csv, the same in every year (units not stated). Two stations (CAM013, CAM120) have no data after November 2017. __units lists the source's 55 cameras, including five wallow cameras with no deposited data.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, units = units, script = "data/comte_2026_alpinenp_sambar_count.R")

stage_dict_row(TABLE,
  description = "Monthly camera-trap totals of introduced sambar deer at 50 stations in two grids (one ground-shot in 2015-2019, one control; both aerially shot from 2019), Alpine National Park, Victoria, April 2015 to November 2024, with station covariates.",
  url = "https://doi.org/10.6084/m9.figshare.35321488",
  reference = "Comte, S., Bengsen, A., Davis, N., Bennett, A., Thomas, A., Thomas, E., & Forsyth, D. M. (2026). From experiment to regional-scale management: variable recovery of alpine peatland metrics associated with culling of sambar deer in Alpine National Park, Australia. Ecological Management & Restoration, 28(1), e70078.",
  doi_paper = "10.1111/emr.70078", doi_data = "10.6084/m9.figshare.35321488",
  original_license = "CC BY 4.0", derived_license = "CC-BY-4.0",
  notes = "Licence read from figshare's OAI-PMH record and DataCite (the figshare JSON API returns none; the page refuses scripts). No readme; paper not read (publisher refuses scripts): the count's detection rule and the classes nm / nfj are undefined in the deposit. Faecal pellet counts, impact scores and cull records not shipped.",
  source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "N-mixture (repeated monthly counts; the authors fit a negative binomial GLMM)",
  sampling_protocol = "camera_trap", design = "Multi-season (10 years x calendar months; BACI culling experiment, then culling in both grids)", realm = "Terrestrial", country = "AUS",
  coordinates = "As published (EPSG:28355)", notes = "Introduced sambar (VU in native range, not flagged in Australia). Monthly totals; days operated per month not deposited.",
  status = "tagged")
