#!/usr/bin/env Rscript
# Table:  wheelhouse_2025_jprf_mustelid_occ
# Source: Borealis doi:10.5683/SP3/R62RDE, "Replication Data for: Riparian areas and fine-scale forest structure drive
#         occupancy patterns of sympatric mustelids". Licence on the record: CC0 1.0 (asserted; the readme leaves its
#         licence line as the unfilled template).
# Paper:  Wheelhouse, L., Bryan, H., Crowley, S., Johnson, C. & Hodder, D. (2025). Riparian Areas and Fine-Scale Forest
#         Cover and Structure Drive Occupancy Patterns of Sympatric Mustelids. Ecol Evol 15: e71370. NOT READ for this
#         script; the readme and files were.
# Data:   one file per winter (2015, 2016, 2020, 2021, 2022), 66 camera sites each; columns <species><k> are the
#         detection (1/0) of the species in sampling period k (4 in 2015, 5 in the others), with temperature, snow
#         depth and days of bait per period, and habitat per site. No missing detection (asserted).
# Mapping (dynamic occupancy, multi-species): unit = site, period = winter, occasion = sampling period, y = detection.
#   Marten (MN), mink (MK) and weasel (W) are in all five files; fisher (FR) only in 2020-2022, so __survey_taxa lists
#   the taxa per winter. surveyEvidence = deposited_matrix.
#   Site habitat can differ between files, so it is shipped at the period level.
# Not shipped: grouse (GR), snowshoe hare (SH), red squirrel (RS) and FS columns, which hold values up to 13 although the
#   readme calls every species column presence or absence (FS is not defined at all).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "wheelhouse_2025_jprf_mustelid_occ"; DOI <- "10.5683/SP3/R62RDE"
API <- "https://borealisdata.ca/api/"
v <- fromJSON(download_cached(paste0(API, "datasets/:persistentId/?persistentId=doi:", DOI), TABLE, "record.json"), simplifyVector = FALSE)$data$latestVersion
stopifnot(identical(v$license$name, "CC0 1.0"))
fl <- rbindlist(lapply(v$files, function(f) list(name = f$dataFile$filename, id = f$dataFile$id)))
YEARS <- c(2015L, 2016L, 2020L, 2021L, 2022L)
SP <- c(MN = "MARAME", MK = "NEOVIS", W = "MUSTSP", FR = "PEKPEN")
one <- function(yr) {
  f <- download_cached(paste0(API, "access/datafile/", fl[name == sprintf("%d_co_occ.tab", yr), id]), TABLE, sprintf("%d.tab", yr))
  d <- fread(f, colClasses = list(character = "Site"))
  K <- if (yr == 2015L) 4L else 5L
  stopifnot(nrow(d) == 66L, !anyDuplicated(d$Site))
  has <- intersect(names(SP), sub("1$", "", grep("1$", names(d), value = TRUE)))
  stopifnot(setequal(has, if (yr >= 2020L) names(SP) else c("MN", "MK", "W")))
  col <- function(stem, k) if (paste0(stem, k) %in% names(d)) as.numeric(d[[paste0(stem, k)]]) else rep(NA_real_, 66L)
  rbindlist(lapply(has, function(s) rbindlist(lapply(seq_len(K), function(k) {
    y <- d[[paste0(s, k)]]; stopifnot(all(y %in% 0:1))
    data.table(unit = trimws(d$Site), taxon = SP[[s]], y = as.integer(y), period = match(yr, YEARS), occasion = k,
               obs_temperature_C = round(col("Temp", k), 2), obs_snow_depth_cm = col("SD", k), obs_bait_days = round(col("Bait", k), 2),
               period_canopy_0_3m_pct = d$cc03, period_canopy_3_10m_pct = d$cc310, period_canopy_over10m_pct = d$cc10,
               period_dist_riparian_m = d$ripdist, period_tree_type = trimws(d$treetype),
               period_coarse_wood_m3 = if ("CWD" %in% names(d)) as.numeric(d$CWD) else NA_real_)
  }))))
}
long <- rbindlist(lapply(YEARS, one))
stopifnot(nrow(long) == 66L * (3L * 4L + 3L * 5L + 3L * 4L * 5L), !anyNA(long$y))
cat("sites:", uniqueN(long$unit), " in all five winters:", long[, uniqueN(period), by = unit][V1 == 5L, .N], "\n")
print(long[, .(det = sum(y)), by = .(taxon, period)][, dcast(.SD, taxon ~ period, value.var = "det")])
taxa <- make_taxa(unname(SP), c("Martes americana", "Neogale vison", "Mustela", "Pekania pennanti"),
                  vernacularName = c("American marten", "American mink", "weasel", "fisher"), taxonRank = c("species", "species", "genus", "species"),
                  lookupName = c("Martes americana", "Neovison vison", "Mustela", "Pekania pennanti"), no_key = "MUSTSP", taxonRemarks = c(NA, NA, "the source records 'weasel' without a species", NA))
