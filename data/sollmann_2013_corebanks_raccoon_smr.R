#!/usr/bin/env Rscript
# Table:  sollmann_2013_corebanks_raccoon_smr
# Never resighted: 86 of the 104 marked raccoons were never identified in a photo. They keep their rows (every y = 0) under
#   the E4.4 mark-resight exception (#141): markResight = TRUE and unit_mark_applied = 1 (all were tagged).
# Source: figshare, doi:10.6084/m9.figshare.3555381.v1 (Ecological Archives E094-046-S1), licence CC0 as in the figshare record.
#   Sollmann, R., Gardner, B., Parsons, A. W., Stocking, J. J., McClintock, B. T., Simons, T. R., Pollock, K. H. & O'Connell, A. F.
#   Supplement 1. R code and data to run spatial mark-resight model for raccoon camera trap and telemetry data.
# Paper:  Sollmann et al. 2013. A spatial mark-resight model augmented with telemetry data. Ecology 94:553-559.
#         doi:10.1890/12-1256.1. Only the abstract was read; design from the supplement's file description.
# Data:   Raccoon_data.R, a dput() of one list, read as text and parsed; evaluated only after asserting it calls nothing but
#         structure(), c() and list(). Slots used: n (20 traps x 6 sampling periods, "unmarked photo-counts"), yknown (104 marked
#         raccoons x 20 x 6, counts of identified photos), X (trap UTM, km), Eff (days each camera worked in each period, scaled:
#         x 7 gives whole days), collar, mi and mall (per period: identified, and all, photos of marked animals).
# Mapping (spatial mark-resight, E9; responseType count, unitKind individual): unit = marked raccoon R001..R104 (row of
#   yknown) or the reserved 'unmarked'; trap = camera T01..T20 (row of X); occasion = the six sampling periods; no period column.
#   Every camera worked in every period (Eff > 0, asserted), so every unit has a row at every trap x occasion.
#   obs_effort_days = Eff x 7 (13, 8, 19, 7, 29, 43 days, the same at all cameras). surveyEvidence = effort_table.
#   Photos of marked raccoons that could not be told apart (49 = sum(mall - mi)) are given per period only, with no camera, so
#   they cannot fill a 'marked_unidentified' unit (a row per trap x occasion); the counts are in `notes`.
#   Coordinates: x, y in metres (source km x 1000). The source says UTM without zone or datum; zone 18N is inferred from the
#   place (South Core Banks) and WGS84 assumed. Raccoon is IUCN LC: positions as published.
#   Dates are not in the deposit. temporalCoverage 2007/2008 is from a search summary of an NCSU thesis on the raccoons of
#   South Core Banks (thesis not opened): not verified.
# Not shipped: telemetry locations of 38 collared raccoons (E9: telemetry out of scope); augmentation size; island outline; code.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "sollmann_2013_corebanks_raccoon_smr"
f <- download_cached("https://ndownloader.figshare.com/files/5624811", TABLE, filename = "Raccoon_data.R")
e <- parse(text = gsub("\r", "", readChar(f, file.size(f), useBytes = TRUE)), keep.source = FALSE)
calls <- function(z) if (is.call(z)) c(as.character(z[[1]]), unlist(lapply(as.list(z)[-1], calls))) else NULL
stopifnot(length(e) == 1L, is.call(e[[1]]), all(calls(e[[1]]) %in% c("structure", "c", "list")))
d <- eval(e[[1]], envir = list2env(list(), parent = baseenv()))
n <- unname(as.matrix(d$n)); yk <- unname(d$yknown); X <- unname(as.matrix(d$X))
eff <- d$Eff[1, , ] * 7
collar <- as.character(d$collar) == "TRUE"
stopifnot(identical(dim(n), c(20L, 6L)), identical(dim(yk), c(104L, 20L, 6L)), identical(dim(X), c(20L, 2L)), !anyNA(n), !anyNA(yk),
          sum(n) == 117, sum(yk) == 33, all(apply(yk, 3, sum) == d$mi), all(d$mall >= d$mi), sum(d$mall - d$mi) == 49,
          all(abs(eff - round(eff)) < 1e-6), all(eff > 0), all(apply(d$Eff, c(2, 3), function(v) length(unique(v))) == 1L),
          all(t(round(eff)) == c(13, 8, 19, 7, 29, 43)), sum(collar) == 38L, max(which(collar)) <= 104L, length(d$locs) == 38L)
grid <- function(y, unit) data.table(unit = unit, trap = sprintf("T%02d", rep(1:20, 6)), occasion = rep(1:6, each = 20),
                                     y = as.integer(y), obs_effort_days = as.integer(round(eff)))
long <- rbind(rbindlist(lapply(1:104, function(i) grid(yk[i, , ], sprintf("R%03d", i)))), grid(n, "unmarked"))
long[, taxon := "PROLOT"]
long <- order_eco(long[, .(unit, taxon, trap, occasion, y, obs_effort_days)])
stopifnot(nrow(long) == 105L * 120L, sum(long$y) == 150L)
never <- long[unit != "unmarked", .(n = sum(y)), by = unit][n == 0L, unit]
seen <- setdiff(sprintf("R%03d", 1:104), never)
stopifnot(length(never) == 86L)
units <- data.table(unit = c(sprintf("R%03d", 1:104), "unmarked"), unit_reserved = rep(0:1, c(104, 1)), unit_mark_applied = rep(1:0, c(104, 1)),
                    unit_radio_collar = c(as.integer(collar[1:104]), NA),
                    unit_mark = c(ifelse(collar[1:104], "tag and radio collar", "tag"), "reserved: photos of unmarked raccoons"))
