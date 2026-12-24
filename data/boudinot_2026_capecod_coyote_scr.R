#!/usr/bin/env Rscript
# Tables: boudinot_2026_capecod_coyote_scr  (individual x transect x year x occasion, from the secr files)
#         boudinot_2026_capecod_coyote_ccr  (closed-capture histories, from the RMark files)
# Source: Dryad doi:10.5061/dryad.hhmgqnkzq, version 6 (published 2026-12-08), CC0 1.0 (Dryad's
#         licence field, asserted; the deposited README states no licence of its own).
#   Boudinot, K., Rosenblatt, E., Hanrahan, C., McKay, S., Medeiros, K., Sacks, B. & Murdoch, J.
#   (2026). Data and code from: Estimating population size using pedigree-based reconstruction
#   of a widespread mesocarnivore. Dryad.
# Paper:  Boudinot et al., Estimating population size using pedigree-based reconstruction of a
#         widespread mesocarnivore. Wildlife Biology, doi:10.1002/wlb3.01807 as Dryad gives it;
#         the DOI did not resolve on 2026-12-23 (404, not in Crossref), so the paper was not
#         read. Everything below is from the deposited README, data files and R scripts.
# Data:   README: coyote scats collected along 60 transects of 1.5 km in Cape Cod National
#         Seashore, Massachusetts, "each transect was surveyed 4 times per year" in 2022 and
#         2023; scats genotyped at 12 microsatellite loci; years analysed separately.
#   secrtraps.txt: 60 transects (integer id 1-78 with gaps), x, y in metres. The README leaves
#         the datum to be confirmed; 2_SECR.R holds the 60 transect centre points in WGS84
#         longitude / latitude and projects them to EPSG:32619 (WGS 84 / UTM zone 19N), and the
#         deposited x, y are that projection of those points in file order (asserted, < 1 m).
#   secrcaps.txt (2022: 103 detections, 57 individuals), secrcaps23.txt (2023: 80 detections,
#         55 individuals): session (always 1), individual id, occasion 1-4, transect. Repeated
#         rows are repeat scats of one individual on one transect in one occasion; 2_SECR.R
#         reads them with detector = "count". Ids are CCNS<YY>_<sex><n>; an animal keeps its
#         first id, so the 21 CCNS22_ ids in the 2023 file are 2022 animals found again.
#   RMARK_22.txt (57 rows: ch, sex), RMARK_23.txt (55 rows: ch): four-occasion capture
#         histories for the Huggins analysis in 1_CMR.R, no individual ids.
#   genotypes_22.csv, genotypes_23.csv (consensus genotypes, no ids), the park boundary
#         shapefile, 1_CMR.R, 2_SECR.R, 3_CRE.R (pedigree estimator; holds model results).
#   The RMark histories are NOT a recode of the secr files (asserted below). 2022: the secr
#         file gives one animal 1001 where RMark has 1000 (otherwise the 57 histories agree as a
#         set). 2023: the two files disagree on the occasions: animals detected per occasion are
#         15 / 24 / 24 / 4 in secrcaps23.txt and 15 / 14 / 14 / 26 in RMARK_23.txt, and the
#         histories do not match as a set under any relabelling of occasions. The deposit does
#         not say which is right, so each table follows its own file (processing guide: a second
#         file that cannot be rebuilt exactly from the first is its own table) and names the
#         other in its notes.
#
# Mapping, _scr (E9 experimental, spatial capture-recapture): unit = individual, taxon = CANLAT,
#   trap = transect, period = year (1 = 2022, 2 = 2023), occasion = 1..4, y = number of scats of
#   the individual collected on the transect in that occasion (responseType = count, as the
#   authors' secr detector). The two years are repeated surveys of one population on one set
#   of transects and the source carries individuals across them, so the unit is the individual
#   across years (E4.4, independent-sessions ruling: these are not replicate populations),
#   at risk in both years: all 91 individuals have rows at every transect x occasion of both
#   years. Survey set: every transect x occasion x year, on the README's statement that each
#   of the 60 transects was surveyed 4 times per year; no per-transect survey record is
#   deposited (surveyEvidence = inferred). unit_sex from the id. __traps: x, y as deposited.
#   E7: Canis latrans is LC; the source makes no statement about land ownership or sensitivity;
#   coordinates as published.
# Mapping, _ccr (closed captures): unit = <year>_<row of the RMark file>, period = year,
#   occasion = 1..4, y = 0/1. The files have no ids, so units are not linked across years
#   (closureNote). unit_sex for 2022 only (RMARK_23.txt has no sex column).
# Not shipped: genotypes (individual genetic data, not survey observations), the boundary
#   shapefile, the pedigree-reconstruction inputs and all estimates in the R scripts.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SCRIPT <- "data/boudinot_2026_capecod_coyote_scr.R"
T_SCR <- "boudinot_2026_capecod_coyote_scr"; T_CCR <- "boudinot_2026_capecod_coyote_ccr"
dir <- download_dryad("10.5061/dryad.hhmgqnkzq", T_SCR)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"),
          all(c("secrtraps.txt", "secrcaps.txt", "secrcaps23.txt", "RMARK_22.txt", "RMARK_23.txt", "README.md", "2_SECR.R") %in% list.files(dir)))
