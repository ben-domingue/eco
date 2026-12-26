#!/usr/bin/env Rscript
# Table:  hatfield_2019_atlforest_bird_binom (and the E7 sibling hatfield_2019_atlforest_bird_exact_binom)
# Source: NERC EIDC doi:10.5285/45f5c9eb-7bd3-435f-97f3-ce149f3b381c (2019). Open Government Licence v3 (asserted).
# Paper:  none named in the deposit; ECOFOR project.
# Data:   BirdSpecies.csv: 450 rows (points) x 267 species columns + LandscapeID, HabitatType, MatrixType, X, Y. A value
#         is the number of the four temporal replicates in which the species was detected (0-4, asserted). The metadata
#         file says 441 points in 49 landscapes; the file has 450 in 50 (one split 13 / 13a). X, Y: SAD69 / UTM 23S, already
#         rounded to 1 km by the source to protect rare species.
# Mapping (binomial counts, ruling #34): unit = <landscape>_<habitat>_<k> (k = order in the file; the source has no point
#   id), y = visits with a detection, obs_trials = 4. surveyEvidence = deposited_matrix.
#   cluster_id = landscape (13a joined to 13).
# Not shipped: nothing.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "hatfield_2019_atlforest_bird_binom"; EXACT <- "hatfield_2019_atlforest_bird_exact_binom"; ID <- "45f5c9eb-7bd3-435f-97f3-ce149f3b381c"
meta <- fromJSON(download_cached(paste0("https://catalogue.ceh.ac.uk/documents/", ID), TABLE, "eidc_record.json", headers = c(Accept = "application/json")))
stopifnot(any(grepl("Open Government Licence", meta$useConstraints$value)))
z <- download_cached(sprintf("https://data-package.ceh.ac.uk/data/%s.zip", ID), TABLE, "data_package.zip")
ex <- file.path(dirname(z), "x"); if (!dir.exists(ex)) unzip(z, exdir = ex)
d <- fread(list.files(ex, "^BirdSpecies.csv$", recursive = TRUE, full.names = TRUE), colClasses = list(character = "LandscapeID"))
M <- c("LandscapeID", "HabitatType", "MatrixType", "X", "Y"); sp <- setdiff(names(d), M)
stopifnot(nrow(d) == 450L, length(sp) == 267L, all(as.matrix(d[, ..sp]) %in% 0:4), !anyNA(d[, ..M]))
d[, k := seq_len(.N), by = .(LandscapeID, HabitatType)][, unit := paste(LandscapeID, HabitatType, k, sep = "_")]; stopifnot(!anyDuplicated(d$unit))
code <- toupper(sub("^([A-Za-z]{3})[a-z]*_([a-z]{3}).*$", "\\1\\2", sp)); dp <- code %in% code[duplicated(code)]
code[dp] <- toupper(sub("^([A-Za-z]{4})[a-z]*_([a-z]{4}).*$", "\\1\\2", sp[dp])); dp <- code %in% code[duplicated(code)]
code[dp] <- toupper(gsub("_", "", sp[dp])); stopifnot(!anyDuplicated(code))
long <- melt(d, id.vars = c("unit", M), measure.vars = sp, variable.name = "s", value.name = "y")
HAB <- c(I = "native forest interior", E = "native forest edge", M = "matrix"); MAT <- c(P = "pasture", E = "Eucalyptus plantation", CF = "control: native forest", CP = "control: pasture", CE = "control: Eucalyptus plantation")
long <- long[, .(unit, taxon = code[match(s, sp)], y = as.integer(y), cluster_id = sub("a$", "", LandscapeID), obs_trials = 4L, unit_habitat = unname(HAB[substr(HabitatType, 1, 1)]),
                 unit_matrix = unname(MAT[MatrixType]), unit_x = X, unit_y = Y, unit_coordinateUncertaintyInMeters = 707L)]
stopifnot(!anyNA(long$unit_habitat), !anyNA(long$unit_matrix), nrow(long) == 450L * 267L)
nm <- gsub("_", " ", sp)
probe <- lapply(nm, gbif_taxon); off <- vapply(probe, function(p) !identical(p$matchType, "EXACT"), TRUE)
if (any(off)) cat("not EXACT:", paste(nm[off], vapply(probe[off], function(p) paste(p$matchType, p$rank), ""), collapse = "; "), "\n")
look <- fcoalesce(c("Ramphocelus bresilius" = "Ramphocelus bresilia", "Tangara cyanoptera" = "Thraupis cyanoptera")[nm], nm)   # names GBIF holds
taxa <- make_taxa(code, nm, lookupName = look)
taxa[, taxon_iucnCategory := unname(mapply(iucn_category, taxonID, scientificName))]
# iucn_category() returns NA when GBIF files the species under an older synonym; take the category when the assessed
# name is exactly the name used here.
iucn_same_name <- function(id, nm) { f <- file.path(GBIF_DIR, paste0("iucn_", sub(".*/", "", id), ".json"))
  j <- if (file.exists(f)) fromJSON(f) else NULL
  if (length(j) && identical(paste(head(strsplit(j$scientificName %||% "", " ")[[1]], 2), collapse = " "), nm)) j$code else NA_character_ }
