#!/usr/bin/env Rscript
# Table:  kusuma_2026_seasia_watermonitor_occ
# Source: figshare doi:10.6084/m9.figshare.35355466 (version 1, published 2026-12-17). Licence
#         CC BY 4.0, as figshare's own OAI-PMH record states (dc:rights "CC BY 4.0") and as
#         figshare registered it with DataCite (rightsIdentifier cc-by-4.0, asserted below from
#         the DataCite record). The figshare JSON API returns an empty licence object for this
#         item and the HTML page refuses scripted requests (403); both were read 2026-12-23.
#   Kusuma, S.A., Ho, S.C.L., Indraswari, K., Luskin, M.S., Nursamsi, I. & Amir, Z. (2026). Data
#   and code for: Monitoring the Monitors: Leveraging Camera Trap Bycatch to Assess Land-Use
#   Change Impacts on Asian Water Monitors (Varanus salvator). figshare.
# Paper:  same title, Journal of Herpetology (named in the README; no DOI in the deposit, DataCite
#         or Crossref on 2026-12-23). Not read: the README and the deposited script were enough.
# Data:   fifteen files, each prefixed by the analysis it supports (README_Varanus_salvator_data.docx).
#         3_Occupancy_records_1km.csv, 36,361 rows: camera-trap records "summarized by sampling
#           unit and date". cell_survey = sampling unit (a 3.46 km2 hexagon x a survey; 978 units
#           in 20 surveys), Polygon1km = the hexagon, active_cams_at_date = the cameras active in
#           the unit on that date (ids joined by " - "), x_centroid / y_centroid = unit centroid
#           (metres; the README names EPSG:4087 for the MaxEnt files and the values fall on the
#           survey landscapes under it, asserted), Date, species (Varanus_salvator, or
#           non-target_detection: "To avoid sharing data on other species, every record of a
#           species other than the Asian water monitor is labelled non-target_detection ... kept
#           because the script uses all records to define when and where cameras were sampling"),
#           independent_events (detections >= 30 min apart on that date), total_indiv_records,
#           trap_nights_at_date (cameras active in the unit that date), Sampling_begin /
#           Sampling_end (first and last sampling dates of the unit), survey_id.
#         3_Occupancy_raw_captures.csv, 62,675 rows: camera-level captures before resampling, with
#           camera_start.date and camera_end.date (each camera's deployment), 21 surveys (the 20
#           above plus Danum_2020, which the authors' script drops as "not in resampled data yet").
#         3_Occupancy_covariates_1km.csv, 978 rows: one per unit; Cell_Effort (camera nights) and
#           fourteen covariates averaged over the unit's cameras.
#         3_Occupancy_script.R: builds a unit x day history between Sampling_begin and
#           Sampling_end, compresses it to 7-day occasions over at most 91 days, keeps the 8
#           surveys with a monitor detection, fits unmarked::occu(~Cell_Effort ~survey_id + ...).
#         2_GLMM_*: one row per camera survey (270, most of them from the published CamTrapAsia
#           compilation) with a monitor capture count and effort. 1_Maxent_*: presence-only
#           points, GBIF records among them, and MaxEnt result summaries.
#
# Mapping (single-species camera-trap occupancy, daily occasions): unit = cell_survey; taxon =
#   VARSAL; occasion = day counted from the unit's Sampling_begin (1 = that date), with `date`;
#   y = 1 when the unit has a Varanus_salvator row on that date, y_raw = its independent events.
#   Survey evidence (effort_table): the deposit gives every camera's deployment dates (raw
#   captures) and which cameras belong to which unit (active_cams_at_date), so the cameras active
#   in a unit on a date follow from the deployment dates. Asserted: that count equals the
#   deposited trap_nights_at_date and camera list on all 22,648 unit-dates that have a record;
#   each unit's Sampling_begin / Sampling_end are its cameras' first start and last end; and
#   Cell_Effort is the sum of (end - start) over its cameras. A survey is a unit-date with at
#   least one camera active. The authors' history marks every date between Sampling_begin and
#   Sampling_end as surveyed; 359 of those unit-dates (31 units) have no camera active and get no
#   row here (no monitor record falls on them, asserted). Cameras with no capture of any species
#   are not in the deposit; Cell_Effort shows the authors' effort has the same content.
#   All 20 resampled surveys are shipped, not only the 8 with a monitor detection: the zeros of
#   the other 12 are as well evidenced. Aggregating occasions 1-7, 8-14, ... gives the authors'
#   7-day occasions (they stop at day 91).
#   unit_: survey, survey part (the unit id after the hexagon: the survey, or its part in BBS,
#   Kerinci, Leuser and Singapore, e.g. BBS_main, Leuser_frag7), polygon, x / y (EPSG:4087), cell effort and the fourteen covariates as deposited.
#   Not shipped: Danum_2020 (camera-level only, no sampling units or covariates), the per-date
#   counts of non-target detections, total_indiv_records, the survey-level GLMM file (one count
#   per survey, largely third-party CamTrapAsia surveys), the MaxEnt points (presence-only, GBIF
#   records among them) and MaxEnt results (model output).
#   E7: Varanus salvator is IUCN Least Concern (asserted); coordinates kept as published. The
#   same camera surveys are the source of amir_2022_seasia_coabundance_count (see notes).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "kusuma_2026_seasia_watermonitor_occ"
fs <- function(id, name) download_cached(paste0("https://ndownloader.figshare.com/files/", id), TABLE, name)
f_rec <- fs(72682975, "3_Occupancy_records_1km.csv"); f_raw <- fs(72682972, "3_Occupancy_raw_captures.csv")
f_cov <- fs(72682969, "3_Occupancy_covariates_1km.csv"); f_scr <- fs(72682978, "3_Occupancy_script.R")
dc <- fromJSON(download_cached("https://api.datacite.org/dois/10.6084/m9.figshare.35355466", TABLE, "datacite.json"))$data$attributes
stopifnot(identical(dc$rightsList$rightsIdentifier, "cc-by-4.0"), dc$version == "1" || is.null(dc$version))
scr <- paste(readLines(f_scr, warn = FALSE), collapse = "\n")
stopifnot(grepl("w = 7", scr, fixed = TRUE), grepl("dur = 91", scr, fixed = TRUE),
          grepl("occu(~Cell_Effort ~survey_id, umf)", scr, fixed = TRUE))

