#!/usr/bin/env Rscript
# Table:  phillips_2026_oklahoma_mesopred_occ
# Source: Dryad doi:10.5061/dryad.08kprr5jh, licence as shown on the Dryad page: CC0 1.0 (the deposited
#         README states no other licence). Version 479215 (Dryad version 6), published 2026-12-08.
#   Phillips, C., & Chitwood, M. C. (2026). Data and code from: Unmarked density estimation for common
#   mesopredators [Dataset]. Dryad. https://doi.org/10.5061/dryad.08kprr5jh
# Paper:  Phillips, C. S., Moeller, A. K., Greene, D. U., Butler, N., Griffin, C. P., Barrett, M.,
#         Andersson, K., Tanner, E. P., Fuhlendorf, S. D., Davis, C. A., Elmore, R. D., & Chitwood, M. C.
#         (2026). Unmarked density estimation for common mesopredators. Ecology and Evolution 16(12),
#         e74876. doi:10.1002/ece3.74876 (open access; read in Europe PMC, PMC13844774).
# Data:   <species><yy>.csv (bobcat, coyote, opossum, raccoon, skunk x 24, 25): one row per image of a
#         motion-triggered camera (3-image bursts), every image whatever it shows: cam, datetime, count
#         (individuals of that species in the image, 0 on every other image). The five files of a year
#         list the same images in the same order (asserted), so they are one image table with five
#         count columns: 60,779 images in 2024 and 80,599 in 2025.
#         datetime is written as UTC ("...Z") but is camera clock time: the authors' script reads it
#         with force_tz(America/Chicago), and detections peak at night on that clock.
#         deploylow<yy>.csv: cam, start, end ("when each camera was active", README) and area (viewshed,
#         10.9 m2 for every camera). Two 28-day windows a year, 10 April to 7 May and 20 May to 16 June,
#         the same for every camera of a round: 104 cameras in 2024 (54 + 50) and 116 in 2025 (57 + 59).
#         Phillips_STE_2024-2025.R: the authors' space-to-event code (spaceNtime).
#   From the paper: 120 cameras a year, 60 per round, 30 in each of two study sites (N, S) in McCurtain
#   County, at GRTS random points re-randomised for the second round and again in 2025, so every camera id
#   is its own site. Cameras were out before each window opened ("the final camera deployed 5 April";
#   second round "3-5 days prior to the onset of data collection") and retrieved after it; data before the
#   window were excluded. Cameras that malfunctioned or flooded were dropped (16 in 2024, 4 in 2025), and
#   the retained 104 and 116 cameras are counted at 28 nights each (2,912 and 3,248 trap nights).
# Mapping: unit = camera (cam); period = deployment round (1, 2 = 2024; 3, 4 = 2025; periodKind session,
#   two rounds a year); occasion = day of the 28-day window (1-28) with date; taxon = the five
#   mesopredators; y = 1 when any image of that camera-day shows the species (count > 0).
#   obs_n_images = images showing the species that day, obs_max_count = most individuals in one image,
#   obs_images_total = all images the camera took that day (whatever they show).
#   surveyEvidence = effort_table: a camera-day is surveyed when it lies in the camera's start-end window
#   of the deployment table, which the paper backs (cameras out before the window, failed cameras
#   removed, 28 trap nights each). The deployment table is believed over the image list: a camera with
#   no image on a day, or none at all (2025_1N_GRTS08), was running and not triggered.
#   The image list is offset from the windows by five hours, the UTC offset of Central Daylight Time: no
#   image is earlier than 05:00 on the first day of a window, and 390 images fall between 00:00 and 05:00
#   on the day after it ends (asserted). Those 390 images are outside the deployment table's windows (the
#   authors' encounter histories ignore them too) and are dropped; the first day of each window therefore
#   holds 19 hours of images, recorded in obs_camera_hours (effortColumn).
# Scope: the authors' model is space-to-event (STE), which reads these images at instantaneous sampling
#   occasions (1 s every 5 minutes, 19:00-07:00) and needs the viewshed area. The standard has no form for
#   STE or instantaneous-sampling tables (E9), so this table is the camera-day detection history the
#   deployment table and image list support (community occupancy from a record table plus a deployment
#   table, the shape of clipp_2024_monongahela_comm); the viewshed area ships as unit_viewshed_m2. The
#   image times within a day are not shipped.
# Coordinates: none in the deposit. The paper says the study sites were delineated "coupled with
#   permission from private landowners"; with no coordinates there is nothing to coarsen (E7).
# Not shipped: image timestamps within the day; the 390 images after the windows; the authors' density
#   and abundance estimates (in the paper only).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "phillips_2026_oklahoma_mesopred_occ"
SCRIPT <- "data/phillips_2026_oklahoma_mesopred_occ.R"
dir <- download_dryad("10.5061/dryad.08kprr5jh", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(dir, "version"), "479215"),
          length(list.files(dir)) == 14L)
