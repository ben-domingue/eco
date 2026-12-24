#!/usr/bin/env Rscript
# Tables: frenzel_2017_tereno_birds_count (all taxa, coordinates coarsened) and
#         frenzel_2017_tereno_birds_exact_count (E7.3 sibling without the IUCN-threatened taxa, coordinates as published)
# Source: PANGAEA, dataset publication series doi:10.1594/PANGAEA.875038 (published 2017-05-04), five child datasets,
#         one per survey year: PANGAEA.875025 (2001), .875026 (2009), .875027 (2012), .875028 (2013), .875030 (2014).
#         Licence as shown on the PANGAEA pages and in every file header: "Creative Commons Attribution 3.0 Unported
#         (CC-BY-3.0)" (asserted from the five headers). Frenzel, M. & Hoehne, R. (2017).
# Paper:  Frenzel, M., Everaars, J. & Schweiger, O. (2016). Bird communities in agricultural landscapes: What are the
#         current drivers of temporal trends? Ecological Indicators 65: 113-121. doi:10.1016/j.ecolind.2015.11.020
#         (not read; the design is from the PANGAEA abstract): six landscapes of 4 x 4 km in Saxony-Anhalt, Germany
#         (FBG, SST, GFH, WAN since 2001; HAR and SIP added in 2009); in each, 5 cells of 1 km2 on a checkerboard and
#         4 points per cell (20 points); "at each point all singing, calling and seen bird species were registered
#         within a radius of 250 m for 5 minutes", from about sunrise for three hours; "three visits in the following
#         periods: (1) 1-30 April, (2) 1-20 May, (3) 21 May-20 June". "Based on the birds recorded in the field, the
#         observed bird numbers at each point were translated into territory numbers per species as an expert guess."
# Data:   PANGAEA.875038 zip: datasets/TERENO_bird_<year>.tab for 2001, 2009, 2012, 2013, 2014 (a '/* ... */' header
#           listing every event, then one row per species recorded at an event): Event (<point>_<YYYYMMDD>; the point
#           is landscape + cell 1-5 + point 1-4, e.g. FBG31), Latitude, Longitude (WGS84, 2 decimals, per point),
#           Date/Time, German and English species name, Latin name, then numbers: estimated territories within /
#           beyond 50 m, singing individuals within / beyond 50 m, calling within / beyond, seen within / beyond, and
#           (2009 on; not in the 2001 file) crossing individuals within / beyond. Blank = none; no zeros are written.
#         Quirks (asserted):
#           - Only species recorded have rows, and an event is listed only where it has rows (the header's event list
#             equals the events in the rows). Of the 1,680 point-visits the protocol schedules (80 points x 3 in 2001,
#             120 x 3 in 2009, 2012, 2013, 2014), 1,634 event labels exist.
#           - 2014: the third visit at WAN (16 June) and FBG (17 June) is entered under one event label each
#             (WAN11_20140616, FBG11_20140617; 159 and 156 rows with 20 different start times each): 20 point counts
#             whose points cannot be told apart. These two labels (40 point counts, 315 rows) are not shipped.
#           - The remaining eight scheduled point-visits have no event: GFH34 and SST24 once in 2009; FBG53, HAR12,
#             HAR13, HAR14 once in 2013; HAR24, HAR53 once in 2014. Whether they were not surveyed or had no bird is
#             not stated; they have no rows (surveyEvidence = inferred, below).
#           - 2009: one row (WAN42_20090617) has 'Milvus migrans' in the German-name column and '1' as Latin name
#             (columns shifted); it is read as Milvus migrans.
#           - 13 rows name a species and give no number in any column (10 in 2001).
#           - 8 events have rows at two start times (a stray row each, except FBG54_20130604 with 8 and 5 rows); 4
#             of them (all 2013) list one species twice. The event's time is the time of most of its rows.
#           - Positions are given to 0.01 degree and are the same for a point in 2009, 2012, 2013 and 2014; the 2001
#             file gives 29 of its 80 points a position 0.01 to 0.02 degree away. The source keeps the point label, so
#             the unit is the label; unit coordinates are the 2009-2014 positions and period_position_differs marks
#             the 2001 rows of those 29 points (whether the points were moved is not stated).
#           - Times of T00:00 (802 rows, 118 events, all in the first visit round of 2009) are missing times.
# Mapping (community counts, repeated point counts; responseType count, unitKind site):
#   unit = point; cluster_id = landscape (the source's 3-letter code); unit_cell = cell within the landscape;
#   period = survey year (1 = 2001, 2 = 2009, 3 = 2012, 4 = 2013, 5 = 2014; __periods); occasion = the visit round of
#   the year at that landscape (1 to 3): a landscape's survey dates are grouped into rounds so that every point has at
#   most one date per round (the rank of a date among the dates of the points visited three times; asserted to be
#   one-to-one), so a point with a missing visit keeps the round numbers of its landscape.
#   y = individuals of the taxon recorded at the point count: the sum of the singing, calling, seen and crossing
#   numbers within and beyond 50 m, over the species' rows at the event (E8, repeated rows within a visit). Each
#   cue x band total ships as obs_n_<cue>_<in50|out50> (0 where nothing was recorded; the two crossing columns are NA
#   in 2001, when the file has no such columns). A species listed with no number counts 1 and obs_count_missing = 1,
#   so y is a minimum there (as for an uncountable flock in raman_2003_kalakad_birds_count).
#   date (ISO), obs_start_hour (decimal hours; NA where the source has no time).
#   surveyEvidence = inferred: a point count exists where the source lists at least one species for the event; a
#   point count at which no bird was recorded would have no row in the source and is absent here (E4, ruling
#   2026-11-06). Every taxon recorded anywhere in the shipped events has a row at every event (taxonInclusion =
#   recorded: the protocol registers all species).
#   E7: the taxa IUCN lists as CR, EN or VU (asserted below) are native here and the point coordinates are finer than
#   0.1 degree (0.01 degree), so the full table is coarsened with coarsen_coords() and the _exact sibling omits those
#   taxa at published precision. unit and cluster_id are the source's codes in both tables.
# Not shipped: the territory numbers (the authors' expert-guess translation of the same observations into
#   territories; a territory-count table could be built from them); the two 2014 event labels above; German and
#   English names beyond one vernacularName; the stray second start times.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "frenzel_2017_tereno_birds_count"
EXACT <- "frenzel_2017_tereno_birds_exact_count"
SCRIPT <- "data/frenzel_2017_tereno_birds_count.R"

