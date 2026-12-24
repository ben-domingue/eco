#!/usr/bin/env Rscript
# Table:  kirkland_2026_scotland_deer_occ
# Source: Dryad doi:10.5061/dryad.59zw3r2q2, licence as shown on the Dryad page: CC0 1.0 (the deposited
#         README states no other licence). Version 480519 (Dryad version 17), published 2026-12-15.
#   Kirkland, H., Brice, E., & Blossey, B. (2026). Data from: Monarch or menace of the glen? Gauging deer
#   browse pressure in upland birchwoods [Dataset]. Dryad. https://doi.org/10.5061/dryad.59zw3r2q2
# Paper:  Kirkland, H., Brice, E., & Blossey, B. (2026). Monarch or menace of the glen? Gauging deer browse
#         pressure in upland birchwoods. Ecology and Evolution 16(12), e74749. doi:10.1002/ece3.74749
#         (open access; read in Europe PMC, PMC13831277).
# Data:   CamTrap_Data_Image.csv: 31,227 images of one infrared-triggered trail camera per site (12
#         sites; three photos per trigger): site, file, datetime, reddeercount, roedeercount (in the file,
#         not in the README), sikadeercount, unknowndeercount ("unidentifiable Cervus spp."), and the tags
#         animal (another animal present), empty, human, error.
#         CamTrap_Data_Deployment.csv: site, deploymentstart, deploymentend ("date and time of camera trap
#         installation" and "retrieval"; the README names both columns deploymentstart).
#         SiteCovariate_Data.csv: 17 sites (the 12 camera sites, 3 herbaceous-only sites and the herbaceous
#         plots of sites 1 and 4) with canopy cover, grassland proportion in three buffers, vegetation
#         cover, distance to road, elevation, slope, deer culled on the property in five years and
#         property size.
#         CamTrap_Data_Abundance.csv: the authors' Royle-Nichols abundance estimate per site (model output).
#         CameraTrap_Analysis.R: the authors' code. Woody_Data.csv, Herb_Data.csv, Browse_Analysis.R,
#         Performance_Analysis.R: the transplant experiment (not a detection survey).
# Mapping: unit = site (one camera each); occasion = day of the deployment (1 = the installation date),
#   with date; taxon = red deer, sika deer, roe deer and Cervus sp. (unidentifiable Cervus, genus rank);
#   y = 1 when any image of that site-day shows the taxon (count > 0); obs_n_images = images showing it,
#   obs_max_count = most individuals in one image, obs_images_total = all images of the site-day.
#   The authors' occasion is the same 24 h calendar day (their code builds one occasion per date from
#   deploymentstart to deploymentend); they pooled the three Cervus columns and left roe deer out.
#   surveyEvidence = effort_table: a site-day is surveyed when it lies between the installation and
#   retrieval dates of the deployment table and is not a day the camera was non-functional. Following
#   the authors' code, a non-functional day is one with an image tagged error that shows no Cervus, no
#   person and is not tagged empty (their "fixing wrong error tag"); that is 14 days, all at site6
#   (asserted), and the camera being shared, those days have no row for any taxon. The script reproduces
#   the paper's 658 sampling days and 135 Cervus detections at 11 sites under the authors' rules (asserted).
#   Every deployment's start and end equal its first and last image to the minute (the camera
#   photographed its own installation and retrieval), except site8: the table says 23/07/2023 15:19 and
#   the first image is 2023-07-25 15:19:01. The image is believed (the table's date is taken as a typing
#   error), so site8 starts on 25 July and 23-24 July, two days with no image, are not shipped.
#   The first and last day of a deployment are part days: obs_camera_hours gives the hours covered.
# Coordinates: none in the deposit (site names are replaced by site1 ... site15); nothing to coarsen.
# __units: the source's 17-row site table, since it gives covariates to five sites with no camera (E6, #219).
# Not shipped: CamTrap_Data_Abundance.csv (model output); the transplant browse, growth and survival
#   data; the animal / empty / human tags (other animals are not identified); image file names and times.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "kirkland_2026_scotland_deer_occ"
SCRIPT <- "data/kirkland_2026_scotland_deer_occ.R"
dir <- download_dryad("10.5061/dryad.59zw3r2q2", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(dir, "version"), "480519"),
          length(list.files(dir)) == 10L)

