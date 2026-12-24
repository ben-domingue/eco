#!/usr/bin/env Rscript
# Tables: stergio_2026_pa_aru_birds_comm  (stationary recorders, two 10-minute recordings per point)
#         stergio_2026_pa_uas_birds_comm  (drone-mounted recorder, three 1-minute recordings per point)
# Source: Dryad doi:10.5061/dryad.wm37pvn4g, version 3 (published 2026-12-03), CC0 1.0 (Dryad's
#         licence field, asserted; the deposited README states no other licence).
#   Stergio, J., Anderson, K. & Wilson, A. (2026). Data from: Highly efficient bird occupancy
#   estimation with airborne bioacoustics. Dryad.
# Paper:  Stergio, Anderson & Wilson. Highly efficient bird occupancy estimation with airborne
#         bioacoustics. Preprint, Authorea, doi:10.22541/authorea.15003731/v1 (the full text
#         refuses scripted requests; only its abstract was read: 54 points at a mixed woodland
#         site in Pennsylvania, single-season occupancy models for 27 species by each method).
#         Everything below is from the deposited README and files.
# Data:   BirdData.csv: 3,684 records, one per species noted in a recording. Point, Type (ARU =
#         ground-based autonomous recording unit, UAS = drone-mounted recorder), Deployment (the
#         visit: 1-2 ARU, 1-3 UAS), Code (<Type>_<Deployment>_<Point>), Species code (four-letter
#         AOU alpha code, not expanded in the deposit), TimeMerlin (mm:ss at which "the BirdNET /
#         Merlin automated detector" flagged the species; blank if it did not), TimeAndy (mm:ss
#         at which the human observer confirmed it), Error (TP = flagged and present, FN =
#         present but not flagged, FP = flagged but absent, "relative to ground-truth"), IS1min
#         (the detection falls in the first minute), Date (DD-Mon), Start (hh:mm), NumOfYear.
#         ARUcovars.csv, UAScovars.csv: 54 points x (Date, Time, Day) for visits 1 and 2 of each
#         method (Excel serial dates, 2023). HabitatCovariates.csv: 54 points x distance to
#         river and to habitat edge (m) and percent cover of woodland, treeline, shrubs, wetlands
#         and trees (= woodland + treeline) within 100 m.
#         Checked: the 54 points of the three covariate files are the same; each has all five
#         recordings in BirdData.csv (ARU 1-2, UAS 1-3); the 216 covariate dates equal the
#         BirdData dates. The README says 55 points: the 55th is point 12, which has one
#         recording (UAS visit 3, ten records, no date) and no covariates. One record has no
#         point (Code "ARU_1_"). UAScovars' Day columns are one less than the day of year of
#         their own dates (ARUcovars' agree); the dates are used.
#
# Mapping (community occupancy, one table per method: each method has its own survey set, on
#   different days and with a different number of visits, so they are two protocols under
#   ruling #31, not a paired design): unit = survey point, occasion = visit (Deployment),
#   taxon = alpha code, y = 1 where the human observer confirmed the species in the recording
#   (Error TP or FN, the README's ground truth), else 0. y_raw = the Error label of the record
#   (TP / FN / FP), empty where the recording has no record of the species. obs_birdnet = 1
#   where the automated detector flagged the species (TP or FP), so the automated call can be
#   rebuilt, false positives included. obs_ttd_s = seconds into the recording at which the
#   observer confirmed the species (TimeAndy), or the recording length where not confirmed
#   (600 s ARU, 60 s UAS; the largest deposited times are 598 s and 60 s), obs_ttd_censored = 1
#   there (time-to-detection ruling, 2026-11-06). obs_birdnet_time_s = TimeMerlin in seconds
#   (empty where not flagged). ARU table only: obs_first_minute = IS1min of the record (0 where
#   there is no record); it is 1 on every UAS record. date from the covariate files (visits 1
#   and 2) and BirdData's Date with the README's year 2023 (UAS visit 3); obs_start_hour from
#   BirdData's Start. unit_ = the seven habitat covariates.
#   Survey set. ARU: sample_table, the 108 point-visits of ARUcovars.csv (each has records).
#   UAS: inferred. Visits 1 and 2 are the 108 point-visits of UAScovars.csv (each has records);
#   visit 3 is in no survey list, so a visit-3 recording is a survey where BirdData.csv has a
#   record for it. All 54 points have one, and point 12 has one more.
#   Taxa: taxonInclusion = recorded, per table: a species the observer confirmed at least once
#   in that method's recordings. Species the detector flagged but the observer never confirmed
#   in a method (26 codes ARU, 1 UAS) have no rows there. The codes not in
#   data/aux/bird_alpha_codes.csv are expanded below from the IBP-AOS list. AGOL and BAOW are
#   not AOU / IBP alpha codes and the deposit does not define them: no rows (93 and 1 records).
#   Which call the authors' occupancy models used (the observer's or the detector's), how the 27
#   modelled species were chosen, and whether the ARU models used all ten minutes are in the
#   paper, not the deposit; the table carries both calls and all recorded species.
#   E7: no coordinates and no site name in the deposit (Chaetura pelagica, recorded by both
#   methods, is IUCN VU; there is nothing to coarsen).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SCRIPT <- "data/stergio_2026_pa_birds_comm.R"
dir <- download_dryad("10.5061/dryad.wm37pvn4g", "stergio_2026_pa_birds_comm")
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"),
          setequal(list.files(dir), c("ARUcovars.csv", "BirdData.csv", "HabitatCovariates.csv", "README.md", "UAScovars.csv")))