zip <- download_cached("https://doi.pangaea.de/10.1594/PANGAEA.875038?format=zip", TABLE, "PANGAEA.875038.zip")
xdir <- file.path(dirname(zip), "unzipped")
if (!dir.exists(xdir)) unzip(zip, exdir = xdir)
YEARS <- c(2001L, 2009L, 2012L, 2013L, 2014L)
files <- file.path(xdir, "datasets", sprintf("TERENO_bird_%d.tab", YEARS))
stopifnot(setequal(list.files(file.path(xdir, "datasets")), basename(files)), file.exists(file.path(xdir, "summary.txt")))
CUES <- c("terr_in50", "terr_out50", "singing_in50", "singing_out50", "calling_in50", "calling_out50", "seen_in50", "seen_out50",
          "crossing_in50", "crossing_out50")
read_year <- function(f, yr) {
  l <- readLines(f, encoding = "UTF-8"); n <- which(l == "*/")[1]
  stopifnot(l[1] == "/* DATA DESCRIPTION:", !is.na(n),
            sum(l[1:n] == "License:\tCreative Commons Attribution 3.0 Unported (CC-BY-3.0) (URI: https://creativecommons.org/licenses/by/3.0/)") == 1L)
  par <- l[grep("^Parameter\\(s\\):", l[1:n]):(grep("^License:", l[1:n]) - 1L)]
  cm <- sub(".*COMMENT: ", "", par[grepl("^\\tNumber \\(No\\)", par)])
  want <- c("estimated number of territories within 50 m radius", "estimated number of territories beyond 50 m radius",
            "singing individuals within 50 m radius", "singing individuals beyond 50 m radius",
            "calling individuals within 50 m radius", "calling individuals beyond 50 m radius",
            "seen individuals within 50 m radius", "seen individuals beyond 50 m radius",
            "crossing individuals within 50 m radius", "crossing individuals beyond 50 m radius")
  stopifnot(identical(cm, if (yr == 2001L) want[1:8] else want))
  d <- fread(text = l[(n + 1):length(l)], sep = "\t", header = TRUE, encoding = "UTF-8", na.strings = "")
  stopifnot(ncol(d) == 7L + length(cm), grepl("^Event", names(d)[1]), grepl("^Latitude", names(d)[2]), grepl("^Longitude", names(d)[3]),
            names(d)[4] == "Date/Time", grepl("German", names(d)[5]), grepl("English", names(d)[6]), grepl("Latin", names(d)[7]))
  setnames(d, c("event", "lat", "lon", "dt", "name_de", "name_en", "sci", CUES[seq_along(cm)]))
  # the header lists exactly the events that have rows
  ev <- sub("^(Event\\(s\\):)?\\t([^ ]+) \\* LATITUDE.*", "\\2", grep("\\* LATITUDE: .* \\* DATE/TIME: ", l[1:n], value = TRUE))
  stopifnot(setequal(ev, d$event), !anyDuplicated(ev))
  d[, year := yr]
  d
}
raw <- rbindlist(Map(read_year, files, YEARS), fill = TRUE)
stopifnot(identical(raw[, .N, by = year]$N, c(1720L, 2498L, 2710L, 2857L, 2670L)),
          all(grepl("^(FBG|SST|GFH|WAN|HAR|SIP)[1-5][1-4]_20[0-9]{6}$", raw$event)),
          all(grepl("^20[0-9]{2}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$", raw$dt)))