readme <- paste(readLines(file.path(dir, "README.md"), warn = FALSE), collapse = "\n")
stopifnot(grepl("each transect was surveyed 4 times per year", readme, fixed = TRUE),
          grepl("An animal keeps the ID it was first given", readme, fixed = TRUE),
          !grepl("licen[sc]e|private|landowner", readme, ignore.case = TRUE))

tr <- fread(file.path(dir, "secrtraps.txt"), header = FALSE, col.names = c("trap", "x", "y"))
stopifnot(nrow(tr) == 60, !anyDuplicated(tr$trap), min(tr$trap) == 1, max(tr$trap) == 78, !anyNA(tr))
# the deposited x, y are EPSG:32619 projections of the centre points listed in 2_SECR.R, in file order
src <- paste(readLines(file.path(dir, "2_SECR.R"), warn = FALSE), collapse = " ")
stopifnot(grepl("st_transform(latlon, crs = 32619)", src, fixed = TRUE), grepl('detector="count"', src, fixed = TRUE))
blk <- sub("#construct sf object.*$", "", sub("^.*coords <- data.frame", "", src))
num <- as.numeric(regmatches(blk, gregexpr("-?[0-9]{2}\\.[0-9]+", blk))[[1]])
stopifnot(length(num) == 120, all(num[1:60] < -69.9 & num[1:60] > -70.3), all(num[61:120] > 41.8 & num[61:120] < 42.1))
utm_to_ll <- function(E, N, zone) {           # WGS 84 / UTM, northern hemisphere
  a <- 6378137; f <- 1 / 298.257223563; k0 <- 0.9996; e2 <- f * (2 - f); ep2 <- e2 / (1 - e2)
  x <- E - 500000; M <- N / k0; mu <- M / (a * (1 - e2 / 4 - 3 * e2^2 / 64 - 5 * e2^3 / 256))
  e1 <- (1 - sqrt(1 - e2)) / (1 + sqrt(1 - e2))
  phi1 <- mu + (3 * e1 / 2 - 27 * e1^3 / 32) * sin(2 * mu) + (21 * e1^2 / 16 - 55 * e1^4 / 32) * sin(4 * mu) + (151 * e1^3 / 96) * sin(6 * mu)
  N1 <- a / sqrt(1 - e2 * sin(phi1)^2); T1 <- tan(phi1)^2; C1 <- ep2 * cos(phi1)^2
  R1 <- a * (1 - e2) / (1 - e2 * sin(phi1)^2)^1.5; D <- x / (N1 * k0)
  lat <- phi1 - (N1 * tan(phi1) / R1) * (D^2 / 2 - (5 + 3 * T1 + 10 * C1 - 4 * C1^2 - 9 * ep2) * D^4 / 24)
  lon <- (D - (1 + 2 * T1 + C1) * D^3 / 6) / cos(phi1)
  list(lat = lat * 180 / pi, lon = (zone * 6 - 183) + lon * 180 / pi) }