# ---- deployments ----------------------------------------------------------------------------------
dep <- fread(file.path(dir, "CamTrap_Data_Deployment.csv"))
stopifnot(identical(names(dep), c("site", "deploymentstart", "deploymentend")), nrow(dep) == 12L, !anyDuplicated(dep$site),
          setequal(dep$site, paste0("site", 1:12)))
pt <- function(z) as.POSIXct(z, format = "%d/%m/%Y %H:%M", tz = "UTC")
dep[, `:=`(t0 = pt(deploymentstart), t1 = pt(deploymentend))]
stopifnot(!anyNA(dep$t0), !anyNA(dep$t1), all(dep$t1 > dep$t0))

# ---- images ---------------------------------------------------------------------------------------
img <- fread(file.path(dir, "CamTrap_Data_Image.csv"), colClasses = "character")
stopifnot(identical(names(img), c("site", "file", "datetime", "reddeercount", "roedeercount", "sikadeercount", "unknowndeercount",
                                  "animal", "empty", "human", "error")), nrow(img) == 31227L, setequal(img$site, dep$site))
CNT <- c(CEREL = "reddeercount", CERNI = "sikadeercount", CAPCA = "roedeercount", CERSP = "unknowndeercount")
for (v in CNT) { stopifnot(all(grepl("^[0-9]+$", img[[v]]))); set(img, j = v, value = as.integer(img[[v]])) }
for (v in c("animal", "empty", "human", "error")) { stopifnot(all(img[[v]] %in% c("TRUE", "FALSE"))); set(img, j = v, value = img[[v]] == "TRUE") }
img[, t := as.POSIXct(trimws(datetime), format = "%Y-%m-%d %H:%M:%S", tz = "UTC")]
stopifnot(!anyNA(img$t), identical(unname(sapply(CNT, function(v) sum(img[[v]] > 0))), c(4389L, 1447L, 486L, 49L)),
          sum(img$error) == 3094L)
img[, date := as.IDate(t)]
fl <- merge(img[, .(first = min(t), last = max(t)), by = site], dep, by = "site")
# start and end are the first and last image to the minute, except site8's start (two days before its first image)
stopifnot(fl[site != "site8", all(format(first, "%Y-%m-%d %H:%M") == format(t0, "%Y-%m-%d %H:%M"))],
          fl[, all(format(last, "%Y-%m-%d %H:%M") == format(t1, "%Y-%m-%d %H:%M"))],
          fl[site == "site8", format(t0) == "2023-07-23 15:19:00" & format(first) == "2023-07-25 15:19:01"])

# the authors' rules, to reproduce the paper's numbers: Cervus pooled, error tag fixed, site7 out, site8 from 23 July
img[, cervus := reddeercount + sikadeercount + unknowndeercount]
img[, bad := error & !(cervus > 0) & !human & !empty]
sd <- img[, .(bad = any(bad), cervus = any(cervus > 0)), by = .(site, date)]
auth <- merge(dep[site != "site7", .(date = seq(as.IDate(t0), as.IDate(t1), by = "day")), by = site], sd, by = c("site", "date"), all.x = TRUE)
auth[is.na(bad), `:=`(bad = FALSE, cervus = FALSE)]
stopifnot(auth[bad == FALSE, .N] == 658L, auth[bad == FALSE & cervus == TRUE, .N] == 135L,
          auth[bad == FALSE & cervus == TRUE, uniqueN(site)] == 10L)       # paper: 658 sampling days, 135 detections, 10 of 11 sites
