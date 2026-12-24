#!/usr/bin/env Rscript
# Tables: ballard_2026_ross_adelie_ms       (the December 2026 rebuild of the encounter histories)
#         ballard_2026_ross_adelie_2025_ms  (the November 2025 table, as analysed in Dugger et al. 2026)
#         Adelie penguin multi-state (colony x breeding status) encounter histories, Cape Crozier,
#         Cape Royds, Cape Bird (Ross Island) and Beaufort Island, Antarctica, seasons 1994-95 to
#         2024-25.
# Source: USAP-DC dataset 602102, doi:10.15784/602102, version 1, published 2026-12-06. Ballard, G.,
#   Dugger, K. M., Schmidt, A. E., Lescroel, A. & Ainley, D. G. (2026). Adelie Penguin Multi-state
#   Encounter Histories, Ross Island, Antarctica, 1994-2025. U.S. Antarctic Program (USAP) Data
#   Center. Licence CC BY 4.0, read 2026-12-23 at https://api.datacite.org/dois/10.15784/602102
#   (rightsList: "Creative Commons Attribution 4.0 International", SPDX cc-by-4.0) and in the ISO
#   record https://www.usap-dc.org/metadata/isoxml/602102iso.xml ("Creative Commons Attribution
#   Only v4.0 Generic [CC BY 4.0]"); the deposit's own README says the same.
# MANUAL DOWNLOAD (reCAPTCHA): USAP-DC serves the files only after a reCAPTCHA, so this script
#   cannot fetch them. In a browser open https://www.usap-dc.org/view/dataset/602102 , choose
#   "Download all files", pass the reCAPTCHA, and save the zip (USAP-DC names it
#   usapdc_602102_download_<YYYYMMDD_HHMMSS>.zip, so the name differs per download) into
#   .cache/raw/ballard_2026_ross_adelie_ms/ . Save the landing-page metadata text beside it as
#   README_602102.txt. The zip holds usapdc_602102/R_encounter_history_output_2025-11-08.csv,
#   usapdc_602102/R_encounter_history_output_1994-2024_2026-12-10.csv and
#   usapdc_602102/README_encounter_histories.txt. The md5 of each of those three files and of
#   README_602102.txt is asserted below (downloaded 2026-12-24 02:17 UTC by Ben).
# Paper:  Dugger, K. M., Ballard, G., Barton, K., Lescroel, A., Lyver, P. O'B., Schmidt, A. E. &
#         Ainley, D. G. (2026). Age and colony variation in Adelie penguin metapopulation vital
#         rates: insights from a 25-year mark-recapture study. Frontiers in Ecology and Evolution
#         14, 1868960. doi:10.3389/fevo.2026.1868960 (title and authors checked on Crossref; not
#         read). It analysed the 2025 file: chicks banded at Royds, Bird and Crozier 1996-97 to
#         2020-21, less 282 chicks known to have died before fledging, with unsearched seasons and
#         geolocator seasons coded missing (README section 6).
# Data:   Both files have one row per marked bird and one column per season rs94..rs24 (1994-95 to
#         2024-25, a season named by the year it begins). Code: 0 not encountered; a two-letter
#         colony code alone (CR Crozier, RO Royds, BI Bird, BE Beaufort, XX unknown) = the season
#         the bird was marked, when not otherwise encountered; colony + status letter (P
#         pre-breeder, B breeder, N non-breeder) = encountered there. HA, ED, IN, FR, CO are
#         incidental resightings at other Ross Sea colonies. Records of dead birds are not
#         encounters.
#         2026 file (R_encounter_history_output_1994-2024_2026-12-10.csv): 54,071 birds; bandnumb,
#           avid (PIT id, 0 = none), mark_group, age (C/A/U), seas, origin, sex_g, rs94..rs24, lost,
#           found_dead, geo_seasons.
#         2025 file (R_encounter_history_output_2025-11-08.csv): 54,072 birds; type in place of
#           mark_group, no found_dead or geo_seasons; bandnumb is "0" (not empty) for 950 PIT-only
#           birds; age empty for 1,275 birds; one sex_g = "C".
#         THE LANDING-PAGE METADATA DISAGREES WITH THE FILES: README_602102.txt (and DataCite)
#         describe the 2026 version as 50,946 birds and seasons to 2020-21; the file deposited,
#         its name and the README inside the zip say 54,071 birds and seasons to 2024-25. The
#         files are followed.
#         How the two versions relate (asserted below): the 54,071 birds of the 2026 file are 54,071
#         of the 2025 file's 54,072 (matched on band number + PIT id); the extra 2025 row is a
#         PIT-only chick with no ids. 233 birds differ, each in one season: 199 SOUTH_BIRD birds
#         marked 2003 by a collaborating project gain the marking code XX (0 in 2025; 178 of them
#         have no encounter at all in the 2025 file), 23 seasons gain a Crozier record (weighbridge),
#         9 Crozier marking codes become CRP, and 2 records are removed. So neither file is rebuilt
#         from the other and both ship (processing guide: a second file ships once only if the
#         script rebuilds it exactly from the first).
# Mapping (standard E1-E5; E9 multi-state capture-recapture), the same for both tables:
#   unit = the bird: "B<band number>" where it has a band number unique in the file, else
#   "P<PIT id>" (the same bird has the same unit in both tables); unit_band and unit_pit hold the
#   ids as deposited. taxon = ADPE (Pygoscelis adeliae). period = season 1..31 (1994-95..2024-25,
#   __periods); no occasion. y = state code 1..24 (colony x status, stateCodes; 0 not encountered),
#   y_raw = the source code.
#   Rows (E4, E4.4). A bird's span at risk: from the season it was marked if marked as a chick
#   (age C), from the study's first season otherwise (adult or unknown age, caught in the wild);
#   to 2024-25, or to its last encounter if its band was found detached (lost = 1: the season of
#   loss is not deposited, so the last encounter is the last season the mark was known present).
#   Within the span a season is a row where a survey could have recorded the bird:
#     (a) a banded bird in 1998-99 to 2024-25, the seasons of band resighting (README section 1);
#     (b) a PIT-tagged bird in 1995-96 to 2024-25: the README dates the weighbridge summary from
#         1996-97, but 37 PIT-tagged birds have records in 1995-96 outside their marking season,
#         so the detections are believed and 1995-96 is included;
#     (c) any season with an encounter code (the marking season; two banded birds without a PIT
#         tag recorded in 1996-97 and 1997-98).
#   A banded bird without a PIT tag therefore has no rows in 1994-95 to 1997-98 other than (c):
#   nothing could have recorded it.
#   PARTLY SEARCHED SEASONS. Cape Bird was not searched 2014-15 to 2021-22 and Beaufort Island was
#   searched only 2001-02 to 2006-07 and 2008-09 (README section 3; the file agrees: no
#   resighting at either colony outside those seasons, asserted). A bird may be seen at any
#   colony, and Crozier and Royds were searched every season from 1998-99, so every such season is
#   a survey of every bird: the rows are kept, y = 0 means not recorded at any colony searched
#   that season, and __periods lists the states not surveyed (states_not_surveyed), as in
#   sossover_2026_outerbanks_coyote_ms ("a missing state, not a missing survey"). The standard
#   has no clause for this; see the report. surveyEvidence = inferred (the search coverage is
#   README prose, not a deposited effort table; USAP-DC 602101 holds
#   resight_effort_by_colony_season, not fetched).
#   Covariates: unit_mark_group (2026) / unit_band_type (2025), unit_age_marked, unit_season_marked,
#   unit_origin, unit_sex, unit_has_band, unit_has_pit, unit_band_lost; 2026 only: unit_found_dead
#   (band recovered from a dead bird or a chick dead before fledging; no season deposited, so it
#   is a unit covariate and the history is not cut; live encounters only are y) and
#   period_geolocator (1 in a season the bird carried a geolocator). obs_marking_season = 1 on the
#   row of the season the bird was marked.
#   2025 table only: the 1,275 birds with an empty age take the age class the 2026 file gives the
#   same bird (1,060 C, 200 U, 15 A), flagged unit_age_from_2026 = 1, so that a bird banded as a
#   chick has no rows before it hatched.
#   NOT shipped: birds with no encounter in a file (178 in the 2025 file, plus its one bird with no
#   ids, whose only record is its marking season: it cannot be named as a unit or linked).
#   E7: Pygoscelis adeliae is LC (asserted); no coordinates in the table (four named colonies).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SCRIPT <- "data/ballard_2026_ross_adelie_ms.R"
T26 <- "ballard_2026_ross_adelie_ms"
T25 <- "ballard_2026_ross_adelie_2025_ms"
DOI <- "10.15784/602102"; URL <- "https://www.usap-dc.org/view/dataset/602102"

