#!/usr/bin/env Rscript
# Table:  passos_2026_laguna_dolphin_rd
# Source: Zenodo doi:10.5281/zenodo.19555502 (concept 10.5281/zenodo.19555501), published
#         2026-10-05, no version label, licence CC BY 4.0 (as shown on the Zenodo record; the
#         deposited READ.ME.md states no licence). Passos, H. P., Romeu, B. & Goncalves
#         Daura-Jorge, F. "Signature whistle-based capture-recapture dataset of bottlenose dolphins
#         (Tursiops truncatus gephyreus) in Laguna, Brazil." LAMAQ, Universidade Federal de Santa
#         Catarina.
# Paper:  none cited by the record (no related identifiers). The authors' script is headed "Code
#         to Passos et al."; the work is H. P. Passos's UFSC thesis (repositorio.ufsc.br handle
#         123456789/265318; the repository refuses requests from outside UFSC, so not read): 1,600
#         h of passive acoustic recordings from 2020, 18 new signature whistles added to 8 known
#         ones, analysed with a robust design and with spatial capture-recapture. Read from the
#         deposit instead: READ.ME.md and the authors' R scripts.
# Data:   six files, all read:
#           sw_recaptures_history.xlsx  sheet "Historico captura": row 1 the clock time of each
#               occasion (Excel day fraction, consecutive hours), row 2 the session C1..C4, row 3
#               the occasion within the session (1..45, 1..52, 1..52, 1..53), row 4 the running
#               occasion 1..202; rows 5-30 the 26 signature whistles (ids 465 ... 1149) x 202
#               hourly occasions, each cell 0 or the letter of the site where the whistle was
#               recorded that hour; a legend in rows 50-54: B = boia (buoy), T = Tesoura/Quarto,
#               R = Bambu proximo ao rio, I = Iate Clube, A = antena no interior da lagoa.
#               Row 31 has no id and zeros in the session-4 columns only (stray; asserted, dropped).
#               Whistle 1092 has no detection anywhere.
#           Recap_Acu.inp               the MARK input: 25 bare 202-character 0/1 strings (no
#               ";", no frequency): exactly the xlsx with letters -> 1 and whistle 1092 dropped,
#               rows in xlsx order (asserted). Also inside R_scripts.zip, byte-identical.
#           sw_recaptures_for_Robust_Design.csv  25 x 12 occasions (";", "/;1;" MARK tail): three
#               secondaries per season. Its first eight rows equal the xlsx pooled by recording day
#               (three calendar days per season); the rest do not (74 cells of rows 7-25 differ,
#               and the row set matches a different id list): a separate processing, not shipped.
#           recaptures_season_site.zip  the oSCR inputs: hist_cap_count.edf.csv (256 whistle
#               records: session, SWId, occasion, recorder R1, R2.3, R2, R3, R4, R5, R6) and one
#               trap file per season (*_dn_site_on-off.tdf1..4.csv: recorder, UTM 22S x/y written
#               with locale dots, oc.1..K, luz.1..K = D/N per occasion, site code).
#               The edf is a third processing of the detections: it has whistle 1832 (absent from
#               the xlsx) and not 1092, and its hourly presence differs from the xlsx in 12 cells.
#               The tdf oc.* columns are not trap operation: the authors' script overwrites them
#               with a fixed active-recorder list per season ("reproduce the trap-operation
#               structure used in the original validated SCR analysis"), and that list leaves
#               out recorder R2 in summer although the edf has 7 summer records at R2.
#           R_scripts.zip               setup.R, oSCR_sw_data_FINAL.R (data prep, 31 oSCR models),
#               plotting, sensitivity, rasterising scripts, the lagoon shapefile (WGS84 UTM 22S).
#           READ.ME.md                  overview; its dimensions are partly wrong (says 22
#               individuals, 202 detections, 6 recorders; the files hold 26, 256, 7).
#
# Mapping (standard E9 robust design, responseType detection, unitKind individual):
#   unit = signature whistle (= individual dolphin), "SW<id>"; taxon = TURTRUGEP (Lahille's
#   bottlenose dolphin, subspecies); period = season 1..4 (summer, autumn, winter, spring 2020,
#   the order of the trap files tdf1..tdf4, whose occasion counts 45/52/52/53 equal the xlsx's);
#   occasion = hour within the season (1..45, 1..52, 1..52, 1..53); y = whistle recorded that
#   hour at any recorder (xlsx cell != "0"); y_raw = the xlsx cell, i.e. the site letter of the
#   detection or "0". obs_hour = clock hour at the start of the occasion (xlsx row 1);
#   obs_day = recording day within the season (1..3); obs_daylight = 1 for the authors' "D", 0 for
#   "N" (luz in the trap files, identical across recorders, asserted).
#   Survey evidence: deposited_matrix. The xlsx is a complete whistle x hour matrix with no blank
#   cell and a clock time for every hour, and the authors' MARK input repeats it exactly; every
#   deposited hour was a recording hour. E4.4: a whistle of unknown age is at risk from the first
#   season, so each of the 25 detected whistles has all 202 hours; 1092, never detected, is not a
#   unit.
#   Not shipped: the RD csv and the edf (separate processings that disagree with the xlsx, see
#   above; the edf is the basis of a possible SCR sibling, which needs a ruling on trap operation);
#   recorder coordinates (no trap column in this table; given as 0.1-degree cells in
#   geographicCoverage, E7: T. t. gephyreus is IUCN VU); the authors' model outputs.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressMessages(library(readxl))
TABLE <- "passos_2026_laguna_dolphin_rd"
API <- "https://zenodo.org/api/records/19555502"
rec <- jsonlite::fromJSON(API)
stopifnot(identical(rec$metadata$license$id, "cc-by-4.0"), identical(rec$doi, "10.5281/zenodo.19555502"))
files <- c("recaptures_season_site.zip", "sw_recaptures_history.xlsx", "READ.ME.md", "Recap_Acu.inp",
           "R_scripts.zip", "sw_recaptures_for_Robust_Design.csv")
