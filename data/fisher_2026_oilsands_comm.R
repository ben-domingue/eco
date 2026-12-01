#!/usr/bin/env Rscript
# Table:  fisher_2026_oilsands_comm
# Source: Borealis (Canadian Dataverse) doi:10.5683/SP4/QUBQVX, version 1.0 (released 2026-11-09), licence CC0 1.0 as
#         shown on the dataset page (asserted from the Dataverse API; the deposited README adds "no copyright or
#         proprietary restrictions", and asks that use cite the Ecology Data Paper). Barnas, A. (depositor).
#         Replication Data for: Fisher et al. 2026 Camera Data From The Oil Sands Monitoring Program: Terrestrial
#         Biological Monitoring, Landscape-Scale Mammals 2021-2024. Ecology (Data Paper). Fetched per file from
#         /api/access/datafile/<id>?format=original (the three .tab files are Dataverse ingests of the deposited CSVs).
# Paper:  Fisher, J. T., Dyck, M. A., Brushett, A., ... & Barnas, A. F. (2026). Camera Data From The Oil Sands Monitoring
#         Program: Terrestrial Biological Monitoring, Landscape-Scale Mammals 2021-2024. Ecology (Data Paper; Metadata
#         S1 not read: no DOI yet on the deposit). Design and column meanings from the deposited README.txt, which the
#         authors say is sourced from Metadata S1.
# Data:   OSM_camera_deployment_2021-2024.csv (430 rows, one per camera site): site (LUxx_cell), grade, topography,
#           ecosite, distance_to_trail, camera_direction, elevation, array (Landscape Unit, 10), long/lat (WGS84, 5
#           decimals, handheld GPS), easting_12n/northing_12n (EPSG:26912), start_date, end_date (the overall operating
#           window; the README says gaps within it, e.g. fully snow-obscured periods, were removed from the detections).
#           Each site was deployed once, for about a year (arrays rotate: LU02/LU03 2021-22, LU01/13/15/21 2022-23,
#           LU09/14/16/22 2023-24).
#         OSM_camera_detections_2021-2024.csv (674,088 rows, one per image): file, array, site, species (42 labels incl.
#           humans, Staff, unknowns; NA and "" are blank images), datetime (two formats by array, standardised here),
#           image_/group_ sex and age counts, comments. Cameras took motion photos plus one timelapse photo every day at
#           12:00:00; 1,075 "No image" rows are Timelapse placeholders for a missing noon photo.
#         OSM_camera_covariates_2021-2024.csv (8,600 rows = 430 sites x 20 buffer radii 250-5000 m): proportions of ABMI
#           2010 landcover classes and 2021 human-footprint features (115 columns).
#         README.txt: the column dictionary, per-array camera and trap-day counts, licence and methods.
#         Checked: the site-days with at least one image row (any label, blank or placeholder) number exactly the
#         README's 146,810 trap days, in total and for each of the 10 arrays; so the authors' trap day is a day with an
#         image, which the daily noon timelapse makes true of every operating day, and removed (obscured) days have no
#         rows. 2,065 image rows on 117 site-days fall outside their camera's start/end window (Staff on deployment or
#         retrieval day at six cameras; LU21_63 has 1,579 images over 2023-06-08..09-25 after its recorded end of
#         2023-06-07); they are inside the authors' 146,810 and are kept.
#
# Mapping (community occupancy, camera effort; standard section 3.6):
#   unit = site (the deposit's code: Landscape Unit + grid cell, not a place name); cluster_id = array (Landscape Unit);
#   occasion = 7-day window counted from the camera's first day (min of start_date and its first image date; 1..65);
#   date = the first calendar day of the window; y = 1 if any image in the window shows the taxon, else 0;
#   y_raw = number of images of the taxon in the window (images, not independent events: the README says so).
#   surveyEvidence = row_presence: a camera-day is surveyed iff the camera has at least one image row that day (the
#   authors' own trap-day rule, asserted to reproduce 146,810); a window is a survey iff it has >= 1 such day;
#   obs_effort_days = surveyed days in the window (1..7). Partial windows (deployment ends, snow gaps) are kept with
#   their effort, not dropped. Why 7 days: a year-long deployment at daily resolution would be ~4.8 M rows for 33 taxa,
#   and a week is the common camera-occupancy occasion; obs_effort_days keeps the partial weeks honest.
#   obs_human_images (ATVer, Hiker, Human, Hunter, Snowmobiler), obs_staff_images (field crew), obs_dog_images
#   (domestic dog): images per window; these labels are not taxa of the table.
#   Taxa: every wild bird or mammal label (26 species) plus the labels identified only to a higher rank, which are
#   their own taxa (E6): Unknown deer -> Odocoileus (tagger comments: "can't see tail", "seems mule-y"), Unknown bear
#   -> Ursidae, Unknown canid -> Canidae, Unknown mustelid -> Mustelidae, Unknown ungulate -> Artiodactyla, Owl ->
#   Strigiformes, Other birds -> Aves (birds other than the named species). Scientific names assigned from the common
#   names (the paper's Table 2 not read); taxonInclusion = recorded.
#   unit_: grade_pct, topography, ecosite, distance_to_trail_m, camera_direction, elevation_m (rounded to 100 m,
#   E7 scope 4), coarsened coordinates; __units adds the deployment window.
#   Coordinates (E7): caribou (Rangifer tarandus, IUCN VU, native range) is detected, and the README says "Land access
#   to active petroleum extraction zones was done in consultation with individual companies or local Indigenous
#   communities" without marking which sites, so every unit is coarsened to the 0.1 degree cell (rule "taxon,
#   private_land"); no _exact sibling, since the private-land reason covers every unit. UTM coordinates not shipped.
# Not shipped: the covariates file (115 ABMI proportions x 20 radii; join it from the deposit on unit = site); "Unknown"
#   and "Other" labels (not identified to any taxon; "Other" comments include snow, a bug, a groundhog); blank images;
#   image_/group_ age and sex counts; file names and comments; easting/northing.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "fisher_2026_oilsands_comm"
DOI <- "10.5683/SP4/QUBQVX"