ll <- utm_to_ll(tr$x, tr$y, 19)
stopifnot(max(abs(ll$lat - num[61:120])) * 111320 < 1, max(abs(ll$lon - num[1:60])) * 111320 * cos(42 * pi / 180) < 1)

read_caps <- function(f, yr) { x <- fread(file.path(dir, f), header = FALSE, col.names = c("session", "id", "occasion", "trap")); x[, year := yr]; x }
caps <- rbind(read_caps("secrcaps.txt", 2022L), read_caps("secrcaps23.txt", 2023L))
stopifnot(identical(caps[, .N, keyby = year]$N, c(103L, 80L)), identical(caps[, uniqueN(id), keyby = year]$V1, c(57L, 55L)),
          all(caps$session == 1), all(caps$occasion %in% 1:4), all(caps$trap %in% tr$trap), !anyNA(caps),
          all(grepl("^CCNS2[23]_[FM][0-9]+$", caps$id)), caps[year == 2022, all(startsWith(id, "CCNS22_"))],
          uniqueN(caps$id) == 91, length(intersect(caps[year == 2022, id], caps[year == 2023, id])) == 21,
          caps[year == 2023 & startsWith(id, "CCNS22_"), uniqueN(id)] == 21)
ind <- data.table(unit = sort(unique(caps$id)))
ind[, unit_sex := c(F = "female", M = "male")[sub("^CCNS2[23]_([FM]).*$", "\\1", unit)]]
sx <- function(yr) as.integer(table(ind[unit %in% caps[year == yr, id], unit_sex]))
stopifnot(identical(sx(2022L), c(25L, 32L)), identical(sx(2023L), c(30L, 25L)))     # the README's counts, females then males

# ---- the RMark histories, and that they are not a recode of the secr files --------------------------------------
r22 <- fread(file.path(dir, "RMARK_22.txt"), colClasses = "character", fill = TRUE)[, .(ch, sex)]
r23 <- fread(file.path(dir, "RMARK_23.txt"), colClasses = "character")
stopifnot(nrow(r22) == 57, nrow(r23) == 55, identical(names(r23), "ch"), all(grepl("^[01]{4}$", c(r22$ch, r23$ch))),
          !any(c(r22$ch, r23$ch) == "0000"), identical(as.integer(table(r22$sex)), c(25L, 32L)), setequal(r22$sex, c("Female", "Male")))
secr_ch <- function(yr) {
  x <- unique(caps[year == yr, .(id, occasion)]); w <- dcast(x, id ~ factor(occasion, 1:4), fun.aggregate = length, value.var = "occasion", drop = FALSE)
  as.matrix(w[, -1]) }
occ_tot <- function(ch) as.integer(colSums(do.call(rbind, strsplit(ch, "")) == "1"))
s22 <- apply(secr_ch(2022L), 1, paste, collapse = ""); s23 <- apply(secr_ch(2023L), 1, paste, collapse = "")
d22 <- table(factor(s22, sort(unique(c(s22, r22$ch))))) - table(factor(r22$ch, sort(unique(c(s22, r22$ch)))))
stopifnot(identical(names(d22)[d22 != 0], c("1000", "1001")), d22[["1000"]] == -1, d22[["1001"]] == 1,   # 2022: one history differs
          identical(as.integer(colSums(secr_ch(2023L))), c(15L, 24L, 24L, 4L)), identical(occ_tot(r23$ch), c(15L, 14L, 14L, 26L)),
          !identical(sort(table(rowSums(secr_ch(2023L)))), sort(table(nchar(gsub("0", "", r23$ch))))))        # 2023: not a relabelling of occasions
cat("  RMark histories are not a recode of the secr files: 2022 differs in one history, 2023 in the occasions\n")

