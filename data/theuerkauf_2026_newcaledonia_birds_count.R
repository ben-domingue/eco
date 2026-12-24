#!/usr/bin/env Rscript
# Tables: theuerkauf_2026_newcaledonia_birds_count (all taxa, coordinates coarsened) and
#         theuerkauf_2026_newcal_birds_exact_count (E7.3 sibling without the IUCN-threatened taxa, coordinates as
#         published; the place segment is cut to fit 40 characters)
# Source: Zenodo, doi:10.5281/zenodo.25215896 (record 25215896, published 2026-12-15), licence "Creative Commons
#         Attribution 4.0 International" as shown on the Zenodo record page (asserted from the record's API JSON).
#         The deposited README adds: "The data can be freely used provided the paper is cited."
#         Theuerkauf, J., Barre, N., Chartendrault, V., Desmoulins, F., Duval, T., Ravary, F., Ugolini, D. & Villard, P.
# Paper:  Theuerkauf, J., Barre, N., Chartendrault, V., Desmoulins, F., Duval, T., Ravary, F., Ugolini, D. & Villard, P.
#         (2026). A 25-year database of multispecies audiovisual point-count surveys of birds in the New Caledonia
#         archipelago. Polish Journal of Ecology 74: 006. doi:10.3161/15052249PJE2026.74.006 (the DOI did not resolve
#         on 2026-12-23; not read). Design from the Zenodo description: "12,091 multispecies audiovisual point-count
#         surveys of birds conducted from 2001 to 2026 on the six major islands of the New Caledonian archipelago
#         [...] Surveys lasted 5, 10 or 15 min. The database is a compilation of surveys from various projects rather
#         than a systematic monitoring programme, so sampling effort is not uniform in space or time."
# Data:   newcaledonia_bird_pointcounts_2001-2026.zip, holding
#         - newcaledonia_bird_pointcounts_2001-2026_data.csv: 12,091 rows (one per survey) x 93 columns: ID (1..12091,
#           unique per survey: the source gives no identifier that links repeat surveys of a point), Start survey,
#           End survey (YYYY-MM-DD hh:mm, local time), Island, Longitude, Latitude (WGS84), UTM easting / northing
#           (zone 58S, whole metres), RGNC easting / northing (Lambert, whole metres), Observer, then 82 columns
#           named by scientific name: "Number of individuals heard or seen, NA if a species has not yet been observed
#           on the given island (in cases the observer did not distinguish between Aerodramus spodiopygius and
#           Collocalia uropygialis, we allocated all individuals to Collocalia uropygialis, and added 'with
#           Collocalia uropygialis' to the Aerodramus spodiopygius variable)" (metadata file).
#         - ..._data.xlsx: "the same data as an Excel workbook, with accented names, and a metadata sheet" (its species
#           cells are asserted equal to the csv's).
#         - ..._metadata.csv: the variable definitions quoted above. README.txt: citation, funders, the use statement.
#         Facts asserted below: every species cell is a whole number, 'NA', or (Aerodramus only, 2,937 surveys, all by
#           one observer on Grande Terre, 2014-2025) 'with Collocalia uropygialis'; a species is NA on all surveys of
#           an island or on none; no survey is without a bird; surveys last 5, 10 or 15 minutes.
# Mapping (community counts, repeated point counts; responseType count, unitKind site):
#   unit = the survey point, defined as the surveys with the same deposited UTM easting and northing (whole metres;
#     the RGNC pair gives the same 5,990 groups, asserted). The source's ID is per survey, so point identity rests on
#     the coordinates the source gives: 1,028 points have two or more surveys (7,129 surveys), 4,962 have one.
#     Units are numbered P0001.. in order of their first survey ID. Latitude / longitude differ by under 0.00001
#     degree among the surveys of 132 points (asserted); the first survey's pair is the unit's.
#   period = calendar year of the survey (period = year - 2000; no survey in 2008); occasion = the order of the
#     survey among the surveys of that point in that year (by start time). date (ISO), obs_start_hour (decimal),
#     obs_duration_min (5, 10 or 15; effortColumn), observer (the name as deposited; the observers are the eight
#     authors), unit_island, obs_survey_id (the source's ID).
#   y = the deposited number. taxon = a code from the scientific name (82 taxa).
#   Taxa surveyed for (E4.2, __survey_taxa keyed on unit, period, occasion): a species that is NA on an island ("not
#     yet observed on the given island") has no rows there; Aerodramus spodiopygius has no row at the 2,937 surveys
#     where it was not told apart from Collocalia uropygialis, and the Collocalia row of those surveys, which holds
#     the two species together, carries obs_swiftlets_combined = 1.
#   surveyEvidence = deposited_matrix: one row per survey with a cell per species, 0 and NA distinct.
#   E7: the taxa IUCN lists as CR, EN or VU (asserted below) are native to New Caledonia and the coordinates are exact,
#     so the full table is coarsened with coarsen_coords() and the _exact sibling omits those taxa at the published
#     coordinates. Island names stay in both (the species lists are per island).
# Not shipped: the UTM and RGNC coordinate pairs (projections of the same positions; the WGS84 pair ships); the end
#   time (start + duration); the xlsx copy.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "theuerkauf_2026_newcaledonia_birds_count"
EXACT <- "theuerkauf_2026_newcal_birds_exact_count"
SCRIPT <- "data/theuerkauf_2026_newcaledonia_birds_count.R"
stopifnot(nchar(TABLE) <= 40L, nchar(EXACT) <= 40L)

