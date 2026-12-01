#!/usr/bin/env Rscript
# Table:  jordan_2026_botswana_wilddog_grid_scr
# Source: Dryad doi:10.5061/dryad.h9w0vt4xq, version 476612 (version 6, published 2026-11-23), licence CC0 1.0 as
#         shown on the Dryad dataset page (asserted from the cached dataset JSON). Jordan, N., Claase, M., Kotze, R.,
#         Loureiro De Sousa, L., Cherry, M., Apps, P., Loveridge, A., Aebischer, T., Tabiti, P., Brack, P. & McNutt, T.
#         "African wild dog population density estimates from scent-marking site and standard grid surveys".
# Paper:  "Scent-marking site surveys produce accurate population density and demographic estimates for endangered
#         African wild dogs" (the README's title; no paper DOI linked from the deposit, not read for this script).
#         Dryad abstract: two concurrent camera-trap surveys in northern Botswana over 59 days in the wet season,
#         06/10/2020 to 02/12/2020: latrine (scent-marking site) cameras at 23 sites, and a standard grid of 82 sites
#         with paired cameras 3-4 km apart. README: the grid had 164 cameras at 82 sites (photographs), the marking
#         site survey 35 cameras at 23 sites (videos); adult wild dogs identified from coat patterns; secr.
# Data:   CaptureWDad_grid.txt: secr capture file ('/'-separated; Session SantWD, Id, Occasion, Detector, Sex, Age),
#           99 rows, 39 individuals, all adults, one row per individual x occasion (no repeats: max 1 per
#           individual x detector x day although the authors fit count detectors). Occasion = a 24 h period from
#           midday to midday, 1..59.
#         TrapsWD_grid.txt: 82 grid sites: Detector, x, y (UTM metres to 0.01 m; zone 35S by position, the array
#           centroid falling at about 19.5 S, 23.7 E, asserted) and columns 1..59 = the site operated (at least one
#           of its two cameras working; 1) or not (0) on each day: the secr usage, 4,499 of 4,838 site-days.
#         Traps_grid.txt: the same 82 sites and coordinates without usage (the authors' plotting file; asserted
#           identical to the first three columns of TrapsWD_grid.txt).
#         CaptureWDad_latr.txt (270 rows, 45 ids incl. 4 pups), Traps_latr.txt (23 latrine sites, coordinates
#           rounded by the source to 1 km in UTM 34S): the latrine survey. The README and the authors' script also
#           name TrapsWD_latr.txt, the latrine sites' daily operation (usage), which is NOT in the deposit.
#         MaskWD26km_grid.csv, MaskWD26km_latr.csv: secr habitat masks (26 km buffer, habitat = 1), model input.
#         awd_secr_comparison_Final.R: the authors' secr analysis (read.capthist(..., detector = "count",
#           fmt = "trapID") on the capture and TrapsWD files, null and trap-response models, 8-trap subsampling).
# Mapping (E9 experimental, SCR; daily occasions): unitKind individual, responseType count (the authors' secr
#   count detector; y = the individual's capture-file rows at the site that day, observed 0 or 1), unit = Id,
#   taxon = LYCPIC, trap = grid site (Detector), occasion = day 1..59. No date column: the abstract's dates
#   (06/10/2020 to 02/12/2020, 58 days inclusive) do not give 59 midday-to-midday periods, so the mapping of
#   occasion to calendar day is not recoverable. unit_sex = F / M from the capture file (constant per id,
#   asserted). Survey evidence: effort_table, the deposited usage matrix: a site-day is surveyed iff marked 1
#   (4,499), every capture falls on an operated site-day (asserted); every individual has a row at every
#   surveyed site-day (39 x 4,499 = 175,461 rows).
#   One table per survey design: the latrine survey would be a second table, but is not built: without
#   TrapsWD_latr.txt the latrine sites' operated days are not in the deposit, and the grid's own usage (93% of
#   site-days, with gaps at start and end) shows they cannot be assumed to be all 59 days (protocol-only zeros
#   ruling, E4). The script asserts the file is absent, so a new deposit version that adds it fails loudly.
#   Individual ids are numbered per survey: 36 grid ids reappear as latrine ids, 19 of them with the other
#   sex (asserted), so ids do not link the two surveys.
#   Coordinates (E7): Lycaon pictus is IUCN EN (native range); the grid coordinates are to 0.01 m, so site
#   positions are centred on the array centroid (local metres; UTM withheld), the centroid given at 0.1 degree in
#   geographicCoverage (E7 scope 2). The README does not say the sites are on private or community land.
# Not shipped: the latrine survey (no usage file); the habitat masks (model input); UTM site positions (E7);
#   density, detection and abundance estimates (model output).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "jordan_2026_botswana_wilddog_grid_scr"
SCRIPT <- "data/jordan_2026_botswana_wilddog_grid_scr.R"
CACHE <- "jordan_2026_botswana_wilddog_scr"