SP <- c(bobcat = "LYNRUF", coyote = "CANLAT", opossum = "DIDVIR", raccoon = "PROLOT", skunk = "MEPMEP")
WIN <- data.table(period = 1:4, yy = c("24", "24", "25", "25"), round = c(1L, 2L, 1L, 2L),
                  start = as.IDate(c("2024-04-10", "2024-05-20", "2025-04-10", "2025-05-20")),
                  end = as.IDate(c("2024-05-07", "2024-06-16", "2025-05-07", "2025-06-16")))
stopifnot(all(WIN$end - WIN$start == 27L))

# ---- deployment table -----------------------------------------------------------------------------
dep <- rbindlist(lapply(c("24", "25"), function(yy) {
  d <- fread(file.path(dir, sprintf("deploylow%s.csv", yy)), colClasses = c("character", "character", "character", "numeric"))
  stopifnot(identical(names(d), c("cam", "start", "end", "area")), all(d$area == 10.9),
            all(grepl("^20[0-9]{2}-[0-9]{2}-[0-9]{2} 00:00:00 CDT$", d$start)), all(grepl("^20[0-9]{2}-[0-9]{2}-[0-9]{2} 23:59:00 CDT$", d$end)))
  d[, yy := yy][] }))
stopifnot(!anyDuplicated(dep$cam), all(grepl("^20(24|25)_[12][NS]_GRTS[0-9]{2}$", dep$cam)), all(substr(dep$cam, 3, 4) == dep$yy))
dep[, `:=`(round = as.integer(substr(cam, 6, 6)), unit_study_site = substr(cam, 7, 7),
           start = as.IDate(substr(start, 1, 10)), end = as.IDate(substr(end, 1, 10)))]
dep <- merge(dep, WIN, by = c("yy", "round", "start", "end"))        # every camera's window is its round's window
stopifnot(nrow(dep) == 220L, identical(dep[, .N, keyby = period]$N, c(54L, 50L, 57L, 59L)),
          dep[, .N, by = yy][order(yy)]$N == c(104L, 116L))             # the paper's retained cameras

# ---- images ---------------------------------------------------------------------------------------
img <- rbindlist(lapply(c("24", "25"), function(yy) {
  L <- lapply(names(SP), function(s) fread(file.path(dir, paste0(s, yy, ".csv")), colClasses = c("character", "character", "integer")))
  for (x in L) stopifnot(identical(names(x), c("cam", "datetime", "count")), identical(x$cam, L[[1]]$cam),
                         identical(x$datetime, L[[1]]$datetime), !anyNA(x$count), all(x$count >= 0L))
  out <- L[[1]][, .(cam, datetime)]
  for (i in seq_along(SP)) set(out, j = SP[[i]], value = L[[i]]$count)
  out }))
stopifnot(nrow(img) == 60779L + 80599L, all(grepl("^20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$", img$datetime)),
          all(img$cam %in% dep$cam), setequal(setdiff(dep$cam, img$cam), "2025_1N_GRTS08"),
          identical(unname(sapply(SP, function(s) sum(img[[s]] > 0))), c(70L + 129L, 619L + 697L, 57L + 13L, 598L + 631L, 8L + 5L)),
          identical(unname(sapply(SP, function(s) max(img[[s]]))), c(1L, 2L, 1L, 5L, 1L)))
img[, `:=`(date = as.IDate(substr(datetime, 1, 10)), hour = as.integer(substr(datetime, 12, 13)))]
img <- merge(img, dep[, .(cam, period, start, end)], by = "cam")
# the five-hour offset between the image list and the windows
stopifnot(all(img$date >= img$start), all(img$date <= img$end + 1L),
          img[date == start, all(hour >= 5L)], img[date == end + 1L, all(hour < 5L)],
          img[date == end + 1L, .N] == 390L, img[date == end + 1L, uniqueN(cam)] == 21L)
