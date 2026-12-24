#!/usr/bin/env Rscript
# Tables: ausems_2023_churchill_whimbrel70s_cjs, ausems_2023_churchill_whimbrel10s_cjs
# Source: Dryad doi:10.5061/dryad.wm37pvms3, version 220413 (published 2023-02-14), licence CC0 1.0 (asserted).
# Paper:  Ausems, A., Perz, J., Johnson, A., Senner, N., Skeel, M. & Nol, E. (2023). Consistent apparent adult survival
#         and nest-site fidelity of Whimbrel near Churchill, Manitoba, Canada over a 40-year period. Journal of Avian
#         Biology 2023, e03077. doi:10.1111/jav.03077. NOT READ (the publisher refuses scripted requests, the thesis
#         server was down); the design is from the abstract and the deposited README.
# Data:   Data.xlsx, sheets "Observations 1973 - 1976" (79 birds), "Observations 2010 - 2014" (90), "Observations 2018 -
#         2019" (22; 7 of them also in 2010-2014), each band number, sex, history (0 not observed, 1 observed), and
#         "Nest Locations 2010 - 2014" (latitude and longitude of the nest per bird and year). Histories of the first
#         two sheets were stored as numbers and lost their leading zeros; padded back to 4 and 5 digits here.
# Mapping (CJS): one table per study period, since the authors analysed them separately and no band is in both. unit =
#   band number, taxon = NUMPHA, period = year, y = the cell. Adults of unknown age: rows from the table's first year
#   (E4.4). The second table joins 2010-2014 and 2018-2019 (7 periods, 2015-2017 not surveyed), as the abstract does:
#   a bird not on the 2018-2019 sheet was not observed then. Asserted: the join gives the abstract's 105 marked birds,
#   61 of them resighted. The authors' survival models use 2010-2014 only.
#   obs_nest_decimalLatitude / Longitude: the bird's nest that year, on detection rows (one detection of 186 has none);
#   one longitude deposited without its minus sign is corrected. IUCN LC: coordinates as published.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressMessages(library(readxl))
SCRIPT <- "data/ausems_2023_churchill_whimbrel_cjs.R"; DOI <- "10.5061/dryad.wm37pvms3"
dir <- download_dryad(DOI, "ausems_2023_churchill_whimbrel_cjs")
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), attr(dir, "version") == "220413")
f <- file.path(dir, "Data.xlsx")
stopifnot(identical(excel_sheets(f), c("Observations 1973 - 1976", "Observations 2010 - 2014", "Observations 2018 - 2019", "Nest Locations 2010 - 2014")))
rd <- function(i, n, k) {
  w <- as.data.table(read_excel(f, i, col_types = "text")); stopifnot(ncol(w) == 3L, nrow(w) == n)
  setnames(w, c("band", "sex", "ch")); w[, ch := paste0(strrep("0", k - nchar(ch)), ch)]
  stopifnot(!anyDuplicated(w$band), all(nchar(w$ch) == k), all(grepl("^[01]+$", w$ch)), all(grepl("1", w$ch)), all(w$sex %in% c("F", "M", "NA")))
  w[, sex := fcase(sex == "F", "female", sex == "M", "male", default = "unknown")][]
}
a <- rd(1, 79L, 4L); b <- rd(2, 90L, 5L); c3 <- rd(3, 22L, 2L)
stopifnot(!length(intersect(a$band, c(b$band, c3$band))), length(intersect(b$band, c3$band)) == 7L)
m <- merge(b, c3, by = "band", all = TRUE, suffixes = c("", "3"))
stopifnot(m[!is.na(sex) & !is.na(sex3), all(sex == sex3)])
m[is.na(ch), ch := "00000"]; m[is.na(ch3), ch3 := "00"]; m[is.na(sex), sex := sex3]; m[, ch := paste0(ch, ch3)]
nd <- function(ch) nchar(gsub("0", "", ch))
stopifnot(nrow(m) == 105L, sum(nd(m$ch) > 1L) == 61L)
n <- suppressWarnings(as.data.table(read_excel(f, 4, col_types = c("text", rep("numeric", 10)))))
stopifnot(nrow(n) == 90L, setequal(n[[1]], b$band), identical(names(n)[2:11], c(paste(2010:2014, "Nest Latitude"), paste(2010:2014, "Nest Longitude"))))
nest <- rbindlist(lapply(1:5, function(k) data.table(band = n[[1]], year = 2009L + k, lat = n[[k + 1L]], lon = n[[k + 6L]])))[!is.na(lat)]
stopifnot(nrow(nest) == 185L, !anyNA(nest$lon), sum(nest$lon > 0) == 1L)
nest[, lon := -abs(lon)]; stopifnot(nest[, all(lat > 58 & lat < 59.5 & lon > -95 & lon < -93)])
taxa <- make_taxa("NUMPHA", "Numenius phaeopus", vernacularName = "Whimbrel")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "LC"))
CIT <- "Ausems, A., Perz, J., Johnson, A., Senner, N., Skeel, M., & Nol, E. (2023). Consistent apparent adult survival and nest-site fidelity of Whimbrel (Numenius phaeopus) near Churchill, Manitoba, Canada over a 40-year period [Dataset]. Dryad. https://doi.org/10.5061/dryad.wm37pvms3"
REF <- "Ausems, A., Perz, J., Johnson, A., Senner, N., Skeel, M., & Nol, E. (2023). Consistent apparent adult survival and nest-site fidelity of Whimbrel Numenius phaeopus near Churchill, Manitoba, Canada over a 40-year period. Journal of Avian Biology, 2023, e03077."
TT <- list(list(t = "ausems_2023_churchill_whimbrel70s_cjs", d = a, yrs = 1973:1976, span = "1973-1976", cov = "1973/1976",
                other = "ausems_2023_churchill_whimbrel10s_cjs"),
           list(t = "ausems_2023_churchill_whimbrel10s_cjs", d = m, yrs = c(2010:2014, 2018L, 2019L), span = "2010-2014 and 2018-2019", cov = "2010/2019",
                other = "ausems_2023_churchill_whimbrel70s_cjs"))