dir <- download_dryad("10.5061/dryad.h9w0vt4xq", CACHE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
f <- function(x) { p <- list.files(dir, paste0("^", x, "$"), recursive = TRUE, full.names = TRUE); stopifnot(length(p) == 1); p }
dep <- basename(list.files(dir, recursive = TRUE))
stopifnot(setequal(dep[!grepl("\\.zip$|\\.json$", dep)],
                   c("awd_secr_comparison_Final.R", "CaptureWDad_grid.txt", "CaptureWDad_latr.txt", "MaskWD26km_grid.csv",
                     "MaskWD26km_latr.csv", "README.md", "Traps_grid.txt", "Traps_latr.txt", "TrapsWD_grid.txt")),
          !"TrapsWD_latr.txt" %in% dep)   # the latrine usage file the README names is not deposited

utm_to_ll <- function(E, N, zone) {           # WGS 84 / UTM; the caller passes N - 1e7 in the southern hemisphere
  a <- 6378137; f <- 1 / 298.257223563; k0 <- 0.9996; e2 <- f * (2 - f); ep2 <- e2 / (1 - e2)
  x <- E - 500000; M <- N / k0; mu <- M / (a * (1 - e2 / 4 - 3 * e2^2 / 64 - 5 * e2^3 / 256))
  e1 <- (1 - sqrt(1 - e2)) / (1 + sqrt(1 - e2))
  phi1 <- mu + (3 * e1 / 2 - 27 * e1^3 / 32) * sin(2 * mu) + (21 * e1^2 / 16 - 55 * e1^4 / 32) * sin(4 * mu) + (151 * e1^3 / 96) * sin(6 * mu)
  N1 <- a / sqrt(1 - e2 * sin(phi1)^2); T1 <- tan(phi1)^2; C1 <- ep2 * cos(phi1)^2
  R1 <- a * (1 - e2) / (1 - e2 * sin(phi1)^2)^1.5; D <- x / (N1 * k0)
  lat <- phi1 - (N1 * tan(phi1) / R1) * (D^2 / 2 - (5 + 3 * T1 + 10 * C1 - 4 * C1^2 - 9 * ep2) * D^4 / 24 +
                                          (61 + 90 * T1 + 298 * C1 + 45 * T1^2 - 252 * ep2 - 3 * C1^2) * D^6 / 720)
  lon <- (D - (1 + 2 * T1 + C1) * D^3 / 6 + (5 - 2 * C1 + 28 * T1 - 3 * C1^2 + 8 * ep2 + 24 * T1^2) * D^5 / 120) / cos(phi1)
  list(lat = lat * 180 / pi, lon = (zone - 1) * 6 - 180 + 3 + lon * 180 / pi)
}

# ---- read and assert the source ---------------------------------------------------------------
cap <- fread(f("CaptureWDad_grid.txt"), sep = "/")
stopifnot(identical(names(cap), c("Session", "Id", "Occasion", "Detector", "Sex", "Age")), nrow(cap) == 99L,
          all(cap$Session == "SantWD"), uniqueN(cap$Id) == 39L, all(cap$Age == "A"), all(cap$Sex %in% c("F", "M")),
          all(cap$Occasion %in% 1:59), !anyDuplicated(cap[, .(Id, Occasion)]),
          nrow(unique(cap[, .(Id, Sex)])) == 39L)
tw <- fread(f("TrapsWD_grid.txt"), sep = "/")
stopifnot(identical(names(tw), c("Detector", "x", "y", as.character(1:59))), nrow(tw) == 82L, identical(tw$Detector, 1:82))
tg <- fread(f("Traps_grid.txt"), sep = "/")
stopifnot(isTRUE(all.equal(tg, tw[, .(Detector, x, y)], check.attributes = FALSE)), all(cap$Detector %in% tw$Detector))
U <- as.matrix(tw[, as.character(1:59), with = FALSE]); dimnames(U) <- NULL
stopifnot(all(U %in% 0:1), sum(U) == 4499L, all(rowSums(U) > 0), sum(U[, 1]) == 3L, sum(U[, 59]) == 5L)
stopifnot(all(U[cbind(cap$Detector, cap$Occasion)] == 1L))   # every capture on an operated site-day

# latrine survey: ids are numbered per survey (asserted here so the dataset notes stay true)
cl <- fread(f("CaptureWDad_latr.txt"), sep = "/")
stopifnot(nrow(cl) == 270L, uniqueN(cl$Id) == 45L, nrow(fread(f("Traps_latr.txt"), sep = "/")) == 23L)
sx <- merge(unique(cap[, .(Id, g = Sex)]), unique(cl[, .(Id, l = Sex)]), by = "Id")
stopifnot(nrow(sx) == 36L, sum(sx$g != sx$l) == 19L)

# ---- survey set and rows ---------------------------------------------------------------------
surv <- as.data.table(which(U == 1L, arr.ind = TRUE))[, .(Detector = tw$Detector[row], Occasion = col)]
ind <- unique(cap[, .(unit = as.character(Id), unit_sex = Sex)])
long <- CJ(unit = ind$unit, i = seq_len(nrow(surv)))
long <- cbind(long[, .(unit)], surv[long$i])
cnt <- cap[, .(y = .N), by = .(unit = as.character(Id), Detector, Occasion)]
long <- merge(long, cnt, by = c("unit", "Detector", "Occasion"), all.x = TRUE)[is.na(y), y := 0L]
long <- merge(long, ind, by = "unit")
long <- order_eco(long[, .(unit, taxon = "LYCPIC", y, trap = as.character(Detector), occasion = as.integer(Occasion), unit_sex)])
stopifnot(nrow(long) == 39L * 4499L, sum(long$y) == 99L, max(long$y) == 1L, all(long[, sum(y), by = unit]$V1 >= 1L))

# ---- traps: centred on the array (E7 scope 2) -------------------------------------------------
cx <- mean(tw$x); cy <- mean(tw$y)
ctr <- utm_to_ll(cx, cy - 1e7, zone = 35)
stopifnot(ctr$lat > -19.7, ctr$lat < -19.3, ctr$lon > 23.5, ctr$lon < 23.9)
ctr_c <- coarsen_coords(ctr$lat, ctr$lon)
traps <- tw[, .(trap = as.character(Detector), x_m = round(x - cx, 1), y_m = round(y - cy, 1), days_operated = rowSums(U))]

taxa <- make_taxa("LYCPIC", "Lycaon pictus", vernacularName = "African wild dog")

dataset <- list(
  title = "Spatial capture-recapture of 39 adult African wild dogs at 82 paired camera-trap grid sites, northern Botswana, 59 daily occasions in the 2020 wet season",
  creator = "Jordan, Neil; Claase, Megan; Kotze, Robynne; Loureiro De Sousa, Lara; Cherry, Michael; Apps, Peter; Loveridge, Andrew; Aebischer, Thierry; Tabiti, Primael; Brack, Peter; McNutt, Tico",
  pubDate = "2026", doi = "10.5061/dryad.h9w0vt4xq", sourceURL = "https://doi.org/10.5061/dryad.h9w0vt4xq",
  citation = "Jordan, N., Claase, M., Kotze, R., Loureiro De Sousa, L., Cherry, M., Apps, P., Loveridge, A., Aebischer, T., Tabiti, P., Brack, P., & McNutt, T. (2026). African wild dog population density estimates from scent-marking site and standard grid surveys [Dataset]. Dryad. https://doi.org/10.5061/dryad.h9w0vt4xq",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Daily detections of individually identified adult African wild dogs (Lycaon pictus) at 82 grid sites with paired camera traps 3-4 km apart in northern Botswana, over 59 days of the 2020 wet season, as the authors' secr input: one row per individual x site x day the site operated, with the individual's sex. The grid ran concurrently with a latrine (scent-marking site) camera survey whose site operation is not deposited, so only the grid is here.",
  samplingProtocol = "Standard camera-trap grid: 82 sites 3-4 km apart, two cameras per site (164 cameras) taking photographs, operated over 59 daily occasions (24 h periods, midday to midday); a site-day is operated when at least one of its cameras worked. Adults identified from coat patterns.",
  samplingProtocolCode = "camera_trap", surveyEvidence = "effort_table",
  surveyEvidenceNote = "The deposited usage matrix (TrapsWD_grid.txt, site x day, 1 = at least one camera working) defines the survey set: 4,499 of 82 x 59 site-days. Every capture falls on an operated site-day.",
  responseType = "count", unitKind = "individual", closure = "closed",
  closureNote = "one 59-day session analysed by the authors as a single closed population (secr, single session)",
  occasionKind = "time", taxonInclusion = "single",
  geographicCoverage = sprintf("Northern Botswana (session code SantWD); grid array centroid %.2f, %.2f (0.1 degree cell centre); site positions in __traps as local metres centred on the array", ctr_c$lat, ctr_c$lon),
  temporalCoverage = "2020-10/2020-12",
  crs = "local: metres, UTM 35S easting/northing (zone inferred from position) minus the mean site position (processor-centred)",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon",
    method = "grid site coordinates (UTM, 0.01 m in the source) centred on the array centroid by the processor (local metres; UTM positions withheld) because Lycaon pictus is IUCN EN in its native range; the centroid is given at 0.1 degree in geographicCoverage"),
  covariateNote = "unit_sex: F / M as in the capture file. __traps: x_m, y_m (local metres), days_operated (days marked 1 in the usage matrix).",
  designNote = "Experimental list of E9: spatial capture-recapture with a trap key and __traps; daily occasions. y counts capture-file rows per individual x site x day (the authors' secr count detector); every value is 0 or 1.",
  notShipped = list(latrine_survey = "the concurrent latrine (scent-marking site) survey, 23 sites, 270 capture rows of 45 ids (CaptureWDad_latr.txt, Traps_latr.txt): its site operation file TrapsWD_latr.txt, named in the README and the authors' script, is not in the deposit, so its survey set is not evidenced",
                    masks = "MaskWD26km_grid.csv and MaskWD26km_latr.csv: secr habitat masks (26 km buffer), model input",
                    utm_coordinates = "grid site UTM coordinates, withheld under E7 (centred instead)",
                    date = "calendar dates: the abstract's 06/10/2020 to 02/12/2020 spans 58 days, not 59 occasions, so occasion is not mapped to a date",
                    model_output = "density, g0, sigma and abundance estimates; the 8-trap subsampling results"),
  notes = "39 adults; ids as deposited. Ids are numbered per survey: 36 of the 39 grid ids also occur in the latrine capture file, 19 of those with the other sex, so the ids do not link individuals across the two surveys. Occasion = day 1..59 of the survey (midday to midday).")