# ---- the manually downloaded files ----------------------------------------------------------
dir <- file.path(RAW_DIR, T26)
zip <- list.files(dir, "^usapdc_602102_download_[0-9]{8}_[0-9]{6}\\.zip$", full.names = TRUE)
if (length(zip) != 1L || !file.exists(file.path(dir, "README_602102.txt")))
  stop("Manual download needed (reCAPTCHA): from ", URL, " save usapdc_602102_download_<stamp>.zip and README_602102.txt into ", dir)
F25 <- "usapdc_602102/R_encounter_history_output_2025-11-08.csv"
F26 <- "usapdc_602102/R_encounter_history_output_1994-2024_2026-12-10.csv"
FRD <- "usapdc_602102/README_encounter_histories.txt"
stopifnot(setequal(unzip(zip, list = TRUE)$Name, c(F25, F26, FRD)))
ex <- file.path(dir, "unzipped")
if (!all(file.exists(file.path(ex, c(F25, F26, FRD))))) unzip(zip, exdir = ex)
md5 <- function(f) unname(tools::md5sum(f))
stopifnot(md5(file.path(ex, F25)) == "fba69a6f69766e20ae85d18ad5ef3f08",
          md5(file.path(ex, F26)) == "aa70f18c3abf106833f6ce8672e392a7",
          md5(file.path(ex, FRD)) == "4632376222818929132062f2f0b8c632",
          md5(file.path(dir, "README_602102.txt")) == "d89e1a6fe12a8eeed7702e30906e7eaa")