taxa <- make_taxa("CANLAT", "Canis latrans", vernacularName = "Coyote")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(taxa$taxon_iucnCategory == "LC")
common <- list(
  creator = "Boudinot, Koryna; Rosenblatt, Elias; Hanrahan, Carolyn; McKay, Stephanie; Medeiros, Kelly; Sacks, Benjamin; Murdoch, James",
  pubDate = "2026-12-08", doi = "10.5061/dryad.hhmgqnkzq", sourceURL = "https://doi.org/10.5061/dryad.hhmgqnkzq",
  citation = "Boudinot, K., Rosenblatt, E., Hanrahan, C., McKay, S., Medeiros, K., Sacks, B., & Murdoch, J. (2026). Data and code from: Estimating population size using pedigree-based reconstruction of a widespread mesocarnivore [Dataset]. Dryad. https://doi.org/10.5061/dryad.hhmgqnkzq",
  paperDOI = "10.1002/wlb3.01807",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Noninvasive genetic sampling of eastern coyotes in Cape Cod National Seashore, Massachusetts, USA: scats collected along 60 transects of 1.5 km, each surveyed four times per year in 2022 and 2023, and genotyped at 12 microsatellite loci, identifying a total of 57 individuals in 2022 and 55 in 2023 (21 in both). The authors estimated abundance by Huggins closed capture-recapture, spatially explicit capture-recapture and pedigree reconstruction, each year separately.",
  samplingProtocolCode = "scat_genotyping", unitKind = "individual", closure = "closed", occasionKind = "time",
  periodKind = "year_or_season", taxonInclusion = "single", temporalCoverage = "2022/2023")
discrepancy <- "The deposit's secr capture files and RMark histories do not agree: in 2022 one animal is 1001 in the secr file and 1000 in RMark; in 2023 the animals detected per occasion are 15 / 24 / 24 / 4 in secrcaps23.txt and 15 / 14 / 14 / 26 in RMARK_23.txt. The deposit does not say which is right; each table follows its own file."

# ---- table 1: SCR ------------------------------------------------------------------------------------------------
cnt <- caps[, .(y = .N), by = .(unit = id, trap = as.character(trap), period = year - 2021L, occasion)]
stopifnot(identical(as.integer(table(cnt$y)), c(155L, 11L, 2L)))             # 155 single scats, 11 pairs, 2 triples
grid <- CJ(unit = ind$unit, trap = as.character(tr$trap), period = 1:2, occasion = 1:4)
long <- cnt[grid, on = .(unit, trap, period, occasion)]
long[is.na(y), y := 0L]
long[, taxon := "CANLAT"]
long <- merge(long, ind, by = "unit")
long <- order_eco(long)
stopifnot(nrow(long) == 91L * 60L * 2L * 4L, sum(long$y) == 183L, long[, sum(y), keyby = period]$V1 == c(103L, 80L),
          long[y > 0, uniqueN(unit), keyby = period]$V1 == c(57L, 55L), long[y > 0, uniqueN(trap), keyby = period]$V1 == c(41L, 41L))
traps <- tr[, .(trap = as.character(trap), x = x, y = y, n_occasions_2022 = 4L, n_occasions_2023 = 4L)]
periods <- data.table(period = 1:2, year = 2022:2023, n_transects = 60L, n_occasions = 4L,
                      n_individuals_detected = c(57L, 55L), n_scats_genotyped = c(103L, 80L))
