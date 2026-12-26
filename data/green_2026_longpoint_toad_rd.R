#!/usr/bin/env Rscript
# Table:  green_2026_longpoint_toad_rd
# Source: Borealis doi:10.5683/SP4/4IOKRO, "Annual Fowler's Toad (Anaxyrus fowleri) Population Monitoring Surveys at Long
#         Point, Ontario, Canada". Licence on the record CC-BY 4.0 (asserted).
# Paper:  none for the whole series; methods in the deposited metadata PDF (read).
# Data:   FOTO_capture_1989to2024_2026-11-17.tab: 23,073 captures of 9,710 Toad_IDs, 1989-2024. Toads were hand-caught
#         on nightly walks from sundown to 03:00, 1 May to 10 June, in some years to August, and identified by toe clips,
#         later by photographs. EncounterDate_local is, per the PDF, the value that groups sampling effort.
# Year-to-year identity: Toad_ID is meant to link years, but no toad of an earlier year appears in 1990-1992, 2002, 2012,
#   2023 or 2024 (asserted), although 2002 has 811 toads. The links are evidently missing in those years, so a multi-year
#   survival table would hold false zeros. This table therefore keeps identity within a year only:
# Mapping (nightly capture histories within years): unit = <year>_<Toad_ID>, period = year, occasion = survey night
#   within the year, y = 1 if caught that night. unit_toad_id carries the source's id (E4.4, #204: ids that recur).
#   Survey nights: `inferred`, dates with at least one capture in the file; a night with no toad at all is absent.
#   Rows run over all the year's nights; a toadlet (Sex T, metamorphosed that summer) starts at its first capture.
# Dropped: toads with no original Toad_number (the source generated one, so they cannot be recognised), captures
#   without a date, one capture dated 2007 in the 1994 season, and 2023-2024 (6 nights, no recapture).
# Endangered in Canada (source): no coordinate or site name is shipped.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "green_2026_longpoint_toad_rd"; DOI <- "10.5683/SP4/4IOKRO"; API <- "https://borealisdata.ca/api/"
v <- fromJSON(download_cached(paste0(API, "datasets/:persistentId/?persistentId=doi:", DOI), TABLE, "record.json"), simplifyVector = FALSE)$data$latestVersion
stopifnot(identical(v$license$name, "CC-BY 4.0"))
fl <- rbindlist(lapply(v$files, function(f) list(name = f$dataFile$filename, id = f$dataFile$id)))
au <- unlist(lapply(v$metadataBlocks$citation$fields, function(f) if (f$typeName == "author") vapply(f$value, function(a) a$authorName$value, "")))
f <- download_cached(paste0(API, "access/datafile/", fl[name == "FOTO_capture_1989to2024_2026-11-17.tab", id]), TABLE, "captures.tab")
d <- fread(f, colClasses = "character", na.strings = c("NA", ""), encoding = "UTF-8")
for (k in names(d)) set(d, which(d[[k]] %in% c("NA", "")), k, NA_character_)   # quoted "NA" is text to fread
d[, yr := as.integer(Year)]
stopifnot(nrow(d) == 23073L, uniqueN(d$Toad_ID) == 9710L, setequal(d$yr, 1989:2024))
u <- unique(d[, .(Toad_ID, yr)]); u[, first := min(yr), by = Toad_ID]
ret <- u[yr > first, .N, keyby = yr]
stopifnot(!any(c(1990:1992, 2002L, 2012L, 2023L, 2024L) %in% ret$yr), uniqueN(d[yr == 2002L, Toad_ID]) == 811L)
n0 <- nrow(d); nonum <- unique(d[is.na(Toad_number), Toad_ID]); stopifnot(length(nonum) == 642L, all(is.na(d[Toad_ID %in% nonum, Toad_number])))
x <- d[!is.na(Toad_number) & yr <= 2022L]; a1 <- nrow(x)
bad <- x[is.na(EncounterDate_local) | as.integer(substr(EncounterDate_local, 1, 4)) != yr]; x <- x[!Encounter_ID %in% bad$Encounter_ID]
cat("captures", n0, "-> numbered, to 2022:", a1, "-> dated:", nrow(x), "; wrong year:", sum(!is.na(bad$EncounterDate_local)), "\n")
nights <- unique(x[, .(yr, date = EncounterDate_local)]); setorder(nights, yr, date); nights[, occasion := seq_len(.N), by = yr]
YEARS <- sort(unique(x$yr)); stopifnot(length(YEARS) == 34L)
cap <- x[, .(obs_n_captures = .N), by = .(Toad_ID, yr, date = EncounterDate_local)]
animals <- x[, .(first_date = min(EncounterDate_local), toadlet = any(Sex == "T" & EncounterDate_local == min(EncounterDate_local), na.rm = TRUE),
                 sex = { s <- unique(na.omit(Sex[Sex %in% c("M", "F")])); if (length(s) == 1L) s else NA_character_ }), by = .(Toad_ID, yr)]
