#!/usr/bin/env Rscript
# Tables: santanagarcon_2014_wa_bruv_count (pelagic stereo-BRUV, MaxN)
#         santanagarcon_2014_wa_longline_count (scientific longline, catch)
# Source: Dryad, doi:10.5061/dryad.178cf, version 14697 (version 1, published 2014-08-19), licence CC0 1.0 as shown on the
#         Dryad dataset page (asserted from the dataset JSON).
#   Santana-Garcon, J., Braccini, M., Langlois, T. J., Newman, S. J., McAuley, R. B. & Harvey, E. S. Data from: Calibration of
#   pelagic stereo-BRUVs and scientific longline surveys for sampling sharks. Dryad.
# Paper:  the same authors and title (2014), Methods in Ecology and Evolution 5(8), 824-833, doi:10.1111/2041-210X.12216.
#         Accepted manuscript read (Curtin repository).
# Data:   Santana-Garcon_etal_MEE-rawdata.xlsx, first sheet: 201 rows, one per gear deployment (OpCode; longlines "L...") and
#         species, with site, method, type (SHARK / SCALEFISH), family, genus, species, abundance_raw and soak time. A
#         deployment with no fish has one row, species NOTHING, abundance 0 (4 stereo-BRUVs, 1 longline). Sheet "LENGTH DATA":
#         347 measured individuals with the deployment's site depth.
# Design (paper): August 2012, sites over 950 km of the Western Australian coast, 15-80 km offshore; at each site three
#   deployments of each gear at the same time (four at one site in the Houtman Abrolhos), at least 1 km apart. The paper
#   reports 10 sites and 31 deployments of each gear; the deposit has 11 sites and 34 of each (one more site with 3 + 3), and
#   all are shipped.
# Mapping: two gears with their own deployments are two tables (E4, ruling #31). unit = site ("S257"), occasion = replicate
#   deployment (the last digit of OpCode, 1-3 or 1-4), taxon = species, y = abundance_raw: MaxN (most individuals of the species
#   in one frame) for stereo-BRUV, individuals caught for longline. surveyEvidence = row_presence: every deployment has at least
#   one row, the empty ones a NOTHING row. Species in no row of a deployment were not seen there: zeros over the species
#   recorded by the same gear. In three longline deployments Carcharhinus sp1 has two rows; that code pools four species the
#   authors could not separate on video, so the rows are summed (asserted).
#   obs_soak_h = soak time (effortColumn). obs_depth_m = site depth from the length sheet, empty for deployments with no
#   measured fish.
# Not shipped: individual lengths and stage; small pelagic fish were left out of the source by its authors.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressPackageStartupMessages(library(readxl))
BRUV <- "santanagarcon_2014_wa_bruv_count"; LINE <- "santanagarcon_2014_wa_longline_count"
dir <- download_dryad("10.5061/dryad.178cf", BRUV)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), identical(attr(dir, "version"), "14697"))
f <- file.path(dir, "Santana-Garcon_etal_MEE-rawdata.xlsx")
a <- as.data.table(read_excel(f, 1)); setnames(a, c("op", "site", "method", "type", "family", "genus", "species", "n", "soak"))
a[, `:=`(n = as.integer(n), soak = as.numeric(soak), site = as.integer(site))]
stopifnot(nrow(a) == 201L, !anyNA(a[, .(op, site, method, species, n, soak)]), all(a$method %in% c("BRUVS", "longline")),
          a[species == "NOTHING", all(n == 0L)], a[species != "NOTHING", all(n > 0L)], a[species == "NOTHING", .N, keyby = method]$N == c(4L, 1L),
          !any(a[species == "NOTHING", op] %in% a[species != "NOTHING", op]))
sets <- unique(a[, .(op, site, method, soak)])
sets[, occasion := as.integer(substr(op, nchar(op), nchar(op)))]
stopifnot(nrow(sets) == 68L, !anyDuplicated(sets$op), sets[, .N, keyby = method]$N == c(34L, 34L), uniqueN(sets$site) == 11L,
          !anyDuplicated(sets[, .(method, site, occasion)]), all(sets$soak > 0),
          sets[, identical(sort(occasion), seq_len(.N)), by = .(method, site)]$V1,
          sets[method == "BRUVS", .N, by = site][, sum(N == 3L) == 10L & sum(N == 4L) == 1L],
          sets[, all(startsWith(op, "L") == (method == "longline"))])