raw[, c("pt", "day") := tstrsplit(event, "_")]
raw[, `:=`(site = substr(pt, 1, 3), date = substr(dt, 1, 10), time = substr(dt, 12, 16))]
stopifnot(identical(gsub("-", "", raw$date), raw$day), all(as.integer(substr(raw$day, 1, 4)) == raw$year),
          raw[, uniqueN(event)] == 1634L,
          identical(raw[, uniqueN(event), by = year]$V1, c(240L, 358L, 360L, 356L, 320L)),
          identical(raw[, uniqueN(pt), by = year]$V1, c(80L, 120L, 120L, 120L, 120L)), uniqueN(raw$pt) == 120L,
          all(raw[, uniqueN(paste(lat, lon)), by = .(pt, year)]$V1 == 1L), !anyNA(raw$lat), !anyNA(raw$lon),
          all(raw[year > 2001L, uniqueN(paste(lat, lon)), by = pt]$V1 == 1L),      # one position per point, 2009 to 2014
          all(raw$lat == round(raw$lat, 2)), all(raw$lon == round(raw$lon, 2)),
          all(unlist(raw[, CUES, with = FALSE]) >= 1L, na.rm = TRUE))          # no zero is written
# the shifted row
stopifnot(sum(raw$sci == "1") == 1L, raw[sci == "1"]$name_de == "Milvus migrans", raw[sci == "1"]$event == "WAN42_20090617")
raw[sci == "1", `:=`(sci = "Milvus migrans", name_de = "Schwarzmilan", name_en = "Black Kite")]
stopifnot(!anyNA(raw$sci), all(grepl("^[A-Z][a-z]+ [a-z]+$", raw$sci)),
          raw[sci == "Milvus migrans", uniqueN(name_de)] == 1L)

# ---- the two 2014 labels that hold a whole visit of 20 point counts ------------------------------------------------
nt <- raw[, .(ntime = uniqueN(time), n = .N), by = event]
lump <- nt[ntime > 2L]
stopifnot(setequal(lump$event, c("WAN11_20140616", "FBG11_20140617")), all(lump$ntime == 20L), sum(lump$n) == 315L,
          setequal(nt[ntime == 2L]$event, c("FBG21_20010409", "SIP31_20090512", "FBG14_20130416", "GFH41_20130417",
                                            "WAN34_20130513", "FBG54_20130604", "SIP44_20140405", "GFH44_20140508")),
          # no other event exists at WAN or FBG on those two days
          raw[day == "20140616" & site == "WAN", uniqueN(event)] == 1L, raw[day == "20140617" & site == "FBG", uniqueN(event)] == 1L)