readme <- paste(readLines(file.path(ex, FRD), warn = FALSE, encoding = "UTF-8"), collapse = " ")
readme <- gsub("\\s+", " ", readme)
has <- function(s) grepl(s, readme, fixed = TRUE)
stopifnot(has("Creative Commons Attribution 4.0 International (CC BY 4.0)"),
          has("band resightings at all colonies, 1998-99 to 2024-25"),
          has("Cape Crozier weighbridge subcolony, 1996-97 to 2018-19"),
          has("a 0 does not mean a colony was searched. Cape Bird was searched regularly through 2013-14, not at all from 2014-15 through 2021-22, and only briefly from 2022-23 to 2024-25"),
          has("Beaufort Island was searched only in 2001-02 through 2006-07 and 2008-09"),
          has("Resighting records of dead birds (DEAD, DNF) are not counted as encounters"),
          has("54,071 birds marked from 1994-95 to 2024-25"), has("further processing by the authors, in Dugger et al. (2026): 54,072 birds"))
# the landing-page text describes a different 2026 file (header: "Data")
landing <- gsub("\\s+", " ", paste(readLines(file.path(dir, "README_602102.txt"), warn = FALSE), collapse = " "))
stopifnot(grepl("The 2026 version (50,946 birds, seasons 1994-95 to 2020-21)", landing, fixed = TRUE))

# ---- read ------------------------------------------------------------------------------------
YRS <- 1994:2024; RS <- paste0("rs", substr(YRS, 3, 4)); NP <- length(YRS)
rd <- function(f) fread(file.path(ex, f), colClasses = "character", na.strings = NULL, encoding = "UTF-8")
a <- rd(F25); b <- rd(F26)
stopifnot(identical(names(a), c("bandnumb", "type", "age", "avid", "seas", "origin", "sex_g", RS, "lost")),
          identical(names(b), c("bandnumb", "avid", "mark_group", "age", "seas", "origin", "sex_g", RS, "lost", "found_dead", "geo_seasons")),
          nrow(a) == 54072L, nrow(b) == 54071L,
          sum(a$bandnumb == "0") == 950L, sum(a$bandnumb == "") == 19L, sum(b$bandnumb == "") == 968L, !any(b$bandnumb == "0"),
          !any(a$avid == ""), !any(b$avid == ""))
a[bandnumb == "0", bandnumb := ""]                       # the 2025 file's "0" is no band (all PIT-only WB birds)
stopifnot(all(a[bandnumb == "", type] == "WB"))
a[, key := paste(bandnumb, avid)]; b[, key := paste(bandnumb, avid)]
stopifnot(!anyDuplicated(a$key), !anyDuplicated(b$key), all(b$key %in% a$key), sum(!a$key %in% b$key) == 1L,
          a[!key %in% b$key, bandnumb == "" && avid == "0" && type == "WB" && age == "C" && seas == "2016"])

# state codes, common to both tables
COL <- c(CR = "Cape Crozier", RO = "Cape Royds", BI = "Cape Bird", BE = "Beaufort Island")
STAT <- c(P = "pre-breeder (seen, not yet known to have bred)", B = "breeder (at least one egg or chick)",
          N = "non-breeder (seen after first known breeding, not breeding)")
CODES <- c(as.vector(t(outer(names(COL), c("", "P", "B", "N"), paste0))),
           "HAP", "EDP", "EDB", "INP", "INB", "FRP", "COP", "XX")
