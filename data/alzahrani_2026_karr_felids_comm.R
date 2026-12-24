#!/usr/bin/env Rscript
# Table:  alzahrani_2026_karr_felids_comm
# Source: Zenodo doi:10.5281/zenodo.25157678 (published 2026-12-13). Licence CC BY 4.0, as shown
#         on the Zenodo record (asserted below from the record's metadata) and in the deposited
#         README ("Data: CC BY 4.0. Code: MIT.").
#   Alzahrani, A., Younes, M., Alagaili, A., Eisa, A., Alkhamis, H., Alowaifeer, A. & Alrefaei, A.
#   (2026). Data and code for: Spatiotemporal Coexistence of Native Wildcats and Feral Cats in
#   King Abdulaziz Royal Reserve. Zenodo.
# Paper:  manuscript of the same title, Wildlife Biology (WLB-2026-01835, README); no DOI in the
#         deposit or on Crossref (2026-12-23). Not read: the README and code describe the files.
# Data:   KARR_felids_data_and_code.zip.
#         data/CameraTrap_DetectionMatrices.xlsx: "stations in rows, days in columns, 1 January
#           2024 to 20 December 2025; 720 days, of which 709 are analysed". Sheet 1 (camera
#           operation, "1 = active, 0 = inactive"): 100 stations x 720 days, every cell 1. Sheet 2:
#           station coordinates. Sheets Feral_cat, Sand_cat, Wildcat: "daily detection (1 =
#           detected, 0 = not detected)", no blank.
#         data/FINAL_IndependentRecords_AnalysisWindow.xlsx: Analysis_Records, the 1,982
#           independent records (30-minute interval per species and station) inside the analysis
#           window; Excluded_Records, 37 records of 21-31 December 2024 and 21-31 December 2025.
#           Arabic column headers, described in the README.
#         data/FINAL_EnvironmentalCovariates_100Stations_QA.xlsx: Station_Covariates (elevation,
#           terrain ruggedness index, MODIS NDVI means under three quality filters, z-scores),
#           and the NDVI series and its quality control.
#         data/FINAL_Analysis_Data_1982.xlsx: record counts per station x species x season x year
#           with trap-nights (the authors' count models).
#         code/KARR_master_analysis.R: the occupancy model (unmarked::occuMulti, "SITE USE
#           (closure not assumed)") reads the detection matrices, drops 21-31 December 2024 and
#           groups the 709 remaining days into 10-day occasions.
#
# Mapping (community detection, three felids, daily occasions): unit = station (CT01-CT100);
#   taxon = FERCAT / SANCAT / WILCAT; occasion = day 1-720 (1 = 2024-01-01), with `date`; y = the
#   deposited daily detection. Survey evidence (effort_table): the deposited operation matrix; a
#   survey is a station-day it marks active, which is every one of the 72,000 (asserted). The
#   detection matrices are checked against the record sheets: every station-day with an analysed
#   or excluded record up to 20 December 2025 is a 1 in that species' matrix and every 1 has a
#   record, except one record (CT59, 2025-07-12) that the record sheet labels Sand cat and the
#   matrices hold as Wildcat (asserted). The matrices are believed: they are what the authors'
#   occupancy model reads. obs_analysis_window = 0 on the 11 days (21-31 December 2024) the
#   authors leave out so that both years end on 20 December. unit_: coordinates as published,
#   elevation, terrain ruggedness, the three NDVI means.
#   Not shipped: the record-level sheets (time stamps, file names), the seasonal count table (an
#   aggregate of the records), NDVI series, quality-control sheets and z-scores.
#   E7: no taxon is flagged (sand cat and wildcat Least Concern; feral domestic cat); the source
#   does not describe the stations as private or community land; coordinates kept as published.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressPackageStartupMessages(library(readxl))
TABLE <- "alzahrani_2026_karr_felids_comm"
rec <- fromJSON(download_cached("https://zenodo.org/api/records/25157678", TABLE, "zenodo_record.json"))
stopifnot(identical(rec$metadata$license$id, "cc-by-4.0"), identical(rec$files$key, "KARR_felids_data_and_code.zip"))
zip <- download_cached("https://zenodo.org/api/records/25157678/files/KARR_felids_data_and_code.zip/content", TABLE, "KARR_felids_data_and_code.zip")
ex <- file.path(dirname(zip), "unzipped"); if (!dir.exists(ex)) unzip(zip, exdir = ex)
D <- file.path(ex, "KARR_felids_data_and_code")
readme <- paste(readLines(file.path(D, "README.md"), warn = FALSE), collapse = "\n")
stopifnot(grepl("Data: CC BY 4.0", readme, fixed = TRUE), grepl("camera operation (1 = active, 0 = inactive)", readme, fixed = TRUE),
          grepl("daily detection (1 = detected, 0 = not detected)", readme, fixed = TRUE),
          grepl("30-minute independence interval applied per species and station", readme, fixed = TRUE))