d <- raw[!event %in% lump$event]
stopifnot(uniqueN(d$event) == 1632L, sum(duplicated(d[, .(event, sci)])) == 4L, all(d[duplicated(d[, .(event, sci)])]$year == 2013L))

# ---- events (point counts) -------------------------------------------------------------------------------------------
mode1 <- function(x) names(sort(-table(x)))[1]
# positions: the 2001 file gives 29 of its 80 points a position 0.01 to 0.02 degree from the one the later files give
pos <- unique(raw[year > 2001L, .(pt, lat, lon)])
p01 <- merge(unique(raw[year == 2001L, .(pt, lat01 = lat, lon01 = lon)]), pos, by = "pt")
p01[, differs := as.integer(lat01 != lat | lon01 != lon)]
stopifnot(nrow(pos) == 120L, nrow(p01) == 80L, sum(p01$differs) == 29L,
          max(abs(p01$lat01 - p01$lat)) < 0.0101, max(abs(p01$lon01 - p01$lon)) < 0.0201)
ev <- d[, .(time = mode1(time), n_sp = uniqueN(sci)), by = .(event, pt, site, year, date)]
stopifnot(nrow(ev) == 1632L, !anyDuplicated(ev$event), sum(ev$time == "00:00") == 118L, all(ev[time == "00:00"]$year == 2009L))
ev[, obs_start_hour := ifelse(time == "00:00", NA_real_, round(as.integer(substr(time, 1, 2)) + as.integer(substr(time, 4, 5)) / 60, 3))]
stopifnot(all(ev$obs_start_hour >= 4 & ev$obs_start_hour <= 11, na.rm = TRUE))
# visit rounds: the rank of a date among the dates of the points of that landscape-year with every visit
nv <- ev[, .(nv = .N), by = .(pt, year)]
stopifnot(identical(as.integer(table(nv$nv)), c(48L, 512L)), all(nv$nv %in% 2:3))    # 48 point-years with two visits, 512 with three
nv[, site := substr(pt, 1, 3)][, top := max(nv), by = .(site, year)]
# every landscape-year has points visited three times, except WAN and FBG in 2014 (two rounds left), where every point has two visits
stopifnot(setequal(unique(nv[top == 2L, paste(site, year)]), c("WAN 2014", "FBG 2014")), all(nv[top == 2L]$nv == 2L))
full <- merge(ev, nv[nv == top, .(pt, year)], by = c("pt", "year"))
full[, round := frank(date, ties.method = "dense"), by = .(pt, year)]
rmap <- unique(full[, .(site, year, date, round)])
stopifnot(!anyDuplicated(rmap[, .(site, year, date)]))               # a date belongs to one round
ev <- merge(ev, rmap, by = c("site", "year", "date"), all.x = TRUE)
stopifnot(!anyNA(ev$round), !anyDuplicated(ev[, .(pt, year, round)]),
          # WAN and FBG have no round 3 in 2014 (the lumped labels); every other landscape-year has three rounds
          identical(ev[, uniqueN(round), by = .(site, year)][V1 != 3L, paste(site, year)], c("FBG 2014", "WAN 2014")) ||
            setequal(ev[, uniqueN(round), by = .(site, year)][V1 != 3L, paste(site, year)], c("FBG 2014", "WAN 2014")))
missing_pv <- nv[nv < top]
stopifnot(setequal(paste(missing_pv$pt, missing_pv$year), c("GFH34 2009", "SST24 2009", "FBG53 2013", "HAR12 2013", "HAR13 2013",
                                                            "HAR14 2013", "HAR24 2014", "HAR53 2014")))
