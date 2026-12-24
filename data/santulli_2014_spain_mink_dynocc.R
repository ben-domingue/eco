#!/usr/bin/env Rscript
# Table:  santulli_2014_spain_mink_dynocc
# Source: PANGAEA, dataset publication series doi:10.1594/PANGAEA.831490 (published 2014-04-07), with two child
#         datasets: doi:10.1594/PANGAEA.831488 (Detection history of Mustela lutreola in northern Spain, 2000-2011)
#         and doi:10.1594/PANGAEA.831489 (Detection history of Neovison vison in northern Spain, 2000-2011).
#         Licence as shown on the three PANGAEA pages and in each file's header: "Creative Commons Attribution 3.0
#         Unported (CC-BY-3.0)" (asserted from the file headers).
#         Santulli Sanzo, G., Palazon, S., Melero, Y., Gosalbez, J. & Lambin, X. (2014).
# Paper:  Santulli, G., Palazon, S., Melero, Y., Gosalbez, J. & Lambin, X. (2014). Multi-season occupancy analysis
#         reveals large scale competitive exclusion of the critically endangered European mink by the invasive
#         non-native American mink in Spain. Biological Conservation 176: 21-29. doi:10.1016/j.biocon.2014.05.002
#         (not read; the design is from the PANGAEA abstract and comments, quoted below).
# Data:   Two tab-delimited files of the same shape (a '/* ... */' metadata header, then 204 rows x 15 columns):
#           Site (the MGRS code of a 10 x 10 km UTM cell, e.g. 30TWP10), Latitude, Longitude (4 decimals), and twelve
#           columns 'Occur [#] (<species> in <year>)' for 2000..2011. Each cell is a two-digit code, one digit per
#           survey of the year; file comment: "two surveys/year (January - March and September - December);
#           1=species detected; 2=species non detected; 3=site not surveyed". Series comment: "Data were gathered
#           from live-trapping surveys conducted between 2000 and 2011 in Northern Spain as part of European mink
#           conservation plan and American mink control plan implemented by technicians of regional governments
#           [...] the trapping events have been grouped into annual primary sampling occasions (each year from 2000
#           to 2011) that included two secondary periods (January - March and September - December). The sites
#           surveyed were cells of 10x10km."
#         Facts asserted below: the two files list the same 204 sites with the same coordinates; every cell is two
#           digits from {1,2,3}; the not-surveyed digit (3) falls on the same site x year x survey in both files (one
#           live-trapping survey detects both species); 1,502 site x year x survey cells were surveyed.
# Mapping (dynamic occupancy, two species; responseType detection, unitKind site): unit = Site (the source's cell
#   code), taxon = MUSLUT / NEOVIS, period = year (1 = 2000 ... 12 = 2011; __periods), occasion = the survey within
#   the year (1 = first digit, 2 = second digit; the file comment lists the surveys as January - March then
#   September - December, so occasion 1 is taken to be January - March and 2 September - December: the digit order
#   is not stated outright), y = 1 where the digit is 1, 0 where it is 2 (y_raw keeps the digit); a digit 3 is not
#   surveyed and has no row. surveyEvidence = deposited_matrix.
#   Coordinates (E7): Mustela lutreola is IUCN CR and native here. The sites are 10 x 10 km UTM cells and the
#   deposited latitude / longitude is the cell's south-west corner (asserted: the 13 cells 30TW?0x sit on longitude
#   -3.0000, the central meridian of zone 30, i.e. easting 500000), so the source locates a survey no finer than
#   a 100 km2 cell, which is the resolution E7 coarsens to (a 0.1 degree cell here is about 91 km2; E7 scope 1
#   coarsens projected coordinates to the 10 km cell of the source's grid). Nothing finer exists to coarsen: the
#   coordinates ship as published, with unit_coordinateUncertaintyInMeters = 14142 (the cell diagonal, from its
#   corner), and coordinatesCoarsened says so. No _exact sibling is needed.
# Not shipped: nothing deposited is left out. The authors' occupancy, colonisation and extinction estimates are in
#   the paper only.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "santulli_2014_spain_mink_dynocc"