stopifnot(setequal(rec$files$key, files))
md5 <- setNames(sub("^md5:", "", rec$files$checksum), rec$files$key)
paths <- sapply(files, function(f) download_cached(sprintf("%s/files/%s/content", API, f), TABLE, f))
stopifnot(identical(unname(tools::md5sum(paths)), unname(md5[files])))
dir <- dirname(paths[1])
xdir <- file.path(dir, "unzipped"); unzip(paths["recaptures_season_site.zip"], exdir = xdir)
unzip(paths["R_scripts.zip"], exdir = file.path(dir, "rscripts"))

# --- the xlsx: 26 whistles x 202 hourly occasions -------------------------------------
x <- as.data.frame(suppressMessages(read_excel(paths["sw_recaptures_history.xlsx"], col_names = FALSE,
                                               .name_repair = "minimal")))
stopifnot(identical(excel_sheets(paths["sw_recaptures_history.xlsx"]), "Histórico captura"),
          ncol(x) == 203, identical(x[4, 1], "ID/Oc"), identical(as.integer(unlist(x[4, -1])), 1:202))
ses <- as.integer(sub("^C", "", unlist(x[2, -1])))
K <- as.integer(table(ses)); stopifnot(identical(K, c(45L, 52L, 52L, 53L)))
stopifnot(identical(unname(unlist(x[3, -1])), paste0(sequence(K), "º")))
tm <- as.numeric(unlist(x[1, -1]))
hour <- as.integer(round(tm * 24) %% 24)
stopifnot(all(unlist(tapply(hour, ses, function(h) diff(h) %% 24 == 1))))          # consecutive hours
day <- as.integer(unlist(tapply(round(tm * 24) %/% 24, ses, function(d) d - min(d) + 1L)))
stopifnot(all(day %in% 1:3))
ids <- as.character(x[5:30, 1])
stopifnot(length(ids) == 26, !anyDuplicated(ids), all(grepl("^[0-9]+$", ids)))
X <- as.matrix(x[5:30, -1]); dimnames(X) <- list(ids, NULL)
stopifnot(!anyNA(X), all(X %in% c("0", "B", "T", "R", "I", "A")))
stopifnot(identical(as.integer(table(factor(X[X != "0"], levels = c("A", "B", "I", "R", "T")))), c(2L, 21L, 17L, 74L, 101L)))
stopifnot(is.na(x[31, 1]), all(is.na(unlist(x[31, 2:150]))), all(unlist(x[31, ses == 4L & seq_len(202) >= 41]) %in% c(NA, "0")),
          all(is.na(as.matrix(x[32:49, ]))))                                        # stray row 31: no id, zeros only