# round windows as surveyed (the protocol's windows are not kept exactly: 2001 round 3 runs to 29 June)
print(ev[, .(first = min(date), last = max(date), n = .N), by = .(year, round)][order(year, round)])

# ---- taxa ------------------------------------------------------------------------------------------------------------
sp <- d[, .(vern = mode1(name_en)), by = sci][order(sci)]
sp[, taxon := toupper(paste0(substr(sub(" .*", "", sci), 1, 4), substr(sub(".* ", "", sci), 1, 4)))]
stopifnot(!anyDuplicated(sp$taxon))
# spellings GBIF holds for five of the source's names; the source's spelling stays in scientificName
fix <- c("Alopochen aegyptiacus" = "Alopochen aegyptiaca", "Delichon urbica" = "Delichon urbicum",
         "Phylloscopus sibilatrix" = "Phylloscopus sibillatrix", "Regulus ignicapillus" = "Regulus ignicapilla",
         "Saxicola torquata" = "Saxicola rubicola")
stopifnot(all(names(fix) %in% sp$sci), nrow(sp) == 129L)
sp[, lookup := ifelse(sci %in% names(fix), fix[sci], sci)]
sp[, remark := ifelse(sci == "Saxicola torquata", "source name Saxicola torquata (the stonechat before its split); the birds of Germany are the European stonechat, Saxicola rubicola, whose GBIF key is given",
               ifelse(sci %in% names(fix), paste0("GBIF spelling: ", lookup), NA_character_))]
taxa <- make_taxa(sp$taxon, sp$sci, vernacularName = sp$vern, lookupName = sp$lookup, taxonRemarks = sp$remark)
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
print(taxa[is.na(taxon_iucnCategory) | taxon_iucnCategory %in% c("CR", "EN", "VU", "NE"), .(taxon, scientificName, taxonID, gbifAcceptedName, taxon_iucnCategory)])
# iucn_category() returns NA where the backbone and the Red List use different genus names (or spellings) for one
# species; the cached Red List record is read directly and its name checked against the source's
na_k <- taxa[is.na(taxon_iucnCategory)]
stopifnot(setequal(na_k$taxon, c("CORVMONE", "LARURIDI", "PARUMONT", "PHYLSIBI", "SYLVCOMM", "SYLVCURR", "SYLVNISO")))
rl <- lapply(sub(".*/", "", na_k$taxonID), function(k) fromJSON(file.path(GBIF_DIR, paste0("iucn_", k, ".json"))))
stopifnot(mapply(function(r, nm) startsWith(r$scientificName, nm), rl, na_k$scientificName), sapply(rl, `[[`, "code") == "LC")
taxa[match(na_k$taxon, taxon), taxon_iucnCategory := "LC"]
flagged <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU")]
print(flagged[, .(taxon, scientificName, taxon_iucnCategory)])
stopifnot(identical(flagged$taxon, "STRETURT"), flagged$taxon_iucnCategory == "VU", !anyNA(taxa$taxon_iucnCategory),
          taxa[taxon == "SAXITORQ"]$taxon_iucnCategory == "NE")

# ---- long table ------------------------------------------------------------------------------------------------------
IND <- CUES[3:10]                                             # individuals: singing, calling, seen, crossing x 2 bands
d[, taxon := sp$taxon[match(sci, sp$sci)]]
d[, n_ind := rowSums(.SD, na.rm = TRUE), .SDcols = IND]
d[, no_number := as.integer(rowSums(!is.na(.SD)) == 0L), .SDcols = CUES]
stopifnot(sum(d$no_number) == 13L, identical(d[no_number == 1L, .N, by = year][order(year)]$N, c(10L, 1L, 1L, 1L)),
          # a row always has an individual number when it has a territory number
          d[n_ind == 0L & no_number == 0L, .N] == 0L)
agg <- d[, c(list(y = sum(n_ind) + as.integer(all(n_ind == 0L)), obs_count_missing = as.integer(all(n_ind == 0L))),
             lapply(.SD, function(v) sum(v, na.rm = TRUE))), by = .(event, taxon), .SDcols = IND]