rec <- fromJSON(download_cached("https://zenodo.org/api/records/25215896", TABLE, "zenodo_record_25215896.json"))
stopifnot(identical(rec$metadata$license$id, "cc-by-4.0"), identical(rec$doi, "10.5281/zenodo.25215896"),
          identical(rec$files$key, "newcaledonia_bird_pointcounts_2001-2026.zip"))
zip <- download_cached("https://zenodo.org/api/records/25215896/files/newcaledonia_bird_pointcounts_2001-2026.zip/content", TABLE)
xdir <- file.path(dirname(zip), "unzipped")
if (!dir.exists(xdir)) unzip(zip, exdir = xdir)
stopifnot(setequal(list.files(xdir), c("README.txt", "newcaledonia_bird_pointcounts_2001-2026_data.csv",
                                       "newcaledonia_bird_pointcounts_2001-2026_data.xlsx",
                                       "newcaledonia_bird_pointcounts_2001-2026_metadata.csv")))
stopifnot(any(grepl("The data can be freely used provided the paper is cited.", readLines(file.path(xdir, "README.txt"), encoding = "UTF-8"), fixed = TRUE)))
md <- fread(file.path(xdir, "newcaledonia_bird_pointcounts_2001-2026_metadata.csv"), encoding = "UTF-8")
stopifnot(nrow(md) == 12L, md$Variable[12] == "(Scientific species names)",
          grepl("NA if a species has not yet been observed on the given island", md$Definition[12], fixed = TRUE))
d <- fread(file.path(xdir, "newcaledonia_bird_pointcounts_2001-2026_data.csv"), encoding = "UTF-8", na.strings = NULL,
           colClasses = list(character = 12:93))
META <- c("ID", "Start survey", "End survey", "Island", "Longitude", "Latitude", "UTM easting", "UTM northing",
          "RGNC easting", "RGNC northing", "Observer")
stopifnot(nrow(d) == 12091L, ncol(d) == 93L, identical(names(d)[1:11], META), identical(d$ID, 1:12091),
          all(grepl("^[A-Z][a-z]+ [a-z]+$", names(d)[12:93])))
SP <- names(d)[12:93]
# the xlsx is the same table: same IDs and the same species cells (compared as text)
xf <- file.path(xdir, "newcaledonia_bird_pointcounts_2001-2026_data.xlsx")
stopifnot(identical(readxl::excel_sheets(xf), c("metadata", "data")))
xd <- as.data.table(readxl::read_excel(xf, "data", col_types = "text"))
stopifnot(nrow(xd) == 12091L, identical(names(xd)[12:93], SP), identical(as.integer(xd$ID), d$ID),
          all(sapply(SP, function(s) identical(xd[[s]], d[[s]]))))
rm(xd)

