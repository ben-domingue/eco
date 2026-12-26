#!/usr/bin/env Rscript
# Tables: roderiksen_2026_finnmark_grouse_count, nilsen_2025_statskog_grouse_count, nilsen_2025_fjellstyr_grouse_count
# Source: three GBIF sampling-event datasets of the Norwegian tetraonid line-transect programme (Hønsefuglportalen), NINA
#         IPT, CC BY 4.0 (asserted in each EML): doi:10.15468/s7c8qd v1.16 (Finnmarkseiendommen), doi:10.15468/q2ehlk
#         v1.9 (Statskog), doi:10.15468/975ski v1.9 (Fjellstyrene). One landowner each; no line is in two (asserted).
# Paper:  protocol in the EML, which cites Eriksen, Moa & Nilsen (2018) J Appl Ecol 55:482-493.
# Data:   event.txt holds two levels: 'Line transect' events (one walk of one line: date, length, line geometry) and
#         'Human observation' events (one cluster of birds, child of a walk, with perpendicular distance and position).
#         occurrence.txt: birds of a cluster by species, sex and age. A walk with no child had no grouse.
# Mapping (annual line-transect counts): unit = line (lineID of the source), period = year, occasion = walk within the
#   year (1, except the few line-years entered more than once on one date), y = birds seen of each of the five tetraonids,
#   all of which the programme records. surveyEvidence = sample_table. Effort = obs_length_m (0 in the source -> NA).
#   Coordinates: mean of the line's vertices (WGS84); each line has one geometry (asserted).
#   date is NA where the source gives January or February, which cannot be a survey date (surveys are in August).
#   Lost birds: 121 Statskog and 266 Fjellstyrene walks have clusters (651 and 1,343) with a distance and position but no
#   occurrence row, for every cluster of the walk (asserted). What was seen is unknown, so these walks are dropped, not
#   zero. Lines left with no walk stay in __units.
# Not shipped: distances and cluster positions (exact-distance ruling open), sex; orphan occurrences.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SRC <- list(
  roderiksen_2026_finnmark_grouse_count = list(doi = "10.15468/s7c8qd", r = "line-transect_data_tetraonidae_fefo", v = "v1.16", n = c(3637L, 396L), orphan = 0L, lost = c(0L, 0L), dup = 1L,
    owner = "Finnmarkseiendommen (FeFo)", place = "Finnmark, northern Norway", pub = "2026", creator = "Rød-Eriksen, Lars; Vang, Roald; Asbjørnsen, Einar; Nilsen, Erlend B.",
    cite = "Rød-Eriksen L, Vang R, Asbjørnsen E, Nilsen E B (2026). Tetraonid line transect surveys from Norway: Data from Finnmarkseiendommen (FeFo). Version 1.16. Norwegian Institute for Nature Research. Samplingevent dataset. https://doi.org/10.15468/s7c8qd"),
  nilsen_2025_statskog_grouse_count = list(doi = "10.15468/q2ehlk", r = "ptarmigan_line_transect_data_statskog", v = "v1.9", n = c(7967L, 1164L), orphan = 0L, lost = c(121L, 651L), dup = 3L,
    owner = "Statskog (state-owned land)", place = "Norway, state-owned land from the south to Troms", pub = "2025", creator = "Nilsen, Erlend B.; Vang, Roald; Breisjøberget, Jo Inge",
    cite = "Nilsen E B, Vang R, Breisjøberget J I (2025). Tetraonid line transect surveys from Norway: Data from Statskog. Version 1.9. Norwegian Institute for Nature Research. Samplingevent dataset. https://doi.org/10.15468/q2ehlk"),
  nilsen_2025_fjellstyr_grouse_count = list(doi = "10.15468/975ski", r = "ptarmigan_line_transect_data_fjellstyrene", v = "v1.9", n = c(11221L, 1130L), orphan = 9L, lost = c(266L, 1343L), dup = 2L,
    owner = "Fjellstyrene (state common land)", place = "Mountain commons of southern and central Norway", pub = "2025", creator = "Nilsen, Erlend B.; Vang, Roald; Kjønsberg, Marius; Kvasnes, Mikkel A. J.",
    cite = "Nilsen E B, Vang R, Kjønsberg M, Kvasnes M A J (2025). Tetraonid line transect surveys from Norway: Data from Fjellstyrene. Version 1.9. Norwegian Institute for Nature Research. Samplingevent dataset. https://doi.org/10.15468/975ski"))