code <- paste(readLines(file.path(D, "code", "KARR_master_analysis.R"), warn = FALSE), collapse = "\n")
stopifnot(grepl('GAP   <- c(as.Date("2024-12-21"), as.Date("2024-12-31"))', code, fixed = TRUE), grepl("OPm <- mat(OP); Ym <- lapply(Y, mat)", code, fixed = TRUE))

f <- file.path(D, "data", "CameraTrap_DetectionMatrices.xlsx"); sh <- excel_sheets(f)
stopifnot(length(sh) == 5, grepl("Feral_cat$", sh[3]), grepl("Sand_cat$", sh[4]), grepl("Wildcat$", sh[5]))
rm <- function(s) { x <- as.data.table(read_excel(f, sheet = s)); m <- as.matrix(x[, -1]); rownames(m) <- x[[1]]; storage.mode(m) <- "integer"; m }
op <- rm(sh[1]); Y <- list(FERCAT = rm(sh[3]), SANCAT = rm(sh[4]), WILCAT = rm(sh[5]))
days <- seq(as.Date("2024-01-01"), as.Date("2025-12-20"), by = 1); ST <- sprintf("CT%02d", 1:100)
stopifnot(identical(dim(op), c(100L, 720L)), identical(colnames(op), format(days)), setequal(rownames(op), ST),
          all(op == 1L), !anyNA(op),                                          # every station active on every day, as deposited
          all(sapply(Y, function(m) identical(dimnames(m), dimnames(op)) && !anyNA(m) && all(m %in% 0:1))),
          identical(unname(sapply(Y, sum)), c(367L, 264L, 1134L)))
# the record sheets against the matrices
rs <- function(s) { r <- as.data.table(read_excel(file.path(D, "data", "FINAL_IndependentRecords_AnalysisWindow.xlsx"), sheet = s, .name_repair = "minimal"))
  r[, .(Station, Species, day = format(as.Date(Date)), Record_ID)] }
ra <- rs("Analysis_Records"); rx <- rs("Excluded_Records")
stopifnot(nrow(ra) == 1982, nrow(rx) == 37, identical(ra[, .N, keyby = Species]$N, c(400L, 288L, 1294L)), all(c(ra$Station, rx$Station) %in% ST))
key <- c(FERCAT = "Feral cat", SANCAT = "Sand cat", WILCAT = "Wildcat")
rd <- unique(rbind(ra, rx)[day <= "2025-12-20", .(Station, Species, day)])
for (k in names(key)) { w <- which(Y[[k]] == 1L, arr.ind = TRUE); md <- data.table(Station = rownames(op)[w[, 1]], day = colnames(op)[w[, 2]])
  z <- rd[Species == key[k]]
  a <- md[!z, on = c("Station", "day")]; b <- z[!md, on = c("Station", "day")]
  if (k == "FERCAT") stopifnot(nrow(a) == 0, nrow(b) == 0)
  if (k == "SANCAT") stopifnot(nrow(a) == 0, nrow(b) == 1, b$Station == "CT59", b$day == "2025-07-12")   # in the record sheet as Sand cat ...
  if (k == "WILCAT") stopifnot(nrow(b) == 0, nrow(a) == 1, a$Station == "CT59", a$day == "2025-07-12") } # ... in the matrices as Wildcat
co <- as.data.table(read_excel(f, sheet = sh[2])); setnames(co, c("Station", "lat", "lon"))
cv <- as.data.table(read_excel(file.path(D, "data", "FINAL_EnvironmentalCovariates_100Stations_QA.xlsx"), sheet = "Station_Covariates"))
stopifnot(setequal(co$Station, ST), setequal(cv$Station, ST), !anyNA(cv[, .(Latitude, Longitude, Elevation, TRI, Raw_NDVI_mean, Primary_NDVI_mean, Strict_NDVI_mean)]))
cv <- cv[match(ST, Station)]; co <- co[match(ST, Station)]
stopifnot(max(abs(cv$Latitude - co$lat)) < 1e-9, max(abs(cv$Longitude - co$lon)) < 1e-9,
          all(co$lat > 25 & co$lat < 29), all(co$lon > 44 & co$lon < 48))