meta_f <- download_cached(sprintf("https://borealisdata.ca/api/datasets/:persistentId/?persistentId=doi:%s", DOI), TABLE, "dataset.json")
meta <- jsonlite::fromJSON(meta_f, simplifyVector = FALSE)$data$latestVersion
stopifnot(identical(meta$license$rightsIdentifier, "CC0-1.0"), meta$versionNumber == 1L, meta$versionMinorNumber == 0L)
fid <- setNames(sapply(meta$files, function(f) f$dataFile$id), sapply(meta$files, function(f) f$dataFile$filename))
stopifnot(setequal(names(fid), c("OSM_camera_deployment_2021-2024.tab", "OSM_camera_covariates_2021-2024.tab",
                                 "OSM_camera_detections_2021-2024.tab", "README.txt")))
get <- function(tab, csv) download_cached(sprintf("https://borealisdata.ca/api/access/datafile/%s?format=original", fid[[tab]]), TABLE, csv)
f_dep <- get("OSM_camera_deployment_2021-2024.tab", "OSM_camera_deployment_2021-2024.csv")
f_cov <- get("OSM_camera_covariates_2021-2024.tab", "OSM_camera_covariates_2021-2024.csv")
f_det <- get("OSM_camera_detections_2021-2024.tab", "OSM_camera_detections_2021-2024.csv")
readme <- readLines(download_cached(sprintf("https://borealisdata.ca/api/access/datafile/%s", fid[["README.txt"]]), TABLE, "README.txt"), warn = FALSE)
stopifnot(any(grepl("There are no copyright or proprietary restrictions on these data", readme, fixed = TRUE)),
          any(grepl("Land access to active petroleum extraction zones was done in consultation with individual companies or local Indigenous communities", readme, fixed = TRUE)))

# ---- deployment table --------------------------------------------------------------------------------------------
dep <- fread(f_dep, na.strings = c("", "NA"))
stopifnot(identical(names(dep), c("site", "grade", "topography", "ecosite", "distance_to_trail", "camera_direction", "elevation",
                                  "array", "long", "lat", "easting_12n", "northing_12n", "start_date", "end_date")),
          nrow(dep) == 430L, !anyDuplicated(dep$site), uniqueN(dep$array) == 10L, all(startsWith(dep$site, paste0(dep$array, "_"))),
          !anyNA(dep[, .(lat, long, start_date, end_date)]), all(dep$lat > 54.5 & dep$lat < 57.6), all(dep$long > -115.1 & dep$long < -110),
          any(abs(dep$lat * 1000 - round(dep$lat * 1000)) > 1e-9))          # finer than 0.001 degree in the deposit