ctr <- coarsen_coords(mean(ll$lat), mean(ll$lon))
ds1 <- c(list(
  title = "Spatial capture-recapture of coyotes from genotyped scats on 60 transects, Cape Cod National Seashore, Massachusetts, 2022-2023"),
  common, list(
  samplingProtocol = "Scats collected along 60 transects of 1.5 km, each surveyed four times per year, and genotyped at 12 microsatellite loci to identify individuals; each transect is one detector at its centre point, and y is the number of an individual's scats collected on the transect in an occasion (secr 'count' detector).",
  responseType = "count",
  closureNote = "The authors analyse each year as its own closed session of four occasions; the dates of the occasions are not deposited. Individuals are carried across the two years (21 detected in both) and every individual has rows in both years.",
  surveyEvidence = "inferred",
  surveyEvidenceNote = "The deposit has no per-transect survey record. Its README states that each of the 60 transects was surveyed 4 times per year, and secrtraps.txt is 'used for both years'; every transect x occasion x year is a survey on that statement. 19 transects have no detection in 2022 and 19 in 2023.",
  geographicCoverage = sprintf("Cape Cod National Seashore, Massachusetts, USA (transect centres around %.2f N, %.2f W)", ctr$lat, abs(ctr$lon)),
  crs = "EPSG:32619 (WGS 84 / UTM zone 19N), per the deposited 2_SECR.R; the README leaves the datum to be confirmed",
  coordinatesCoarsened = list(value = FALSE, method = "transect centre points in __traps as deposited (metres, EPSG:32619); Canis latrans is IUCN LC and the source makes no statement about land ownership or sensitivity"),
  notShipped = list(`genotypes_22.csv, genotypes_23.csv` = "consensus microsatellite genotypes of the individuals (no ids in the files); genetic data, not survey observations",
                    `RMARK_22.txt, RMARK_23.txt` = sprintf("closed-capture histories; not a recode of the secr files, shipped as %s", T_CCR),
                    `CapeCodNationalSeashoreBoundary.*` = "park boundary shapefile used for the secr habitat mask",
                    `model outputs` = "pedigree-reconstruction results and abundance estimates in 3_CRE.R"),
  notes = paste("Experimental (E9): trap key with __traps. A transect is represented by one point (its centre), as in the authors' secr analysis; the transect lines are not deposited.",
                "y is a count of scats (155 individual-transect-occasions with one scat, 11 with two, 2 with three).",
                "Individuals first identified in 2023 (ids CCNS23_) have all-zero rows in 2022 (E4.4, at risk from the first period).",
                discrepancy, sprintf("The RMark histories are %s.", T_CCR), "The paper's DOI as Dryad gives it did not resolve when the table was built; the paper was not read.")))
dsw <- write_table(long, T_SCR, ds1, taxa = taxa, periods = periods, traps = traps, script = SCRIPT)
stage_dict_row(T_SCR,
  description = "Spatial capture-recapture of 91 coyotes identified from genotyped scats on 60 transects in Cape Cod National Seashore, Massachusetts: scats per individual x transect x occasion (four per year) in 2022 and 2023, with transect centre coordinates.",
  url = "https://doi.org/10.5061/dryad.hhmgqnkzq",
  reference = "Boudinot, K., Rosenblatt, E. G., Hanrahan, C. R., McKay, S. D., Medeiros, K. C., Sacks, B. N., & Murdoch, J. D. Estimating population size using pedigree-based reconstruction of a widespread mesocarnivore. Wildlife Biology.",
  doi_paper = "10.1002/wlb3.01807", doi_data = "10.5061/dryad.hhmgqnkzq",
  original_license = "CC0 1.0", derived_license = "CC0-1.0",
  notes = "Survey set from the README's statement that every transect was surveyed 4 times per year (inferred). The secr files and the RMark histories of the same deposit disagree (2023 occasions); sibling table boudinot_2026_capecod_coyote_ccr. Paper DOI from Dryad did not resolve on 2026-12-23. Fetched as the Dryad version zip.",
  source_via = "Dryad")
stage_tag_row(T_SCR, dsw, taxon_group = "Mammals", model_family = "Spatial capture-recapture (closed, genetic, count detector)",
  sampling_protocol = "scat_genotyping", design = "Multi-session (two years x four occasions; 60 scat transects)",
  realm = "Terrestrial", country = "USA", coordinates = "As published (transect centres, EPSG:32619, in __traps)",
  notes = "Experimental (E9): trap key + __traps; transects as point detectors. Survey set from the README. Sibling: boudinot_2026_capecod_coyote_ccr.",
  status = "tagged")