b <- as.data.table(read_excel(f, 2))
dep <- unique(b[, .(op = as.character(OpCode), depth = as.numeric(`site depth`))])
stopifnot(!anyDuplicated(dep$op), all(dep$op %in% sets$op))
sets[, depth := dep$depth[match(op, dep$op)]]
dups <- a[, .N, by = .(op, species)][N > 1L]
stopifnot(nrow(dups) == 3L, all(dups$species == "Carcharhinus sp1"), all(startsWith(dups$op, "L")))

nm <- data.table(species = sort(setdiff(a$species, "NOTHING")))
code <- function(s) toupper(paste0(substr(sub(" .*", "", s), 1, 3), substr(sub("^[^ ]+ ", "", s), 1, 3)))
nm[, taxon := code(species)]
nm[species == "UNKNOWN", taxon := "SHARKUNK"]; nm[species == "Family Dasyatidae", taxon := "DASYATIDAE"]
nm[species == "Carcharhinus sp1", taxon := "CARSP1"]; nm[species == "Carcharhinus limbatus/tilstoni", taxon := "CARLIMTIL"]
nm[species == "Pseudocaranx spp", taxon := "PSESPP"]; nm[species == "Squalus spp", taxon := "SQUSPP"]
stopifnot(!anyDuplicated(nm$taxon))
nm[, `:=`(look = species, rank = "species", rem = NA_character_)]
nm[species == "UNKNOWN", `:=`(look = "Elasmobranchii", rank = "class", rem = "Source: type SHARK, species UNKNOWN; sharks and rays share the type, so the record is placed at Elasmobranchii.")]
nm[species == "Family Dasyatidae", `:=`(look = "Dasyatidae", rank = "family")]
nm[species == "Carcharhinus sp1", `:=`(look = "Carcharhinus", rank = "genus", rem = "Pools C. brachyurus, C. obscurus, C. brevipinna and C. sorrah, which the authors could not separate on all videos (paper).")]
nm[species == "Carcharhinus limbatus/tilstoni", `:=`(look = "Carcharhinus", rank = "genus", rem = "Species pair C. limbatus / C. tilstoni, not separable by external features (paper); the GBIF key is the genus.")]
nm[species == "Pseudocaranx spp", `:=`(look = "Pseudocaranx", rank = "genus")]
nm[species == "Squalus spp", `:=`(look = "Squalus", rank = "genus")]
alltaxa <- make_taxa(nm$taxon, nm$species, taxonRank = nm$rank, lookupName = nm$look, taxonRemarks = nm$rem,
                     allow_higher = c("CARSP1", "CARLIMTIL", "SQUSPP"))
stopifnot(alltaxa[taxon %in% c("CARSP1", "CARLIMTIL", "SQUSPP"), all(taxonRank == "genus")])
alltaxa[, taxon_group := a$type[match(scientificName, a$species)]]