h <- gbif_taxon_hinted("Mustela", list(kingdom = "Animalia", family = "Mustelidae"))   # the bare genus is ambiguous in GBIF
stopifnot(identical(h$rank, "genus"), identical(h$canonicalName, "Mustela"))
taxa[taxon == "MUSTSP", `:=`(taxonID = h$taxonID, gbifMatchType = h$matchType)]
print(taxa)
survey_taxa <- unique(long[, .(taxon, period)])
cite <- "Wheelhouse, L., Bryan, H., Crowley, S., Johnson, C., & Hodder, D. (2025). Replication Data for: Riparian areas and fine-scale forest structure drive occupancy patterns of sympatric mustelids [Dataset]. Borealis. https://doi.org/10.5683/SP3/R62RDE"
ref <- "Wheelhouse, L., Bryan, H., Crowley, S., Johnson, C., & Hodder, D. (2025). Riparian Areas and Fine-Scale Forest Cover and Structure Drive Occupancy Patterns of Sympatric Mustelids. Ecology and Evolution, 15, e71370."
dataset <- list(
  title = "Camera-trap detections of marten, mink, weasels and fisher at 66 sites a winter, John Prince Research Forest, British Columbia, five winters 2015-2022",
  creator = "Wheelhouse, Lauren; Bryan, Heather; Crowley, S.; Johnson, C.; Hodder, D.", pubDate = "2025", doi = DOI, paperDOI = "10.1002/ece3.71370",
  sourceURL = paste0("https://doi.org/", DOI), citation = cite, intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Detection histories of four mustelid taxa at 66 baited camera sites in each of five winters (2015, 2016, 2020, 2021, 2022), four or five sampling periods a winter, with temperature, snow depth and bait availability per period and forest structure per site. The authors modelled occupancy and co-occurrence.",
  samplingProtocol = "Baited video camera traps; every video was watched and species, date and time recorded, then reduced to detection per sampling period.",
  samplingProtocolCode = "camera_trap", surveyEvidence = "deposited_matrix", responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "occasion = sampling period within the winter (4 in 2015, 5 otherwise); the files do not date the periods",
  periodKind = "year_or_season", occasionKind = "time", taxonInclusion = "target",
  surveyTaxaNote = "Fisher has columns only in the 2020, 2021 and 2022 files; __survey_taxa lists the taxa per winter.",
  geographicCoverage = "John Prince Research Forest, central British Columbia, Canada (54.58-54.75 N, 124.17-124.60 W; no site coordinates deposited)",
  temporalCoverage = "2015/2022",
  covariateNote = "obs_temperature_C = mean temperature, obs_snow_depth_cm = mean snow depth (2020 on), obs_bait_days = mean days bait was available, per sampling period; period_canopy_* = canopy cover by height class (%), period_dist_riparian_m, period_tree_type and period_coarse_wood_m3 (2021 on) are the site's values in that winter's file.",
  notShipped = list(`GR, SH, RS, FS` = "grouse, snowshoe hare, red squirrel and an undefined code: values up to 13 where the readme says presence or absence",
                    sdavg = "mean of the per-period snow depths (2021, 2022)"),
  notes = "The readme gives the collection dates as February 2020 to April 2022 although the files include 2015 and 2016.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = data.table(period = 1:5, year = YEARS), survey_taxa = survey_taxa, script = "data/wheelhouse_2025_jprf_mustelid_occ.R")
stage_dict_row(TABLE, description = "Detection/non-detection of marten, mink, weasels and fisher at 66 baited camera sites in each of five winters, John Prince Research Forest, British Columbia, with weather, bait and forest covariates.",
  url = paste0("https://doi.org/", DOI), reference = ref, doi_paper = "10.1002/ece3.71370", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Fisher surveyed for only in 2020-2022 (__survey_taxa). Paper not read.", source_via = "Borealis")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Dynamic occupancy (multi-species)", sampling_protocol = "camera_trap",
  design = "Multi-season (5 winters x 4-5 periods)", realm = "Terrestrial", country = "CAN", coordinates = "None in source", notes = "Baited cameras; same forest as koetke_2024_jprf_moose_count.")