readme <- paste(readLines(file.path(dir, "README.md"), warn = FALSE), collapse = "\n")
stopifnot(!grepl("licen[sc]e|copyright|permission", readme, ignore.case = TRUE), grepl("2023 breeding-bird season", readme, fixed = TRUE))

b <- fread(file.path(dir, "BirdData.csv"), na.strings = "")
setnames(b, c("Species code", "Deployment"), c("sp", "visit"))
stopifnot(nrow(b) == 3684, setequal(b$Type, c("ARU", "UAS")), setequal(b$Error, c("TP", "FN", "FP")), !anyNA(b$sp), uniqueN(b$sp) == 95,
          b[, .N, keyby = .(Type, Error)]$N == c(403L, 202L, 1365L, 921L, 48L, 745L),
          b[Error == "TP", !anyNA(TimeMerlin) & !anyNA(TimeAndy)], b[Error == "FP", !anyNA(TimeMerlin) & all(is.na(TimeAndy))],
          b[Error == "FN", !anyNA(TimeAndy) & sum(!is.na(TimeMerlin)) == 1],     # one FN carries a detector time as well
          b[Type == "UAS", all(IS1min == 1)], all(b$IS1min %in% 0:1))
# records with no usable survey: one with no point
stopifnot(sum(is.na(b$Point)) == 1, b[is.na(Point), Code == "ARU_1_" & sp == "CEDW"])
b <- b[!is.na(Point)]
stopifnot(all(b$Code == paste(b$Type, b$visit, b$Point, sep = "_")))
secs <- function(x) { stopifnot(all(grepl("^[0-9]+:[0-9]{2}$", x[!is.na(x)]))); p <- tstrsplit(x, ":"); as.integer(p[[1]]) * 60L + as.integer(p[[2]]) }
b[, `:=`(t_human = secs(TimeAndy), t_birdnet = secs(TimeMerlin))]
LEN <- c(ARU = 600L, UAS = 60L)
stopifnot(b[Type == "ARU", max(t_human, t_birdnet, na.rm = TRUE)] == 598, b[Type == "UAS", max(t_human, t_birdnet, na.rm = TRUE)] == 60)

# the survey frame: 54 points, visits 1-2 of each method listed with their dates
hab <- fread(file.path(dir, "HabitatCovariates.csv"))
cov <- rbindlist(lapply(c(ARU = "ARUcovars.csv", UAS = "UAScovars.csv"), function(f) {
  x <- fread(file.path(dir, f)); stopifnot(identical(x$Point, hab$Point), !anyNA(x))
  melt(x, id.vars = "Point", measure.vars = list(Date = c("Date1", "Date2"), Time = c("Time1", "Time2"), Day = c("Day1", "Day2")), variable.name = "visit")
}), idcol = "Type")
cov[, `:=`(visit = as.integer(visit), date = as.Date(Date, origin = "1899-12-30"))]
stopifnot(nrow(hab) == 54, !anyDuplicated(hab$Point), !anyNA(hab), nrow(cov) == 216, all(format(cov$date, "%Y") == "2023"),
          range(cov[Type == "ARU", date]) == as.Date(c("2023-05-30", "2023-06-30")),
          cov[Type == "ARU", all(Day == as.integer(format(date, "%j")))], cov[Type == "UAS", all(Day == as.integer(format(date, "%j")) - 1L)],
          max(abs(hab$trees - hab$woodland - hab$treeline)) < 1e-6)