late <- img[date == end + 1L]
late_det <- sapply(SP, function(s) sum(late[[s]] > 0))
stopifnot(identical(unname(late_det), c(12L, 0L, 6L, 43L, 0L)))        # bobcat, coyote, opossum, raccoon, skunk
img <- img[date <= end]
# clock time is local: the nocturnal species are photographed at night on the deposited clock
stopifnot(img[PROLOT > 0 | DIDVIR > 0, mean(hour >= 19L | hour < 7L)] > 0.85)

# ---- camera-days ----------------------------------------------------------------------------------
days <- dep[, .(date = start + 0:27, occasion = 1:28), by = .(unit = cam, period, unit_study_site, unit_viewshed_m2 = area)]
stopifnot(nrow(days) == 220L * 28L, days[, .N, by = substr(unit, 1, 4)]$N == c(2912L, 3248L))   # the paper's trap nights
tot <- img[, .(obs_images_total = .N), by = .(unit = cam, date)]
long <- rbindlist(lapply(SP, function(s) {
  a <- img[, .(y = as.integer(any(get(s) > 0)), obs_n_images = sum(get(s) > 0), obs_max_count = max(get(s))), by = .(unit = cam, date)]
  x <- merge(days, a, by = c("unit", "date"), all.x = TRUE)
  x[is.na(y), `:=`(y = 0L, obs_n_images = 0L, obs_max_count = 0L)]
  x[, taxon := s][] }))
long <- merge(long, tot, by = c("unit", "date"), all.x = TRUE)
long[is.na(obs_images_total), obs_images_total := 0L]
long[, obs_camera_hours := fifelse(occasion == 1L, 19, 24)]
long[, date := format(date)]
long <- order_eco(long[, .(unit, taxon, y, period, occasion, date, unit_study_site, unit_viewshed_m2,
                           obs_camera_hours, obs_n_images, obs_max_count, obs_images_total)])
stopifnot(nrow(long) == 220L * 28L * 5L, !anyNA(long), all(long$y %in% 0:1), all((long$y == 1L) == (long$obs_n_images > 0L)),
          long[, sum(obs_n_images), keyby = taxon]$V1 == c(1316L, 64L, 187L, 13L, 1186L),     # CANLAT, DIDVIR, LYNRUF, MEPMEP, PROLOT
          long[taxon == "CANLAT", sum(obs_images_total)] == 141378L - 390L,
          long[, uniqueN(unit[y == 1L]), keyby = .(taxon, yr = substr(unit, 1, 4))]$V1 ==
            c(39L, 42L, 7L, 4L, 7L, 13L, 3L, 1L, 40L, 26L),      # cameras with a detection, 2024/2025 (paper: 38/42, 7/4, 6/13, 3/1, 39/26)
          long[unit == "2025_1N_GRTS08", all(y == 0L & obs_images_total == 0L)])