OTHER <- c(HA = "Cape Hallett", ED = "Edmonson Point", IN = "Inexpressible Island", FR = "Franklin Island", CO = "Coulman Island")
code_label <- function(cd) {
  cc <- substr(cd, 1, 2); s <- substr(cd, 3, 3)
  if (cd == "XX") return("marked that season, colony unknown, not otherwise encountered (XX)")
  place <- if (cc %in% names(COL)) COL[[cc]] else paste0(OTHER[[cc]], " (incidental resighting)")
  if (s == "") sprintf("marked at %s that season, not otherwise encountered (%s)", place, cd)
  else sprintf("encountered at %s, %s (%s)", place, STAT[[s]], cd)
}
stopifnot(length(CODES) == 24L, !anyDuplicated(CODES))
BAND_FROM <- 1998L      # band resightings at all colonies from 1998-99 (README section 1)
PIT_FROM  <- 1995L      # PIT-tag records: README 1996-97; the file has 37 in 1995-96 (asserted in build())
BIRD_GAP  <- 2014:2021  # Cape Bird not searched (README section 3)
BEAU_YRS  <- c(2001:2006, 2008L)   # the only seasons Beaufort Island was searched

build <- function(x, version) {
  is26 <- version == "2026"
  H <- as.matrix(x[, ..RS]); n <- nrow(x)
  stopifnot(all(H %in% c("0", CODES)))
  si <- match(x$seas, YRS)                               # marking season index (NA: one bird, no season)
  stopifnot(sum(is.na(si)) == 1L, x[is.na(si), avid] == "711000754", all(x$age_use %in% c("A", "C", "U")),
            all(x$origin %in% c("CROZ", "ROYD", "BIRD", "BEAU", "SOUTH_BIRD")), all(x$lost %in% c("0", "1")))
  has_band <- x$bandnumb != ""; has_pit <- x$avid != "0"
  nz <- H != "0"
  first <- apply(nz, 1, function(v) if (any(v)) which(v)[1] else NA_integer_)
  last  <- apply(nz, 1, function(v) if (any(v)) max(which(v)) else NA_integer_)
  # a two-letter code (marked, not otherwise encountered) occurs only in the marking season
  two <- which(nchar(H) == 2, arr.ind = TRUE)
  stopifnot(all(two[, 2] == si[two[, 1]]))
  # chicks: nothing before the marking season
  ck <- x$age_use == "C" & !is.na(first)
  stopifnot(all(first[ck] >= si[ck]))
  # search coverage, against the file. A resighting = a three-letter code outside the marking season.
  e <- as.data.table(which(nz, arr.ind = TRUE)); setnames(e, c("i", "j"))
  e[, `:=`(code = H[cbind(i, j)], yr = YRS[j], mark = !is.na(si[i]) & j == si[i], pit = has_pit[i], band = has_band[i])]
  rs3 <- e[nchar(code) == 3 & !mark]
  rs3[, col := substr(code, 1, 2)]
  stopifnot(nrow(rs3[col == "BI" & yr %in% BIRD_GAP]) == 0L,
            identical(sort(unique(rs3[col == "BE", yr])), BEAU_YRS),
            all(BAND_FROM:2024 %in% rs3[col == "CR", yr]), all(BAND_FROM:2024 %in% rs3[col == "RO", yr]),
            all(setdiff(BAND_FROM:2024, BIRD_GAP) %in% rs3[col == "BI", yr]),
            # before 1998-99: PIT-tagged birds only, from 1995-96, bar two banded birds
            nrow(rs3[yr < PIT_FROM]) == 0L, rs3[yr == 1995L, .N] == 37L, rs3[yr == 1995L, all(pit)],
            rs3[yr < BAND_FROM & !pit, .N] == 2L, identical(rs3[yr < BAND_FROM & !pit, yr], 1996:1997),
            # PIT-only birds are only ever recorded at Crozier
            all(substr(H[!has_band, ][H[!has_band, ] != "0"], 1, 2) == "CR"),
            # a lost band: none of those birds has a PIT tag, so the history ends with the band
            all(!has_pit[x$lost == "1"]), sum(x$lost == "1") == 25L)

  # unit ids
  dupband <- x$bandnumb %in% x$bandnumb[has_band & duplicated(x$bandnumb)]
  unit <- ifelse(has_band & !dupband, paste0("B", x$bandnumb), paste0("P", x$avid))
  keep_bird <- !is.na(first)                             # never encountered in this file: not a unit (E4.4)
  noid <- !has_band & !has_pit
  keep_bird <- keep_bird & !noid
  stopifnot(!anyDuplicated(unit[keep_bird]), all(has_pit[!(has_band & !dupband)] | noid[!(has_band & !dupband)]))

  start <- ifelse(x$age_use == "C", si, 1L)
  stopifnot(!anyNA(start[keep_bird]))
  end <- ifelse(x$lost == "1", last, NP)
  g <- CJ(i = which(keep_bird), j = seq_len(NP))
  g[, `:=`(yr = YRS[j], code = H[cbind(i, j)])]
  g <- g[j >= start[i] & j <= end[i] &
         (code != "0" | (has_band[i] & yr >= BAND_FROM) | (has_pit[i] & yr >= PIT_FROM))]
  stopifnot(nrow(g[code != "0"]) == sum(nz[keep_bird, ]))   # every encounter of a kept bird has its row
  sexmap <- c(M = "male", F = "female")
  long <- g[, .(unit = unit[i], taxon = "ADPE", y = match(code, c("0", CODES)) - 1L, y_raw = code, period = j,
                unit_band = fifelse(has_band[i], x$bandnumb[i], NA_character_),
                unit_pit = fifelse(has_pit[i], x$avid[i], NA_character_),
                unit_grp = if (is26) x$mark_group[i] else x$type[i],
                unit_age_marked = x$age_use[i],
                unit_season_marked = as.integer(x$seas[i]),
                unit_origin = x$origin[i],
                unit_sex = unname(sexmap[x$sex_g[i]]),
                unit_has_band = as.integer(has_band[i]), unit_has_pit = as.integer(has_pit[i]),
                unit_band_lost = as.integer(x$lost[i]),
                obs_marking_season = as.integer(!is.na(si[i]) & j == si[i]))]
  setnames(long, "unit_grp", if (is26) "unit_mark_group" else "unit_band_type")
  if (is26) {
    geo <- strsplit(x$geo_seasons, ";", fixed = TRUE)
    stopifnot(all(x$found_dead %in% c("0", "1")), all(unlist(geo) %in% as.character(2016:2019)), sum(lengths(geo) > 0) == 239L)
    gl <- data.table(i = rep(seq_len(n), lengths(geo)), yr = as.integer(unlist(geo)), geo = 1L)
    g2 <- merge(g[, .(i, yr, ord = .I)], gl, by = c("i", "yr"), all.x = TRUE)[order(ord)]
    long[, `:=`(unit_found_dead = as.integer(x$found_dead[g$i]), period_geolocator = fifelse(is.na(g2$geo), 0L, 1L))]
    stopifnot(sum(long$period_geolocator) == nrow(gl[i %in% which(keep_bird)]))   # every geolocator season is a row
  } else {
    long[, unit_age_from_2026 := as.integer(x$age[g$i] == "")]
  }
  long <- order_eco(long)

  srcs <- function(y) paste(c("marking",
    if (y == 1995) "records of PIT-tagged birds (source not named in the README)",
    if (y >= 1996 && y <= 2018) "weighbridge annual summary (PIT-tagged birds, Cape Crozier)",
    if (y >= BAND_FROM) "band resighting",
    if (y >= 2016) "weighbridge nest monitoring (Cape Crozier)",
    if (y >= 2018) "automated weighbridge detections (PIT-tagged birds, Cape Crozier)"), collapse = "; ")
  searched <- function(y) c("CR", "RO", if (!y %in% BIRD_GAP) "BI", if (y %in% BEAU_YRS) "BE")
  st_of <- function(cc) paste(match(paste0(rep(cc, each = 3), c("P", "B", "N")), CODES), collapse = ";")
  periods <- data.table(period = seq_len(NP), season = sprintf("%d-%02d", YRS, (YRS + 1) %% 100), year = YRS,
    start_date = sprintf("%d-07-01", YRS), end_date = sprintf("%d-06-30", YRS + 1L),
    sources = vapply(YRS, srcs, ""),
    band_resighting = as.integer(YRS >= BAND_FROM),
    colonies_searched = vapply(YRS, function(y) if (y >= BAND_FROM) paste(searched(y), collapse = ";") else "", ""),
    colonies_not_searched = vapply(YRS, function(y) if (y >= BAND_FROM) paste(setdiff(names(COL), searched(y)), collapse = ";") else "", ""),
    states_surveyed = vapply(YRS, function(y) if (y >= BAND_FROM) st_of(searched(y)) else "", ""),
    states_not_surveyed = vapply(YRS, function(y) if (y >= BAND_FROM) {
      ns <- setdiff(names(COL), searched(y))
      paste(c(if (length(ns)) sprintf("%s (%s)", st_of(ns), paste(COL[ns], collapse = ", ")),
              "17;18;19;20;21;22;23 (other Ross Sea colonies, incidental resightings only)"), collapse = "; ")
    } else "all resighting states for birds without a PIT tag (no band resighting this season)", ""),
    n_rows = as.integer(table(factor(long$period, seq_len(NP)))),
    n_marked = as.integer(table(factor(long[obs_marking_season == 1L, period], seq_len(NP)))),
    n_resighted = as.integer(table(factor(long[y > 0 & nchar(y_raw) == 3 & obs_marking_season == 0L, period], seq_len(NP)))))
  list(long = long, periods = periods, n_file = n, n_never = sum(is.na(first)), n_noid = sum(noid & !is.na(first)))
}