r <- fread(f_rec); raw <- fread(f_raw); cv <- fread(f_cov)
stopifnot(nrow(r) == 36361, nrow(raw) == 62675, nrow(cv) == 978, !anyNA(r), !anyNA(cv), !anyDuplicated(cv$cell_survey),
          setequal(r$cell_survey, cv$cell_survey), setequal(r$species, c("Varanus_salvator", "non-target_detection")),
          sum(r$species == "Varanus_salvator") == 31, uniqueN(r$survey_id) == 20, uniqueN(raw$survey_id) == 21,
          identical(setdiff(raw$survey_id, r$survey_id), "Danum_2020"),
          all(r$Date >= r$Sampling_begin & r$Date <= r$Sampling_end),
          r[, uniqueN(Sampling_begin) == 1 && uniqueN(Sampling_end) == 1 && uniqueN(x_centroid) == 1 && uniqueN(y_centroid) == 1 &&
                uniqueN(survey_id) == 1 && uniqueN(Polygon1km) == 1, by = cell_survey][, all(V1)],
          all(startsWith(r$cell_survey, paste0(r$Polygon1km, "_"))),
          # the unit id is hexagon_survey, but BBS, Kerinci, Leuser and Singapore carry a part label (BBS_main, Leuser_frag7, Singapore_PU)
          setequal(unique(r[cell_survey != paste0(Polygon1km, "_", survey_id), survey_id]), c("BBS", "Kerinci", "Leuser", "Singapore")))

# camera deployments, and the unit each camera belongs to
dep <- unique(raw[, .(survey_id, cam = camera_id, s = camera_start.date, e = camera_end.date)])
stopifnot(nrow(dep) == 1259, !anyDuplicated(dep[, .(survey_id, cam)]), all(dep$e >= dep$s),
          raw[, all(Photo.Date >= camera_start.date & Photo.Date <= camera_end.date)])