for (s in TT) {
  J <- length(s$yrs); new <- J == 7L
  long <- s$d[, .(period = seq_len(J), y = as.integer(strsplit(ch, "")[[1]])), by = .(band, sex)]
  long[, year := s$yrs[period]]
  stopifnot(sum(long$y) == sum(nd(s$d$ch)))
  if (new) {
    long <- merge(long, nest, by = c("band", "year"), all.x = TRUE)
    stopifnot(long[!is.na(lat), .N] == 185L, long[!is.na(lat), all(y == 1L)], long[year <= 2014L & y == 1L & is.na(lat), .N] == 1L)
  }
  out <- long[, .(unit = paste0("b", band), taxon = "NUMPHA", y, period, unit_sex = sex)]
  if (new) out[, `:=`(obs_nest_decimalLatitude = long$lat, obs_nest_decimalLongitude = long$lon)]
  out <- order_eco(out)
  periods <- data.table(period = seq_len(J), year = s$yrs)
  dataset <- list(
    title = sprintf("Annual mark-resight histories of %d adult whimbrels breeding near Churchill, Manitoba, %s", nrow(s$d), s$span),
    creator = "Ausems, Anne; Perz, Johanna; Johnson, Andrew; Senner, Nathan; Skeel, Margaret; Nol, Erica",
    pubDate = "2023", doi = DOI, sourceURL = paste0("https://doi.org/", DOI), citation = CIT, paperDOI = "10.1111/jav.03077",
    intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = paste("Capture and resighting histories of banded adult whimbrels breeding in the subarctic Churchill region, used to estimate apparent adult survival with Cormack-Jolly-Seber models in two study periods, 1973-1976 and 2010-2014.",
                     if (new) "This table is the second study period with the later resightings of 2018-2019." else "This table is the first study period."),
    samplingProtocol = "Banded breeding adults recaptured or resighted in the study area each breeding season; one record per year.",
    samplingProtocolCode = "ring_resight", surveyEvidence = "deposited_matrix",
    responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one annual record per bird",
    periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
    geographicCoverage = "Churchill region, Manitoba, Canada (nests at 58.66-58.75 N, 93.77-94.05 W in 2010-2014)", temporalCoverage = s$cov,
    covariateNote = paste("unit_sex: female, male or unknown (NA in the source).", if (new) "obs_nest_decimalLatitude / obs_nest_decimalLongitude: position of the bird's nest that year (WGS84 assumed), 2010-2014, on detection rows only."),
    notes = paste("Rows run from the table's first year for every bird (adults of unknown age, E4.4). The paper could not be opened, so whether effort was equal between years is not known.",
                  if (new) "The authors' survival models used 2010-2014 only; 2018-2019 come from a separate sheet of 22 birds, and a bird absent from it was not observed in those years (the join reproduces the abstract's 105 marked and 61 resighted birds). 2015-2017 have no data, so the step from period 5 to 6 is four years."
                  else "Histories were deposited as numbers without leading zeros and are padded to four digits.",
                  sprintf("The other study period is %s; no bird is in both.", s$other)))
  if (new) dataset$coordinatesCoarsened <- list(value = FALSE, method = "nest positions as published (whimbrel is IUCN LC); one longitude deposited without its minus sign is corrected")
  ds <- write_table(out, s$t, dataset, taxa = taxa, periods = periods, script = SCRIPT)
  stage_dict_row(s$t,
    description = sprintf("Annual CJS mark-resight histories of %d adult whimbrels (Numenius phaeopus) breeding near Churchill, Manitoba, %s, with sex%s.", nrow(s$d), s$span, if (new) " and yearly nest positions" else ""),
    url = paste0("https://doi.org/", DOI), reference = REF, doi_paper = "10.1111/jav.03077", doi_data = DOI,
    original_license = "CC0 1.0", derived_license = "CC0 1.0", notes = "One table per study period, as analysed. Paper not opened (publisher refuses scripts).", source_via = "Dryad")
  stage_tag_row(s$t, ds, taxon_group = "Birds", model_family = "CJS capture-recapture", sampling_protocol = "ring_resight",
    design = sprintf("Multi-season (%d years, %s)", J, s$span), realm = "Terrestrial", country = "CAN",
    coordinates = if (new) "As published" else "None in source", notes = if (new) "Nest positions per bird and year in obs_ columns." else "")
}
