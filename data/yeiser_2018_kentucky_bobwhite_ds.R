#!/usr/bin/env Rscript
# Table:  yeiser_2018_kentucky_bobwhite_ds
# Source: Dryad, doi:10.5061/dryad.bn7p2f5 (CC0 1.0).
# Paper:  Yeiser, J. M., Morgan, J. J., Baxley, D. L., Chandler, R. B. & Martin, J. A. (2018). Private land conservation has
#         landscape-scale benefits for wildlife in agroecosystems. Journal of Applied Ecology 55: 1930-1939.
#         doi:10.1111/1365-2664.13136 (not openly readable). The design is from chapters 1 and 2 of the first author's
#         dissertation (Yeiser 2018, University of Georgia), the same study: 5-minute roadside point counts in June of
#         2010-2015 in the Green River Basin, Kentucky; "Some points were not surveyed correctly in our initial year of
#         sampling (2010), so we removed those sampling events from the analysis (i.e., those points for that year are
#         'NA')"; "We sampled 231 points in 2010 and 247 points from 2011-2015".
# Data:   JAPPL-2017-01144_Data.zip: seven .Rdata files of model inputs. DataNoForecast has the six survey years; the six
#         *ReEnroll files repeat them followed by 19 forecast years without data (y asserted equal for one of them).
#         Used here: y (247 points x 6 years, singing males), ydet (247 x 5 distance bands x 6), db (band limits 0, 25, 65,
#         125, 225, 450 m), crep0 (standardised local CREP density per point and year). Others: D, crepall, U
#         (distances to, and CREP density of, the raster cells within 10 km), pix, point.area (geometry).
#         The deposited yearly totals are 153, 172, 178, 189, 221, 174; the dissertation's chapter 2 text gives 159, 182,
#         180, 195, 227, 180, and its Table 3.3 gives the deposited 153 (2010) and 174 (2015).
# Mapping (binned point-transect distance sampling, one visit a year; responseType multinomial_cell, unitKind site):
#   unit = point (source code), period = year - 2009, occasion = distance band 1-5 with y_raw its label, y = singing males
#   first detected in the band. A year with NA at a point has no rows (16 points in 2010).
#   surveyEvidence = deposited_matrix. E7: points are roadside in private farmland, but no coordinates are deposited.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "yeiser_2018_kentucky_bobwhite_ds"; DOI <- "10.5061/dryad.bn7p2f5"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
xd <- file.path(dirname(dir), "unzipped"); if (!dir.exists(xd)) unzip(file.path(dir, "JAPPL-2017-01144_Data.zip"), exdir = xd)
rd <- function(f, o) { e <- new.env(); load(list.files(xd, f, full.names = TRUE, recursive = TRUE), e); e[[o]] }
d <- rd("DataNoForecast", "data"); f0 <- rd("Data0ReEnroll", "data_0")
stopifnot(identical(as.numeric(d$db), c(0, 25, 65, 125, 225, 450)), identical(dim(d$y), c(247L, 6L)), identical(dim(d$ydet), c(247L, 5L, 6L)),
          isTRUE(all.equal(unname(f0$y[, 1:6]), unname(d$y))), all(is.na(f0$y[, 7:25])))
pts <- rownames(d$y); na <- is.na(unname(d$y))
stopifnot(!anyDuplicated(pts), identical(rownames(d$ydet), pts), identical(colSums(na), c(16, 0, 0, 0, 0, 0)))
for (b in 1:5) stopifnot(identical(unname(is.na(d$ydet[, b, ])), na))
stopifnot(all(apply(d$ydet, c(1, 3), sum)[!na] == d$y[!na]), !anyNA(d$crep0),
          identical(as.integer(colSums(d$y, na.rm = TRUE)), c(153L, 172L, 178L, 189L, 221L, 174L)))
LAB <- c("0-25", "25-65", "65-125", "125-225", "225-450")
g <- CJ(t = 1:6, i = 1:247, b = 1:5)[!na[cbind(i, t)]]
long <- g[, .(unit = pts[i], taxon = "NOBO", y = as.integer(d$ydet[cbind(i, b, t)]), y_raw = LAB[b], period = t, occasion = b,
              period_crep_local_std = round(d$crep0[cbind(i, t)], 4))]