# ---- surveys -----------------------------------------------------------------------------------------------------------
fmt <- "^20[0-2][0-9]-[01][0-9]-[0-3][0-9] [0-2][0-9]:[0-5][0-9]$"
stopifnot(all(grepl(fmt, d$`Start survey`)), all(grepl(fmt, d$`End survey`)))
d[, st := as.POSIXct(`Start survey`, format = "%Y-%m-%d %H:%M", tz = "UTC")]
d[, en := as.POSIXct(`End survey`, format = "%Y-%m-%d %H:%M", tz = "UTC")]
d[, dur := as.integer(round(as.numeric(difftime(en, st, units = "mins"))))]
d[, `:=`(date = substr(`Start survey`, 1, 10), year = as.integer(substr(`Start survey`, 1, 4)),
         obs_start_hour = round(as.integer(substr(`Start survey`, 12, 13)) + as.integer(substr(`Start survey`, 15, 16)) / 60, 3))]
stopifnot(!anyNA(d$st), !anyNA(d$en), identical(as.integer(table(d$dur)), c(3782L, 6135L, 2174L)), setequal(d$dur, c(5L, 10L, 15L)),
          setequal(d$year, setdiff(2001:2026, 2008L)),
          identical(sort(unique(d$Island)), c("Grande Terre", "Ile des Pins", "Lifou", "Mare", "Ouvea", "Tiga")),
          uniqueN(d$Observer) == 8L, !anyNA(d$Longitude), !anyNA(d$Latitude),
          all(d$Latitude > -22.8 & d$Latitude < -19.9), all(d$Longitude > 163.5 & d$Longitude < 168.2))
# ---- units: the surveys at one deposited position ------------------------------------------------------------------------
d[, ukey := paste(`UTM easting`, `UTM northing`)]
stopifnot(uniqueN(d$ukey) == 5990L, uniqueN(d[, .(`RGNC easting`, `RGNC northing`)]) == 5990L,
          uniqueN(d[, .(ukey, `RGNC easting`, `RGNC northing`)]) == 5990L,
          uniqueN(d[, .(Longitude, Latitude)]) == 6122L, all(d[, uniqueN(Island), by = ukey]$V1 == 1L))
setorder(d, ID)
u <- d[, .(first_id = ID[1], unit_island = Island[1], lat = Latitude[1], lon = Longitude[1], n = .N,
           dlat = max(Latitude) - min(Latitude), dlon = max(Longitude) - min(Longitude)), by = ukey]
setorder(u, first_id)
u[, unit := sprintf("P%04d", .I)]
stopifnot(sum(u$dlat > 0 | u$dlon > 0) == 132L, max(u$dlat) < 1e-5, max(u$dlon) < 1e-5,
          sum(u$n > 1L) == 1028L, sum(u[n > 1L]$n) == 7129L, sum(u$n == 1L) == 4962L)
d[u, on = "ukey", unit := i.unit]
setorder(d, unit, st, ID)
d[, period := year - 2000L]
d[, occasion := seq_len(.N), by = .(unit, period)]
stopifnot(!anyDuplicated(d[, .(unit, st)]), max(d$occasion) == 9L,
          d[, uniqueN(year), by = unit][V1 > 1L, .N] == 828L)                  # points surveyed in two or more years
# nine surveys start before the previous survey at the same position has ended (kept as deposited)
d[, prev_en := shift(en), by = unit]
stopifnot(sum(d$prev_en > d$st, na.rm = TRUE) == 9L)
# within a point-year, how far apart are the surveys?
sp_y <- d[, .(n = .N, span = as.integer(as.IDate(max(date)) - as.IDate(min(date)))), by = .(unit, period)][n > 1L]
stopifnot(nrow(sp_y) == 1687L, sum(sp_y$span > 30L) == 452L, max(sp_y$span) == 332L)

# ---- species cells -------------------------------------------------------------------------------------------------------
W <- "with Collocalia uropygialis"
M <- as.matrix(d[, ..SP])
stopifnot(all(grepl("^[0-9]+$", M) | M == "NA" | M == W), all(which(M == W, arr.ind = TRUE)[, 2] == match("Aerodramus spodiopygius", SP)))
comb <- M[, "Aerodramus spodiopygius"] == W
stopifnot(sum(comb) == 2937L, all(d$Island[comb] == "Grande Terre"), uniqueN(d$Observer[comb]) == 1L,
          all(d$year[comb] %in% 2014:2025), all(M[comb, "Collocalia uropygialis"] != "NA"))
