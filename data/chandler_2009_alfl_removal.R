#!/usr/bin/env Rscript
# Table:  chandler_2009_alfl_removal
# Source: unmarked package files csv/alfl.csv and csv/alflCovs.csv (GPL >= 3): alder flycatcher
#         point counts with three 5-minute intervals at 50 points, Massachusetts, 2005
#         (Chandler, King & DeStefano 2009, Auk 126). The dataset of the unmarked
#         capture-recapture (multinomPois) vignette.
# Data:   alfl.csv: one row per detected individual with id (point), survey (1-3), and
#         interval1-3 (0/1 detected in that interval); alflCovs.csv: 50 points x woody,
#         struct, time.1-3 (time of day of each survey, decimal hours), date.1-3 (day of the
#         season of each survey; the origin is not stated in the package). All 50 points were
#         surveyed three times (no NA in time or date), asserted. Until 2026-12 the table
#         shipped survey 1 only, as in the unmarked vignette; all three surveys are shipped
#         now (#220), since the paper's detection model (p ~ time * date) rests on them.
#         The paper has 89 plots over 2005-2006; the package holds the 50 plots of 2005 only.
# Mapping (standard E1-E5, E9 declared stretch; multinomial N-mixture, removal design within
#   each survey, the layout unmarked::gmultmix takes): unit = point, taxon = EMPALN,
#   period = survey 1..3 (__periods), occasion = removal interval 1..3 with y_raw =
#   "int1".."int3", y = number of individuals FIRST detected in that interval of that survey;
#   unit_woody, unit_struct; period_time_h, period_date_day (constant within point x survey,
#   so period_ under E5; gmultmix's yearlySiteCovs).
#   multinomialType = removal (E9: the cell-probability function is metadata, not data).
#   surveyEvidence = deposited_matrix (every point has a time and date for every survey;
#   points with no detections in a survey are all-zero cells).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressPackageStartupMessages(library(unmarked))
TABLE <- "chandler_2009_alfl_removal"

alfl <- read.csv(system.file("csv", "alfl.csv", package = "unmarked"))
covs <- read.csv(system.file("csv", "alflCovs.csv", package = "unmarked"), row.names = 1)
stopifnot(nrow(covs) == 50, all(alfl$id %in% rownames(covs)), all(alfl$survey %in% 1:3),
          nrow(alfl) == 98L, identical(as.vector(table(alfl$survey)), c(50L, 31L, 17L)),
          all(as.matrix(alfl[, c("interval1", "interval2", "interval3")]) %in% 0:1),
          all(rowSums(alfl[, c("interval1", "interval2", "interval3")]) > 0),
          !anyNA(covs), all(covs[, paste0("time.", 1:3)] > 4 & covs[, paste0("time.", 1:3)] < 11),
          all(covs$date.1 < covs$date.2 & covs$date.2 < covs$date.3))           # surveys in date order
alfl$ch <- factor(paste0(alfl$interval1, alfl$interval2, alfl$interval3),
                  levels = c("001", "010", "011", "100", "101", "110", "111"))
alfl$id <- factor(alfl$id, levels = rownames(covs))
# first-detection interval counts per point x survey: M x (3 surveys x 3 intervals), survey-major
y <- do.call(cbind, lapply(1:3, function(s) {
  H <- table(alfl$id[alfl$survey == s], alfl$ch[alfl$survey == s])
  cbind(rowSums(H[, c("100", "101", "110", "111")]), rowSums(H[, c("010", "011")]), H[, "001"])
}))
storage.mode(y) <- "integer"
stopifnot(nrow(y) == 50, sum(y) == nrow(alfl), sum(y[, 1:3]) == 50L)
long <- array_to_eco(y, taxon = "EMPALN", site_ids = rownames(covs),
                     site_covs = data.frame(woody = covs$woody, struct = covs$struct),
                     period = rep(1:3, each = 3),
                     period_covs = list(time_h = as.matrix(covs[, paste0("time.", 1:3)]),
                                        date_day = as.matrix(covs[, paste0("date.", 1:3)])),
                     y_raw = matrix(rep(c("int1", "int2", "int3"), 3), 50, 9, byrow = TRUE))
long <- order_eco(long)
stopifnot(nrow(long) == 450, setequal(long$unit, rownames(covs)), sum(long$y) == 98L,
          identical(sort(unique(long$period)), 1:3), identical(sort(unique(long$occasion)), 1:3),
          all(long[, .(s = sum(y)), by = period]$s == c(50L, 31L, 17L)))