long <- order_eco(long)
stopifnot(nrow(long) == 1466L * 5L, sum(long$y) == 1087L, uniqueN(long$unit) == 247L)
periods <- data.table(period = 1:6, year = 2010:2015, n_points = as.integer(colSums(!na)))
taxa <- make_taxa("NOBO", "Colinus virginianus", vernacularName = "Northern Bobwhite")
dataset <- list(
  title = "Northern Bobwhite point counts in five distance bands at 247 roadside points over six years, Kentucky farmland, 2010-2015",
  creator = "Yeiser, John M.; Morgan, John J.; Baxley, Danna L.; Chandler, Richard B.; Martin, James A.", pubDate = "2019-02-14", doi = DOI,
  sourceURL = paste0("https://doi.org/", DOI),
  citation = "Yeiser, J. M., Morgan, J. J., Baxley, D. L., Chandler, R. B., & Martin, J. A. (2019). Data from: Private land conservation has landscape-scale benefits for wildlife in agroecosystems [Data set]. Dryad. https://doi.org/10.5061/dryad.bn7p2f5",
  paperDOI = "10.1111/1365-2664.13136", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Singing male Northern Bobwhite counted once each June from 2010 to 2015 at 247 roadside points in the Green River Basin, Kentucky, along a gradient of land enrolled in the Conservation Reserve Enhancement Program (CREP). Counts are given in five distance bands out to 450 m.",
  samplingProtocol = "Five-minute roadside point counts in June by state agency biologists; singing males recorded with distance, grouped into bands and truncated at 450 m.",
  samplingProtocolCode = "point_count", surveyEvidence = "deposited_matrix", responseType = "multinomial_cell",
  distanceBreaks = c(0, 25, 65, 125, 225, 450), distanceUnits = "m", transectType = "point", unitKind = "site",
  closure = "closed", closureNote = "the occasions are the distance bands of one five-minute count; abundance is open between years.",
  periodKind = "year_or_season", occasionKind = "cell", taxonInclusion = "single", temporalCoverage = "2010-06/2015-06",
  geographicCoverage = "Green River Basin, south central Kentucky, USA (private farmland, points on roadsides); no coordinates in the deposit",
  covariateNote = "period_crep_local_std: density of CREP land in the point's own sampling unit in the year, standardised by the authors (the constants are not deposited).",
  notes = "The published paper was not readable by script; the protocol is from the first author's dissertation (University of Georgia, 2018), which reports the same study. Sixteen points were not surveyed correctly in 2010 and have no rows that year. The dissertation's text gives yearly totals 2 to 10 birds higher than the deposited counts (its Table 3.3 agrees with the deposit). The authors fit an open-population distance-sampling model with density dependence.",
  notShipped = list(landscape_crep = "D, crepall, U: distances to, and standardised CREP density of, up to 485 raster cells within 10 km of each point and year, the input to the authors' landscape smoother",
                    forecast_files = "six files that repeat these data with simulated CREP re-enrolment for 19 forecast years (no counts)",
                    geometry = "pix and point.area, which follow from distanceBreaks"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE, description = "Yearly June point counts of singing Northern Bobwhite in five distance bands at 247 roadside points in Kentucky farmland, 2010-2015, with local conservation-program land.",
  url = paste0("https://doi.org/", DOI), reference = "Yeiser, J. M., Morgan, J. J., Baxley, D. L., Chandler, R. B. & Martin, J. A. (2018). Private land conservation has landscape-scale benefits for wildlife in agroecosystems. Journal of Applied Ecology, 55, 1930-1939. https://doi.org/10.1111/1365-2664.13136",
  doi_paper = "10.1111/1365-2664.13136", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Distance bands as deposited (0, 25, 65, 125, 225, 450 m); landscape CREP rasters not shipped.", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "Distance sampling (open population)", sampling_protocol = "point_count",
  design = "Multi-season (247 points x 6 years, one count a year, 5 distance bands)", realm = "Terrestrial", country = "USA", coordinates = "None in source",
  notes = "Roadside points in private farmland; no coordinates in the deposit.", status = "tagged")
