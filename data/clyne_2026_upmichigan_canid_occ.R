#!/usr/bin/env Rscript
# Table:  clyne_2026_upmichigan_canid_occ
# Source: Dryad doi:10.5061/dryad.v9s4mw7bt, licence as shown on the Dryad page: CC0 1.0 (the deposited
#         README states no other licence). Version 480769 (Dryad version 5), published 2026-12-17.
#   Clyne, A., Petroelje, T., Belant, J., Nelson, J. M., & Lafferty, D. (2026). Data from: Intraguild
#   interference among canids: Wolves, coyotes, and red foxes as potential competitors of the gray fox
#   [Dataset]. Dryad. https://doi.org/10.5061/dryad.v9s4mw7bt
# Paper:  none linked yet (Dryad lists only the code: https://github.com/anthonyclyne/UP_canid_cooccurrence,
#         archived as doi:10.5281/zenodo.25254139). The design below is from the deposited README, the
#         deposit's sampling_frame_summary.txt and the code's scripts/01_build_pao_objects.R.
# Data:   README.md and UP_canid_cooccurrence_Data.zip (424 MB), which holds
#   data/derived/pao/<pair>_OctJun_Monthly.pao (6 files): RPresence 'pao' objects saved with save() as
#     `pao_object`, one per ordered species pair (GF_Coyote, GF_RF, GF_Wolf, RF_Coyote, RF_GF, RF_Wolf;
#     species A = the first-named dominant species of the README's table, B = the focal fox). det.data is
#     843 hexagonal grid cells (unitnames = GRID_ID) x 9 monthly occasions (2023_10 ... 2024_06), coded
#     0 neither, 1 A only, 2 B only, 3 both; no NA. unitcov = the four grid covariates standardised;
#     survcov = month dummies.
#   data/raw/covariates/grid_covariates_2024.csv: GRID_ID x Year (2018-2024; 11,551 cells in 2024) with
#     road_density_km_per_km2 and the proportions Conifer, Developed, Hardwood, in original units.
#   data/raw/spatial/unit_a_tessellation/UnitATess.*: the hexagon tessellation (6,555 polygons, GRID_ID;
#     the .prj declares WGS 84 / UTM zone 12N, EPSG:32612, and the coordinates are consistent with it).
#   data/derived/overlap/overlap_input_octjun_30min.rds: 29,990 "independent" events (one per species x
#     cell x 30 minutes) with local timestamps and deployment_id, clipped at 2024-06-20 15:51 local.
#   output/: model selection tables, overlap statistics, figures and a 612 MB .RData of fitted models.
#   The original detection and deployment records are not deposited ("not publicly distributed because
#   they contain sensitive information").
# Mapping: unit = hexagonal grid cell (GRID_ID); occasion = month (1 = October 2023 ... 9 = June 2024,
#   months binned in UTC by the authors' script), obs_month the month label; taxon = the four canids;
#   y = 1 when the species was photographed in the cell in that month. Each species' 0/1 history is
#   decoded from the two-species codes (A: code 1 or 3; B: code 2 or 3) and is identical in every pao
#   file that holds the species (asserted, three files per species). unit_ covariates are the 2024 row
#   of grid_covariates_2024.csv in original units; they reproduce the pao objects' standardised unitcov
#   exactly (asserted).
#   surveyEvidence = deposited_matrix: the matrices are complete (no NA) and the README says "zero
#   represents nondetection during a sampled occasion". The authors' script keeps only deployments marked
#   "Camera Functioning" whose start_date <= 2023-10-01 and end_date >= 2024-06-30 in the (undeposited)
#   deployment table, so every one of the 843 cells had at least one camera running through all nine
#   months (874 deployments x 274 nights = 239,476 camera nights; 31 cells have two cameras, the deposit
#   does not say which).
# Coordinates: E7 (a): the source says the original detection and deployment records are withheld because
#   they contain sensitive information, and publishes only the hexagon a camera is in. Hexagons are about
#   3.4 km across, finer than 0.1 degree, so the hexagon centre (centre of the polygon's bounding box) is
#   snapped to the centre of its 10 km cell of the source's grid (E7 scope 1), uncertainty 7,071 m. The
#   statement covers all records, so all four taxa are covered and there is no _exact sibling. The
#   deposit says nothing about land ownership.
# __units: the whole sampling frame, the 6,555 hexagons of the tessellation, since the source gives the
#   unsurveyed cells geometry and covariates (E6, #219); 331 of them have no 2024 covariate row. The
#   5,327 covariate cells outside the tessellation are not part of this survey's frame.
# Not shipped: the two-species codes (a recode of the four histories), the standardised covariates,
#   covariate rows for 2018-2023 (the authors use 2024), the hexagon polygons, the diel event file
#   (its months are local-time and clipped at 20 June, so its events do not line up with the UTC month
#   bins: 184 cell-months have y = 1 and no event, 47 have an event and y = 0), and every model output.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "clyne_2026_upmichigan_canid_occ"
SCRIPT <- "data/clyne_2026_upmichigan_canid_occ.R"