setnames(agg, IND, paste0("obs_n_", IND))
stopifnot(sum(agg$obs_count_missing) == 13L, all(agg$y >= 1L), nrow(agg) == nrow(d) - 4L,
          sum(agg$y) == sum(d$n_ind) + 13L, nrow(sp) == uniqueN(agg$taxon))
grid <- CJ(event = ev$event, taxon = taxa$taxon)
long <- merge(grid, agg, by = c("event", "taxon"), all.x = TRUE)
for (cn in c("y", "obs_count_missing", paste0("obs_n_", IND))) set(long, which(is.na(long[[cn]])), cn, 0L)
long <- merge(long, ev[, .(event, unit = pt, cluster_id = site, year, occasion = round, date, obs_start_hour)], by = "event")
# crossing individuals were not a column in 2001
long[year == 2001L, c("obs_n_crossing_in50", "obs_n_crossing_out50") := NA_integer_]
long[, period := match(year, YEARS)]
long <- merge(long, pos[, .(unit = pt, unit_decimalLatitude = lat, unit_decimalLongitude = lon)], by = "unit")
long[, unit_cell := as.integer(substr(unit, 4, 4))]
long[, period_position_differs := as.integer(year == 2001L & unit %in% p01[differs == 1L]$pt)]
long[, c("event", "year") := NULL]
long <- order_eco(long)
n_ev <- nrow(ev)
stopifnot(nrow(long) == n_ev * nrow(taxa), n_ev == 1632L, uniqueN(long$unit) == 120L,
          !anyDuplicated(long[, .(unit, taxon, period, occasion)]), all(long[, max(y), by = taxon]$V1 > 0L),
          long[period == 1L, all(is.na(obs_n_crossing_in50))], long[period > 1L, !anyNA(obs_n_crossing_in50)],
          long[period > 1L, all(y == obs_n_singing_in50 + obs_n_singing_out50 + obs_n_calling_in50 + obs_n_calling_out50 +
                                  obs_n_seen_in50 + obs_n_seen_out50 + obs_n_crossing_in50 + obs_n_crossing_out50 + obs_count_missing)],
          uniqueN(long[period_position_differs == 1L]$unit) == 29L)
cat(sprintf("  %d rows; %d points, %d point counts, %d taxa; %d individuals\n", nrow(long), uniqueN(long$unit), n_ev, nrow(taxa), sum(long$y)))
periods <- ev[, .(n_point_counts = .N, n_points = uniqueN(pt), first_date = min(date), last_date = max(date)), by = year][order(year)]
periods <- cbind(data.table(period = seq_along(YEARS)), periods)

fl <- sprintf("%s (IUCN %s)", flagged$scientificName, flagged$taxon_iucnCategory)
cc <- coarsen_coords(long$unit_decimalLatitude, long$unit_decimalLongitude)
coarse <- copy(long)[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon)]
coarse[, unit_coordinateUncertaintyInMeters := as.integer(cc$uncertainty_m)]
coarse <- order_eco(coarse)
exact <- long[!taxon %in% flagged$taxon]
stopifnot(nrow(exact) == n_ev * (nrow(taxa) - 1L))

