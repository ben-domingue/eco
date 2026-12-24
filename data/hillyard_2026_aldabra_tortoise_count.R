#!/usr/bin/env Rscript
# Table:  hillyard_2026_aldabra_tortoise_count
# Source: Dryad, doi:10.5061/dryad.0p2ngf2hj (CC0 1.0), version of 2026-09-29.
# Paper:  Hillyard, L. B. et al. (2026). Inferring the abundance of an island megaherbivore from semi-structured
#         distance sampling. Ecology and Evolution 16: e74282. doi:10.1002/ece3.74282 (open access, read).
# Data:   M.rds: 3,683 rows, one per 50 m transect section x season surveyed (430 sections of 17 transects, ten seasons:
#           Dry and Wet of 2018-2022), with the tortoise count, zeros included, and the habitat code (harmonised).
#         torts.rds: 9,162 tortoises, each with walk id (TransectID), transect, date, section, habitat, perpendicular
#           distance (0 to 50 m) and season. Counting them by section and season gives M's count exactly (asserted).
#         AnalysisCode.R, README.md. The wet season of year t is November of t to April of t + 1 (paper).
#         Facts about the walks, asserted below:
#         - 15 transect-seasons, all on four transects (PBC, PDA, PDB, PDV), hold two walks on two dates (36 days to five months
#           apart), whose tortoises M adds up. The paper says each transect was walked once per season.
#         - 2018 Dry, transects GTK and GTT: both walks of 2018-09-13 (one coded GTT, one coded GTK) carry only GTT
#           section codes, so M gives GTT the tortoises of both and gives GTK 0 on all 40 sections, although GTK has 29
#           to 136 tortoises in each other season. Which sections the GTK walk's tortoises were on cannot be recovered.
#         - 2021 Wet: the walk coded GTK carries only GTT sections and the walk coded GTT only GTK sections; the section
#           codes are followed, as M does.
# Mapping (repeated counts, one species, multi-season; responseType count, unitKind site):
#   unit = 50 m section (source code), cluster_id = transect, period = season in time order (1 = 2018 Dry, 2 = 2018 Wet,
#   ..., 10 = 2022 Wet; __periods), occasion = walk within the season (1, or 2 where there were two), date = walk date,
#   unit_habitat. y = tortoises recorded on the section on that walk, so M's two-walk sums are split by TransectID and a
#   walk covers every section of its transect, as M's rows do (E1: y is never an aggregate over surveys).
#   surveyEvidence = row_presence (M has an explicit row, 0 included, per section surveyed).
# Not shipped: see notShipped (exact distances: how the standard carries unbinned distances is an open question).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "hillyard_2026_aldabra_tortoise_count"; DOI <- "10.5061/dryad.0p2ngf2hj"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
M <- as.data.table(readRDS(file.path(dir, "M.rds"))); tt <- as.data.table(readRDS(file.path(dir, "torts.rds")))
M <- M[, .(unit = site, season = Occasion, count, cluster_id = Transect, unit_habitat = VegType)]
SEAS <- paste0(rep(2018:2022, each = 2), c("_Dry", "_Wet"))
stopifnot(nrow(M) == 3683L, uniqueN(M$unit) == 430L, uniqueN(M$cluster_id) == 17L, setequal(M$season, SEAS), !anyNA(M),
          !anyDuplicated(M[, .(unit, season)]), all(substr(M$unit, 1, 3) == M$cluster_id), all(M$count >= 0),
          all(M[, uniqueN(unit_habitat), by = unit]$V1 == 1L), nrow(tt) == 9162L, !anyNA(tt), !anyDuplicated(tt$ID),
          all(tt$DistFromTransect >= 0 & tt$DistFromTransect <= 50))