# ---- how the two versions relate (header) ----------------------------------------------------
m <- merge(a, b, by = "key", suffixes = c(".a", ".b"))
Ha <- as.matrix(m[, paste0(RS, ".a"), with = FALSE]); Hb <- as.matrix(m[, paste0(RS, ".b"), with = FALSE])
df <- Ha != Hb
chg <- table(paste(Ha[df], Hb[df], sep = ">"))
stopifnot(nrow(m) == 54071L, sum(rowSums(df) > 0) == 233L, sum(df) == 233L,
          identical(as.vector(chg[c("0>XX", "0>CRN", "0>CRP", "CR>CRP", "BIP>0", "CR>0")]), c(199L, 9L, 14L, 9L, 1L, 1L)),
          sum(m$age.a != m$age.b) == 1276L, sum(m$seas.a != m$seas.b) == 1L, sum(m$sex_g.a != m$sex_g.b) == 2L,
          all(m$origin.a == m$origin.b), all(m$lost.a == m$lost.b),
          m[age.a == "", .N] == 1275L, identical(as.vector(table(m[age.a == "", age.b])[c("A", "C", "U")]), c(15L, 1060L, 200L)),
          sum(a$sex_g == "C") == 1L)
# age class used for the span at risk: the file's own; the 2025 file's empty ages from the 2026 file
b[, age_use := age]
a[, age_use := age]
a[age == "", age_use := b$age[match(key, b$key)]]
a[is.na(age_use) | age_use == "", age_use := "U"]
stopifnot(all(a$age_use %in% c("A", "C", "U")))
r26 <- build(b, "2026")
r25 <- build(a, "2025")
stopifnot(r26$n_never == 0L, r26$n_noid == 0L, r25$n_never == 178L, r25$n_noid == 1L,
          uniqueN(r26$long$unit) == 54071L, uniqueN(r25$long$unit) == 54072L - 178L - 1L,
          all(r25$long$unit %in% r26$long$unit),
          uniqueN(r25$long[unit_age_from_2026 == 1L, unit]) == 1275L - 178L)