f_ml <- download_cached("https://doi.pangaea.de/10.1594/PANGAEA.831488?format=textfile", TABLE, "PANGAEA.831488_Mustela_lutreola.tab")
f_nv <- download_cached("https://doi.pangaea.de/10.1594/PANGAEA.831489?format=textfile", TABLE, "PANGAEA.831489_Neovison_vison.tab")
read_pangaea <- function(f, species) {
  l <- readLines(f, encoding = "UTF-8"); n <- which(l == "*/")[1]
  stopifnot(l[1] == "/* DATA DESCRIPTION:", !is.na(n),
            sum(l[1:n] == "License:\tCreative Commons Attribution 3.0 Unported (CC-BY-3.0) (URI: https://creativecommons.org/licenses/by/3.0/)") == 1L,
            sum(l[1:n] == "Comment:\ttwo surveys/year (January - March and September - December); 1=species detected; 2=species non detected; 3=site not surveyed") == 1L)
  d <- fread(text = l[(n + 1):length(l)], sep = "\t", header = TRUE, colClasses = "character")
  stopifnot(identical(names(d), c("Site", "Latitude", "Longitude", sprintf("Occur [#] (%s in %d)", species, 2000:2011))))
  d
}
ml <- read_pangaea(f_ml, "Mustela lutreola"); nv <- read_pangaea(f_nv, "Neovison vison")
stopifnot(nrow(ml) == 204L, nrow(nv) == 204L, !anyDuplicated(ml$Site), identical(ml$Site, nv$Site),
          identical(ml$Latitude, nv$Latitude), identical(ml$Longitude, nv$Longitude),
          all(grepl("^30T[A-Z]{2}[0-9]{2}$", ml$Site)))
site <- ml$Site
M <- list(MUSLUT = unname(as.matrix(ml[, 4:15])), NEOVIS = unname(as.matrix(nv[, 4:15])))
stopifnot(all(sapply(M, function(m) all(grepl("^[123]{2}$", m)))))
# digit 1 = first survey of the year, digit 2 = second; array site x (year, survey) x taxon
dig <- function(m, k) matrix(as.integer(substr(m, k, k)), nrow(m))
R <- lapply(M, function(m) { a <- array(NA_integer_, c(204L, 2L, 12L)); a[, 1, ] <- dig(m, 1); a[, 2, ] <- dig(m, 2); a })
# one live-trapping survey detects both species: the not-surveyed pattern is the same in the two files
stopifnot(identical(R$MUSLUT == 3L, R$NEOVIS == 3L))
surveyed <- R$MUSLUT != 3L
stopifnot(sum(surveyed) == 1502L, sum(R$MUSLUT == 1L) == 395L, sum(R$NEOVIS == 1L) == 659L,
          all(apply(surveyed, 1, any)),                       # every site was surveyed at least once
          sum(R$MUSLUT == 1L & R$NEOVIS == 1L) == 51L)        # both species caught at the same survey

lat <- as.numeric(ml$Latitude); lon <- as.numeric(ml$Longitude)
stopifnot(!anyNA(lat), !anyNA(lon), all(lat > 41.4 & lat < 43.4), all(lon > -4.3 & lon < -0.9),
          uniqueN(paste(lat, lon)) == 204L,
          # south-west corners: the cells whose easting digit is 0 in the 100 km squares W? lie on the zone's
          # central meridian (easting 500000 = longitude -3)
          sum(grepl("^30TW[A-Z]0", site)) == 13L, all(lon[grepl("^30TW[A-Z]0", site)] == -3))