long <- merge(animals, nights, by = "yr", allow.cartesian = TRUE)
long <- long[!(toadlet & date < first_date)]
long <- merge(long, cap, by = c("Toad_ID", "yr", "date"), all.x = TRUE); long[is.na(obs_n_captures), obs_n_captures := 0L]
long <- long[, .(unit = paste(yr, Toad_ID, sep = "_"), taxon = "ANAFOW", y = as.integer(obs_n_captures > 0), period = match(yr, YEARS), occasion, date,
                 obs_n_captures, unit_toad_id = Toad_ID, unit_sex = sex, unit_toadlet = as.integer(toadlet))]
stopifnot(sum(long$y) == nrow(cap), !anyDuplicated(long[, .(unit, period, occasion)]))
rec <- uniqueN(long$unit) - uniqueN(long$unit_toad_id); many <- long[, sum(y), by = unit][V1 > 1, .N]
cat("toad-years", uniqueN(long$unit), "toads", uniqueN(long$unit_toad_id), "caught on more than one night in a year:", many, "\n")
taxa <- make_taxa("ANAFOW", "Anaxyrus fowleri", vernacularName = "Fowler's toad"); taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
periods <- merge(data.table(period = seq_along(YEARS), year = YEARS), nights[, .(yr, date)][, .(n_nights = .N, first_night = min(date), last_night = max(date)), by = .(year = yr)], by = "year")[, .(period, year, n_nights, first_night, last_night)]
setorder(periods, period)
cite <- sprintf("%s (2026). Annual Fowler's Toad (Anaxyrus fowleri) Population Monitoring Surveys at Long Point, Ontario, Canada [Dataset]. Borealis. https://doi.org/%s", paste(au, collapse = "; "), DOI); cat(cite, "\n")
ttl <- sprintf("Nightly capture histories of Fowler's toads within 34 years, Long Point, Ontario, 1989-2022: %s toad-years on %d survey nights", format(uniqueN(long$unit), big.mark = ","), nrow(nights))
dataset <- list(title = ttl, creator = paste(au, collapse = "; "), pubDate = "2026", doi = DOI, sourceURL = paste0("https://doi.org/", DOI), citation = cite,
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Mark-recapture of an isolated, nationally Endangered population of Fowler's toads on the north shore of Lake Erie. Toads were hand-caught on nightly walks through each breeding season and identified by toe clips or photographs. The table gives, for each toad and year, whether it was caught on each survey night of that year.",
  samplingProtocol = "Nightly walks along beaches and dunes from sundown to 03:00, 1 May to 10 June and in some years to August; every toad caught, measured and individually identified (toe clips, later photographs).",
  samplingProtocolCode = "hand_capture", surveyEvidence = "inferred",
  surveyEvidenceNote = "The source lists captures, not nights walked. A survey night is a date with at least one capture of a numbered toad; nights on which none was caught are absent, so nightly detection is overstated if there were such nights.",
  responseType = "detection", unitKind = "individual", closure = "open", closureNote = sprintf("occasion = survey night within the year. The unit is a toad in one year: %d toad ids recur in a later year (unit_toad_id), but links between years are incomplete.", uniqueN(long[, .(unit, unit_toad_id)][, .N, by = .(unit, unit_toad_id)][, .N, by = unit_toad_id][N > 1, unit_toad_id])),
  periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "single", geographicCoverage = "Long Point, north shore of Lake Erie, Ontario, Canada", temporalCoverage = "1989/2022",
  covariateNote = "obs_n_captures = captures of the toad that night; unit_toad_id = the source's Toad_ID; unit_sex = M or F when the year's records agree, else empty; unit_toadlet = 1 when first caught that year as a toadlet, whose rows start that night. __periods: survey nights and first and last night of each year.",
  notShipped = list(`2023-2024` = "6 nights in all, every toad caught once", `toads without an original number` = "642 ids generated by the source for unnumbered toads, which cannot be recognised again",
    `undated or misdated captures` = sprintf("%d captures", nrow(bad)), `coordinates, site names` = "the source lists the population as Endangered in Canada; capture positions stay at the source",
    `measurements` = "size, mass, temperature, microhabitat, tissue tubes"),
  notes = "Do not use unit_toad_id for survival between years without checking it: no toad of an earlier year is recognised in 1990-1992, 2002 or 2012 although 61 to 811 toads were caught in each of those years, so the source's links between years are missing there. The length of the season varies between years (__periods); 2020 was surveyed only from 31 July.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/green_2026_longpoint_toad_rd.R")
stage_dict_row(TABLE, description = "Nightly capture histories of individually identified Fowler's toads (Anaxyrus fowleri) within each year 1989-2022 at Long Point, Ontario, with survey nights per year in __periods.",
  url = paste0("https://doi.org/", DOI), reference = cite, doi_paper = "", doi_data = DOI, original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "Identity kept within a year because the source's links between years are incomplete; no locations shipped.", source_via = "Borealis")
stage_tag_row(TABLE, ds, taxon_group = "Amphibians", model_family = "Closed / open capture-recapture within years", sampling_protocol = "hand_capture", design = "Multi-session (34 years, nightly occasions)",
  realm = "Terrestrial", country = "CAN", coordinates = "None in source (withheld: nationally Endangered)", notes = "Survey nights inferred from captures.")