isna <- M == "NA"
# NA is per island: a species is NA on all surveys of an island or on none
pool_na <- sapply(SP, function(s) tapply(isna[, s], d$Island, mean))
ISL <- c("Grande Terre", "Ile des Pins", "Lifou", "Mare", "Ouvea", "Tiga")
pool_n <- rowSums(pool_na == 0)[ISL]
print(pool_n)
stopifnot(all(pool_na %in% c(0, 1)), all(colSums(pool_na == 0) >= 1L),
          identical(as.integer(pool_n), c(76L, 48L, 36L, 36L, 34L, 19L)))      # species with counts, per island
Y <- matrix(suppressWarnings(as.integer(M)), nrow(M), dimnames = dimnames(M))
stopifnot(identical(is.na(Y), isna | M == W), all(rowSums(Y, na.rm = TRUE) > 0L), sum(Y, na.rm = TRUE) == 203075L,
          all(colSums(Y, na.rm = TRUE) >= 1L))

# ---- taxa ----------------------------------------------------------------------------------------------------------------
code <- toupper(paste0(substr(sub(" .*", "", SP), 1, 4), substr(sub(".* ", "", SP), 1, 4)))
stopifnot(!anyDuplicated(code))
# six names the GBIF backbone holds under an older genus or spelling; the source's name stays in scientificName
fix <- c("Artamus leucorynchus" = "Artamus leucoryn", "Cincloramphus mariei" = "Megalurulus mariei",
         "Eugymnomyza aubryana" = "Gymnomyza aubryana", "Ptilinopus holosericeus" = "Drepanoptila holosericea",
         "Tachyspiza fasciata" = "Accipiter fasciatus", "Tachyspiza haplochroa" = "Accipiter haplochrous")
stopifnot(all(names(fix) %in% SP))
lk <- ifelse(SP %in% names(fix), fix[SP], SP)
rem <- ifelse(SP %in% names(fix), paste0("GBIF backbone name: ", lk), NA_character_)
rem[SP == "Aerodramus spodiopygius"] <- "not told apart from Collocalia uropygialis at 2,937 surveys (one observer, Grande Terre, 2014-2025): no rows there (__survey_taxa); the birds are in the Collocalia uropygialis row"
rem[SP == "Collocalia uropygialis"] <- "at 2,937 surveys the count includes Aerodramus spodiopygius, which the observer did not tell apart (obs_swiftlets_combined = 1)"
taxa <- make_taxa(code, SP, lookupName = lk, taxonRemarks = rem)
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
print(taxa[is.na(taxon_iucnCategory) | taxon_iucnCategory %in% c("CR", "EN", "VU", "NE"), .(taxon, scientificName, taxonID, gbifAcceptedName, taxon_iucnCategory)])
# iucn_category() returns NA where the backbone and the Red List use different genus names for one species; the
# cached Red List record is read directly where it names the source's species itself
na_k <- taxa[is.na(taxon_iucnCategory)]
stopifnot(setequal(na_k$taxon, c("CHALLUCI", "CRYPFLAV", "CYANSAIS", "EUNYUVAE", "GALLPHIL", "GLICUNDU")))
rl <- lapply(sub(".*/", "", na_k$taxonID), function(k) fromJSON(file.path(GBIF_DIR, paste0("iucn_", k, ".json"))))
names(rl) <- na_k$taxon
stopifnot(mapply(function(r, nm) startsWith(r$scientificName, nm), rl, na_k$scientificName))
own <- setdiff(na_k$taxon, "CYANSAIS")
stopifnot(identical(unname(sapply(rl[own], `[[`, "code")), c("LC", "LC", "VU", "LC", "LC")),      # CHALLUCI CRYPFLAV EUNYUVAE GALLPHIL GLICUNDU
          # the Red List copy GBIF serves holds Cyanoramphus saisseti only as a synonym of C. novaezelandiae (LC), another
          # species concept: E7 (b) is not decidable for the New Caledonian endemic, so it is treated as flagged
          grepl("^Cyanoramphus novaezelandiae", rl$CYANSAIS$acceptedName), identical(rl$CYANSAIS$taxonomicStatus, "SYNONYM"))
