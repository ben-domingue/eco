#!/usr/bin/env Rscript
# Table:  furnas_2019_mojave_lizards_ds
# Source: Dryad, doi:10.5061/dryad.j1m1t3t (CC0 1.0).
# Paper:  Furnas, B. J., Newton, D. S., Capehart, G. D. & Barrows, C. W. (2019). Hierarchical distance sampling to estimate
#         population sizes of common lizards across a desert ecoregion. Ecology and Evolution 9: 3046-3058.
#         doi:10.1002/ece3.4780 (open access, read).
# Data:   lizard_data.RData, a list `data`: y.csbliz, y.weswhi, y.zetliz (229 sites x 6 distance bins x 3 visits, counts of
#         adult lizards), ndvi, dev, ambient (standardised), standards (their means and SDs), tlengths (transect length,
#         m), rands (66,812 prediction cells). lizard_model.R gives the species behind the codes and the bin breaks
#         0, 0.5, 1.5, 2.5, 3.5, 6.5, 13.5 m. The bins are the authors' data: the exact distances are not deposited.
#         Counts are NA for all bins and species at 18 site-visits (212 sites with 3 visits, 16 with 2, 1 with 1, as in
#         the paper); the temperature array has a value there, so it is not evidence of a visit.
# Mapping (binned line-transect distance sampling, repeat visits; responseType multinomial_cell, unitKind site):
#   unit = site (transect), cluster_id = the number in the site code (123 values, one to four sites each; the letter A to D is the site. The
#   paper describes 1-3 survey locations per hexagon of a national grid; that the number is the hexagon is our reading).
#   period = visit 1-3 (one to four weeks apart, April to July 2016): the authors hold the site's population constant
#   and let availability change between visits (gdistsamp), so periodKind = visit. occasion = distance bin 1-6, y_raw =
#   its label. taxon = the authors' code. Covariates are put back on their own scale with `standards`.
#   surveyEvidence = deposited_matrix (NA not surveyed, 0 none seen; NA pattern identical across species and bins).
# Not shipped: rands (prediction grid).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "furnas_2019_mojave_lizards_ds"; DOI <- "10.5061/dryad.j1m1t3t"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
e <- new.env(); load(file.path(dir, "lizard_data.RData"), e); d <- e$data
code <- readLines(file.path(dir, "lizard_model.R"), warn = FALSE)
stopifnot(any(grepl("breaks<-c(0,0.5,1.5,2.5,3.5,6.5,13.5)", code, fixed = TRUE)), any(grepl("^# A. tigris", code)),
          any(grepl("^# U. stansburiana", code)), any(grepl("^# C. draconoides", code)))
BR <- c(0, 0.5, 1.5, 2.5, 3.5, 6.5, 13.5); LAB <- paste(head(BR, -1), BR[-1], sep = "-")
SP <- c(CSBLIZ = "y.csbliz", WESWHI = "y.weswhi", ZETLIZ = "y.zetliz")
sites <- rownames(d$y.csbliz); na0 <- is.na(d$y.csbliz[, 1, ])
stopifnot(length(sites) == 229L, !anyDuplicated(sites), all(grepl("^[0-9]+[A-Z]$", sites)))
for (s in SP) { y <- d[[s]]; stopifnot(identical(dim(y), c(229L, 6L, 3L)), identical(rownames(y), sites))
  for (b in 1:6) stopifnot(identical(is.na(y[, b, ]), na0)) }
stopifnot(sum(!na0) == 669L, identical(as.integer(table(rowSums(!na0))), c(1L, 16L, 212L)), identical(rownames(d$ambient), sites),
          identical(unname(sapply(SP, function(s) sum(d[[s]], na.rm = TRUE))), c(185L, 195L, 111L)),
          !anyNA(d$ndvi), !anyNA(d$dev), !anyNA(d$tlengths))
st <- d$standards; un <- function(x, k) x * st[k, "sd"] + st[k, "mn"]
temp <- un(d$ambient, "ambient"); dev <- un(d$dev, "dev"); ndvi <- un(d$ndvi, "ndvi")
stopifnot(all(temp > 8 & temp < 48), all(dev > -1e-6 & dev < 1))
g <- CJ(sp = names(SP), k = 1:3, i = 1:229, b = 1:6, sorted = FALSE)[!na0[cbind(i, k)]]
long <- g[, .(unit = sites[i], taxon = sp, y_raw = LAB[b], period = k, occasion = b, cluster_id = sub("[A-Z]$", "", sites[i]),
  unit_transect_length_m = d$tlengths[i], unit_ndvi = round(ndvi[i], 1), unit_developed_prop = round(pmax(dev[i], 0), 4),
  period_air_temp_c = round(temp[cbind(i, k)], 2))]