# a surveyed transect-season has all its sections
stopifnot(M[, .N, by = .(cluster_id, season)][, uniqueN(N), by = cluster_id][, all(V1 == 1L)])
t1 <- tt[, .(unit = SectionCode, season = occasion, walk = TransectID, code = TransectCode, date = format(DateOfTransect))]
t1[, cluster_id := substr(unit, 1, 3)]
chk <- merge(M, t1[, .N, by = .(unit, season)], by = c("unit", "season"), all = TRUE)
stopifnot(!anyNA(chk$count), all(chk$count == fcoalesce(chk$N, 0L)))
stopifnot(all(t1[, uniqueN(date), by = walk]$V1 == 1L), uniqueN(t1$walk) == 157L)
# the GTK / GTT mix-ups
mis <- unique(t1[code != cluster_id, .(season, code, cluster_id)])[order(season, code)]
stopifnot(identical(mis$season, c("2018_Dry", "2021_Wet", "2021_Wet")), identical(mis$code, c("GTK", "GTK", "GTT")),
          M[cluster_id == "GTK" & season == "2018_Dry", .N == 40L && sum(count) == 0L],
          M[cluster_id == "GTT" & season == "2018_Dry", .N == 23L && sum(count) == 89L],
          range(M[cluster_id == "GTK" & season != "2018_Dry", sum(count), by = season]$V1) == c(29L, 136L))
bad <- function(x) x$season == "2018_Dry" & x$cluster_id %in% c("GTK", "GTT")
M <- M[!bad(M)]; t1 <- t1[!bad(t1)]
stopifnot(nrow(M) == 3620L, nrow(t1) == 9073L)
walks <- unique(t1[, .(cluster_id, season, walk, date)])[order(cluster_id, season, date)]
walks[, occasion := seq_len(.N), by = .(cluster_id, season)]
two <- walks[, .(n = .N, gap = as.integer(as.IDate(max(date)) - as.IDate(min(date)))), by = .(cluster_id, season)][n > 1]
ts <- unique(M[, .(cluster_id, season)])
stopifnot(nrow(ts) == 140L, nrow(walks) == 155L, nrow(fsetdiff(ts, walks[, .(cluster_id, season)])) == 0L,
          nrow(two) == 15L, all(two$n == 2L), min(two$gap) == 36L, max(two$gap) < 153L,
          setequal(two$cluster_id, c("PBC", "PDA", "PDB", "PDV")))