m <- unique(r[, .(cam = unlist(strsplit(active_cams_at_date, " - ", fixed = TRUE))), by = .(cell_survey, survey_id)])
stopifnot(nrow(m) == 1218, !anyDuplicated(m[, .(survey_id, cam)]),                 # a camera is in one unit
          nrow(dep[survey_id != "Danum_2020"]) == 1218)
m <- merge(m, dep, by = c("survey_id", "cam")); stopifnot(nrow(m) == 1218)
eff <- m[, .(Date = seq(s, e, by = 1)), by = .(cell_survey, cam)][, .(n = .N, cams = paste(sort(cam), collapse = " - ")), keyby = .(cell_survey, Date)]
chk <- merge(unique(r[, .(cell_survey, Date, trap_nights_at_date, active_cams_at_date)]), eff, by = c("cell_survey", "Date"), all.x = TRUE)
stopifnot(nrow(chk) == 22648, !anyNA(chk$n), all(chk$n == chk$trap_nights_at_date),
          all(sapply(strsplit(chk$active_cams_at_date, " - ", fixed = TRUE), function(z) paste(sort(z), collapse = " - ")) == chk$cams))
u <- merge(unique(r[, .(cell_survey, Polygon1km, survey_id, x_centroid, y_centroid, Sampling_begin, Sampling_end)]),
           m[, .(b = min(s), e = max(e), nights = sum(as.integer(e - s)), n_cameras = .N), by = cell_survey], by = "cell_survey")
u <- merge(u, cv, by = c("cell_survey", "survey_id"))
stopifnot(nrow(u) == 978, all(u$Sampling_begin == u$b), all(u$Sampling_end == u$e), all(u$Cell_Effort == u$nights))
# the authors' span (every date from Sampling_begin to Sampling_end) against the dates with a camera active
span <- u[, .(Date = seq(Sampling_begin, Sampling_end, by = 1)), by = cell_survey]
gap <- span[!eff, on = c("cell_survey", "Date")]
stopifnot(nrow(span) == 50234, nrow(gap) == 359, uniqueN(gap$cell_survey) == 31, nrow(eff) == 50234 - 359,
          nrow(eff[!span, on = c("cell_survey", "Date")]) == 0)
# EPSG:4087 (equidistant cylindrical on WGS84): the centroids fall on the surveys' landscapes
lon <- u$x_centroid / (6378137 * pi / 180); lat <- u$y_centroid / (6378137 * pi / 180)
stopifnot(all(lon > 97 & lon < 119), all(lat > -6 & lat < 15),
          u[survey_id == "Singapore", all(abs(x_centroid / (6378137 * pi / 180) - 103.8) < 0.2 & abs(y_centroid / (6378137 * pi / 180) - 1.35) < 0.2)])

vs <- r[species == "Varanus_salvator", .(events = sum(independent_events)), keyby = .(cell_survey, Date)]
stopifnot(nrow(vs) == 31, sum(vs$events) == 32, nrow(vs[!eff, on = c("cell_survey", "Date")]) == 0, uniqueN(vs$cell_survey) == 19)
long <- merge(eff[, .(cell_survey, Date, obs_camera_nights = n)], vs, by = c("cell_survey", "Date"), all.x = TRUE)
long[is.na(events), events := 0L]
long <- merge(long, u, by = "cell_survey")
long <- long[, .(unit = cell_survey, taxon = "VARSAL", y = as.integer(events > 0), y_raw = events,
                 occasion = as.integer(Date - Sampling_begin) + 1L, date = format(Date),
                 unit_survey = survey_id, unit_survey_part = sub("^[0-9]+_", "", cell_survey), unit_polygon = Polygon1km, unit_x = round(x_centroid, 1), unit_y = round(y_centroid, 1),
                 unit_cell_effort = Cell_Effort, unit_n_cameras = n_cameras,
                 unit_elevation = elevation, unit_dist_to_edge = dist_to_edge, unit_human_pop_density_1km = human_pop_density_1km,
                 unit_dist_to_river = dist_to_river, unit_forest_integrity = forest_integrity, unit_human_footprint = human_footprint,
                 unit_forest_cover_1km = forest_cover_1km, unit_forest_cover_2km = forest_cover_2km,
                 unit_degraded_forest_1km = degraded_forest_1km, unit_degraded_forest_2km = degraded_forest_2km,
                 unit_oil_palm_1km = oil_palm_1km, unit_oil_palm_2km = oil_palm_2km,
                 unit_forest_loss_1km = forest_loss_1km, unit_forest_loss_2km = forest_loss_2km,
                 obs_camera_nights)]