long <- rbindlist(lapply(names(R), function(tx) {
  idx <- which(surveyed, arr.ind = TRUE)                       # site, survey, year
  v <- R[[tx]][surveyed]
  data.table(unit = site[idx[, 1]], taxon = tx, y = as.integer(v == 1L), y_raw = as.character(v),
             period = idx[, 3], occasion = idx[, 2],
             unit_decimalLatitude = lat[idx[, 1]], unit_decimalLongitude = lon[idx[, 1]],
             unit_coordinateUncertaintyInMeters = 14142L)
}))
long <- order_eco(long)
stopifnot(nrow(long) == 2L * 1502L, uniqueN(long$unit) == 204L, all(long$y_raw %in% c("1", "2")),
          sum(long[taxon == "MUSLUT"]$y) == 395L, sum(long[taxon == "NEOVIS"]$y) == 659L)
cat(sprintf("  %d rows; %d sites, %d surveys, %d site-years\n", nrow(long), uniqueN(long$unit), sum(surveyed),
            uniqueN(long[, paste(unit, period)])))

taxa <- make_taxa(c("MUSLUT", "NEOVIS"), c("Mustela lutreola", "Neovison vison"),
                  vernacularName = c("European mink", "American mink"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
taxa[, taxonRemarks := c("native; critically endangered (the source's title says so, and IUCN CR)",
                         "introduced and invasive in Spain; animals trapped were culled (American mink control plan). The source's name Neovison vison is kept; GBIF's accepted name is in gbifAcceptedName")]
# iucn_category() returns NA for the American mink (GBIF's backbone calls key 2433652 Mustela vison, the Red List
# Neogale vison: one species under two genus names); its cached Red List record is read directly
nv_cat <- fromJSON(file.path(GBIF_DIR, "iucn_2433652.json"))
stopifnot(is.na(taxa[taxon == "NEOVIS"]$taxon_iucnCategory), identical(taxa[taxon == "NEOVIS"]$taxonID, "https://www.gbif.org/species/2433652"),
          grepl("^Neovison vison", nv_cat$scientificName), grepl("^Neogale vison", nv_cat$acceptedName), identical(nv_cat$code, "LC"))
taxa[taxon == "NEOVIS", taxon_iucnCategory := "LC"]
stopifnot(identical(taxa$taxon_iucnCategory, c("CR", "LC")))
periods <- data.table(period = 1:12, year = 2000:2011,
                      n_surveys = as.integer(apply(surveyed, 3, sum)),
                      n_sites = as.integer(apply(surveyed, 3, function(s) sum(rowSums(s) > 0))))
stopifnot(sum(periods$n_surveys) == 1502L)

dataset <- list(
  title = "Live-trapping detection histories of European and American mink in 204 cells of 10 x 10 km, northern Spain, 2000 to 2011",
  creator = "Santulli Sanzo, Giulia; Palazon, Santiago; Melero, Yolanda; Gosalbez, Joaquim; Lambin, Xavier",
  pubDate = "2014-04-07", doi = "10.1594/PANGAEA.831490", paperDOI = "10.1016/j.biocon.2014.05.002",
  sourceURL = "https://doi.org/10.1594/PANGAEA.831490",
  citation = "Santulli Sanzo, G., Palazon, S., Melero, Y., Gosalbez, J., & Lambin, X. (2014). European mink (Mustela lutreola) and American mink (Neovison vison) detection histories in Northern Spain between 2000 and 2011 [dataset publication series]. PANGAEA. https://doi.org/10.1594/PANGAEA.831490",
  intellectualRights = list(spdx = "CC-BY-3.0", url = "https://creativecommons.org/licenses/by/3.0/"),
  abstract = "Detection histories of the critically endangered European mink and the invasive American mink from live-trapping surveys run by regional governments across the whole Spanish range of the European mink, 2000 to 2011. Sites are cells of 10 x 10 km; each year has up to two surveys (January - March and September - December). The authors fitted a two-species multi-season occupancy model and found the native mink more likely to go locally extinct where the invasive mink occurred. American mink caught were culled.",
  samplingProtocol = "Live-trapping surveys of riparian mustelids under the European mink conservation plan and the American mink control plan; trapping events grouped by the authors into cells of 10 x 10 km, years (primary periods) and two secondary periods a year (January - March, September - December); a species is detected in a cell at a secondary period if it was trapped there then; American mink caught were culled.",
  samplingProtocolCode = "live_trap", surveyEvidence = "deposited_matrix",
  responseType = "detection", unitKind = "site", taxonInclusion = "target",
  closure = "closed", closureNote = "the authors treat the two secondary periods of a year (January - March and September - December) as closed and model change between years; American mink trapped were removed (culled), so its state can change within a year through the survey itself",
  periodKind = "year_or_season", occasionKind = "time", temporalCoverage = "2000/2011",
  geographicCoverage = "Northern Spain (the Spanish range of the European mink; about 41.5 to 43.4 N, 4.2 to 0.9 W): 204 cells of 10 x 10 km of the UTM grid, zone 30T",
  coordinatesCoarsened = list(value = FALSE, rule = "taxon",
    method = "Mustela lutreola (IUCN CR, native) is in the table, but the source's sites are 10 x 10 km UTM cells and its coordinates are the south-west corners of those cells, so the source locates a survey no finer than a 100 km2 cell, the resolution E7 coarsens to (E7 scope 1: the 10 km cell of the source's grid). Shipped as published; unit_coordinateUncertaintyInMeters is the cell diagonal."),
  covariateNote = "y_raw: the source's digit (1 detected, 2 not detected). unit_decimalLatitude / unit_decimalLongitude: the south-west corner of the 10 km cell, as deposited.",
  notShipped = list(model_output = "the authors' occupancy, colonisation, extinction and co-occurrence estimates (in the paper, not the deposit)"),
  notes = "unit is the MGRS code of the 10 km cell. Occasion 1 is the first digit of the source's two-digit code and occasion 2 the second; the source lists the two surveys as January - March and September - December, and the digits are taken in that order. A cell-year-survey coded 3 (not surveyed) has no rows; the not-surveyed pattern is the same for both species. 1,502 surveys at 204 cells; no cell was surveyed at all 24 occasions.")

ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/santulli_2014_spain_mink_dynocc.R")
stage_dict_row(TABLE,
  description = "Live-trapping detection histories of the European mink and the invasive American mink in 204 cells of 10 x 10 km in northern Spain, two surveys a year, 2000-2011.",
  url = "https://doi.org/10.1594/PANGAEA.831490",
  reference = "Santulli, G., Palazon, S., Melero, Y., Gosalbez, J. & Lambin, X. (2014). Multi-season occupancy analysis reveals large scale competitive exclusion of the critically endangered European mink by the invasive non-native American mink in Spain. Biological Conservation, 176, 21-29. https://doi.org/10.1016/j.biocon.2014.05.002",
  doi_paper = "10.1016/j.biocon.2014.05.002", doi_data = "10.1594/PANGAEA.831490",
  original_license = "CC BY 3.0", derived_license = "CC BY 3.0",
  notes = "Two child datasets (PANGAEA.831488 European mink, PANGAEA.831489 American mink) in one table; two-digit codes split into two surveys a year; code 3 = not surveyed, no row. Sites are 10 km UTM cells (south-west corner coordinates), so nothing finer than the E7 resolution exists.",
  source_via = "PANGAEA (text files)")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Dynamic occupancy (two-species)",
  sampling_protocol = "live_trap", design = "Multi-season (12 years, up to 2 surveys a year; 204 cells of 10 km)",
  realm = "Freshwater", country = "ESP", coordinates = "As published (10 km UTM cells, south-west corner)",
  notes = "Native CR European mink and invasive American mink (culled when caught); unbalanced: 1,502 of 4,896 cell-surveys conducted.")