stopifnot(sd[bad == TRUE, .N] == 14L, sd[bad == TRUE, all(site == "site6")],
          sd[bad == TRUE, !any(cervus)], img[date %in% sd[bad == TRUE]$date & site == "site6", sum(roedeercount)] == 0L)

# ---- site-days ------------------------------------------------------------------------------------
dep[site == "site8", t0 := fl[site == "site8"]$first]                       # the image is believed over the table
days <- dep[, .(date = seq(as.IDate(t0), as.IDate(t1), by = "day"), t0, t1), by = .(unit = site)]
days[, occasion := seq_len(.N), by = unit]
days[, obs_camera_hours := round(as.numeric(difftime(pmin(t1, as.POSIXct(paste(date + 1L, "00:00:00"), tz = "UTC")),
                                                     pmax(t0, as.POSIXct(paste(date, "00:00:00"), tz = "UTC")), units = "hours")), 2)]
stopifnot(nrow(days) == 658L + 14L + 62L - 2L, all(days$obs_camera_hours > 0 & days$obs_camera_hours <= 24),
          days[, sum(obs_camera_hours < 24), by = unit][, all(V1 == 2L)])
days <- days[!sd[bad == TRUE, .(unit = site, date)], on = c("unit", "date")]
stopifnot(nrow(days) == 718L, nrow(img[!days, on = c(site = "unit", "date")][!(site == "site6" & date %in% sd[bad == TRUE]$date)]) == 0L)
tot <- img[, .(obs_images_total = .N), by = .(unit = site, date)]
long <- rbindlist(lapply(names(CNT), function(tx) {
  v <- CNT[[tx]]
  a <- img[, .(y = as.integer(any(get(v) > 0)), obs_n_images = sum(get(v) > 0), obs_max_count = max(get(v))), by = .(unit = site, date)]
  x <- merge(days[, .(unit, date, occasion, obs_camera_hours)], a, by = c("unit", "date"), all.x = TRUE)
  x[is.na(y), `:=`(y = 0L, obs_n_images = 0L, obs_max_count = 0L)]
  x[, taxon := tx][] }))
long <- merge(long, tot, by = c("unit", "date"), all.x = TRUE)
long[is.na(obs_images_total), obs_images_total := 0L]
long[, obs_date_doy := yday(date)]

# ---- site covariates ------------------------------------------------------------------------------
sc <- fread(file.path(dir, "SiteCovariate_Data.csv"))
stopifnot(identical(names(sc), c("site", "canopy.prop", "grassland0.5km.prop", "grassland2km.prop", "grassland5km.prop", "site.veg.cover",
                                 "road.dist", "elev", "slope", "cull.2020", "cull.2021", "cull.2022", "cull.2023", "cull.2024", "size")),
          nrow(sc) == 17L, !anyDuplicated(sc$site), all(dep$site %in% sc$site),
          setequal(setdiff(sc$site, dep$site), c("site1H", "site4H", "site13", "site14", "site15")),
          sc[!site %in% dep$site, all(is.na(size) & is.na(cull.2024))], sc[site %in% dep$site, !anyNA(size)])
frame <- sc[, .(unit = site, unit_canopy_pct = canopy.prop, unit_grassland_500m_prop = grassland0.5km.prop,
                unit_grassland_2km_prop = grassland2km.prop, unit_grassland_5km_prop = grassland5km.prop,
                unit_veg_cover_pct = site.veg.cover, unit_road_dist_m = road.dist, unit_elev_m = elev, unit_slope_deg = slope,
                unit_cull_2020 = cull.2020, unit_cull_2021 = cull.2021, unit_cull_2022 = cull.2022, unit_cull_2023 = cull.2023,
                unit_cull_2024 = cull.2024, unit_property_km2 = size)]