dep[, `:=`(start = as.IDate(start_date), end = as.IDate(end_date))]
stopifnot(all(dep$end > dep$start), min(dep$start) == as.IDate("2021-07-08"), max(dep$end) == as.IDate("2024-09-30"))
cov <- fread(f_cov)
stopifnot(nrow(cov) == 8600L, ncol(cov) == 118L, setequal(cov$site, dep$site), all(cov[, .N, by = site]$N == 20L))

# ---- detections ---------------------------------------------------------------------------------------------------
det <- fread(f_det, na.strings = "NA", select = c("file", "array", "site", "species", "datetime"))
stopifnot(nrow(det) == 674088L, setequal(det$site, dep$site), all(det$array == dep$array[match(det$site, dep$site)]))
det[, dt := as.POSIXct(trimws(sub("Z$", "", sub("T", " ", datetime))), tz = "UTC")]
stopifnot(!anyNA(det$dt))
det[, day := as.IDate(dt)]
det[is.na(species), species := ""]
stopifnot(det[file == "No image", .N] == 1075L, all(det[file == "No image", species] == ""),
          all(format(det[file == "No image", dt], "%H:%M:%S") == "12:00:00"))

# survey set: site-days with any image row; reproduce the README's trap days (total and per array)
sd <- unique(det[, .(site, array, day)])
readme_days <- c(LU01 = 15306, LU02 = 12914, LU03 = 8884, LU09 = 17532, LU13 = 14397, LU14 = 17299, LU15 = 13674,
                 LU16 = 16960, LU21 = 12955, LU22 = 16889)
per_array <- sd[, .N, by = array]
stopifnot(nrow(sd) == 146810L, all(per_array$N == readme_days[per_array$array]))
ow <- merge(det[, .(site, day)], dep[, .(site, start, end)], by = "site")[day < start | day > end]
stopifnot(nrow(ow) == 2065L, uniqueN(ow[, .(site, day)]) == 117L)
cat(sprintf("  146,810 camera-days with images (README trap days); %d rows on %d site-days outside the deployment window kept\n",
            nrow(ow), uniqueN(ow[, .(site, day)])))

# labels
labs <- data.table(
  label = c("White-tailed deer", "Black bear", "Moose", "Coyote", "Snowshoe hare", "Grey wolf", "Red squirrel", "Lynx", "Fisher",
            "Caribou", "Marten", "Red fox", "Ruffed grouse", "Spruce grouse", "Cougar", "Grey jay", "Wolverine", "Canada goose",
            "Striped skunk", "Short-tailed weasel", "Otter", "Long-tailed weasel", "Elk", "Raven", "Beaver", "Porcupine",
            "Unknown deer", "Unknown bear", "Unknown canid", "Unknown mustelid", "Unknown ungulate", "Owl", "Other birds"),
  taxon = c("ODOVIR", "URSAME", "ALCALC", "CANLAT", "LEPAME", "CANLUP", "TAMHUD", "LYNCAN", "PEKPEN", "RANTAR", "MARAME", "VULVUL",
            "BONUMB", "CANCAN", "PUMCON", "PERCAN", "GULGUL", "BRACAN", "MEPMEP", "MUSERM", "LONCAN", "NEOFRE", "CERCAN", "CORCOR",
            "CASCAN", "ERIDOR", "ODOSPP", "URSIDAE", "CANIDAE", "MUSTELIDAE", "ARTIODACTYLA", "STRIGIFORMES", "AVES"),
  scientificName = c("Odocoileus virginianus", "Ursus americanus", "Alces alces", "Canis latrans", "Lepus americanus", "Canis lupus",
                     "Tamiasciurus hudsonicus", "Lynx canadensis", "Pekania pennanti", "Rangifer tarandus", "Martes americana",
                     "Vulpes vulpes", "Bonasa umbellus", "Canachites canadensis", "Puma concolor", "Perisoreus canadensis", "Gulo gulo",
                     "Branta canadensis", "Mephitis mephitis", "Mustela erminea", "Lontra canadensis", "Neogale frenata",
                     "Cervus canadensis", "Corvus corax", "Castor canadensis", "Erethizon dorsatum",
                     "Odocoileus", "Ursidae", "Canidae", "Mustelidae", "Artiodactyla", "Strigiformes", "Aves"),
  taxonRank = c(rep("species", 26), "genus", "family", "family", "family", "order", "order", "class"),
  taxon_class = c(rep("Mammalia", 12), "Aves", "Aves", "Mammalia", "Aves", "Mammalia", "Aves", rep("Mammalia", 4), "Mammalia",
                  "Aves", "Mammalia", "Mammalia", rep("Mammalia", 5), "Aves", "Aves"))