periods <- data.table(period = 1:3, survey = 1:3, year = 2005L,
                      date_day_min = sapply(1:3, function(s) min(covs[[paste0("date.", s)]])),
                      date_day_max = sapply(1:3, function(s) max(covs[[paste0("date.", s)]])),
                      n_detected = c(50L, 31L, 17L))

taxa <- make_taxa("EMPALN", "Empidonax alnorum", vernacularName = "Alder Flycatcher")
dataset <- list(
  title = "Alder flycatcher removal counts, 50 points x 3 surveys x 3 five-minute intervals, Massachusetts 2005 (unmarked alfl.csv)",
  creator = "Chandler, Richard B.; King, David I.; DeStefano, Stephen",
  pubDate = "2009", sourceURL = "https://cran.r-project.org/package=unmarked",
  citation = "Chandler, R. B., King, D. I. & DeStefano, S. (2009). Scrub-shrub bird habitat associations at multiple spatial scales in beaver meadows in Massachusetts. The Auk 126(1), 186-197. https://doi.org/10.1525/auk.2009.08083. Data as bundled in unmarked (Fiske & Chandler 2011), files csv/alfl.csv and csv/alflCovs.csv.",
  paperDOI = "10.1525/auk.2009.08083",
  intellectualRights = list(spdx = "GPL-3.0-or-later", url = "https://www.gnu.org/licenses/gpl-3.0.html"),
  abstract = "Textbook multinomial N-mixture (removal) dataset: alder flycatchers first detected in each of three consecutive 5-minute intervals of a 15-minute point count at 50 points in beaver meadows, Massachusetts, 2005, on each of three surveys, with the time and date of each survey. The unmarked capture-recapture vignette analyses survey 1; Chandler, King & DeStefano (2009) model detection on time and date across the surveys.",
  samplingProtocol = "15-minute point counts split into three 5-minute removal intervals; individuals assigned to the interval of first detection. Per-individual time and distance records in the source are collapsed to interval counts.",
  samplingProtocolCode = "point_count", surveyEvidence = "deposited_matrix",
  responseType = "multinomial_cell", multinomialType = "removal", unitKind = "site", closure = "closed",
  closureNote = "occasion (removal intervals within one 15-minute count); between the three surveys of the season the paper assumes a closed population (repeated-count N-mixture), gmultmix allows temporary emigration",
  periodKind = "visit", occasionKind = "cell", taxonInclusion = "single",
  geographicCoverage = "Beaver meadows, western Massachusetts, USA (no coordinates in the package files)",
  temporalCoverage = "2005",
  coordinatesCoarsened = NA,
  notes = "Until December 2026 the table held survey 1 only (unit_time_survey1, unit_date_survey1); it now holds all three surveys, with survey time (decimal hours) and date (day of the season, origin not stated in the package) as period_time_h and period_date_day (#220). The paper analyses 89 plots over 2005-2006; the package, and so this table, holds the 50 plots of 2005.",
  notShipped = list(plots_2006 = "the paper's 2006 plots (89 plots over 2005-2006) are not in the package files",
                    per_individual_rows = "individual capture histories across intervals are collapsed to first-detection interval counts"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/chandler_2009_alfl_removal.R")
stage_dict_row(TABLE,
  description = "Alder flycatcher removal counts (individuals first detected in each of three 5-minute intervals) on each of three surveys at 50 points in Massachusetts beaver meadows, 2005, with woody vegetation and structure per point and time and date per survey (unmarked alfl.csv; Chandler, King & DeStefano 2009). First multinomial_cell table.",
  url = "https://cran.r-project.org/package=unmarked",
  reference = "Chandler, R. B., King, D. I. & DeStefano, S. (2009). Scrub-shrub bird habitat associations at multiple spatial scales in beaver meadows in Massachusetts. The Auk 126(1), 186-197.",
  doi_paper = "10.1525/auk.2009.08083", original_license = "GPL-3", derived_license = "GPL-3",
  notes = "Textbook dataset bundled with an R package. occasion indexes the removal interval (standard E9 declared stretch); multinomialType = removal. Round-trip tested in converters/rt_03_alfl_removal.R.",
  source_via = "R package (unmarked)")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "Multinomial N-mixture (removal)",
  sampling_protocol = "point_count", design = "Single-season, 3 surveys (removal within survey)", realm = "Terrestrial", country = "USA",
  coordinates = "None in source", notes = "Textbook dataset (unmarked). Declared stretch: occasion = removal interval.")