long <- merge(long, frame, by = "unit")
long[, date := format(date)]
long <- order_eco(long[, c("unit", "taxon", "y", "occasion", "date", names(frame)[-1], "obs_camera_hours", "obs_date_doy",
                           "obs_n_images", "obs_max_count", "obs_images_total"), with = FALSE])
stopifnot(nrow(long) == 718L * 4L, all(long$y %in% 0:1), !anyNA(long[, .(unit, taxon, y, occasion, date, obs_camera_hours, obs_n_images)]),
          long[taxon == "CEREL" & y == 1L, uniqueN(unit)] == 8L, long[taxon == "CERNI" & y == 1L, uniqueN(unit)] == 6L,
          long[unit == "site7" & taxon != "CAPCA", all(y == 0L)], long[unit == "site10", all(y == 0L)],
          isTRUE(all.equal(setkey(unique(long[, names(frame), with = FALSE]), unit), setkey(frame[unit %in% dep$site], unit), check.attributes = FALSE)))

taxa <- make_taxa(c("CEREL", "CERNI", "CAPCA", "CERSP"),
                  c("Cervus elaphus", "Cervus nippon", "Capreolus capreolus", "Cervus"),
                  vernacularName = c("Red deer", "Sika deer", "Roe deer", "Unidentified Cervus deer"),
                  taxonRank = c("species", "species", "species", "genus"), allow_higher = "CERSP",
                  taxonRemarks = c(NA, "Introduced in Scotland.", NA, "The source's unknowndeercount: unidentifiable Cervus spp. (red or sika deer)."))
taxa[, taxon_iucnCategory := c(iucn_category(taxonID[1:3], scientificName[1:3]), NA)]
stopifnot(identical(taxa$taxon_iucnCategory[1:3], c("LC", "LC", "LC")))