# ---- table 2: closed-capture histories (RMark files) ---------------------------------------------------------------
ch <- rbind(data.table(year = 2022L, ch = r22$ch, unit_sex = tolower(r22$sex)), data.table(year = 2023L, ch = r23$ch, unit_sex = NA_character_))
ch[, unit := sprintf("%d_%02d", year, seq_len(.N)), by = year]
long2 <- ch[, .(occasion = 1:4, y = as.integer(strsplit(ch, "")[[1]])), by = .(unit, period = year - 2021L, unit_sex)]
long2[, taxon := "CANLAT"]
long2 <- order_eco(long2)
stopifnot(nrow(long2) == (57L + 55L) * 4L, uniqueN(long2$unit) == 112, long2[, sum(y), keyby = period]$V1 == c(82L, 69L))
periods2 <- data.table(period = 1:2, year = 2022:2023, n_individuals = c(57L, 55L), n_occasions = 4L)
ds2 <- c(list(
  title = "Closed-capture histories of coyotes identified from genotyped scats, Cape Cod National Seashore, Massachusetts, 2022-2023"),
  common, list(
  samplingProtocol = "Scats collected along 60 transects of 1.5 km, each surveyed four times per year, and genotyped at 12 microsatellite loci to identify individuals; an individual is captured in an occasion when one of its scats was collected on any transect.",
  responseType = "detection",
  closureNote = "Each year is one closed session of four occasions (Huggins models, 1_CMR.R). The RMark files carry no individual ids, so a unit is a row of its year's file and is not linked to any unit of the other year, although the deposit's secr files show that 21 animals were detected in both years.",
  surveyEvidence = "deposited_matrix",
  geographicCoverage = "Cape Cod National Seashore, Massachusetts, USA",
  notShipped = list(`genotypes_22.csv, genotypes_23.csv` = "consensus microsatellite genotypes; genetic data, not survey observations",
                    `secr files` = sprintf("captures by transect and the transect coordinates, shipped as %s", T_SCR),
                    `model outputs` = "abundance estimates"),
  notes = paste("The histories as deposited for the authors' Huggins analysis: every row has at least one capture, and all four occasions were surveyed in both years. unit_sex is given for 2022 only (RMARK_23.txt has no sex column).",
                discrepancy, sprintf("The spatial table, with individual ids and sex for both years, is %s; use one table or the other, not both.", T_SCR),
                "The paper's DOI as Dryad gives it did not resolve when the table was built; the paper was not read.")))
dsw2 <- write_table(long2, T_CCR, ds2, taxa = taxa, periods = periods2, script = SCRIPT)
stage_dict_row(T_CCR,
  description = "Closed-population capture histories (four occasions per year) of coyotes identified from genotyped scats in Cape Cod National Seashore, Massachusetts: 57 individuals in 2022 and 55 in 2023, as deposited for a Huggins analysis, without individual ids.",
  url = "https://doi.org/10.5061/dryad.hhmgqnkzq",
  reference = "Boudinot, K., Rosenblatt, E. G., Hanrahan, C. R., McKay, S. D., Medeiros, K. C., Sacks, B. N., & Murdoch, J. D. Estimating population size using pedigree-based reconstruction of a widespread mesocarnivore. Wildlife Biology.",
  doi_paper = "10.1002/wlb3.01807", doi_data = "10.5061/dryad.hhmgqnkzq",
  original_license = "CC0 1.0", derived_license = "CC0-1.0",
  notes = "RMark input files; they disagree with the secr files of the same deposit (2023 occasions), so they are their own table; sibling boudinot_2026_capecod_coyote_scr. Units are not linked across years (no ids). Fetched as the Dryad version zip.",
  source_via = "Dryad")
stage_tag_row(T_CCR, dsw2, taxon_group = "Mammals", model_family = "Closed capture-recapture (Huggins, genetic)",
  sampling_protocol = "scat_genotyping", design = "Multi-session (two years x four occasions; units not linked across years)",
  realm = "Terrestrial", country = "USA", coordinates = "None in source (the RMark files have none; transect coordinates are in the sibling _scr table)",
  notes = "No individual ids in the source files; sex for 2022 only. Sibling with ids and transects: boudinot_2026_capecod_coyote_scr.",
  status = "tagged")