legend <- setNames(as.character(x[50:54, 2]), as.character(x[50:54, 1]))
stopifnot(identical(names(legend), c("B", "T", "R", "I", "A")))
Y <- (X != "0") * 1L
never <- ids[rowSums(Y) == 0]; stopifnot(identical(never, "1092"))

# the MARK input is the xlsx, letters -> 1, without 1092, rows in xlsx order
inp <- trimws(readLines(paths["Recap_Acu.inp"], warn = FALSE)); inp <- inp[nzchar(inp)]
stopifnot(length(inp) == 25, all(nchar(inp) == 202), all(grepl("^[01]+$", inp)),
          identical(inp, unname(apply(Y[ids != "1092", ], 1, paste, collapse = ""))))
stopifnot(identical(tools::md5sum(paths["Recap_Acu.inp"])[[1]],
                    tools::md5sum(file.path(dir, "rscripts", "R", "R", "Recap_Acu.inp"))[[1]]))

# the RD csv: rows 1-8 equal the xlsx pooled by recording day; the rest do not
rd <- fread(paths["sw_recaptures_for_Robust_Design.csv"], header = FALSE, sep = ";")
stopifnot(nrow(rd) == 25, ncol(rd) == 15, all(rd$V13 == "/"), all(rd$V14 == 1L))
R <- as.matrix(rd[, 1:12]); grp <- (ses - 1L) * 3L + day
pooled <- t(apply(Y[ids != "1092", ], 1, function(r) as.integer(tapply(r, grp, max))))
stopifnot(identical(unname(R[1:6, ]), unname(pooled[1:6, ])), identical(unname(R[8, ]), unname(pooled[8, ])),
          sum(R != pooled) == 74L)

# the oSCR edf: a third processing (1832 instead of 1092; 12 hourly cells differ)
edf <- fread(file.path(xdir, "hist_cap_count.edf (1).csv")); setnames(edf, trimws(names(edf)))
stopifnot(nrow(edf) == 256, identical(as.integer(edf[, .N, keyby = Session]$N), c(61L, 72L, 39L, 84L)))
edf[, id := sub("^w", "", SWId)][, gocc := Occasion + c(0L, cumsum(K))[Session]]
stopifnot(identical(setdiff(unique(edf$id), ids), "1832"), identical(setdiff(ids, edf$id), "1092"))
E <- matrix(0L, 26, 202, dimnames = list(ids, NULL)); ee <- edf[id %in% ids]
E[cbind(match(ee$id, ids), ee$gocc)] <- 1L
stopifnot(sum(E != Y) == 12L)

# trap files: occasion counts and the day/night covariate
tdf <- sprintf("%s_dn_site_on-off.tdf%d (1).csv", c("verao", "outono", "inverno", "primavera"), 1:4)
luz <- unlist(lapply(1:4, function(s) {
  t <- fread(file.path(xdir, tdf[s]), sep = ";")
  stopifnot(nrow(t) == 7, identical(t$Recorder, c("R1", "R2.3", "R2", "R3", "R4", "R5", "R6")),
            identical(t$site, c("boi", "teq", "tes", "qua", "bam", "icl", "int")), all(t$occasion == K[s]))
  L <- as.matrix(t[, paste0("luz.", seq_len(K[s])), with = FALSE])
  stopifnot(all(L %in% c("D", "N")), all(apply(L, 2, uniqueN) == 1L))
  L[1, ] }))
stopifnot(length(luz) == 202, all(hour[luz == "N"] %in% c(18:23, 0:6)), all(hour[luz == "D"] %in% 6:18))
cat(sprintf("  %d whistles detected (of %d listed) x %d hours in 4 seasons; %d whistle-hours detected\n",
            sum(rowSums(Y) > 0), length(ids), 202, sum(Y)))