for (i in which(is.na(taxa$taxon_iucnCategory))) set(taxa, i, "taxon_iucnCategory", iucn_same_name(taxa$taxonID[i], taxa$scientificName[i]))
cat("no category:", taxa[is.na(taxon_iucnCategory), scientificName], "\n")
fl <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU"), taxon]; flag <- taxa[taxon %in% fl, paste(sprintf("%s (%s)", scientificName, taxon_iucnCategory), collapse = ", ")]
cat("flagged:", flag, "\n"); print(table(taxa$taxon_iucnCategory, useNA = "ifany")); stopifnot(length(fl) > 0)
cite <- "Hatfield, J.; Banks-Leite, C. (2019). Bird survey data from the Atlantic Forest of Brazil, 2015-2017. NERC Environmental Information Data Centre. https://doi.org/10.5285/45f5c9eb-7bd3-435f-97f3-ce149f3b381c"
emit <- function(name, exact) {
  lt <- copy(long); tt <- copy(taxa)
  if (exact) { lt <- lt[!taxon %in% fl]; tt <- tt[!taxon %in% fl] } else lt[, `:=`(unit_x = floor(unit_x / 10000) * 10000 + 5000, unit_y = floor(unit_y / 10000) * 10000 + 5000, unit_coordinateUncertaintyInMeters = 7071L)]
  n <- nrow(tt); ttl <- sprintf("Visits with a detection, out of four, for %d bird species at 450 points in 50 landscapes, Atlantic Forest, São Paulo, Brazil, 2015-2017", n)
  dataset <- list(title = paste0(ttl, if (exact) " (without threatened species; coordinates as published)" else ""), creator = "Hatfield, Jack; Banks-Leite, Cristina", pubDate = "2019", doi = paste0("10.5285/", ID),
    sourceURL = paste0("https://doi.org/10.5285/", ID), citation = cite, intellectualRights = list(spdx = "OGL-UK-3.0", url = "https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/"),
    abstract = "Point counts of birds across fragmented and continuous landscapes of native forest, Eucalyptus plantation and pasture in the Vale do Paraíba and Serra do Mar. Each point was surveyed four times; the source gives, per point and species, how many of the four visits detected the species.",
    samplingProtocol = "Four 15-minute point counts per point between December 2015 and February 2017, split evenly between dry and wet seasons; all birds identified within 25 m recorded.",
    samplingProtocolCode = "point_count", surveyEvidence = "deposited_matrix", responseType = "binomial_count", unitKind = "site", closure = "none", closureNote = "visits are summed by the source: obs_trials = 4 per point, spread over 14 months",
    occasionKind = "none", effortColumn = "obs_trials", taxonInclusion = "recorded", geographicCoverage = "Vale do Paraíba and Serra do Mar, São Paulo state, Brazil", temporalCoverage = "2015-12/2017-02",
    crs = "EPSG:29193 (SAD69 / UTM zone 23S, as the source's metadata says)",
    coordinatesCoarsened = if (exact) list(value = FALSE, method = sprintf("As published: the source had rounded coordinates to 1 km to protect rare species. IUCN-threatened species are not in this table (E7 scope, 3): %s; %s has them, coarsened.", flag, TABLE)) else
      list(value = TRUE, rule = "taxon", method = sprintf("Projected coordinates (rounded to 1 km by the source) snapped to the centre of their 10 km grid cell (E7 scope, 1), because IUCN-threatened species are in the table: %s. %s keeps the others as published.", flag, EXACT)),
    covariateNote = "obs_trials = visits (4); cluster_id = landscape; unit_habitat = position of the point; unit_matrix = land use around the fragment, or the control landscape's cover.",
    notes = "The metadata file says 441 points in 49 landscapes; the data file has 450 rows in 50 (13 and 13a are one landscape), all shipped. The source has no point id: k in the unit is the row order within landscape and habitat. Contains data supplied by UK Centre for Ecology & Hydrology.",
    notShipped = if (exact) list(`threatened species` = paste0(flag, ": in ", TABLE, " only")) else list(`coordinates at 1 km` = paste("in", EXACT, "for the species that are not threatened")))
  ds <- write_table(lt, name, dataset, taxa = tt, script = "data/hatfield_2019_atlforest_bird_binom.R")
  stage_dict_row(name, description = paste0(ttl, "."), url = paste0("https://doi.org/10.5285/", ID), reference = cite, doi_paper = "", doi_data = paste0("10.5285/", ID), original_license = "Open Government Licence v3", derived_license = "OGL-UK-3.0",
    notes = if (exact) "E7 sibling without threatened species; coordinates as published (1 km)." else "Coordinates coarsened to 10 km cells.", source_via = "NERC EIDC")
  stage_tag_row(name, ds, taxon_group = "Birds", model_family = "Community occupancy (binomial counts)", sampling_protocol = "point_count", design = "Single-season (4 visits summed)", realm = "Terrestrial", country = "BRA",
    coordinates = if (exact) "As published" else "Coarsened (10 km UTM cell)", notes = "Forest fragments, edges, matrix and control landscapes.")
}
emit(TABLE, FALSE); emit(EXACT, TRUE)