human <- c("ATVer", "Hiker", "Human", "Hunter", "Snowmobiler")
other <- c("", "Unknown", "Other", "Staff", "Domestic dog", human)
stopifnot(!anyDuplicated(labs$taxon), setequal(unique(det$species), c(labs$label, other)))
stopifnot(det[species == "Caribou", .N] == 2489L, det[species %in% labs$label, .N] == 312060L)

# ---- occasions ----------------------------------------------------------------------------------------------------
first_img <- det[, .(first = min(day)), by = site]
dep <- merge(dep, first_img, by = "site")
dep[, origin := as.IDate(pmin(as.integer(start), as.integer(first)))]
stopifnot(all(as.integer(dep$start) - as.integer(dep$origin) <= 1L))       # one camera has an image the day before its recorded start
sd <- merge(sd, dep[, .(site, origin)], by = "site")
sd[, occasion := (as.integer(day) - as.integer(origin)) %/% 7L + 1L]
surv <- sd[, .(effort = .N), by = .(site, array, occasion, origin)]
surv[, date := origin + 7L * (occasion - 1L)]
stopifnot(sum(surv$effort) == 146810L, all(surv$effort %between% c(1L, 7L)))
cat(sprintf("  %d camera-weeks surveyed (%d full, %d partial), occasions 1..%d\n", nrow(surv), sum(surv$effort == 7L),
            sum(surv$effort < 7L), max(surv$occasion)))

det <- merge(det, dep[, .(site, origin)], by = "site")
det[, occasion := (as.integer(day) - as.integer(origin)) %/% 7L + 1L]
cnt <- det[species %in% labs$label, .(images = .N), by = .(site, occasion, label = species)][labs[, .(label, taxon)], on = "label", nomatch = 0L]
obsc <- det[, .(human = sum(species %in% human), staff = sum(species == "Staff"), dog = sum(species == "Domestic dog")), by = .(site, occasion)]
surv <- merge(surv, obsc, by = c("site", "occasion"))

# ---- coordinates (E7: flagged taxon + land reached under company / community agreement) ----------------------------
cc <- coarsen_coords(dep$lat, dep$long)
dep[, `:=`(clat = cc$lat, clon = cc$lon, unc_m = cc$uncertainty_m, elev100 = round(elevation, -2))]
cat(sprintf("  coordinates coarsened to %d 0.1-degree cells\n", uniqueN(dep[, .(clat, clon)])))

# ---- long table ---------------------------------------------------------------------------------------------------
long <- surv[rep(seq_len(.N), each = nrow(labs))][, taxon := rep(labs$taxon, times = nrow(surv))]
long <- merge(long, cnt[, .(site, occasion, taxon, images)], by = c("site", "occasion", "taxon"), all.x = TRUE)
long[is.na(images), images := 0L]
long <- merge(long, dep[, .(site, clat, clon, unc_m, grade, topography, ecosite, distance_to_trail, camera_direction, elev100)], by = "site")
long <- long[, .(unit = site, taxon, y = as.integer(images > 0L), y_raw = images, occasion, date = format(date), cluster_id = array,
                 unit_decimalLatitude = clat, unit_decimalLongitude = clon, unit_coordinateUncertaintyInMeters = unc_m,
                 unit_grade_pct = grade, unit_topography = topography, unit_ecosite = ecosite, unit_distance_to_trail_m = distance_to_trail,
                 unit_camera_direction = camera_direction, unit_elevation_m = elev100,
                 obs_effort_days = effort, obs_human_images = human, obs_staff_images = staff, obs_dog_images = dog)]
long <- order_eco(long)
stopifnot(nrow(long) == nrow(surv) * nrow(labs), sum(long$y_raw) == 312060L, uniqueN(long$unit) == 430L,
          sum(long[taxon == "RANTAR", y_raw]) == 2489L, !anyDuplicated(long[, .(unit, taxon, occasion)]))
cat(sprintf("  %d rows, %d detections (taxon x camera-week)\n", nrow(long), sum(long$y)))

# ---- taxa ---------------------------------------------------------------------------------------------------------
rem <- c(ODOSPP = "Source label 'Unknown deer'; tagger comments ('can't see tail', 'seems mule-y') show white-tailed vs mule deer could not be told apart, so genus Odocoileus",
         URSIDAE = "Source label 'Unknown bear'", CANIDAE = "Source label 'Unknown canid'", MUSTELIDAE = "Source label 'Unknown mustelid'",
         ARTIODACTYLA = "Source label 'Unknown ungulate'", STRIGIFORMES = "Source label 'Owl' (not identified to species)",
         AVES = "Source label 'Other birds': birds other than the eight named bird species, not identified further")