long <- rbindlist(lapply(names(Y), function(k) {
  m <- Y[[k]][ST, ]
  data.table(unit = rep(ST, times = 720), taxon = k, y = as.vector(m), occasion = rep(1:720, each = 100), date = rep(format(days), each = 100)) }))
i <- match(long$unit, ST)
long[, `:=`(unit_decimalLatitude = round(co$lat[i], 6), unit_decimalLongitude = round(co$lon[i], 6),
            unit_elevation_m = cv$Elevation[i], unit_tri = cv$TRI[i],
            unit_ndvi_raw_mean = cv$Raw_NDVI_mean[i], unit_ndvi_primary_mean = cv$Primary_NDVI_mean[i], unit_ndvi_strict_mean = cv$Strict_NDVI_mean[i],
            obs_analysis_window = as.integer(!(date >= "2024-12-21" & date <= "2024-12-31")))]
long <- order_eco(long)
stopifnot(nrow(long) == 3 * 100 * 720, long[, sum(y), keyby = taxon]$V1 == c(367L, 264L, 1134L),
          long[taxon == "WILCAT", sum(obs_analysis_window)] == 70900,          # the README's 70,900 camera-trap nights
          long[y == 1, uniqueN(unit), keyby = taxon]$V1 == c(49L, 21L, 68L))

taxa <- make_taxa(names(key), c("Felis catus", "Felis margarita", "Felis lybica"),
                  vernacularName = c("Feral cat (domestic cat)", "Sand cat", "Wildcat"),
                  taxonRemarks = c("Feral domestic cats; the deposit names the taxon 'Feral cat'.", NA,
                                   "The deposit names the taxon only 'Wildcat' (the native wildcat of the reserve); the scientific name Felis lybica (Afro-Asiatic wildcat, the wildcat of the Arabian Peninsula) is supplied here, not by the deposit."))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
# GBIF's backbone holds Felis lybica under the species Felis silvestris, and its IUCN endpoint answers
# for this key with the assessment of Felis lybica itself, so iucn_category() returns NA (names differ).
# The assessment is of the taxon the table means: read it from the cached answer.
iu <- fromJSON(file.path(GBIF_DIR, paste0("iucn_", sub(".*/", "", taxa[taxon == "WILCAT", taxonID]), ".json")))
stopifnot(is.na(taxa[taxon == "WILCAT", taxon_iucnCategory]), grepl("^Felis lybica", iu$scientificName), identical(iu$code, "LC"))
taxa[taxon == "WILCAT", taxon_iucnCategory := "LC"]
stopifnot(identical(taxa$taxon_iucnCategory, c("NE", "LC", "LC")), !anyNA(taxa$taxonID))   # E7(b): none flagged