long <- order_eco(long)
stopifnot(nrow(long) == 49875, sum(long$y) == 31, sum(long$y_raw) == 32, uniqueN(long$unit) == 978, all(long$obs_camera_nights %in% 1:10),
          long[, max(occasion)] == 237, long[y == 1, uniqueN(unit_survey)] == 8,
          sum(long$obs_camera_nights) == sum(u$Cell_Effort) + 1218)      # inclusive camera-days = Cell_Effort + one per camera

taxa <- make_taxa("VARSAL", "Varanus salvator", vernacularName = "Asian water monitor")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "LC"))                     # E7(b): not flagged

dataset <- list(
  title = "Camera-trap detections of Asian water monitors (Varanus salvator) in 978 sampling units of 20 camera surveys in Thailand, Peninsular Malaysia, Singapore, Sumatra and Borneo, 2013-2019, daily occasions",
  creator = "Kusuma, S. A.; Ho, S. C. L.; Indraswari, K.; Luskin, M. S.; Nursamsi, I.; Amir, Z.", pubDate = "2026-12-17",
  doi = "10.6084/m9.figshare.35355466", sourceURL = "https://doi.org/10.6084/m9.figshare.35355466",
  citation = "Kusuma, S. A., Ho, S. C. L., Indraswari, K., Luskin, M. S., Nursamsi, I., & Amir, Z. (2026). Data and code for: Monitoring the Monitors: Leveraging Camera Trap Bycatch to Assess Land-Use Change Impacts on Asian Water Monitors (Varanus salvator) [Dataset]. figshare. https://doi.org/10.6084/m9.figshare.35355466.v1",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/",
                            note = "As stated in figshare's OAI-PMH record (dc:rights: CC BY 4.0) and its DataCite registration (asserted in the script); the figshare JSON API returns no licence for this item."),
  abstract = "Asian water monitors recorded as bycatch in 20 mammal-focused camera-trap surveys of forest landscapes in Southeast Asia (2013-2019). Cameras were resampled by the authors into 3.46 km2 hexagonal sampling units; this table gives, for each unit and each day on which at least one of its cameras was deployed, whether a water monitor was recorded, with the number of cameras active and unit-level covariates (elevation, distance to river and forest edge, forest cover, degradation and loss, oil palm cover, human population density, Human Footprint, Forest Landscape Integrity).",
  samplingProtocol = "Unbaited camera traps deployed for mammal surveys; cameras resampled by the authors into 3.46 km2 hexagonal sampling units (hexagon x survey), detections of several cameras in a unit pooled. A detection is one or more independent events (photographs of the species at least 30 minutes apart) on the day.",
  samplingProtocolCode = "camera_trap",
  responseType = "detection", unitKind = "site", closure = "closed", occasionKind = "time", taxonInclusion = "single",
  closureNote = "The authors fit single-season occupancy models to each unit's first 91 days in 7-day occasions; a unit's deployment here runs 1 to 237 days (median 53), so closure over the whole span is the user's assumption to check.",
  occasionLength = "1 day", effortColumn = "obs_camera_nights",
  surveyEvidence = "effort_table",
  geographicCoverage = list(description = "Twenty camera-trap surveys in forest landscapes of southern Thailand (Khao Chong, Khao Yai), Peninsular Malaysia (Pasoh, Ulu Muda), Singapore, Sumatra (Leuser, Kerinci, Bukit Barisan Selatan) and Malaysian Borneo (Lambir, Danum Valley)",
                            westBoundingCoordinate = round(min(lon), 1), eastBoundingCoordinate = round(max(lon), 1),
                            southBoundingCoordinate = round(min(lat), 1), northBoundingCoordinate = round(max(lat), 1)),
  temporalCoverage = "2013-05/2019-09",
  crs = "EPSG:4087 (WGS 84 / World Equidistant Cylindrical; the README names it for the deposit's MaxEnt files, and the unit centroids fall on the survey landscapes under it)",
  coordinatesCoarsened = list(value = FALSE, method = "Kept as published: centroids of the 3.46 km2 sampling units. Varanus salvator is IUCN Least Concern, and the source replaced every other species by the label non-target_detection, so the table holds no flagged taxon."),
  notShipped = list(Danum_2020 = "41 cameras (8 monitor captures) deposited at camera level only; the authors' script drops the survey as not yet resampled, and it has no sampling units or covariates",
                    `non-target detections` = "per-date counts of records of other species (species masked by the source); they are used here only as part of the source's record of which cameras were active",
                    total_indiv_records = "individuals summed over the records of a date; the detection and its event count are shipped",
                    `2_GLMM files` = "one capture count and effort per camera survey (270 surveys, most from the published CamTrapAsia compilation): an aggregate per survey with no replication",
                    `1_Maxent files` = "presence-only points (GBIF and CamTrapAsia records among them) and MaxEnt result summaries: out of scope and model output",
                    `unit-dates with no camera active` = "359 dates of 31 units between Sampling_begin and Sampling_end on which none of the unit's cameras was deployed; the authors' history counts them as surveyed, this table does not"),
  notes = "Units are hexagon x survey, as in the authors' analysis: a hexagon surveyed in several surveys (Pasoh 2013-2017, Ulu Muda 2015a-2016c) is several units (unit_polygon, unit_survey), which are not independent. unit_survey_part is the survey label inside the unit id, which splits BBS, Kerinci, Leuser and Singapore into parts (BBS_main, Leuser_frag7, Singapore_PU); the authors' models use survey_id (unit_survey). The authors' occupancy models use only the 8 surveys with a monitor detection (Lambir2017, Pasoh_TEAM_2017, Singapore and five Ulu Muda surveys), 7-day occasions and the first 91 days; all 20 surveys ship here with daily occasions counted from each unit's first sampling date. Water monitors were detected on 31 unit-days in 19 units. obs_camera_nights is the number of the unit's cameras deployed that day, from the deposited camera start and end dates (both days counted); unit_cell_effort is the authors' Cell_Effort (sum over cameras of end minus start). Cameras that captured nothing at all are not in the deposit. The same camera surveys underlie amir_2022_seasia_coabundance_count (tiger, clouded leopard, sambar and red muntjac counts in 3-km cells and 5-day occasions, doi:10.5061/dryad.b8gtht7h3; there Leuser, Kerinci and BBS are split into main and fragment parts): same deployments, different taxa, different cells, no shared observation, and that table carries no coordinates.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, script = "data/kusuma_2026_seasia_watermonitor_occ.R")