# --- long table --------------------------------------------------------------------------
keep <- ids != "1092"
units <- paste0("SW", ids[keep])
Yk <- Y[keep, ]; rownames(Yk) <- units
Xk <- X[keep, ]; rownames(Xk) <- units
obs <- list(hour = matrix(hour, nrow(Yk), 202, byrow = TRUE),
            day = matrix(day, nrow(Yk), 202, byrow = TRUE),
            daylight = matrix(as.integer(luz == "D"), nrow(Yk), 202, byrow = TRUE))
long <- array_to_eco(Yk, taxon = "TURTRUGEP", site_ids = units, period = ses, obs_covs = obs, y_raw = Xk)
stopifnot(nrow(long) == 25L * 202L, sum(long$y) == sum(Y), uniqueN(long$unit) == 25L,
          identical(long[unit == units[1], .N, by = period]$N, K), max(long$occasion) == 53L,
          all(long[y == 1, y_raw] %in% names(legend)), all(long[y == 0, y_raw] == "0"))

taxa <- make_taxa("TURTRUGEP", "Tursiops truncatus gephyreus", vernacularName = "Lahille's bottlenose dolphin",
                  taxonRank = "subspecies", taxon_iucnCategory = "VU",
                  taxonRemarks = "IUCN Red List: Tursiops truncatus ssp. gephyreus assessed Vulnerable (Vermeulen et al. 2019); GBIF's IUCN endpoint returns NE for the subspecies key, so the category is set from the IUCN assessment")
stopifnot(identical(iucn_category(taxa$taxonID, "Tursiops truncatus gephyreus"), "NE"))   # GBIF lacks the subspecies assessment
periods <- data.table(period = 1:4, year = 2020L, season = c("summer", "autumn", "winter", "spring"),
                      season_source = c("verao", "outono", "inverno", "primavera"),
                      n_occasions = K, first_hour = as.integer(tapply(hour, ses, `[`, 1)),
                      n_detected = as.integer(colSums(t(apply(Yk, 1, function(r) tapply(r, ses, max))))),
                      recorders_active_authors = c("R1, R2.3, R4, R5", "R1, R2, R3, R4, R5, R6",
                                                   "R1, R2, R3, R4, R5, R6", "R1, R2, R3, R4, R5"),
                      note = "season of 2020 (southern hemisphere); occasions are consecutive hours; recorders_active_authors is the authors' oSCR trap-operation list, not a deposited record")