REF <- "Santana-Garcon, J., Braccini, M., Langlois, T. J., Newman, S. J., McAuley, R. B., & Harvey, E. S. (2014). Calibration of pelagic stereo-BRUVs and scientific longline surveys for sampling sharks. Methods in Ecology and Evolution, 5(8), 824-833. https://doi.org/10.1111/2041-210X.12216"
ship <- function(name, meth, other, what, title, protocol, code, effort_note, tagp) {
  st <- sets[method == meth]
  cnt <- a[method == meth & species != "NOTHING", .(y = sum(n)), by = .(op, species)]
  sp <- nm[species %in% cnt$species]
  long <- CJ(op = st$op, species = sp$species)
  long <- merge(merge(long, cnt, by = c("op", "species"), all.x = TRUE), st, by = "op")
  long[is.na(y), y := 0L]
  long[, taxon := nm$taxon[match(species, nm$species)]]
  long <- order_eco(long[, .(unit = paste0("S", site), taxon, y, occasion, obs_soak_h = round(soak, 2), obs_depth_m = depth)])
  stopifnot(nrow(long) == 34L * nrow(sp), sum(long$y) == a[method == meth, sum(n)])
  cat(sprintf("  %s: %d taxa, %d individuals, %d of 34 sets with nothing, depth missing for %d\n", name, nrow(sp), sum(long$y), a[method == meth & species == "NOTHING", .N], sum(is.na(st$depth))))
  taxa <- alltaxa[taxon %in% long$taxon]
  dataset <- list(title = title,
    creator = "Santana-Garcon, Julia; Braccini, Matias; Langlois, Tim J.; Newman, Stephen J.; McAuley, Rory B.; Harvey, Euan S.",
    pubDate = "2014", doi = "10.5061/dryad.178cf", sourceURL = "https://doi.org/10.5061/dryad.178cf",
    citation = "Santana-Garcon, J., Braccini, M., Langlois, T. J., Newman, S. J., McAuley, R. B., & Harvey, E. S. (2014). Data from: Calibration of pelagic stereo-BRUVs and scientific longline surveys for sampling sharks [Dataset]. Dryad. https://doi.org/10.5061/dryad.178cf",
    paperDOI = "10.1111/2041-210X.12216", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = paste("Pelagic stereo baited cameras and scientific longlines were set side by side along 950 km of the Western Australian coast in August 2012 to compare what each gear samples, with a focus on requiem sharks.", what),
    samplingProtocol = protocol, samplingProtocolCode = code, surveyEvidence = "row_presence", effortColumn = "obs_soak_h",
    responseType = "count", unitKind = "site", closure = "closed",
    closureNote = "the three (at one site four) deployments of a site were made at the same time, at least 1 km apart: spatial replicates.",
    occasionKind = "spatial", taxonInclusion = "recorded",
    geographicCoverage = "Continental shelf off Western Australia, about 950 km of coast including the Houtman Abrolhos Islands; no coordinates deposited", temporalCoverage = "2012-08/2012-08",
    covariateNote = paste("obs_soak_h: hours the gear was in the water.", effort_note, "obs_depth_m: site depth from the deposit's length sheet, empty for deployments with no measured fish."),
    notes = sprintf("The other gear at the same sites is %s. The paper analyses 10 sites and 31 deployments of each gear; the deposit has 11 sites and 34, all shipped here. Fewer than 30 units.", other),
    notShipped = list(lengths = "individual lengths and maturity stage (sheet LENGTH DATA)", small_pelagics = "small pelagic fish (Clupeidae, small carangids) were left out by the authors and are not in the deposit"))
  ds <- write_table(long, name, dataset, taxa = taxa, script = "data/santanagarcon_2014_wa_bruv_count.R")
  stage_dict_row(name, description = paste0(title, "."), url = "https://doi.org/10.5061/dryad.178cf", reference = REF, doi_paper = "10.1111/2041-210X.12216",
    doi_data = "10.5061/dryad.178cf", original_license = "CC0 1.0", derived_license = "CC0 1.0", notes = paste("Sites shared with", other), source_via = "Dryad (version zip)")
  stage_tag_row(name, ds, taxon_group = "Fish", model_family = "Community abundance (N-mixture)", sampling_protocol = code,
    design = "Single-season (11 sites x 3-4 simultaneous deployments)", realm = "Marine", country = "AUS", coordinates = "None in source", notes = tagp)
}
ship(BRUV, "BRUVS", LINE, "This table holds the camera deployments: the maximum number of each species seen in one frame, per deployment.",
     "MaxN of 22 shark, ray and bony fish taxa on pelagic stereo-BRUVs, 34 deployments at 11 sites off Western Australia, August 2012",
     "Pelagic baited remote underwater stereo-video deployed for 1 to 6 hours; relative abundance is MaxN, the maximum number of individuals of a species in one frame.",
     "baited_video", "The authors standardise MaxN per hour.", "y is MaxN, not a total count.")
ship(LINE, "longline", BRUV, "This table holds the longline deployments: individuals of each species caught.",
     "Longline catches of 19 shark, ray and bony fish taxa, 34 deployments at 11 sites off Western Australia, August 2012",
     "500 m longlines of about 50 baited 12/0 hooks set before dawn, hooks about 8 m above the seafloor; all individuals caught identified.",
     "longline", "Hooks per line (about 50) are not deposited.", "Individuals caught per set; hooks per set not deposited.")