taxa[match(own, taxon), taxon_iucnCategory := sapply(rl[own], `[[`, "code")]
taxa[taxon == "CYANSAIS", taxonRemarks := "IUCN category not resolved: the Red List copy GBIF serves treats the name as a synonym of Cyanoramphus novaezelandiae (LC), a different species concept; treated as flagged for E7 (coarsened table only)"]
flagged <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU") | taxon == "CYANSAIS"]
print(flagged[, .(taxon, scientificName, taxon_iucnCategory)])
INTRODUCED <- c("Acridotheres tristis", "Columba livia", "Estrilda astrild", "Gallus gallus", "Lonchura castaneothorax",
                "Meleagris gallopavo", "Passer domesticus", "Pavo cristatus", "Pycnonotus cafer", "Spilopelia chinensis")
stopifnot(setequal(flagged$taxon, c("CYANSAIS", "EUGYAUBR", "EUNYCORN", "EUNYUVAE", "RHYNJUBA")),
          identical(taxa[match(c("EUGYAUBR", "EUNYCORN", "EUNYUVAE", "RHYNJUBA"), taxon)]$taxon_iucnCategory, c("CR", "VU", "VU", "EN")),
          !any(flagged$scientificName %in% INTRODUCED),        # all five are New Caledonian endemics (native range)
          sum(is.na(taxa$taxon_iucnCategory)) == 1L)

# ---- long table ----------------------------------------------------------------------------------------------------------
colnames(Y) <- code
idx <- which(!is.na(Y), arr.ind = TRUE)
long <- data.table(row = idx[, 1], taxon = code[idx[, 2]], y = Y[idx])
sv <- d[, .(row = .I, unit, period, occasion, date, observer = Observer, obs_duration_min = dur, obs_start_hour, obs_survey_id = ID, comb)]
sv[, comb := ..comb]
long <- merge(long, sv, by = "row")
long[, obs_swiftlets_combined := as.integer(comb & taxon == "COLLUROP")]
long <- merge(long, u[, .(unit, unit_island, unit_decimalLatitude = lat, unit_decimalLongitude = lon)], by = "unit")
long[, c("row", "comb") := NULL]
long <- order_eco(long)
n_exp <- sum(as.integer(table(d$Island)[ISL]) * pool_n) - 2937L
stopifnot(nrow(long) == n_exp, nrow(long) == sum(!is.na(Y)), sum(long$y) == 203075L, uniqueN(long$unit) == 5990L,
          uniqueN(long[, .(unit, period, occasion)]) == 12091L, !anyDuplicated(long[, .(unit, taxon, period, occasion)]),
          sum(long$obs_swiftlets_combined) == 2937L, long[taxon == "AEROSPOD", .N] == 12091L - 2937L,
          all(long[, max(y), by = taxon]$V1 > 0L))
survey_taxa <- unique(long[, .(taxon, unit, period, occasion)])
cat(sprintf("  %d rows; %d points, %d surveys, %d taxa; %d individuals\n", nrow(long), uniqueN(long$unit), 12091L, nrow(taxa), sum(long$y)))
periods <- d[, .(year = year[1], n_surveys = .N, n_points = uniqueN(unit)), by = period][order(period)]
stopifnot(nrow(periods) == 25L)

fl <- paste(sprintf("%s (%s)", flagged$scientificName, ifelse(is.na(flagged$taxon_iucnCategory), "IUCN category unresolved, treated as flagged", paste("IUCN", flagged$taxon_iucnCategory))), collapse = ", ")
cc <- coarsen_coords(long$unit_decimalLatitude, long$unit_decimalLongitude)
coarse <- copy(long)[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon)]
coarse[, unit_coordinateUncertaintyInMeters := as.integer(cc$uncertainty_m)]
coarse <- order_eco(coarse)
exact <- long[!taxon %in% flagged$taxon]
stopifnot(uniqueN(exact[, .(unit, period, occasion)]) == 12091L, all(exact[, max(y), by = taxon]$V1 > 0L))