for (r in list(r26, r25)) cat(sprintf("  %d rows, %d birds, %d encounters\n", nrow(r$long), uniqueN(r$long$unit), sum(r$long$y > 0)))

taxa <- make_taxa("ADPE", "Pygoscelis adeliae", vernacularName = "Adelie penguin")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "LC"))      # E7: not flagged

# ---- metadata --------------------------------------------------------------------------------
CITE <- "Ballard, G., Dugger, K. M., Schmidt, A. E., Lescroel, A., & Ainley, D. G. (2026). Adelie Penguin Multi-state Encounter Histories, Ross Island, Antarctica, 1994-2025 [Data set]. U.S. Antarctic Program (USAP) Data Center. https://doi.org/10.15784/602102"
PAPER <- "Dugger, K. M., Ballard, G., Barton, K., Lescroel, A., Lyver, P. O'B., Schmidt, A. E., & Ainley, D. G. (2026). Age and colony variation in Adelie penguin metapopulation vital rates: insights from a 25-year mark-recapture study. Frontiers in Ecology and Evolution, 14, 1868960."
SE_NOTE <- paste0(
  "The deposited history does not distinguish not searched from not seen (README: 'a 0 does not mean a colony was searched'); the survey set is rebuilt from the README's statements, checked against the file. ",
  "A bird has a row in a season within its span at risk (from marking for a chick, from 1994-95 for a bird of adult or unknown age, E4.4; to the last encounter for a bird whose band was found detached) when a source could have recorded it: band resighting, 1998-99 to 2024-25, for a banded bird; PIT-tag records, 1995-96 to 2024-25, for a PIT-tagged bird (the README dates the weighbridge summary from 1996-97; 37 PIT-tagged birds are recorded in 1995-96, and the detections are believed); and any season with an encounter code, including the marking season. ",
  "Banded birds without a PIT tag have no rows in 1994-95 to 1997-98 apart from their marking season and two resightings. ",
  "Partly searched seasons keep their rows: Cape Bird was not searched in 2014-15 to 2021-22 and Beaufort Island was searched only in 2001-02 to 2006-07 and 2008-09, while Crozier and Royds were searched every season from 1998-99, so y = 0 means not recorded at any colony searched that season, not absent from an unsearched one. __periods lists, per season, the colonies searched and the states not surveyed (states_not_surveyed); treat those states as undetectable (p = 0) or the season as missing for birds that may have been there, as the authors did. ",
  "PIT-only birds (unit_has_band = 0) can be recorded only at the Cape Crozier weighbridge subcolony.")