long <- merge(M[, .(unit, season, cluster_id, unit_habitat, count)], walks, by = c("cluster_id", "season"), allow.cartesian = TRUE)
long[t1[, .N, by = .(unit, walk)], on = .(unit, walk), y := i.N]; long[is.na(y), y := 0L]
stopifnot(sum(long$y) == 9073L, all(long[, sum(y) == count[1], by = .(unit, season)]$V1))
long[, `:=`(period = match(season, SEAS), taxon = "ALDGIG")]
long <- order_eco(long[, .(unit, taxon, y, period, occasion, date, cluster_id, unit_habitat)])
extra <- M[two, on = .(cluster_id, season), .N]
stopifnot(nrow(long) == 3620L + extra, uniqueN(long$unit) == 430L)
periods <- walks[, .(start_date = min(date), end_date = max(date), n_walks = .N), by = season][, period := match(season, SEAS)][order(period)]
stopifnot(all(diff(as.IDate(periods$start_date)) > 0), all(as.IDate(periods$start_date)[-1] > as.IDate(periods$end_date)[-10]))
setcolorder(periods, "period")
taxa <- make_taxa("ALDGIG", "Aldabrachelys gigantea", vernacularName = "Aldabra giant tortoise")
dataset <- list(
  title = "Aldabra giant tortoise counts on 430 transect sections of 50 m over ten seasons, Aldabra Atoll, 2018-2023",
  creator = "Hillyard, Lara; Bunbury, Nancy; Kaiser-Bunbury, Chris; Hodgson, Dave; A'Bear, Luke; Sanchez, Cheryl; Jones, Christopher; Burt, April; Fleischer-Dogley, Frauke; Hudson, Dave",
  pubDate = "2026-09-29", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Hillyard, L., Bunbury, N., Kaiser-Bunbury, C., Hodgson, D., A'Bear, L., Sanchez, C., Jones, C., Burt, A., Fleischer-Dogley, F., & Hudson, D. (2026). Data and code from: Inferring the abundance of an island megaherbivore from semi-structured distance sampling [Data set]. Dryad. https://doi.org/10.5061/dryad.0p2ngf2hj",
  paperDOI = "10.1002/ece3.74282",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Counts of Aldabra giant tortoises on 17 line transects divided into 50 m sections, walked in the dry (May to October) and wet (November to April) seasons of 2018 to 2022 on Aldabra Atoll, Seychelles. One row per section and walk, with the section's habitat.",
  samplingProtocol = "Two observers walk a transect between sunrise and 09:00 and record every tortoise seen within 50 m of the line with its 50 m section and perpendicular distance. Mostly visible adults and sub-adults: small juveniles are cryptic.",
  samplingProtocolCode = "line_transect", responseType = "count", unitKind = "site",
  closure = "open", closureNote = "most transect-seasons have one walk; 15 have two, 36 days to about five months apart, so the count on a section may change between them as tortoises move.",
  periodKind = "session", occasionKind = "time", taxonInclusion = "single", surveyEvidence = "row_presence",
  surveyEvidenceNote = "The deposited section table has a row, zero included, for every section of a transect surveyed in a season. Where the tortoise records of a transect-season come from two dated walks, each walk is taken to cover all sections of the transect; a second walk that met no tortoise at all would leave no trace.",
  temporalCoverage = "2018-06-05/2023-01-27", geographicCoverage = "Aldabra Atoll, Seychelles (islands of Grande Terre, Picard and Malabar); no coordinates in the deposit",
  covariateNote = "unit_habitat: MAN mangroves, OMX open mixed scrub, SMX standard mixed scrub, PEM Pemphis scrub, GRA grassland, EXP exposed surface, CHP champignon rock, SND sand (labels as harmonised by the authors).",
  notes = "The authors analyse the wet-season counts, summed per section and season, in a hierarchical distance-sampling model. In 2021 Wet the walk codes of transects GTK and GTT are swapped in the individual records; the section codes are followed. Counts are of tortoises within 50 m of the line.",
  notShipped = list(
    distances = "the exact perpendicular distance of each of the 9,162 tortoises (torts.rds, DistFromTransect): the standard has no settled form for unbinned distances; the counts are complete without them",
    gtk_gtt_2018_dry = "transects GTK and GTT in 2018 Dry (63 section rows, 89 tortoises): the two walks of 2018-09-13 both carry GTT section codes, so GTT holds the tortoises of two walks and GTK's 40 zeros are not evidence of absence",
    helper_columns = "M (count + 200) and the factor-coded copies of section and habitat"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE, description = "Counts of Aldabra giant tortoises on 430 fifty-metre sections of 17 transects in ten dry and wet seasons, Aldabra Atoll, Seychelles, 2018-2023, with habitat.",
  url = paste0("https://doi.org/", DOI), reference = "Hillyard, L. B., Bunbury, N., Kaiser-Bunbury, C. N., Hodgson, D., A'Bear, L., Sanchez, C. L., Jones, C. W., Burt, A., Fleischer-Dogley, F. & Hudson, D. W. (2026). Inferring the abundance of an island megaherbivore from semi-structured distance sampling. Ecology and Evolution, 16, e74282. https://doi.org/10.1002/ece3.74282",
  doi_paper = "10.1002/ece3.74282", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Seasonal sums split into dated walks; exact distances not shipped; two transects in 2018 Dry dropped (section codes contradictory).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Reptiles", model_family = "N-mixture (open population)", sampling_protocol = "line_transect",
  design = "Multi-season (ten dry and wet seasons; one walk a season, two in 15 transect-seasons)", realm = "Terrestrial", country = "SYC",
  coordinates = "None in source", notes = "Section counts from a distance-sampling survey; the exact distances are at the source.", status = "tagged")