traps <- data.table(trap = sprintf("T%02d", 1:20), x = round(X[, 1] * 1000), y = round(X[, 2] * 1000))
taxa <- make_taxa("PROLOT", "Procyon lotor", vernacularName = "Raccoon")
stopifnot(identical(iucn_category(taxa$taxonID, taxa$scientificName), "LC"))
taxa[, taxon_iucnCategory := "LC"]
unid <- paste(d$mall - d$mi, collapse = ", ")
title <- "Spatial mark-resight of raccoons: photos of 104 marked raccoons and of unmarked raccoons at 20 camera traps on South Core Banks, North Carolina"
dataset <- list(title = title,
  creator = "Sollmann, Rahel; Gardner, Beth; Parsons, Arielle W.; Stocking, Jessica J.; McClintock, Brett T.; Simons, Theodore R.; Pollock, Kenneth H.; O'Connell, Allan F.",
  pubDate = "2016", doi = "10.6084/m9.figshare.3555381.v1", sourceURL = "https://doi.org/10.6084/m9.figshare.3555381.v1",
  citation = "Sollmann, R., Gardner, B., Parsons, A. W., Stocking, J. J., McClintock, B. T., Simons, T. R., Pollock, K. H., & O'Connell, A. F. (2016). Supplement 1. R code and data to run spatial mark-resight model for raccoon camera trap and telemetry data [Data set]. Wiley. https://doi.org/10.6084/m9.figshare.3555381.v1",
  paperDOI = "10.1890/12-1256.1", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Raccoons on South Core Banks, a barrier island of Cape Lookout National Seashore, were tagged, 38 of them with radio collars, and then photographed by 20 camera traps over six sampling periods. The authors fitted a spatial mark-resight model with telemetry. One row per marked raccoon x camera x sampling period, and per camera x sampling period for photos of unmarked raccoons.",
  samplingProtocol = "Twenty camera traps run over six sampling periods of 7 to 43 days; photos of marked raccoons identified to the individual where possible.",
  samplingProtocolCode = "camera_trap", surveyEvidence = "effort_table", effortColumn = "obs_effort_days",
  responseType = "count", unitKind = "individual", markResight = TRUE,
  closure = "closed", closureNote = "the six sampling periods are one mark-resight study in the authors' model; their dates are not in the deposit.",
  occasionKind = "time", taxonInclusion = "single", crs = "EPSG:32618",
  coordinatesCoarsened = list(value = FALSE, method = "camera positions as published (UTM km, shipped in metres). Zone 18N and WGS84 are inferred. Not flagged (E7): raccoon is IUCN LC (GBIF IUCN record)."),
  temporalCoverage = "2007/2008",
  geographicCoverage = "South Core Banks, Cape Lookout National Seashore, North Carolina, USA",
  covariateNote = "obs_effort_days: days the camera worked in the sampling period. __units: unit_reserved (1 for 'unmarked'), unit_mark_applied (1 for every tagged raccoon), unit_radio_collar, unit_mark. __traps: x, y (EPSG:32618, metres).",
  designNote = "Spatial mark-resight (E9). Sampling periods are occasions; there is no period column.",
  notes = sprintf("Marks were applied at capture, before or outside this table. %d marked raccoons were never identified in a photo and keep their rows (all y = 0): every marked unit except %s. Photos of marked raccoons that could not be identified are known only per sampling period, not per camera, so they are not in the table: %s in occasions 1 to 6. Survey dates are not in the deposit: temporalCoverage 2007-2008 comes from a search summary of a North Carolina State University thesis on the same raccoons and is not verified.", length(never), paste(seen, collapse = ", "), unid),
  notShipped = list(telemetry = "radio locations of 38 collared raccoons (telemetry: out of scope, E9)",
                    marked_unidentified = sprintf("49 photos of marked, unidentified raccoons, given per sampling period without a camera (%s)", unid),
                    model_inputs = "augmentation size, island outline shapefile, MCMC code"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, units = units, traps = traps, script = "data/sollmann_2013_corebanks_raccoon_smr.R")
stage_dict_row(TABLE, description = paste0(title, ", over six sampling periods."), url = "https://doi.org/10.6084/m9.figshare.3555381.v1",
  reference = "Sollmann, R., Gardner, B., Parsons, A. W., Stocking, J. J., McClintock, B. T., Simons, T. R., Pollock, K. H., & O'Connell, A. F. (2013). A spatial mark-resight model augmented with telemetry data. Ecology, 94(3), 553-559. https://doi.org/10.1890/12-1256.1",
  doi_paper = "10.1890/12-1256.1", doi_data = "10.6084/m9.figshare.3555381.v1", original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Marked raccoons plus reserved unit 'unmarked'; 49 unidentified marked photos have no camera and are not shipped; telemetry not shipped.", source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Spatial mark-resight (camera traps)", sampling_protocol = "camera_trap",
  design = "Single-season (6 sampling periods, 20 cameras)", realm = "Terrestrial", country = "USA", coordinates = "As published (UTM 18N, zone inferred)",
  notes = "Experimental (E9): spatial mark-resight, applied tags, trap key + __traps + __units.")