taxa <- make_taxa(c("CANLAT", "LYNRUF", "PROLOT", "DIDVIR", "MEPMEP"),
                  c("Canis latrans", "Lynx rufus", "Procyon lotor", "Didelphis virginiana", "Mephitis mephitis"),
                  vernacularName = c("Coyote", "Bobcat", "Northern raccoon", "Virginia opossum", "Striped skunk"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(all(taxa$taxon_iucnCategory == "LC"))

periods <- dep[, .(n_cameras = .N), keyby = .(period, year = as.integer(paste0("20", yy)), round, start_date = format(start), end_date = format(end))]
stopifnot(nrow(periods) == 4L)

dataset <- list(
  title = "Camera-trap detections of five mesopredators by camera-day at 220 random camera sites, McCurtain County, Oklahoma, USA, April to June 2024 and 2025",
  creator = "Phillips, Cyrena; Chitwood, M. Colter",
  pubDate = "2026", doi = "10.5061/dryad.08kprr5jh", sourceURL = "https://doi.org/10.5061/dryad.08kprr5jh",
  citation = "Phillips, C., & Chitwood, M. C. (2026). Data and code from: Unmarked density estimation for common mesopredators [Dataset]. Dryad. https://doi.org/10.5061/dryad.08kprr5jh",
  paperDOI = "10.1002/ece3.74876",
  abstract = "Motion-triggered camera traps at spatially balanced random (GRTS) points in two study sites of managed pine forest in McCurtain County, southeastern Oklahoma, set to estimate the density of coyote, bobcat, northern raccoon, Virginia opossum and striped skunk without marked animals. Cameras ran in two 28-day rounds each spring (10 April to 7 May, 20 May to 16 June) in 2024 and 2025, at new random points each round. The deposit lists every image with the number of each species in it; this table gives, for each camera and day, whether each species was photographed. The authors used the space-to-event estimator and obtained density estimates for coyote and raccoon only.",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  samplingProtocol = "Unbaited motion-triggered camera traps (3-image bursts) 30-40 cm above the ground at generalised random tessellation stratified points, 30 per study site per round, two 28-day rounds a year at re-randomised points; cameras that malfunctioned or flooded are excluded by the authors; every image was tagged for five mesopredator species, and a species is detected on a camera-day when any image of that day shows it.",
  samplingProtocolCode = "camera_trap", occasionLength = "1 day", effortColumn = "obs_camera_hours",
  surveyEvidence = "effort_table",
  surveyEvidenceNote = "A camera-day is surveyed when it lies inside the camera's start-end window in the source's deployment table (28 days for every retained camera; the paper says cameras were set before the window opened, retrieved after it, and that failed cameras were removed). Camera-days with no image are kept as surveyed. The deposited image list runs five hours behind the windows (nothing before 05:00 on the first day; 390 images from 00:00-05:00 after the last day, dropped), so the first day holds 19 hours (obs_camera_hours).",
  responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "28 consecutive days per camera within one spring round; the authors' own model (space-to-event) does not assume site closure.",
  periodKind = "session", occasionKind = "time", taxonInclusion = "target",
  geographicCoverage = "Two study sites (44.9 and 48.2 km2) in McCurtain County, southeastern Oklahoma, USA (no coordinates in the deposit)",
  temporalCoverage = "2024-04/2025-06",
  covariateNote = "unit_study_site: N or S, the northern or southern study site. unit_viewshed_m2: the camera's viewshed area as the authors computed it (5 m trigger distance, 50 degree lens), 10.9 m2 for every camera. obs_camera_hours: hours of the day covered by the deposited images (19 on the first day of a window, else 24). obs_n_images: images of that camera-day showing the taxon. obs_max_count: the most individuals of the taxon in one image that day. obs_images_total: all images the camera took that day, whatever they show (the same on each taxon's row).",
  notShipped = list(
    image_times = "The time of each image within the day. The authors' space-to-event model samples the images at instantaneous occasions (1 s every 5 minutes, 19:00-07:00); the standard has no form for that table, so the camera-day history is shipped and the image list stays at the source.",
    images_after_window = "390 images (21 cameras) dated 00:00-05:00 on the day after a window ends, outside the deployment table's windows; 43 show raccoon, 12 bobcat and 6 opossum.",
    estimates = "Density and abundance estimates (in the paper only)."),
  notes = "Every camera id is its own site: points were re-randomised for the second round and for 2025, so no unit recurs across periods. Period 1 and 2 are the 2024 rounds, 3 and 4 the 2025 rounds. The image timestamps are camera clock time written with a 'Z'. The paper's Table 1 reports more images of each species (for example 900 coyote images in 2024) than the deposited files hold inside the windows (619); cameras with a detection agree for 2025 and differ by one camera for coyote, bobcat and raccoon in 2024. Camera 2025_1N_GRTS08 is in the deployment table and has no image. The study sites were delineated with permission from private landowners (paper); the deposit has no coordinates.")

ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = SCRIPT)
stage_dict_row(TABLE,
  description = "Camera-day detection of coyote, bobcat, raccoon, Virginia opossum and striped skunk at 220 random camera sites in southeastern Oklahoma, two 28-day rounds each spring of 2024 and 2025, from an image table and a deployment table deposited for space-to-event density estimation.",
  url = "https://doi.org/10.5061/dryad.08kprr5jh",
  reference = "Phillips, C. S., Moeller, A. K., Greene, D. U., Butler, N., Griffin, C. P., Barrett, M., Andersson, K., Tanner, E. P., Fuhlendorf, S. D., Davis, C. A., Elmore, R. D., & Chitwood, M. C. (2026). Unmarked density estimation for common mesopredators. Ecology and Evolution, 16(12), e74876.",
  doi_paper = "10.1002/ece3.74876", doi_data = "10.5061/dryad.08kprr5jh",
  original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Dryad version zip; images binned to camera-days inside the deployment windows; the authors' space-to-event occasions are not a form the standard has; 390 images after the windows dropped.",
  source_via = "Dryad (version zip)")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Community occupancy (multi-species; source used space-to-event density estimation)",
  sampling_protocol = "camera_trap", design = "Multi-session (4 rounds x 28 camera-days, new random sites each round)",
  realm = "Terrestrial", country = "USA", coordinates = "None in source",
  notes = "Mesopredators at GRTS random camera points; all LC; viewshed area shipped for unmarked density models.")