# GBIF's backbone holds the long-tailed weasel as Mustela frenata (no Neogale) and spells the porcupine Erethizon
# dorsatus (FUZZY on dorsatum): the same species, looked up under the backbone names
lookup <- labs$scientificName
lookup[lookup == "Neogale frenata"] <- "Mustela frenata"; lookup[lookup == "Erethizon dorsatum"] <- "Erethizon dorsatus"
taxa <- make_taxa(labs$taxon, labs$scientificName, vernacularName = labs$label, taxonRank = labs$taxonRank, lookupName = lookup,
                  taxon_class = labs$taxon_class, taxonRemarks = unname(rem[labs$taxon]))
iucn <- iucn_category(taxa$taxonID, taxa$scientificName)
sp <- taxa$taxonRank == "species"
# three keys where the GBIF backbone name (Mustela frenata, Cervus elaphus, Erethizon dorsatus) differs from the name
# IUCN assessed, which is the deposit's own species (Neogale frenata, Cervus canadensis, Erethizon dorsatum): the
# cached GBIF IUCN records (iucn_5218919/8600904/6066824.json) give LC for all three
na3 <- c("NEOFRE", "CERCAN", "ERIDOR")
stopifnot(identical(sort(taxa$taxon[sp & is.na(iucn)]), sort(na3)))
iucn[taxa$taxon %in% na3] <- "LC"
stopifnot(!anyNA(iucn[sp]), identical(taxa$taxon[sp][iucn[sp] %in% c("CR", "EN", "VU")], "RANTAR"))
taxa[, taxon_iucnCategory := unname(iucn)]

units <- dep[, .(unit = site, cluster_id = array, decimalLatitude = clat, decimalLongitude = clon, coordinateUncertaintyInMeters = unc_m,
                 deployment_start = format(start), deployment_end = format(end))]