rec <- unique(b[, .(Point, Type, visit, Date, Start, NumOfYear)])          # one row per recording with records
stopifnot(nrow(rec) == 271, !anyDuplicated(rec[, .(Point, Type, visit)]),
          setequal(rec$Point, c(hab$Point, 12L)), rec[Point == 12, .N == 1 && Type == "UAS" && visit == 3 && Date == "#N/A"],
          rec[Point != 12, !any(Date == "#N/A")],
          identical(rec[Point != 12, .N, keyby = .(Type, visit)]$N, rep(54L, 5)))   # every frame point has all five recordings
rec[, date := as.Date(ifelse(Date == "#N/A", NA_character_, paste0(Date, "-2023")), "%d-%b-%Y")]
stopifnot(rec[Point != 12, !anyNA(date)], rec[!is.na(date), all(NumOfYear == as.integer(format(date, "%j")))])
m <- merge(cov, rec, by = c("Point", "Type", "visit"))
stopifnot(nrow(m) == 216, all(m$date.x == m$date.y))                               # covariate dates = BirdData dates
hm <- function(x) { p <- tstrsplit(x, ":"); as.integer(p[[1]]) + as.integer(p[[2]]) / 60 }
rec[, start_hour := round(ifelse(Start == "#N/A", NA_real_, suppressWarnings(hm(Start))), 3)]
m <- merge(cov, rec, by = c("Point", "Type", "visit"))
cat(sprintf("  covariate-file start time vs BirdData Start: max difference %.1f min\n", max(abs((m$Time - m$Date.x) * 24 - m$start_hour)) * 60))

# alpha codes
alpha <- fread(file.path(ECO_ROOT, "data", "aux", "bird_alpha_codes.csv"))[, .(code, commonName, scientificName)]
extra <- data.table(
  code = c("AMKE", "AMWO", "BHNU", "BLGR", "BOBO", "CLSW", "EAME", "EAWV", "EUST", "GRHE", "HOFI", "HOSP", "KILL", "NHWR", "OSPR",
           "PISI", "PUMA", "RHWO", "SAVS", "VESP", "VIRA", "WTSP"),
  commonName = c("American Kestrel", "American Woodcock", "Brown-headed Nuthatch", "Blue Grosbeak", "Bobolink", "Cliff Swallow",
                 "Eastern Meadowlark", "Eastern Warbling Vireo", "European Starling", "Green Heron", "House Finch", "House Sparrow",
                 "Killdeer", "Northern House Wren", "Osprey", "Pine Siskin", "Purple Martin", "Red-headed Woodpecker",
                 "Savannah Sparrow", "Vesper Sparrow", "Virginia Rail", "White-throated Sparrow"),
  scientificName = c("Falco sparverius", "Scolopax minor", "Sitta pusilla", "Passerina caerulea", "Dolichonyx oryzivorus",
                     "Petrochelidon pyrrhonota", "Sturnella magna", "Vireo gilvus", "Sturnus vulgaris", "Butorides virescens",
                     "Haemorhous mexicanus", "Passer domesticus", "Charadrius vociferus", "Troglodytes aedon", "Pandion haliaetus",
                     "Spinus pinus", "Progne subis", "Melanerpes erythrocephalus", "Passerculus sandwichensis", "Pooecetes gramineus",
                     "Rallus limicola", "Zonotrichia albicollis"))
UNDEFINED <- c("AGOL", "BAOW")
stopifnot(!any(extra$code %in% alpha$code), !any(UNDEFINED %in% c(alpha$code, extra$code)))
alpha <- rbind(alpha, extra)
stopifnot(setequal(setdiff(unique(b$sp), alpha$code), UNDEFINED), b[sp == "AGOL", .N] == 93, b[sp == "BAOW", .N] == 1)
b <- b[!sp %in% UNDEFINED]

# one row per recording x species: the pair UAS_3_12 x AMRE is entered twice (FN at 0:06 and 0:11); the first is kept
stopifnot(b[, .N, by = .(Code, sp)][N > 1, .N == 1 && Code == "UAS_3_12" && sp == "AMRE"])
b <- b[order(Code, sp, t_human)][!duplicated(paste(Code, sp))]