base <- list(
  creator = "Frenzel, Mark; Hoehne, Rene", pubDate = "2017-05-04",
  doi = "10.1594/PANGAEA.875038", sourceURL = "https://doi.org/10.1594/PANGAEA.875038",
  citation = "Frenzel, M., & Hoehne, R. (2017). TERENO (Terrestrial Environmental Observatories) bird monitoring in six agriculturally dominated landscapes of Saxony-Anhalt (Germany) [dataset publication series]. PANGAEA. https://doi.org/10.1594/PANGAEA.875038",
  paperDOI = "10.1016/j.ecolind.2015.11.020",
  intellectualRights = list(spdx = "CC-BY-3.0", url = "https://creativecommons.org/licenses/by/3.0/"),
  samplingProtocol = "Five-minute point counts within a radius of 250 m at 20 points per landscape (4 points in each of 5 cells of 1 km2), from about sunrise for three hours, three visits a year (April, May, late May to June); every bird singing, calling, seen or (from 2009) crossing was registered, within and beyond 50 m; y = individuals of the taxon registered at the point count, summed over cues and both distance bands.",
  samplingProtocolCode = "point_count", surveyEvidence = "inferred",
  surveyEvidenceNote = "The source lists only the species recorded, and an event (point x date) only where at least one species was recorded. A point count exists here where the source lists at least one species for the event; a point count at which no bird was recorded would have no row in the source and is absent from this table. Of the 1,680 point counts the protocol schedules, 1,632 are in the table: 40 are the third 2014 visit at WAN and FBG, entered in the source under one event label per landscape (not separable by point, not shipped), and 8 have no event in the source (GFH34 and SST24 in 2009, FBG53, HAR12, HAR13 and HAR14 in 2013, HAR24 and HAR53 in 2014; not surveyed or no bird recorded, the source does not say).",
  responseType = "count", unitKind = "site",
  closure = "closed", closureNote = "the three visits of a breeding season (April to June) are the occasions; survey years (2001, 2009, 2012, 2013, 2014) are the periods. The source gives a point one position in 2009-2014 and, for 29 of the 80 points of 2001, a position 0.01 to 0.02 degree away in 2001 (period_position_differs = 1); the unit is the source's point label.",
  periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "recorded",
  temporalCoverage = "2001/2014",
  covariateNote = "cluster_id: landscape (the source's code). unit_cell: 1 km2 cell within the landscape (1 to 5). occasion: visit round of the year at the landscape (1 to 3). obs_n_<cue>_in50 / _out50: individuals singing, calling, seen and crossing within 50 m and from 50 to 250 m (crossing: NA in 2001, when it was not a column of the source). obs_count_missing = 1: the source lists the species at the point count with no number; y is then 1, a minimum. obs_start_hour: start of the count, decimal hours (NA for the first round of 2009, where the source has no time). period_position_differs = 1: the 2001 file gives the point a position 0.01 to 0.02 degree from its 2009-2014 position (the unit coordinates).",
  notes = "Every taxon recorded in the shipped point counts has a row at every point count. Bands: within 50 m, and beyond 50 m to the 250 m limit. 13 species x point-count records carry no number (y = 1, obs_count_missing = 1). Four species x point-count pairs of 2013 are listed twice in the source and are summed (E8, repeated rows within a visit). Names are the source's (129 taxa; older genus names such as Parus caeruleus and Carduelis chloris); Saxicola torquata is keyed to the European stonechat.")
nsb <- list(
  territories = "the two territory columns (estimated territories within and beyond 50 m): the authors' expert-guess translation of the same observations into territory numbers; a territory-count table could be built from them",
  lumped_events_2014 = "the event labels WAN11_20140616 and FBG11_20140617 (159 and 156 rows): each holds the whole third 2014 visit of its landscape, 20 point counts at 20 start times, which cannot be assigned to points",
  second_start_times = "the second start time of 8 events whose rows carry two times (the time of most rows is kept)",
  names = "German species names; English names are in vernacularName",
  positions_2001 = "the 2001 positions of 29 points that differ from the 2009-2014 positions (flagged by period_position_differs)")
abs0 <- "Bird point counts in six agricultural landscapes of 4 x 4 km in Saxony-Anhalt, Germany, started in 2001 under the EU project Greenveins (four landscapes) and continued from 2009 under TERENO / LTER (six landscapes), in 2001, 2009, 2012, 2013 and 2014. Twenty points per landscape, three visits a year, five minutes per point, all birds within 250 m. One row per point count x taxon; y = individuals registered."
d1 <- c(list(title = "Bird point counts at 120 points in six agricultural landscapes of Saxony-Anhalt, Germany, 2001 to 2014 (coordinates coarsened)"), base, list(
  abstract = paste(abs0, sprintf("Coordinates coarsened to 0.1 degree because %s is in the table; %s has the other taxa at the published coordinates.", fl, EXACT)),
  geographicCoverage = "Six agricultural landscapes of 4 x 4 km in Saxony-Anhalt, Germany (about 51.4 to 52.1 N, 11.0 to 11.8 E); point coordinates coarsened to 0.1 degree",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon", method = sprintf("point coordinates (published to 0.01 degree) replaced by 0.1 degree cell centres (coarsen_coords) because %s, native here, is in the table; unit and cluster_id are the source's codes", fl)),
  notShipped = c(nsb, list(exact_coordinates = sprintf("point coordinates at the published 0.01 degree (in %s, without the flagged taxon)", EXACT)))))