SP <- c("Lagopus lagopus" = "LAGLAG", "Lagopus muta" = "LAGMUT", "Tetrao urogallus" = "TETURO", "Lyrurus tetrix" = "LYRTET", "Tetrastes bonasia" = "TETBON")
taxa <- make_taxa(unname(SP), names(SP), vernacularName = c("willow ptarmigan", "rock ptarmigan", "western capercaillie", "black grouse", "hazel grouse"))
taxa[, taxon_iucnCategory := unname(mapply(iucn_category, taxonID, scientificName))]
print(taxa[, .(taxon, scientificName, taxon_iucnCategory)])
stopifnot(all(taxa$taxon_iucnCategory %in% c("LC", "NT")))
seen <- character()
for (TABLE in names(SRC)) { s <- SRC[[TABLE]]
  zip <- download_cached(paste0("https://ipt.nina.no/archive.do?r=", s$r), TABLE, "dwca.zip")
  ex <- file.path(dirname(zip), "x"); if (!dir.exists(ex)) unzip(zip, exdir = ex)
  eml <- paste(readLines(file.path(ex, "eml.xml"), warn = FALSE), collapse = " ")
  stopifnot(grepl("creativecommons.org/licenses/by/4.0", eml, fixed = TRUE), grepl(paste0("/", s$v, "\""), eml, fixed = TRUE))
  ev <- fread(file.path(ex, "event.txt"), quote = "", colClasses = "character", encoding = "UTF-8")
  oc <- fread(file.path(ex, "occurrence.txt"), quote = "", colClasses = "character", encoding = "UTF-8")
  w <- ev[eventRemarks == "Line transect"]; ob <- ev[eventRemarks == "Human observation"]
  stopifnot(nrow(w) + nrow(ob) == nrow(ev), identical(c(nrow(w), uniqueN(w$locationID)), s$n), !anyDuplicated(ev$eventID),
            all(ob$parentEventID %in% w$eventID), all(oc$scientificName %in% names(SP)), sum(!oc$eventID %in% ob$eventID) == s$orphan,
            !any(w$locationID %in% seen), w[, uniqueN(footprintWKT), by = locationID][, all(V1 == 1L)])
  seen <- c(seen, unique(w$locationID))
  w[, line := sub("^In the original data this is known as lineID ([0-9]+),.*$", "\\1", locationRemarks)]
  stopifnot(all(grepl("^[0-9]+$", w$line)), w[, uniqueN(line), by = locationID][, all(V1 == 1L)], w[, uniqueN(locationID), by = line][, all(V1 == 1L)])
  w[, unit := paste0("L", line)][, yr := as.integer(substr(eventDate, 1, 4))][, len := as.numeric(sampleSizeValue)]
  geo <- unique(w[nzchar(footprintWKT), .(unit, footprintWKT)])
  ll <- function(x) { m <- matrix(as.numeric(unlist(strsplit(trimws(unlist(strsplit(gsub("^LINESTRING *\\(|\\)$", "", x), ","))), " +"))), ncol = 2, byrow = TRUE); colMeans(m) }
  xy <- t(vapply(geo$footprintWKT, ll, numeric(2), USE.NAMES = FALSE)); geo[, `:=`(lon = round(xy[, 1], 5), lat = round(xy[, 2], 5))]
  stopifnot(all(geo$lat > 57 & geo$lat < 72), all(geo$lon > 4 & geo$lon < 32))
  YEARS <- sort(unique(w$yr)); setorder(w, unit, eventDate, eventID)
  w[, period := match(yr, YEARS)][, occasion := seq_len(.N), by = .(unit, yr)]
  stopifnot(uniqueN(w[occasion > 1, .(unit, yr)]) == s$dup)
  w[, date := fifelse(substr(eventDate, 6, 7) %in% c("01", "02"), NA_character_, eventDate)]
  oc <- merge(oc, ob[, .(eventID, walk = parentEventID)], by = "eventID")
  oc[, n := as.integer(individualCount)]; stopifnot(!anyNA(oc$n), all(oc$n >= 1L))
  cnt <- oc[, .(y = sum(n), obs_n_clusters = uniqueN(eventID), obs_n_juvenile = sum(n[lifeStage == "Juvenile"])), by = .(walk, taxon = unname(SP[scientificName]))]
  lost <- ob[!eventID %in% oc$eventID]; lw <- unique(lost$parentEventID)
  stopifnot(identical(c(length(lw), nrow(lost)), s$lost), !any(lw %in% oc$walk))
  W <- w; w <- w[!eventID %in% lw]
  long <- merge(CJ(walk = w$eventID, taxon = unname(SP)), cnt, by = c("walk", "taxon"), all.x = TRUE)
  for (k in c("y", "obs_n_clusters", "obs_n_juvenile")) set(long, which(is.na(long[[k]])), k, 0L)
  long <- merge(long, w[, .(walk = eventID, unit, period, occasion, date, obs_length_m = fifelse(len > 0, len, NA_real_), unit_region = stateProvince, unit_site = locality)], by = "walk")
  one <- long[, .(r = uniqueN(unit_region), l = uniqueN(unit_site)), by = unit]; stopifnot(all(one$r == 1L), all(one$l == 1L))
  long <- merge(long, geo[, .(unit, unit_decimalLatitude = lat, unit_decimalLongitude = lon)], by = "unit", all.x = TRUE)
  long[, walk := NULL]; setcolorder(long, c("unit", "taxon", "y", "period", "occasion", "date"))
  stopifnot(nrow(long) == (s$n[1] - s$lost[1]) * 5L, sum(long$y) == sum(oc$n))
  frame <- merge(unique(W[, .(unit, unit_region = stateProvince, unit_site = locality)]), geo[, .(unit, unit_decimalLatitude = lat, unit_decimalLongitude = lon)], by = "unit", all.x = TRUE)
  gone <- setdiff(frame$unit, long$unit); units <- if (length(gone)) frame else NULL
  stopifnot(nrow(frame) == s$n[2], fsetequal(unique(long[, names(frame), with = FALSE]), frame[!unit %in% gone]))
  nl <- uniqueN(long$unit); nw <- nrow(w); YR <- YEARS[sort(unique(long$period))]; stopifnot(identical(YR, YEARS))
  stopifnot(all(!w$eventID %in% oc$walk == !w$eventID %in% ob$parentEventID))
  cat("  lines with no usable walk:", length(gone), "\n")
  empty <- sum(!w$eventID %in% oc$walk); jan <- sum(is.na(w$date)); z0 <- sum(w$len == 0)
  cat(TABLE, "walks with no grouse:", empty, " undated:", jan, " zero length:", z0, "\n")
  span <- sprintf("%d-%d", min(YEARS), max(YEARS))
  used <- long[, sum(y), by = taxon][V1 > 0, taxon]; stopifnot(length(used) == 5L)
  dataset <- list(title = sprintf("Grouse counts on %d transect lines, %s, Norway, %s: five species, %s walks", nl, s$owner, span, format(nw, big.mark = ",")),
    creator = paste0(s$creator, " (Norwegian Institute for Nature Research)"), pubDate = s$pub, doi = s$doi, sourceURL = paste0("https://doi.org/", s$doi), citation = s$cite,
    intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/legalcode"),
    abstract = "Annual August line-transect surveys of willow ptarmigan and other grouse in the Norwegian programme Hønsefuglportalen: two people and pointing dogs walk pre-defined lines and record every cluster of grouse. One row per walk and species, y the birds seen, with the length walked. Walks that met no grouse are in the source as transect events without observations.",
    samplingProtocol = "Teams of two trained volunteers with pointing dogs search both sides of a pre-defined line once a year, mainly 5-20 August, recording species, cluster size by age and sex, and perpendicular distance.",
    samplingProtocolCode = "line_transect", surveyEvidence = "sample_table", responseType = "count", unitKind = "site", closure = "closed",
    closureNote = sprintf("one walk per line and year; %d line-year(s) hold more than one walk on the same date, given as further occasions", s$dup),
    periodKind = "year_or_season", occasionKind = "time", effortColumn = "obs_length_m", taxonInclusion = "target",
    geographicCoverage = s$place, temporalCoverage = sprintf("%d/%d", min(YEARS), max(YEARS)),
    coordinatesCoarsened = list(value = FALSE, method = "Mean of the vertices of the line as published; no species is IUCN-threatened (GBIF IUCN records)."),
    covariateNote = "obs_length_m = length walked; obs_n_clusters = clusters making up y; obs_n_juvenile = juveniles in y; unit_region = county; unit_site = the source's locality (study area).",
    notShipped = c(list(`perpendicular distances, cluster positions` = "one per cluster; exact distances await a ruling on the standard", sex = "sex and age classes beyond the juvenile count"),
      if (s$lost[1]) list(`walks with lost birds` = sprintf("%d walks whose %s clusters have a distance but no species or count in the archive: what was seen is unknown, so the walk has no rows%s", s$lost[1], format(s$lost[2], big.mark = ","), if (length(gone)) sprintf("; %d lines with no other walk are in __units only", length(gone)) else "")),
      if (s$orphan) list(`orphan occurrences` = sprintf("%d occurrence rows whose observation event is not in the archive", s$orphan))),
    notes = paste0("The lines walked change between years, and study design varies between areas (EML). The programme targets willow ptarmigan habitat, so forest grouse are recorded but thinly covered.",
      if (jan) sprintf(" %d walks carry a January or February date in the source; their date is left empty and the year kept.", jan) else "",
      if (z0) sprintf(" %d walks give a length of 0, shipped as NA.", z0) else ""))
  ds <- write_table(long, TABLE, dataset, taxa = copy(taxa), periods = data.table(period = seq_along(YEARS), year = YEARS), units = units, script = "data/nina_norway_grouse_transects.R")
  stage_dict_row(TABLE, description = sprintf("Counts of five grouse species on %d line transects walked once a year with pointing dogs, %s, %s.", nl, s$owner, span),
    url = paste0("https://doi.org/", s$doi), reference = s$cite, doi_paper = "", doi_data = s$doi, original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
    notes = sprintf("NINA IPT DwC-A %s (%s); distances not shipped.", s$r, s$v), source_via = "GBIF (NINA IPT)")
  stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "Annual count index (multi-species, multi-season)", sampling_protocol = "line_transect",
    design = sprintf("Multi-season (%d years, one walk a year)", length(YEARS)), realm = "Terrestrial", country = "NOR", coordinates = "As published",
    notes = "Length walked as effort; sibling tables for the other two landowners.")
}