n_sp <- sum(sp)
dataset <- list(
  title = sprintf("Weekly camera-trap detections of %d boreal mammal and bird taxa at 430 cameras across 10 Landscape Units of the Alberta oil sands, 2021-2024", nrow(taxa)),
  creator = "Fisher, Jason T.; Dyck, Marissa A.; Brushett, Aidan; Aubertin-Young, Macgregor; Arthurs, Emerald; Brandon, Brianna; Braun, Megan; Carlson, Madison; Clarke, Jamie F.; Daman, Sarah; Eliuk, Laura; Frey, Sandra; Gaston, Millicent V.; Marks, Shay; Murray, Sean; Smith, Rebecca M.; Barnas, Andrew F.",
  pubDate = "2026", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Barnas, A. (2026). Replication Data for: Fisher et al. 2026 Camera Data From The Oil Sands Monitoring Program: Terrestrial Biological Monitoring, Landscape-Scale Mammals 2021-2024. Ecology (Data Paper) [Data set]. Borealis, V1. https://doi.org/10.5683/SP4/QUBQVX",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/",
                            note = "Borealis dataset licence CC0 1.0; README: no copyright or proprietary restrictions, citation of Fisher et al. (2026) Ecology requested"),
  abstract = sprintf("Oil Sands Monitoring Program (Terrestrial Biological Monitoring, Landscape-Scale Mammals) camera traps: 430 cameras in a constrained random-stratified design of 2-km2 hexagonal cells across 10 Landscape Units of the Athabasca, Cold Lake and Peace River oil sands regions, each operated for about a year between 2021 and 2024 (146,810 trap days, 674,088 human-classified images). Images are aggregated here to weekly detection/non-detection of %d wild mammal and bird species and 7 higher-rank groups, with the number of images per week in y_raw and surveyed days per week as effort.", n_sp),
  samplingProtocol = "Reconyx PC900 / Hyperfire II cameras about 1 m above ground on game trails with scent lure, 36-50 per Landscape Unit in 2-km2 hexagonal cells, motion-triggered plus a daily noon timelapse photo, operated about one year; every image classified by trained technicians in Timelapse 2.0; fully obscured periods removed. Occasion = 7-day window from the camera's first day; a camera-day is surveyed when it has any image (the authors' trap-day count); obs_effort_days = surveyed days in the window.",
  samplingProtocolCode = "camera_trap", occasionLength = "7 days", effortColumn = "obs_effort_days",
  surveyEvidence = "row_presence",
  responseType = "detection", unitKind = "site", closure = "open",
  closureNote = "one deployment of about a year per camera (32-455 days); weekly occasions span all seasons, so occupancy may change across them; no period",
  occasionKind = "time", taxonInclusion = "recorded",
  geographicCoverage = "Athabasca, Cold Lake and Peace River oil sands regions, northeastern Alberta, Canada (54.56-57.56 N, 110.08-115.05 W); 10 Landscape Units (cluster_id); camera coordinates coarsened to 0.1 degree cells (E7)",
  temporalCoverage = "2021-07/2024-09",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon, private_land",
    method = "camera coordinates (5 decimals, handheld GPS) replaced by 0.1 degree cell centres (coarsen_coords), elevation rounded to 100 m, UTM pair not shipped: caribou (Rangifer tarandus, IUCN VU, native range) is detected, and the README states 'Land access to active petroleum extraction zones was done in consultation with individual companies or local Indigenous communities' without saying which sites or that the locations may be published, so every unit is coarsened (E7 private-land ruling 2026-11-06) and no _exact sibling ships"),
  covariateNote = "unit_ columns from the deployment table (field estimates at deployment). obs_effort_days: camera-days with any image in the window. obs_human_images (ATVer, Hiker, Human, Hunter, Snowmobiler), obs_staff_images (field crew), obs_dog_images (domestic dog): images in the window. y_raw counts images, not independent events.",
  notShipped = list(`OSM_camera_covariates_2021-2024.csv` = "ABMI 2010 landcover and 2021 human-footprint proportions, 115 variables at 20 buffer radii (250-5000 m); join from the deposit on unit = site",
                    `Unknown, Other` = "labels not identified to any taxon (3,089 and 98 images; 'Other' comments include snow, a bug, a groundhog)",
                    `blank images` = "species NA or empty (307,285 images, incl. noon timelapse) and 1,075 'No image' placeholders: used only for the survey set",
                    `image_*, group_*` = "per-image and per-sequence sex and age counts",
                    `file, comments` = "image file names and tagger comments",
                    `easting_12n, northing_12n` = "UTM coordinates (E7: coordinates coarsened)",
                    `Domestic dog, humans, Staff` = "not taxa of the table; shipped as obs_dog_images, obs_human_images, obs_staff_images"),
  notes = "2,065 images on 117 camera-days fall outside the camera's recorded start/end dates (mostly field staff on setup or retrieval day; LU21_63 has images for 110 days after its recorded end date); they are inside the authors' 146,810 trap days and are kept. Partial weeks are kept with obs_effort_days. Scientific names assigned from the deposit's common names (Short-tailed weasel = Mustela erminea s.l.).")

ds <- write_table(long, TABLE, dataset, taxa = taxa, units = units, script = "data/fisher_2026_oilsands_comm.R")

stage_dict_row(TABLE,
  description = sprintf("Weekly camera-trap detection/non-detection (images per week in y_raw) of %d wild mammal and bird species and 7 higher-rank groups at 430 cameras in 10 Landscape Units of the Alberta oil sands (Oil Sands Monitoring Program, 2021-2024), each camera operating about a year, with surveyed days per week as effort and 0.1-degree coordinates.", n_sp),
  url = paste0("https://doi.org/", DOI),
  reference = "Fisher, J. T., Dyck, M. A., Brushett, A., et al., & Barnas, A. F. (2026). Camera Data From The Oil Sands Monitoring Program: Terrestrial Biological Monitoring, Landscape-Scale Mammals 2021-2024. Ecology (Data Paper).",
  doi_paper = "", doi_data = DOI,
  original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Borealis Dataverse, per-file original CSVs. Survey set = camera-days with any image (reproduces the README's 146,810 trap days per array). Coordinates coarsened: caribou (VU) and land accessed in consultation with companies / Indigenous communities.",
  source_via = "Borealis (Dataverse)")
stage_tag_row(TABLE, ds, taxon_group = "Multiple", model_family = "Community occupancy",
  sampling_protocol = "camera_trap", design = "Single-season (one ~1-year deployment per camera; weekly occasions; 10 Landscape Units)",
  realm = "Terrestrial", country = "CAN", coordinates = "Coarsened (0.1 deg)",
  notes = "Boreal mammals and birds incl. caribou (VU); 7 higher-rank groups from 'Unknown ...' labels; humans, staff and dogs as obs_ image counts.",
  status = "tagged")