stage_dict_row(TABLE,
  description = "Daily camera-trap detection/non-detection of Asian water monitors (Varanus salvator) in 978 hexagonal sampling units (3.46 km2) of 20 camera surveys across Southeast Asian forest landscapes, 2013-2019, with cameras active per day and 14 unit covariates.",
  url = "https://doi.org/10.6084/m9.figshare.35355466",
  reference = "Kusuma, S. A., Ho, S. C. L., Indraswari, K., Luskin, M. S., Nursamsi, I., & Amir, Z. Monitoring the Monitors: Leveraging Camera Trap Bycatch to Assess Land-Use Change Impacts on Asian Water Monitors (Varanus salvator). Journal of Herpetology (no DOI at the time of building).",
  doi_paper = "", doi_data = "10.6084/m9.figshare.35355466",
  original_license = "CC BY 4.0", derived_license = "CC-BY-4.0",
  notes = "Licence read from figshare's OAI-PMH record and DataCite (the figshare JSON API returns none; the page refuses scripts). Survey set from the deposited camera deployment dates. Same camera surveys as amir_2022_seasia_coabundance_count (other taxa, other cells). Danum_2020, the survey-level GLMM file and the MaxEnt points are not shipped.",
  source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Reptiles", model_family = "Single-season occupancy",
  sampling_protocol = "camera_trap", design = "Single-season (20 surveys stacked as hexagon x survey units, daily occasions)", realm = "Terrestrial", country = "THA,MYS,SGP,IDN",
  coordinates = "As published (unit centroids, EPSG:4087)", notes = "Bycatch of mammal camera surveys; 31 detection-days in 49,875 unit-days. Other species masked by the source.",
  status = "tagged")