base <- list(
  creator = "Theuerkauf, Joern; Barre, Nicolas; Chartendrault, Vivien; Desmoulins, Frederic; Duval, Thomas; Ravary, Fabien; Ugolini, David; Villard, Pascal",
  pubDate = "2026-12-15", doi = "10.5281/zenodo.25215896", sourceURL = "https://doi.org/10.5281/zenodo.25215896",
  citation = "Theuerkauf, J., Barre, N., Chartendrault, V., Desmoulins, F., Duval, T., Ravary, F., Ugolini, D., & Villard, P. (2026). A 25-year database of multispecies audiovisual point-count surveys of birds in the New Caledonia archipelago [Data set]. Zenodo. https://doi.org/10.5281/zenodo.25215896",
  paperDOI = "10.3161/15052249PJE2026.74.006",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  samplingProtocol = "Audiovisual point counts of 5, 10 or 15 minutes by one observer: the number of individuals of each bird species heard or seen. A compilation of surveys from many projects, not a systematic monitoring programme, so effort is uneven in space and time.",
  samplingProtocolCode = "point_count", surveyEvidence = "deposited_matrix",
  responseType = "count", unitKind = "site", effortColumn = "obs_duration_min",
  closure = "open", closureNote = "the period is the calendar year and the occasions are the surveys of a point within it, in order of start time; they are not designed replicates: of the 1,687 point-years with two or more surveys, 452 span more than 30 days (up to 332), so closure within a year is not given by the design. Use date to choose the surveys a closed model needs. A point is the set of surveys at one deposited position (identical UTM coordinates to the metre); the source's ID is per survey.",
  periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "recorded",
  temporalCoverage = "2001/2026",
  surveyTaxaNote = "__survey_taxa (taxon, unit, period, occasion) lists the species counted at each survey. The source gives NA, not 0, for a species 'not yet observed on the given island', so a species has rows only on the islands where the source gives it counts (76 species on Grande Terre, 48 on Ile des Pins, 36 on Lifou, 36 on Mare, 34 on Ouvea, 19 on Tiga); and Aerodramus spodiopygius has no row at the 2,937 surveys where the observer did not tell it from Collocalia uropygialis.",
  covariateNote = "unit_island: island (names without accents, as in the csv). observer: the name as deposited. obs_duration_min: length of the survey (5, 10 or 15 minutes). obs_start_hour: local start time, decimal hours. obs_survey_id: the source's ID of the survey. obs_swiftlets_combined = 1 on the Collocalia uropygialis row of a survey where the count also holds Aerodramus spodiopygius.",
  notes = "5,990 points: 4,962 surveyed once, 1,028 more than once (7,129 surveys), 828 in two or more years. Point identity is derived from the coordinates: surveys with the same UTM easting and northing are one point. Nine surveys start before the previous survey at the same position ended (as deposited). No survey in 2008. Survey length differs between surveys (obs_duration_min), so counts are not comparable without it.")
nsb <- list(
  projected_coordinates = "UTM (zone 58S) and RGNC91-93 Lambert coordinate pairs: projections of the positions shipped in WGS84",
  end_time = "End survey (start time plus obs_duration_min)",
  xlsx = "the xlsx copy of the data (species cells asserted equal to the csv's)")
abs0 <- "Point counts of birds on the six main islands of New Caledonia (Grande Terre, Ile des Pins, Ouvea, Lifou, Mare, Tiga), 2001 to 2026: 12,091 surveys of 5, 10 or 15 minutes by eight observers, compiled from many projects, with a count for each of 82 species (22 endemic) at every survey on the islands where the species is known. One row per survey x species; surveys at the same position are one point."
d1 <- c(list(title = "Bird point counts at 5,990 points over 12,091 surveys, New Caledonia, 2001 to 2026 (coordinates coarsened)"), base, list(
  abstract = paste(abs0, sprintf("Coordinates coarsened to 0.1 degree because threatened endemics are in the table; %s has the other taxa at the published coordinates.", EXACT)),
  geographicCoverage = "New Caledonia: Grande Terre, Ile des Pins and the Loyalty Islands (Ouvea, Lifou, Mare, Tiga); about 19.9 to 22.8 S, 163.5 to 168.2 E; point coordinates coarsened to 0.1 degree",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon", method = sprintf("point coordinates replaced by 0.1 degree cell centres (coarsen_coords) because these taxa, native here, are in the table: %s. Units are numbered, not named; island names are kept.", fl)),
  notShipped = c(nsb, list(exact_coordinates = sprintf("the exact point coordinates (in %s, without the flagged taxa)", EXACT)))))