mk_dataset <- function(r, version) {
  is26 <- version == "2026"
  nb <- uniqueN(r$long$unit); used <- sort(unique(r$long$y))
  sc <- c(list(`0` = "not encountered at any colony searched that season"), setNames(lapply(CODES[used[used > 0]], code_label), used[used > 0]))
  other <- if (is26) T25 else T26
  list(
    title = sprintf("Adelie penguin multi-state (colony x breeding status) encounter histories of %s marked birds, Ross Island and Beaufort Island, Antarctica, 1994-95 to 2024-25 (%s)",
                    format(nb, big.mark = ","), if (is26) "December 2026 rebuild" else "November 2025 version, as analysed in Dugger et al. 2026"),
    creator = "Ballard, Grant; Dugger, Katie M.; Schmidt, Annie E.; Lescroel, Amelie; Ainley, David G.",
    pubDate = "2026", doi = DOI, sourceURL = "https://doi.org/10.15784/602102", paperDOI = "10.3389/fevo.2026.1868960",
    citation = CITE,
    intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
    abstract = paste0("One state per marked Adelie penguin per austral-summer season, 1994-95 to 2024-25, for birds flipper-banded or PIT-tagged at Cape Crozier, Cape Royds and Cape Bird (Ross Island) and Beaufort Island, Ross Sea: the colony where the bird was recorded and whether it was a pre-breeder, a breeder or a non-breeder, compiled from band resightings, nest monitoring and the Cape Crozier weighbridge. Built for multi-state mark-recapture models of survival, recruitment, breeding propensity and movement among colonies. ",
      if (is26) "This is the version rebuilt in December 2026 with revised processing and corrected inventories; it adds the marking group, a dead-recovery flag and geolocator seasons."
      else "This is the table built in November 2025, from which Dugger et al. (2026) analysed chicks banded 1996-97 to 2020-21."),
    samplingProtocol = "Chicks and some adults marked each season with numbered stainless-steel flipper bands (a subset at Cape Crozier with PIT tags); bands read through binoculars on foot searches of the colonies each breeding season (November to January), banded birds' nests monitored, and PIT tags read by the weighbridge at the entrance of one Cape Crozier subcolony; records collapsed to one code per bird per season (first colony recorded, and breeding status).",
    samplingProtocolCode = "tag_resight", responseType = "state", unitKind = "individual",
    stateCodes = sc, stateKind = c("biological_state", "location"),
    closure = "none", closureNote = "one state per bird per breeding season; open between seasons (multi-state capture-recapture: survival, recruitment, breeding propensity, movement among colonies)",
    periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
    surveyEvidence = "inferred", surveyEvidenceNote = SE_NOTE,
    temporalCoverage = "1994/2025",
    geographicCoverage = "Adelie penguin colonies at Cape Crozier (77.45 S, 169.23 E), Cape Royds (77.55 S, 166.17 E) and Cape Bird (77.22 S, 166.47 E), Ross Island, and Beaufort Island (76.97 S, 166.90 E), Ross Sea, Antarctica; a few incidental resightings at Cape Hallett, Edmonson Point, Inexpressible Island, Franklin Island and Coulman Island",
    covariateNote = paste0("unit_band and unit_pit: the flipper band number and PIT tag id as deposited (NA where none). ",
      if (is26) "unit_mark_group: CHICK_BAND banded as a chick in this study, CHICK_PIT PIT-tagged as a chick, ADULT marked as an adult, OTHER marked by collaborating projects or of unknown origin. "
      else "unit_band_type: the original banding type (CHIC chick, BREF adult, WB PIT-tagged at the weighbridge subcolony, SCII adults banded at Cape Bird 2003-04, Craig_Millar / Joe_Waas / FIONA / EMMA collaborating projects, RANDOM unknown). ",
      "unit_age_marked: C chick, A adult, U unknown. unit_season_marked: the year the marking season began. unit_origin: colony where marked (SOUTH_BIRD = southern segment of Cape Bird). unit_sex: from field cues (weighbridge summary, copulation records, sex at marking), may be wrong; NA = unknown. unit_band_lost: the band was found detached in some season (the history ends at the last encounter). obs_marking_season: 1 on the row of the season the bird was marked. ",
      if (is26) "unit_found_dead: the band was recovered from a dead bird or from a chick that died before fledging, in a season the source does not give: an outcome known after the fact, not a predictor, and the history is not cut. period_geolocator: 1 in a season the bird carried a leg-mounted geolocator (2016-17 to 2019-20; the authors censored 2016-17 to 2018-19)."
      else "unit_age_from_2026: 1 where the 2025 file has no age class and unit_age_marked is the class the December 2026 file gives the same bird."),
    notShipped = c(
      if (!is26) list(never_encountered = "178 birds of the 2025 file with no encounter code in any season (banded by a collaborating project at southern Cape Bird in 2003; the 2026 file gives them the marking code XX), and one PIT-only chick marked 2016 with neither a band number nor a PIT id, whose only record is its marking season"),
      list(source_resightings = "the band resightings, inventories and search effort by colony and season behind these histories are USAP-DC 602101 (doi:10.15784/602101), a separate deposit, not fetched")),
    notes = paste0(
      if (is26) sprintf("The deposit holds two versions; this is the December 2026 rebuild. The November 2025 table, which Dugger et al. (2026) analysed, is %s: the same birds (all 54,071 here are in the 2025 file, matched on band number and PIT id; units agree across the tables), and 233 birds differ in one season each (199 marked 2003 at southern Cape Bird gain the marking code XX, 23 gain a Cape Crozier record, 9 Crozier marking codes become pre-breeder records, 2 records are removed); 1,276 age classes, 2 sexes and 1 marking season also differ. ", other)
      else sprintf("The deposit holds two versions; this is the November 2025 table, the one Dugger et al. (2026) analysed (restricted to chicks banded at Royds, Bird and Crozier 1996-97 to 2020-21, less 282 chicks known to have died before fledging, with unsearched seasons and geolocator seasons coded missing). The December 2026 rebuild, with corrected inventories, a dead-recovery flag and geolocator seasons, is %s: the same birds (units agree across the tables) and 233 birds differing in one season each. One sex code 'C' in the file is shipped as NA. ", other),
      "The landing page and DataCite describe the 2026 version as 50,946 birds and seasons to 2020-21; the deposited file and its README have 54,071 birds and seasons to 2024-25, and the file is followed. ",
      "Seasons are named by the year they begin (period 1 = 1994-95). The colony of a season is the first colony recorded that season; seasons known only from the weighbridge summary before 2016-17 are assigned to the colony where the bird was marked. Records of dead birds are not encounters. ",
      "Rows before a bird's first encounter (birds of adult or unknown age) are y = 0; drop them to condition on first capture, as MARK does. To approximate the published sample",
      if (is26) " select unit_mark_group = CHICK_BAND, unit_origin CROZ, ROYD or BIRD, unit_season_marked 1996 to 2020, unit_found_dead = 0, periods 3 to 27." else " select unit_band_type = CHIC, unit_origin CROZ, ROYD or BIRD, unit_season_marked 1996 to 2020, periods 3 to 27 (the 282 chicks the authors removed are not identified in this file)."))
}