d2 <- c(list(title = "Bird point counts at 120 points in six agricultural landscapes of Saxony-Anhalt, Germany, 2001 to 2014 (without threatened taxa, coordinates as published)"), base, list(
  abstract = paste(abs0, sprintf("The E7.3 sibling of %s without %s, so coordinates ship as published (0.01 degree).", TABLE, fl)),
  geographicCoverage = "Six agricultural landscapes of 4 x 4 km in Saxony-Anhalt, Germany: Friedeburg (FBG), Schafstaedt (SST), Greifenhagen (GFH), Wanzleben (WAN), Harsleben (HAR), Siptenfelde (SIP); about 51.4 to 52.1 N, 11.0 to 11.8 E",
  coordinatesCoarsened = list(value = FALSE, method = sprintf("as published (WGS84, 0.01 degree; the 2009-2014 position of each point); the IUCN-threatened %s is not in this table (it is in %s, coarsened)", fl, TABLE)),
  notShipped = c(nsb, list(threatened_taxa = sprintf("%s: in %s only, whose coordinates are coarsened", fl, TABLE)))))

ds1 <- write_table(coarse, TABLE, d1, taxa = taxa, periods = periods, script = SCRIPT)
ds2 <- write_table(exact, EXACT, d2, taxa = taxa[!taxon %in% flagged$taxon], periods = periods, script = SCRIPT)
for (x in list(list(TABLE, ds1, FALSE), list(EXACT, ds2, TRUE))) {
  stage_dict_row(x[[1]],
    description = paste("Bird point counts (individuals per species per five-minute count within 250 m) at 120 points in six agricultural landscapes of Saxony-Anhalt, Germany, three visits a year in 2001, 2009, 2012, 2013 and 2014.",
                        if (x[[3]]) "Without the IUCN-VU turtle dove; coordinates as published." else "All taxa; coordinates coarsened to 0.1 degree."),
    url = "https://doi.org/10.1594/PANGAEA.875038",
    reference = "Frenzel, M., Everaars, J. & Schweiger, O. (2016). Bird communities in agricultural landscapes: What are the current drivers of temporal trends? Ecological Indicators, 65, 113-121. https://doi.org/10.1016/j.ecolind.2015.11.020",
    doi_paper = "10.1016/j.ecolind.2015.11.020", doi_data = "10.1594/PANGAEA.875038",
    original_license = "CC BY 3.0", derived_license = "CC BY 3.0",
    notes = paste("Five yearly PANGAEA files stacked; survey set inferred (only recorded species are listed; 1,632 of 1,680 scheduled point counts); cue x distance-band numbers summed into y and kept as obs_ columns; territory estimates not shipped.",
                  if (x[[3]]) sprintf("E7.3 sibling of %s.", TABLE) else sprintf("Coarsened for Streptopelia turtur (VU); %s is the exact sibling.", EXACT)),
    source_via = "PANGAEA (zip of the series)")
  stage_tag_row(x[[1]], x[[2]], taxon_group = "Birds", model_family = "Community abundance (N-mixture, multi-season)",
    sampling_protocol = "point_count", design = "Multi-season (5 survey years; 120 points, up to 3 visits a year)",
    realm = "Terrestrial", country = "DEU", coordinates = if (x[[3]]) "As published (0.01 deg)" else "Coarsened (0.1 deg)",
    notes = if (x[[3]]) "TERENO farmland bird monitoring; exact sibling without the VU turtle dove." else "TERENO farmland bird monitoring; coarsened for the VU turtle dove; survey set inferred from listed events.")
}