long[, y := NA_integer_]
for (s in names(SP)) { w <- g$sp == s; long$y[w] <- as.integer(d[[SP[[s]]]][as.matrix(g[w, .(i, b, k)])]) }
long <- order_eco(long)
stopifnot(nrow(long) == 669L * 18L, !anyNA(long$y), sum(long$y) == 491L, uniqueN(long$cluster_id) == 123L)
taxa <- make_taxa(names(SP), c("Uta stansburiana", "Aspidoscelis tigris", "Callisaurus draconoides"),
                  vernacularName = c("Common Side-blotched Lizard", "Western Whiptail", "Zebra-tailed Lizard"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(all(taxa$taxon_iucnCategory == "LC"))
nv <- colSums(!na0)
periods <- data.table(period = 1:3, label = paste("visit", 1:3), year = 2016L, n_sites = as.integer(nv))
dataset <- list(
  title = "Binned distance-sampling counts of three common lizards at 229 transects, up to three visits, Mojave Desert, California, 2016",
  creator = "Furnas, Brett J.; Newton, D. Scott; Capehart, Griffin D.; Barrows, Cameron W.", pubDate = "2019-02-27", doi = DOI,
  sourceURL = paste0("https://doi.org/", DOI),
  citation = "Furnas, B. J., Newton, D. S., Capehart, G. D., & Barrows, C. W. (2019). Data from: Hierarchical distance sampling to estimate population sizes of common lizards across a desert ecoregion [Data set]. Dryad. https://doi.org/10.5061/dryad.j1m1t3t",
  paperDOI = "10.1002/ece3.4780", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Visual encounter transects of about 400 m at 229 sites across the Mojave Desert ecoregion of California, April to July 2016, walked on up to three visits one to four weeks apart. Adult common side-blotched lizards, western whiptails and zebra-tailed lizards are counted in six perpendicular distance bins out to 13.5 m, with air temperature at each visit.",
  samplingProtocol = "Two-person visual encounter survey on foot along a transect of about 400 m (usually two crossing 200 m legs); one person looks for lizards and estimates the perpendicular distance to each with a laser range finder. Air temperature is the mean of a reading before each leg.",
  samplingProtocolCode = "line_transect", surveyEvidence = "deposited_matrix", responseType = "multinomial_cell",
  distanceBreaks = BR, distanceUnits = "m", transectType = "line", effortColumn = "unit_transect_length_m", unitKind = "site",
  closure = "closed", closureNote = "the occasions are the distance bins of one visit. The authors hold the site's population constant across visits and let the share available for detection (above ground) change with temperature.",
  periodKind = "visit", occasionKind = "cell", taxonInclusion = "target", temporalCoverage = "2016-04/2016-07",
  geographicCoverage = "Mojave Desert ecoregion within California, USA (66,830 km2); no site coordinates in the deposit",
  covariateNote = "unit_ndvi: mean normalised difference vegetation index of the surrounding 1 km cell, June 2016, in the source's scaling; unit_developed_prop: share of the 1 km cell developed (urban, agriculture, transport, mining); both back-transformed from the deposited standardised values. period_air_temp_c: mean ambient temperature of the visit, back-transformed. unit_transect_length_m: transect length.",
  notes = "The authors pooled distances into these bins because of heaping at 5 and 10 m, and truncated at 13.5 m; the exact distances are not deposited. Transect legs usually cross, so a small area is covered twice. Other lizard species were surveyed but are not in the deposit. Visit dates are not deposited. cluster_id is the number in the site code (123 groups of one to four sites), read as the sampling hexagon; the paper says one to three locations per hexagon.",
  notShipped = list(prediction_grid = "rands: covariates of 66,812 one-kilometre cells used to extrapolate density",
                    temperature_without_survey = "the 18 temperature values at site-visits with no lizard data"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE, description = "Counts of three common lizard species in six distance bins on 229 transects walked up to three times in the Mojave Desert, California, 2016, with air temperature, vegetation index and development.",
  url = paste0("https://doi.org/", DOI), reference = "Furnas, B. J., Newton, D. S., Capehart, G. D. & Barrows, C. W. (2019). Hierarchical distance sampling to estimate population sizes of common lizards across a desert ecoregion. Ecology and Evolution, 9, 3046-3058. https://doi.org/10.1002/ece3.4780",
  doi_paper = "10.1002/ece3.4780", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Distance bins are the authors' (0, 0.5, 1.5, 2.5, 3.5, 6.5, 13.5 m); covariates back-transformed with the deposited means and SDs.", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Reptiles", model_family = "Distance sampling (hierarchical, temporary emigration)", sampling_protocol = "line_transect",
  design = "Single-season (229 transects x up to 3 visits x 6 distance bins)", realm = "Terrestrial", country = "USA", coordinates = "None in source",
  notes = "gdistsamp design: period = visit, occasion = distance bin.", status = "tagged")