out <- list()
for (v in c("2026", "2025")) {
  r <- if (v == "2026") r26 else r25; TABLE <- if (v == "2026") T26 else T25
  ds <- write_table(r$long, TABLE, mk_dataset(r, v), taxa = taxa, periods = r$periods, script = SCRIPT)
  nb <- format(uniqueN(r$long$unit), big.mark = ",")
  stage_dict_row(TABLE,
    description = sprintf("Multi-state encounter histories (colony x pre-breeder / breeder / non-breeder) of %s flipper-banded or PIT-tagged Adelie penguins at Cape Crozier, Cape Royds, Cape Bird and Beaufort Island, Ross Sea, Antarctica, seasons 1994-95 to 2024-25 (%s).",
                          nb, if (v == "2026") "December 2026 rebuild, with dead-recovery flag and geolocator seasons" else "November 2025 version, as analysed in Dugger et al. 2026"),
    url = "https://doi.org/10.15784/602102", reference = PAPER,
    doi_paper = "10.3389/fevo.2026.1868960", doi_data = DOI,
    original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
    notes = sprintf("Manual download (reCAPTCHA). Two versions of one deposit; the other is %s. Cape Bird (2014-15 to 2021-22) and Beaufort Island (most seasons) were not searched: __periods states_not_surveyed.", if (v == "2026") T25 else T26),
    source_via = "USAP-DC (browser download, reCAPTCHA)")
  stage_tag_row(TABLE, ds, taxon_group = "Birds",
    model_family = "Multi-state capture-recapture (colony x breeding status: survival, recruitment, breeding propensity, movement)",
    sampling_protocol = "tag_resight", design = "Multi-session (31 breeding seasons), four colonies", realm = "Marine",
    country = "ATA", coordinates = "None in source (four named colonies; their positions are in geographicCoverage)",
    notes = "Individuals as unit; flipper bands and PIT tags; unsearched colony-seasons listed in __periods.")
}