dataset <- list(
  title = "Camera-trap detections of red, sika and roe deer by day at 12 upland birchwood sites, Scotland, May to October 2023",
  creator = "Kirkland, Hannah; Brice, Elaine; Blossey, Bernd",
  pubDate = "2026", doi = "10.5061/dryad.59zw3r2q2", sourceURL = "https://doi.org/10.5061/dryad.59zw3r2q2",
  citation = "Kirkland, H., Brice, E., & Blossey, B. (2026). Data from: Monarch or menace of the glen? Gauging deer browse pressure in upland birchwoods [Dataset]. Dryad. https://doi.org/10.5061/dryad.59zw3r2q2",
  paperDOI = "10.1002/ece3.74749",
  abstract = "One trail camera at each of 12 upland birchwood sites in Scotland where woody seedlings were transplanted in spring 2023 to gauge deer browse pressure. Cameras ran for about two months from planting (one from late July to October), and every image was tagged with the number of red, sika, roe and unidentified Cervus deer. This table gives, for each site and day, whether each was photographed. The authors pooled the Cervus records into a daily detection history and fitted a Royle-Nichols model to estimate site-level deer abundance, which they related to browsing of the transplants.",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  samplingProtocol = "One infrared-triggered trail camera per site, on a tree about 70 cm above ground near the centre of the transplant plot, three photos per trigger; every image tagged with counts of red, sika, roe and unidentified Cervus deer; a taxon is detected on a site-day when any image of that calendar day shows it. Days on which the camera was non-functional (images tagged as errors) are excluded.",
  samplingProtocolCode = "camera_trap", occasionLength = "1 day", effortColumn = "obs_camera_hours",
  surveyEvidence = "effort_table",
  surveyEvidenceNote = "A site-day is surveyed when it lies between the installation and retrieval dates of the source's deployment table and is not a non-functional day under the authors' rule (an image tagged error that shows no Cervus, no person and is not tagged empty): 14 days at site6. Deployment times equal the first and last image to the minute; for site8 the table's start (23 July 2023) is two days before the first image (25 July, same minute of the day) and the image is believed, so 23 and 24 July are not shipped. Site-days with no image are kept as surveyed.",
  responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "One deployment of 53 to 78 days per site; the authors fit a Royle-Nichols model across the days.",
  occasionKind = "time", taxonInclusion = "target",
  geographicCoverage = "Twelve upland birchwood sites across Scotland, United Kingdom (sites are de-identified in the deposit; no coordinates)",
  temporalCoverage = "2023-05/2023-10",
  covariateNote = "unit_canopy_pct: canopy cover (%) from upward photographs. unit_grassland_500m_prop, _2km_prop, _5km_prop: proportion of grassland within that radius (Scotland Habitat and Land Cover Map 2022). unit_veg_cover_pct: vegetation cover within 1 m of the transplants, averaged over plants. unit_road_dist_m: distance to the nearest paved road. unit_elev_m, unit_slope_deg: Copernicus DEM. unit_cull_2020 ... unit_cull_2024: deer culled on the property in the year to April of that year (empty where there is no cull record). unit_property_km2: property size. obs_camera_hours: hours of the day the camera was deployed (part days at installation and retrieval). obs_date_doy: day of year (the authors' detection covariate). obs_n_images: images of that site-day showing the taxon. obs_max_count: the most individuals of the taxon in one image that day. obs_images_total: all images of the site-day, whatever they show.",
  notShipped = list(
    abundance_estimates = "CamTrap_Data_Abundance.csv: site-level abundance estimates from the authors' Royle-Nichols model (model output).",
    non_functional_days = "14 site-days at site6 on which the camera was non-functional (the authors' rule); the camera is shared by all taxa, so they have no rows.",
    site8_first_days = "23 and 24 July 2023 at site8: inside the deployment table's dates but before the camera's first image, which matches the table's start time two days later.",
    transplant_data = "Woody_Data.csv and Herb_Data.csv: survival, growth and browsing of planted seedlings (an experiment, not a detection survey).",
    image_tags = "The animal, empty and human tags, image file names and image times; other animals are not identified."),
  notes = "The authors modelled the three Cervus columns pooled, left roe deer out, and dropped site7, where Cervus is reported absent; all 12 camera sites and four taxa are shipped here, and the script reproduces the paper's 658 sampling days and 135 Cervus detections under the authors' rules. The authors' code also marks one more site-day (a site code 'BU' on 2023-06-15) as non-functional, but the deposited site names are replaced by numbers, so that line matches nothing and the day is kept. Site8's camera ran from late July to October (the paper says one camera was moved because its view was obstructed). No Cervus was photographed at site7 or site10. __units holds the source's 17 sites, five of them with no camera (site1H, site4H, site13, site14, site15).")

ds <- write_table(long, TABLE, dataset, taxa = taxa, units = frame, script = SCRIPT)
stage_dict_row(TABLE,
  description = "Daily camera-trap detection of red, sika, roe and unidentified Cervus deer at 12 upland birchwood sites in Scotland, 2023, from an image table and a deployment table, with site and deer-cull covariates.",
  url = "https://doi.org/10.5061/dryad.59zw3r2q2",
  reference = "Kirkland, H., Brice, E., & Blossey, B. (2026). Monarch or menace of the glen? Gauging deer browse pressure in upland birchwoods. Ecology and Evolution, 16(12), e74749.",
  doi_paper = "10.1002/ece3.74749", doi_data = "10.5061/dryad.59zw3r2q2",
  original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Dryad version zip; camera files only (transplant experiment not shipped); 14 non-functional days and two pre-image days dropped; abundance estimates not shipped.",
  source_via = "Dryad (version zip)")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Community occupancy (multi-species, single season; source used Royle-Nichols on pooled Cervus)",
  sampling_protocol = "camera_trap", design = "Single-season (53-78 daily occasions per site)",
  realm = "Terrestrial", country = "GBR", coordinates = "None in source",
  notes = "Deer at 12 de-identified sites; below the 30-unit sample floor.")