# ---- download (the Dryad version holds README.md and one zip) -------------------------------------
ddir <- download_dryad("10.5061/dryad.v9s4mw7bt", TABLE)
stopifnot(identical(attr(ddir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(ddir, "version"), "480769"))
readme <- file.path(ddir, "README.md"); zip <- file.path(ddir, "UP_canid_cooccurrence_Data.zip")
stopifnot(file.size(zip) == 424220445)
rm_txt <- paste(readLines(readme, warn = FALSE), collapse = " ")
stopifnot(grepl("are not publicly distributed because they contain sensitive information", rm_txt, fixed = TRUE),
          grepl("In detection histories, zero represents nondetection during a sampled occasion", rm_txt, fixed = TRUE),
          !grepl("private|landowner", rm_txt, ignore.case = TRUE))
dir <- file.path(dirname(zip), "UP_canid_cooccurrence_Data")
zl <- unzip(zip, list = TRUE)$Name
want <- zl[grepl("/data/derived/pao/.+\\.pao$|/data/raw/covariates/.+\\.csv$|/data/raw/spatial/.+\\.(shp|dbf|prj)$|/output/results/overlap/sampling_frame_summary\\.txt$", zl)]
stopifnot(length(want) == 11L)
if (!all(file.exists(file.path(dirname(zip), want)))) unzip(zip, files = want, exdir = dirname(zip))

# ---- detection histories -------------------------------------------------------------------------
PAIRS <- list(GF_Coyote = c("CANLAT", "UROCIN"), GF_RF = c("VULVUL", "UROCIN"), GF_Wolf = c("CANLUP", "UROCIN"),
              RF_Coyote = c("CANLAT", "VULVUL"), RF_GF = c("UROCIN", "VULVUL"), RF_Wolf = c("CANLUP", "VULVUL"))
MON <- c("2023_10", "2023_11", "2023_12", "2024_01", "2024_02", "2024_03", "2024_04", "2024_05", "2024_06")
pao <- lapply(names(PAIRS), function(n) {
  e <- new.env(); load(file.path(dir, "data/derived/pao", paste0(n, "_OctJun_Monthly.pao")), envir = e)
  stopifnot(identical(ls(e), "pao_object")); unclass(get("pao_object", e)) })
names(pao) <- names(PAIRS)
units <- pao[[1]]$unitnames
stopifnot(length(units) == 843L, !anyDuplicated(units), all(grepl("^[A-Z]{2}-[0-9]+$", units)))
for (p in pao) stopifnot(identical(p$unitnames, units), identical(names(p$det.data), MON), p$nunits == 843L, p$nsurveys == 9L,
                         p$nseasons == 1, !anyNA(p$det.data), all(as.matrix(p$det.data) %in% 0:3))
dec <- function(n, pos) { M <- as.matrix(pao[[n]]$det.data); 1L * (M %in% if (pos == 1L) c(1L, 3L) else c(2L, 3L)) }
Y <- list()
for (n in names(PAIRS)) for (pos in 1:2) {
  tx <- PAIRS[[n]][pos]; y <- dec(n, pos)
  if (is.null(Y[[tx]])) Y[[tx]] <- y else stopifnot(identical(Y[[tx]], y))   # each species: the same history in all 3 files
}
stopifnot(setequal(names(Y), c("CANLAT", "CANLUP", "VULVUL", "UROCIN")),
          identical(unname(sapply(Y[c("CANLAT", "CANLUP", "VULVUL", "UROCIN")], sum)), c(3899L, 3851L, 2349L, 23L)))
long <- rbindlist(lapply(names(Y), function(tx)
  data.table(unit = rep(units, 9), taxon = tx, occasion = rep(1:9, each = 843), y = Y[[tx]],
             obs_month = rep(sub("_", "-", MON), each = 843))))
# the paper's abstract: gray foxes detected at 20 sites
stopifnot(long[taxon == "UROCIN" & y == 1, uniqueN(unit)] == 20L)
sf <- readLines(file.path(dir, "output/results/overlap/sampling_frame_summary.txt"))
stopifnot(any(sf == "Continuous deployments: 874"), any(sf == "Sites (GRID_ID): 843"), any(sf == "Nights per camera: 274"),
          any(sf == "Cells with >1 camera: 31"))

# ---- covariates and the grid frame ----------------------------------------------------------------
cv <- fread(file.path(dir, "data/raw/covariates/grid_covariates_2024.csv"))
stopifnot(identical(names(cv), c("GRID_ID", "Year", "road_density_km_per_km2", "Conifer", "Developed", "Hardwood")), !anyNA(cv))
c24 <- cv[Year == 2024]
stopifnot(nrow(c24) == 11551L, !anyDuplicated(c24$GRID_ID), all(units %in% c24$GRID_ID))
m <- c24[match(units, GRID_ID)]
stopifnot(max(abs(scale(as.matrix(m[, 3:6])) - as.matrix(pao[[1]]$unitcov[, names(m)[3:6]]))) < 1e-9)

# hexagon centres from the shapefile (ESRI polygon records; centre of each record's bounding box)
shp_dir <- file.path(dir, "data/raw/spatial/unit_a_tessellation")
stopifnot(grepl('^PROJCS\\["WGS_1984_UTM_Zone_12N"', readLines(file.path(shp_dir, "UnitATess.prj"), warn = FALSE)[1]))
con <- file(file.path(shp_dir, "UnitATess.shp"), "rb"); raw <- readBin(con, "raw", file.size(file.path(shp_dir, "UnitATess.shp"))); close(con)
stopifnot(readBin(raw[33:36], "integer", size = 4, endian = "little") == 5L)      # polygons
pos <- 101L; bb <- list()
while (pos < length(raw)) {
  len <- readBin(raw[(pos + 4):(pos + 7)], "integer", size = 4, endian = "big")    # content length in 16-bit words
  stopifnot(readBin(raw[(pos + 8):(pos + 11)], "integer", size = 4, endian = "little") == 5L)
  bb[[length(bb) + 1L]] <- readBin(raw[(pos + 12):(pos + 43)], "double", n = 4, size = 8, endian = "little")
  pos <- pos + 8L + 2L * len
}
bb <- do.call(rbind, bb)
dbf <- as.data.table(foreign::read.dbf(file.path(shp_dir, "UnitATess.dbf"), as.is = TRUE))
stopifnot(nrow(bb) == 6555L, nrow(dbf) == 6555L, identical(names(dbf), "GRID_ID"), !anyDuplicated(dbf$GRID_ID),
          all(units %in% dbf$GRID_ID), sum(dbf$GRID_ID %in% c24$GRID_ID) == 6224L,
          all(bb[, 3] - bb[, 1] < 3400), all(bb[, 4] - bb[, 2] < 3500),        # no polygon wider than a hexagon (m)
          all(bb[, 1] > 2e6 & bb[, 3] < 2.7e6 & bb[, 2] > 5.2e6 & bb[, 4] < 5.6e6))
hex <- data.table(unit = dbf$GRID_ID, cx = (bb[, 1] + bb[, 3]) / 2, cy = (bb[, 2] + bb[, 4]) / 2)
hex[, `:=`(unit_x = floor(cx / 10000) * 10000 + 5000, unit_y = floor(cy / 10000) * 10000 + 5000,
           unit_coordinateUncertaintyInMeters = 7071L)]
frame <- merge(c24[, .(unit = GRID_ID, unit_road_density_km_per_km2 = road_density_km_per_km2, unit_conifer = Conifer,
                       unit_developed = Developed, unit_hardwood = Hardwood)],
               hex[, .(unit, unit_x, unit_y, unit_coordinateUncertaintyInMeters)], by = "unit", all.y = TRUE)
setcolorder(frame, c("unit", "unit_x", "unit_y", "unit_coordinateUncertaintyInMeters"))
stopifnot(nrow(frame) == 6555L, !anyNA(frame$unit_x), sum(is.na(frame$unit_hardwood)) == 331L, sum(!frame$unit %in% units) == 5712L)

long <- order_eco(merge(long, frame, by = "unit"))
stopifnot(nrow(long) == 843L * 9L * 4L, !anyNA(long), uniqueN(long[, .(unit_x, unit_y)]) < 843L,
          isTRUE(all.equal(setkey(unique(long[, names(frame), with = FALSE]), unit), setkey(frame[unit %in% units], unit), check.attributes = FALSE)))   # __units equals the core on surveyed units

taxa <- make_taxa(c("CANLUP", "CANLAT", "VULVUL", "UROCIN"),
                  c("Canis lupus", "Canis latrans", "Vulpes vulpes", "Urocyon cinereoargenteus"),
                  vernacularName = c("Gray wolf", "Coyote", "Red fox", "Gray fox"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(all(taxa$taxon_iucnCategory == "LC"))

dataset <- list(
  title = "Monthly camera-trap detections of gray wolf, coyote, red fox and gray fox in 843 hexagonal grid cells, Upper Peninsula of Michigan, USA, October 2023 to June 2024",
  creator = "Clyne, Anthony; Petroelje, Tyler; Belant, Jerrold; Nelson, J. Matthew; Lafferty, Diana",
  pubDate = "2026", doi = "10.5061/dryad.v9s4mw7bt", sourceURL = "https://doi.org/10.5061/dryad.v9s4mw7bt",
  citation = "Clyne, A., Petroelje, T., Belant, J., Nelson, J. M., & Lafferty, D. (2026). Data from: Intraguild interference among canids: Wolves, coyotes, and red foxes as potential competitors of the gray fox [Dataset]. Dryad. https://doi.org/10.5061/dryad.v9s4mw7bt",
  abstract = "Camera traps that ran without interruption from October 2023 through June 2024 across Michigan's Upper Peninsula, aggregated to a hexagonal grid: for each of 843 grid cells and nine months, whether gray wolf, coyote, red fox and gray fox were photographed. The authors fitted two-species single-season co-occurrence models for pairs involving the two foxes and estimated diel activity overlap; gray foxes were detected in only 20 cells. Road density and the proportions of conifer, hardwood and developed land cover are given for each cell.",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  samplingProtocol = "Motion-triggered camera traps of a regional camera survey, one or two per hexagonal grid cell (874 cameras in 843 cells), kept only if the deployment record showed the camera functioning from before 1 October 2023 until after 30 June 2024 (274 nights each); a species is detected in a cell-month when any camera in the cell photographed it in that calendar month (UTC).",
  samplingProtocolCode = "camera_trap", surveyEvidence = "deposited_matrix",
  responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "The authors treat October to June as one closure window and read occupancy as site use; nine months is a long season for wide-ranging canids.",
  occasionKind = "time", taxonInclusion = "target",
  geographicCoverage = "Upper Peninsula of Michigan, USA",
  temporalCoverage = "2023-10/2024-06",
  crs = "EPSG:32612 (WGS 84 / UTM zone 12N, as the source shapefile's .prj declares)",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon",
    method = "E7 (a): the source README says 'Original camera-trap detection and deployment records are not publicly distributed because they contain sensitive information' and publishes only the hexagonal grid cell (about 3.4 km across) of each camera. The cell centre (centre of the polygon's bounding box in the source shapefile, WGS 84 / UTM zone 12N) is snapped to the centre of its 10 km cell of that grid (floor(x / 10000) * 10000 + 5000; unit_coordinateUncertaintyInMeters 7071; E7 scope 1). The statement covers all records, so all four taxa are coarsened and there is no _exact sibling. All four are IUCN Least Concern. The deposit makes no statement about land ownership."),
  covariateNote = "unit_road_density_km_per_km2, unit_conifer, unit_developed, unit_hardwood: the 2024 row of the source's grid covariates, in original units (km of road per km2; proportions of the cell); the authors standardised them for modelling. obs_month: the calendar month of the occasion (YYYY-MM).",
  notShipped = list(
    two_species_codes = "The 0-3 two-species codes of the six pao objects: a recode of the four single-species histories shipped here (each species' history is identical in the three files that hold it).",
    standardised_covariates = "The pao objects' standardised covariates and month dummies; the raw 2024 covariates are shipped. Covariate rows for 2018-2023 are not used by the authors.",
    diel_events = "overlap_input_octjun_30min.rds: 29,990 events thinned to one per species x cell x 30 minutes, with local timestamps, clipped at 2024-06-20 15:51. Not attached as a count because its months are local-time and the occupancy months are UTC, so 184 cell-months have a detection and no event and 47 the reverse.",
    polygons = "The hexagon polygons (UnitATess shapefile); only the coarsened centres are shipped.",
    model_outputs = "Model selection tables, fitted model objects, overlap estimates and figures.",
    raw_records = "The detection and deployment records are not in the deposit (withheld by the authors as sensitive)."),
  notes = "The survey set is the authors' filter on a deployment table that is not deposited: a cell is in the table only if a camera there functioned through the whole window. 31 cells had two cameras; the deposit does not say which, so effort per cell is not shipped. __units holds the whole sampling frame, the 6,555 hexagons of the source's tessellation, with coarsened centres and the 2024 covariates (missing for 331 unsurveyed cells); 5,712 of them have no rows here.")

ds <- write_table(long, TABLE, dataset, taxa = taxa, units = frame, script = SCRIPT)
stage_dict_row(TABLE,
  description = "Monthly camera-trap detection of gray wolf, coyote, red fox and gray fox in 843 hexagonal grid cells of Michigan's Upper Peninsula, October 2023 to June 2024, with land-cover and road-density covariates.",
  url = "https://doi.org/10.5061/dryad.v9s4mw7bt",
  reference = "Clyne, A., Petroelje, T., Belant, J., Nelson, J. M., & Lafferty, D. (2026). Data from: Intraguild interference among canids: Wolves, coyotes, and red foxes as potential competitors of the gray fox [Dataset]. Dryad.",
  doi_paper = "", doi_data = "10.5061/dryad.v9s4mw7bt",
  original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Dryad version zip (README and one 424 MB zip inside); four single-species histories decoded from six two-species RPresence pao objects; cell centres coarsened to 10 km (source withholds camera records as sensitive); no paper linked yet.",
  source_via = "Dryad (version zip)")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Community occupancy (multi-species, single season; two-species co-occurrence)",
  sampling_protocol = "camera_trap", design = "Single-season (9 monthly occasions)",
  realm = "Terrestrial", country = "USA", coordinates = "Coarsened (10 km UTM cell)",
  notes = "Canid guild; hexagonal grid cells as units; source withholds camera locations as sensitive.")