build <- function(type, TABLE, expect) {
  bb <- b[Type == type]; rr <- rec[Type == type]
  spp <- sort(bb[Error != "FP", unique(sp)])                       # recorded = confirmed by the observer at least once
  fp_only <- setdiff(unique(bb$sp), spp)
  grid <- CJ(i = seq_len(nrow(rr)), taxon = spp)
  grid[, `:=`(Point = rr$Point[i], visit = rr$visit[i], date = format(rr$date[i]), obs_start_hour = rr$start_hour[i])]
  long <- merge(grid, bb[, .(Point, visit, taxon = sp, Error, IS1min, t_human, t_birdnet)], by = c("Point", "visit", "taxon"), all.x = TRUE)
  long[, `:=`(y = as.integer(!is.na(Error) & Error != "FP"), y_raw = Error, obs_birdnet = as.integer(!is.na(t_birdnet)))]
  long[, `:=`(obs_ttd_s = ifelse(y == 1L, t_human, LEN[[type]]), obs_ttd_censored = 1L - y, obs_birdnet_time_s = t_birdnet)]
  if (type == "ARU") long[, obs_first_minute := ifelse(is.na(IS1min), 0L, IS1min)]
  long <- merge(long, hab[, .(Point, unit_dist_river_m = distriver, unit_dist_edge_m = edge, unit_woodland_pct = woodland,
                              unit_treeline_pct = treeline, unit_shrubs_pct = shrubs, unit_wetlands_pct = wetlands, unit_trees_pct = trees)],
                by = "Point", all.x = TRUE)
  long[, `:=`(unit = as.character(Point), occasion = visit)]
  long[, c("Point", "visit", "i", "Error", "IS1min", "t_human", "t_birdnet") := NULL]
  long <- order_eco(long)
  n_fp_dropped <- bb[sp %in% fp_only, .N]
  cat(sprintf("  %s: %d recordings, %d taxa, %d detector-only codes without rows (%d FP records)\n", type, nrow(rr), length(spp), length(fp_only), n_fp_dropped))
  stopifnot(nrow(long) == nrow(rr) * length(spp), nrow(rr) == expect$surveys, length(spp) == expect$taxa, length(fp_only) == expect$fp_codes,
            n_fp_dropped == expect$fp_records, sum(long$y) == bb[Error != "FP", .N], sum(long$y) == expect$dets,
            sum(long$obs_birdnet) == bb[!is.na(t_birdnet) & sp %in% spp, .N], long[y == 1, all(y_raw %in% c("TP", "FN"))],
            long[y == 0, all(is.na(y_raw) | y_raw == "FP")], !anyNA(long[unit != "12", .(date, obs_start_hour, unit_trees_pct)]))
  tx <- alpha[match(spp, code)]
  taxa <- make_taxa(tx$code, tx$scientificName, vernacularName = tx$commonName)
  taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
  print(taxa[is.na(taxon_iucnCategory) | !taxon_iucnCategory %in% c("LC", "NT"), .(taxon, scientificName, taxon_iucnCategory)])
  method <- if (type == "ARU") "stationary autonomous recording units (ARU), two 10-minute recordings per point" else
    "a drone-mounted recorder (UAS), three recordings of about 1 minute per point"
  other <- if (type == "ARU") "stergio_2026_pa_uas_birds_comm" else "stergio_2026_pa_aru_birds_comm"
  dataset <- list(
    title = sprintf("Bird detections in %s recordings at %d points in a mixed woodland site, Pennsylvania, May-June 2023",
                    if (type == "ARU") "stationary recorder" else "drone-mounted recorder", uniqueN(long$unit)),
    creator = "Stergio, Jake; Anderson, Katherine; Wilson, Andrew", pubDate = "2026-12-03",
    doi = "10.5061/dryad.wm37pvn4g", sourceURL = "https://doi.org/10.5061/dryad.wm37pvn4g",
    citation = "Stergio, J., Anderson, K., & Wilson, A. (2026). Data from: Highly efficient bird occupancy estimation with airborne bioacoustics [Dataset]. Dryad. https://doi.org/10.5061/dryad.wm37pvn4g",
    paperDOI = "10.22541/authorea.15003731/v1",
    intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = "Acoustic bird surveys at each of 54 points at a mixed woodland site in Pennsylvania, USA, in the 2023 breeding season, by two methods: two 10-minute recordings from stationary autonomous recording units and three recordings of about one minute from a recorder mounted on an unmanned aircraft. Each recording was run through an automated detector and reviewed by a human observer; the deposit lists every species either of them noted, classed as true positive, false negative or false positive. The authors fitted single-season occupancy models for 27 species by each method.",
    samplingProtocol = sprintf("Acoustic recordings by %s; each recording reviewed by a human observer and by an automated detector (BirdNET / Merlin). y = 1 where the observer confirmed the species in the recording.", method),
    samplingProtocolCode = "acoustic", occasionLength = if (type == "ARU") "10 minutes" else "about 1 minute",
    responseType = "detection", unitKind = "site", closure = "closed", occasionKind = "time", taxonInclusion = "recorded",
    surveyEvidence = expect$evidence,
    geographicCoverage = "A mixed woodland site in Pennsylvania, USA (no coordinates or site name deposited)", temporalCoverage = "2023-05/2023-06",
    notShipped = c(list(
      `AGOL, BAOW` = "94 records (AGOL 93, BAOW 1 in the deposit) under two codes that are not AOU / IBP alpha codes and that the deposit does not define",
      `detector-only species` = sprintf("%d false-positive records of %d species the automated detector flagged in this method's recordings and the observer never confirmed (not recorded, so not taxa of the table)", n_fp_dropped, length(fp_only)),
      `record with no point` = "one ARU visit-1 record (CEDW, FN) whose Code is 'ARU_1_'",
      `duplicate entry` = "UAS_3_12 x AMRE is entered twice (0:06 and 0:11); one row, the earlier time",
      `NumOfYear, Day1, Day2` = "day of year; the dates are shipped (UAScovars' Day columns are one less than the day of year of their dates)"),
      if (type == "UAS") list(IS1min = "1 on every UAS record")),
    notes = paste0("One of two tables from this deposit, one per recording method; the other is ", other, " (the same 54 points, different days). ",
      "y is the human observer's confirmation (the source's ground truth: Error TP or FN); obs_birdnet is the automated detector's call, 1 also on its false positives (y = 0, y_raw = FP), so a detector-based history is y_raw in (TP, FP). ",
      "The paper's full text could not be read; which call its occupancy models used, how its 27 species were chosen and whether the models used the whole recording are not stated in the deposit. ",
      "obs_ttd_s is seconds from the start of the recording to the observer's confirmation, the recording length where not confirmed (obs_ttd_censored = 1). ",
      if (type == "ARU") "obs_first_minute is the source's IS1min flag (the detection falls in the first minute, for comparison with the 1-minute drone recordings). " else
        "The authors' occupancy models used visits 1 and 2; visit 3 was used for sensitivity analyses (README). Point 12 has one recording (visit 3) with no date and no habitat covariates; it is not among the 54 points of the covariate files. ",
      "Taxa are the species the observer confirmed at least once by this method; AGOL (93 records over both methods) and BAOW (1) are undefined codes and have no rows. The README counts 55 points and 96 species; the files hold 54 points with covariates plus point 12, and 95 codes."))
  if (type == "UAS") dataset$surveyEvidenceNote <- "Visits 1 and 2: the 108 point-visits listed in UAScovars.csv, each of which has records. Visit 3 is in no survey list: a visit-3 recording is a survey where BirdData.csv has at least one record for it, so a recording in which nothing was noted would be absent; all 54 points of the covariate files have a visit-3 recording, and point 12 has one more."
  ds <- write_table(long, TABLE, dataset, taxa = taxa, script = SCRIPT)
  stage_dict_row(TABLE,
    description = sprintf("Detection/non-detection of %d bird species in %s at %d points at a mixed woodland site in Pennsylvania (May-June 2023), as confirmed by a human listener, with the automated detector's call, time to detection and seven habitat covariates per point.",
                          length(spp), if (type == "ARU") "two 10-minute stationary-recorder (ARU) recordings" else "three 1-minute drone-mounted (UAS) recordings", uniqueN(long$unit)),
    url = "https://doi.org/10.5061/dryad.wm37pvn4g",
    reference = "Stergio, J., Anderson, K., & Wilson, A. (2026). Highly efficient bird occupancy estimation with airborne bioacoustics. Authorea preprint.",
    doi_paper = "10.22541/authorea.15003731/v1", doi_data = "10.5061/dryad.wm37pvn4g",
    original_license = "CC0 1.0", derived_license = "CC0-1.0",
    notes = sprintf("One of two tables (ARU, UAS) from one deposit; sibling %s. Paper full text not read (403 to scripts). AGOL and BAOW are undefined codes and were dropped. Fetched as the Dryad version zip.", other),
    source_via = "Dryad")
  stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "Community occupancy",
    sampling_protocol = "acoustic", design = sprintf("Single-season (%s)", if (type == "ARU") "two visits" else "three visits"), realm = "Terrestrial", country = "USA",
    coordinates = "None in source",
    notes = sprintf("%s recordings; y = human-confirmed, obs_birdnet = automated call. Sibling table: %s.", if (type == "ARU") "Stationary recorder (ARU)" else "Drone-mounted recorder (UAS)", other),
    status = "tagged")
  invisible(ds)
}
build("ARU", "stergio_2026_pa_aru_birds_comm", list(surveys = 108L, taxa = 60L, fp_codes = 26L, fp_records = 46L, dets = 1697L, evidence = "sample_table"))
build("UAS", "stergio_2026_pa_uas_birds_comm", list(surveys = 163L, taxa = 63L, fp_codes = 1L, fp_records = 3L, dets = 1643L, evidence = "inferred"))