dataset <- list(
  title = "Robust-design acoustic capture histories of 25 signature-whistle-identified Lahille's bottlenose dolphins, Laguna, Brazil, four seasons of 2020",
  creator = "Passos, Hanna Pontes; Romeu, Bianca; Gonçalves Daura-Jorge, Fábio",
  pubDate = "2026", doi = "10.5281/zenodo.19555502", sourceURL = "https://doi.org/10.5281/zenodo.19555502",
  citation = "Passos, H. P., Romeu, B., & Gonçalves Daura-Jorge, F. (2026). Signature whistle-based capture-recapture dataset of bottlenose dolphins (Tursiops truncatus gephyreus) in Laguna, Brazil [Dataset]. Zenodo. https://doi.org/10.5281/zenodo.19555502",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Acoustic capture-recapture histories of Lahille's bottlenose dolphins in the Laguna estuarine system, southern Brazil, from passive acoustic monitoring in four seasons of 2020. Individuals are identified by their signature whistles (SIGID method, Janik et al. 2013); each season is a primary period of 45 to 53 consecutive recording hours, and an hour is a secondary occasion. The authors analysed the data with robust-design and spatial capture-recapture (oSCR) models to estimate abundance, survival and density.",
  samplingProtocol = "Passive acoustic monitoring with bottom-moored recorders at up to seven positions in the Laguna lagoon channel and lagoon interior (buoy, Tesoura/Quarto, Bambu near the river, Iate Clube, an interior antenna), recording continuously for two to three days per season; signature whistles identified with the SIGID method (Janik et al. 2013) and matched to a catalogue of individual whistles. A whistle recorded at any recorder within an hour is a capture in that hour.",
  samplingProtocolCode = "acoustic", surveyEvidence = "deposited_matrix", responseType = "detection", unitKind = "individual",
  closure = "closed", closureNote = "occasion within period (robust design: hours within a 2-3 day seasonal recording session; open between seasons). A signature whistle stands for one individual dolphin; ids are the authors' whistle catalogue numbers, global across seasons.",
  periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "single",
  geographicCoverage = "Laguna estuarine system, Santa Catarina, southern Brazil; recorders lie in the 0.1-degree cells centred 28.45 S 48.75 W and 28.45 S 48.85 W (deposited UTM 22S recorder coordinates not shipped: no trap column here, and the taxon is IUCN VU)",
  temporalCoverage = "2020/2020",
  notes = "Occasions are consecutive clock hours (obs_hour = start hour, obs_day = recording day 1-3 within the season, obs_daylight = the authors' day/night covariate); seasons have 45, 52, 52 and 53 hours. y_raw is the site letter the authors recorded for the detection (B buoy, T Tesoura/Quarto, R Bambu near the river, I Iate Clube, A interior antenna), one letter per hour even when the whistle was heard at two recorders. Whistle 1092 of the 26 catalogued is never detected and has no rows (E4.4). Hours before a whistle's first capture are kept as 0 (E4). The deposit holds three processings of the detections that do not agree exactly (this xlsx and its identical MARK input; the daily RD csv; the oSCR record file); this table follows the xlsx. Which recorders ran in each season is stated only by the authors' oSCR script and is in __periods.",
  notShipped = list(
    `sw_recaptures_for_Robust_Design.csv` = "the authors' daily robust-design matrix (25 x 12): rows 1-6 and 8 equal this table pooled by recording day, but 74 cells in rows 7-25 differ and the row set follows a different whistle list; a separate processing, not a recode, so not shipped",
    `hist_cap_count.edf.csv` = "the oSCR record file (256 whistle records by recorder and hour): includes whistle 1832, absent from the xlsx, lacks 1092, and its hourly presence differs from the xlsx in 12 cells; a candidate spatial capture-recapture sibling, held for a ruling on trap operation (the tdf oc columns are not operation, and the authors' active-recorder list omits R2 in summer although R2 has 7 summer records)",
    `*_dn_site_on-off.tdf*.csv` = "recorder coordinates and oc columns (see above); the luz day/night covariate ships as obs_daylight",
    `Recap_Acu.inp` = "identical to this table's y (asserted)",
    `stray xlsx row 31` = "a row with no id and zeros in the last 41 session-4 columns",
    `model outputs` = "the authors' oSCR estimates (density, p0, sigma) and the fitted-model rds"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/passos_2026_laguna_dolphin_rd.R")

stage_dict_row(TABLE,
  description = "Robust-design acoustic capture histories of 25 Lahille's bottlenose dolphins identified by signature whistle in Laguna, southern Brazil: 4 seasons of 2020 x 45-53 hourly occasions; y = whistle recorded in the hour, with the recording site letter in y_raw.",
  url = "https://doi.org/10.5281/zenodo.19555502",
  reference = "Passos, H. P., Romeu, B., & Gonçalves Daura-Jorge, F. (2026). Signature whistle-based capture-recapture dataset of bottlenose dolphins (Tursiops truncatus gephyreus) in Laguna, Brazil. Zenodo. doi:10.5281/zenodo.19555502",
  doi_paper = "", doi_data = "10.5281/zenodo.19555502",
  original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "Built from sw_recaptures_history.xlsx (identical to the deposited MARK .inp). The daily RD csv and the oSCR record file are separate processings that differ from it and are not shipped; an SCR sibling awaits a ruling on trap operation.",
  source_via = "Zenodo")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Robust design capture-recapture (acoustic individual identification)",
  sampling_protocol = "acoustic", design = "Robust design (4 seasons x 45-53 hourly occasions)", realm = "Marine",
  country = "BRA", coordinates = "None in source (this table has no trap column; recorder UTM in the deposit, 0.1-deg cells in geographicCoverage)",
  notes = "Individuals identified by signature whistle (SIGID); estuarine/lagoon; no coordinates shipped (recorder UTM in the deposit, taxon IUCN VU).")