d2 <- c(list(title = "Bird point counts at 5,990 points over 12,091 surveys, New Caledonia, 2001 to 2026 (without threatened taxa, coordinates as published)"), base, list(
  abstract = paste(abs0, sprintf("The E7.3 sibling of %s without the %d flagged taxa, so coordinates ship as published.", TABLE, nrow(flagged))),
  geographicCoverage = "New Caledonia: Grande Terre, Ile des Pins and the Loyalty Islands (Ouvea, Lifou, Mare, Tiga); about 19.9 to 22.8 S, 163.5 to 168.2 E",
  coordinatesCoarsened = list(value = FALSE, method = sprintf("as published (WGS84; the first survey's pair for each point); the flagged taxa are not in this table (they are in %s, coarsened): %s", TABLE, fl)),
  notShipped = c(nsb, list(threatened_taxa = sprintf("%s: in %s only, whose coordinates are coarsened", fl, TABLE)))))

ds1 <- write_table(coarse, TABLE, d1, taxa = taxa, periods = periods, survey_taxa = survey_taxa, script = SCRIPT)
ds2 <- write_table(exact, EXACT, d2, taxa = taxa[!taxon %in% flagged$taxon], periods = periods,
                   survey_taxa = survey_taxa[!taxon %in% flagged$taxon], script = SCRIPT)
for (x in list(list(TABLE, ds1, FALSE), list(EXACT, ds2, TRUE))) {
  stage_dict_row(x[[1]],
    description = paste("Bird point counts (individuals per species per 5, 10 or 15 minute survey) at 5,990 points on the six main islands of New Caledonia, 12,091 surveys, 2001-2026.",
                        if (x[[3]]) "Without the five flagged endemics; coordinates as published." else "All 82 taxa; coordinates coarsened to 0.1 degree."),
    url = "https://doi.org/10.5281/zenodo.25215896",
    reference = "Theuerkauf, J., Barre, N., Chartendrault, V., Desmoulins, F., Duval, T., Ravary, F., Ugolini, D. & Villard, P. (2026). A 25-year database of multispecies audiovisual point-count surveys of birds in the New Caledonia archipelago. Polish Journal of Ecology, 74, 006. https://doi.org/10.3161/15052249PJE2026.74.006",
    doi_paper = "10.3161/15052249PJE2026.74.006", doi_data = "10.5281/zenodo.25215896",
    original_license = "CC BY 4.0 (README: the data can be freely used provided the paper is cited)", derived_license = "CC BY 4.0",
    notes = paste("One row per survey in the source; points derived from identical coordinates (1,028 of 5,990 resurveyed); per-island species lists and unseparated swiftlets carried by __survey_taxa.",
                  if (x[[3]]) sprintf("E7.3 sibling of %s.", TABLE) else sprintf("Coarsened for kagu (EN), crow honeyeater (CR), horned and Ouvea parakeets (VU) and the New Caledonian parakeet (category unresolved); %s is the exact sibling.", EXACT)),
    source_via = "Zenodo")
  stage_tag_row(x[[1]], x[[2]], taxon_group = "Birds", model_family = "Community abundance (N-mixture, multi-season)",
    sampling_protocol = "point_count", design = "Multi-season (25 years; 5,990 points, 1,028 resurveyed, up to 9 surveys a year)",
    realm = "Terrestrial", country = "NCL", coordinates = if (x[[3]]) "As published" else "Coarsened (0.1 deg)",
    notes = if (x[[3]]) "New Caledonia point counts; exact sibling without the five flagged endemics." else "New Caledonia point counts, a compilation with uneven effort; coarsened for threatened endemics; most points surveyed once.")
}