ds <- write_table(long, TABLE, dataset, taxa = taxa, traps = traps, script = SCRIPT)
stage_dict_row(TABLE,
  description = "Camera-trap spatial capture-recapture of 39 adult African wild dogs at 82 paired-camera grid sites in northern Botswana, 59 daily occasions in the 2020 wet season, on the deposited site-day usage matrix; site coordinates centred on the array.",
  url = "https://doi.org/10.5061/dryad.h9w0vt4xq",
  reference = "Jordan, N., Claase, M., Kotze, R., Loureiro De Sousa, L., Cherry, M., et al. (2026). Scent-marking site surveys produce accurate population density and demographic estimates for endangered African wild dogs.",
  doi_paper = "", doi_data = "10.5061/dryad.h9w0vt4xq", original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "SCR (E9 experimental), daily occasions with the deposited usage matrix; coordinates centred (IUCN EN). The concurrent latrine survey is not built: its usage file is not deposited.",
  source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Spatial capture-recapture",
  sampling_protocol = "camera_trap", design = "Single-season (one 59-day SCR session, daily occasions; 82 grid sites)",
  realm = "Terrestrial", country = "BWA", coordinates = "Coarsened (trap coordinates centred on the array, local metres)",
  notes = "Experimental (E9): trap key + __traps; full individual x site-day rectangle; IUCN EN.")