dataset <- list(
  title = "Daily camera-trap detections of wildcat, sand cat and feral cat at 100 stations in King Abdulaziz Royal Reserve, Saudi Arabia, 2024-2025",
  creator = "Alzahrani, Abdulrahaman; Younes, Mahmoud; Alagaili, Abdulaziz; Eisa, Atia; Alkhamis, Hussein; Alowaifeer, Abdullah; Alrefaei, Abdulwahed", pubDate = "2026-12-13",
  doi = "10.5281/zenodo.25157678", sourceURL = "https://doi.org/10.5281/zenodo.25157678",
  citation = "Alzahrani, A., Younes, M., Alagaili, A., Eisa, A., Alkhamis, H., Alowaifeer, A., & Alrefaei, A. (2026). Data and code for: Spatiotemporal Coexistence of Native Wildcats and Feral Cats in King Abdulaziz Royal Reserve [Dataset]. Zenodo. https://doi.org/10.5281/zenodo.25157678",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "A camera-trap survey of three felids (native wildcat, sand cat, feral domestic cat) at 100 stations in King Abdulaziz Royal Reserve, Saudi Arabia, from 1 January 2024 to 20 December 2025. The deposit gives a station x day operation matrix and a station x day detection matrix per species, with station coordinates, elevation, terrain ruggedness and MODIS NDVI.",
  samplingProtocol = "One hundred camera-trap stations operated continuously; images identified to species, ambiguous images removed, and records of a species at a station less than 30 minutes apart treated as one independent record. The deposit gives daily detection (1 = detected) per station and species and a daily operation matrix.",
  samplingProtocolCode = "camera_trap",
  responseType = "detection", unitKind = "site", closure = "open", occasionKind = "time", taxonInclusion = "target",
  closureNote = "Daily occasions over 720 consecutive days. The authors read occupancy as site use ('closure not assumed') and fit a multi-species occupancy model to 10-day occasions over the 709 days with obs_analysis_window = 1.",
  occasionLength = "1 day",
  surveyEvidence = "effort_table",
  geographicCoverage = list(description = "King Abdulaziz Royal Reserve, central Saudi Arabia",
                            westBoundingCoordinate = round(min(co$lon), 2), eastBoundingCoordinate = round(max(co$lon), 2),
                            southBoundingCoordinate = round(min(co$lat), 2), northBoundingCoordinate = round(max(co$lat), 2)),
  temporalCoverage = "2024-01/2025-12",
  crs = "WGS84 assumed (README: decimal degrees)",
  coordinatesCoarsened = list(value = FALSE, method = "Kept as published (rounded to 6 decimals): no taxon is flagged (sand cat and wildcat are IUCN Least Concern; feral domestic cat), and the source does not describe the stations as private or community land."),
  notShipped = list(`record sheets` = "FINAL_IndependentRecords_AnalysisWindow.xlsx: the 1,982 analysed and 37 excluded independent records with time stamps and image file names; the daily detections built from them are the table. The 26 excluded records of 21-31 December 2025 fall after the last day of the matrices",
                    `seasonal counts` = "FINAL_Analysis_Data_1982.xlsx: record counts per station, species, season and year, an aggregate of the records",
                    `NDVI series and z-scores` = "16-day NDVI values, seasonal NDVI, quality-control sheets, NDVI standard deviations and composite counts, and the standardised (_z) copies of the covariates"),
  notes = "The deposited operation matrix marks every station active on every one of the 720 days (72,000 station-days; 70,900 in the authors' analysis window), so every station-day is a survey; no camera downtime is recorded. obs_analysis_window = 0 on 21-31 December 2024, which the authors exclude so that both years end on 20 December; those days are in the deposited matrices and are kept here. One station-day (CT59, 2025-07-12) is a wildcat detection in the deposited matrices and a sand cat record in the deposited record sheet; the matrices are shipped as deposited. The authors' seasons are Winter (21 December to 20 March), Spring (to 20 June), Summer (to 20 September) and Autumn (to 20 December). The deposit names the wildcat only as 'Wildcat'; see __taxa.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, script = "data/alzahrani_2026_karr_felids_comm.R")

stage_dict_row(TABLE,
  description = "Daily camera-trap detection/non-detection of wildcat, sand cat and feral cat at 100 stations in King Abdulaziz Royal Reserve, Saudi Arabia, over 720 days (January 2024 to December 2025), from the deposited operation and detection matrices, with coordinates, elevation, ruggedness and NDVI.",
  url = "https://doi.org/10.5281/zenodo.25157678",
  reference = "Alzahrani, A., Younes, M., Alagaili, A., Eisa, A., Alkhamis, H., Alowaifeer, A., & Alrefaei, A. Spatiotemporal coexistence of native wildcats and feral cats in King Abdulaziz Royal Reserve. Wildlife Biology (manuscript WLB-2026-01835; no DOI at the time of building).",
  doi_paper = "", doi_data = "10.5281/zenodo.25157678",
  original_license = "CC BY 4.0 (data; code MIT)", derived_license = "CC-BY-4.0",
  notes = "Zenodo zip. Operation matrix is all 1 (no downtime recorded). One station-day differs between the detection matrices and the record sheet (CT59, 2025-07-12). Wildcat scientific name supplied by the processor.",
  source_via = "Zenodo")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Community occupancy (multi-species, site use)",
  sampling_protocol = "camera_trap", design = "Single-season (720 daily occasions over two years; closure not assumed)", realm = "Terrestrial", country = "SAU",
  coordinates = "As published", notes = "Three felids; 1,765 detection-days in 216,000 rows; the authors analyse 709 of the 720 days (obs_analysis_window).",
  status = "tagged")
