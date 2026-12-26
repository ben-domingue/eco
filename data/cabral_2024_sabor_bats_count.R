#!/usr/bin/env Rscript
# Table:  cabral_2024_sabor_bats_count (and the E7 sibling cabral_2024_sabor_bats_exact_count)
# Source: GBIF sampling-event dataset doi:10.15468/rpee8h, version 1.0 (2024), GBIF Portugal IPT resource
#         movhera_ahbs_chiroptera_acoustic_2021. Licence CC BY 4.0 (asserted in the EML).
# Paper:  none; Compensatory Measures programme (MC5.7) of the Baixo Sabor dams (EML).
# Data:   event.txt (120 rows): one 15-minute detector session at one of 60 points, once in 2021 and once in 2022
#         (asserted). occurrence.txt (2,760 rows): every session x 23 classes, 12 species and 11 genera or complexes; the
#         complex is named only in identificationRemarks. y = individualCount, 0 where absent.
#         The EML says 117 sessions and 2,291 records; the archive has 120 and its counts add to that total (printed).
#   Column shift: for the class Eptesicus all 120 individualCount values are the word 'Vespertilionidae' and all are
#   'present', so its counts are lost. The class is not shipped.
# Mapping (annual acoustic counts): unit = locationID, period = year, no occasion, y = bat records of the class.
#   surveyEvidence = sample_table. A complex holding a flagged species is treated as flagged.
# Not shipped: Eptesicus (above).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "cabral_2024_sabor_bats_count"; EXACT <- "cabral_2024_sabor_bats_exact_count"
zip <- download_cached("http://ipt.gbif.pt/ipt/archive.do?r=movhera_ahbs_chiroptera_acoustic_2021", TABLE, "dwca.zip")
ex <- file.path(dirname(zip), "x"); if (!dir.exists(ex)) unzip(zip, exdir = ex)
eml <- paste(readLines(file.path(ex, "eml.xml"), warn = FALSE), collapse = " ")
stopifnot(grepl("creativecommons.org/licenses/by/4.0", eml, fixed = TRUE), grepl("movhera_ahbs_chiroptera_acoustic_2021/v1.0", eml, fixed = TRUE))
ev <- fread(file.path(ex, "event.txt"), quote = "", colClasses = "character", encoding = "UTF-8")
oc <- fread(file.path(ex, "occurrence.txt"), quote = "", colClasses = "character", encoding = "UTF-8")
ev[, yr := as.integer(substr(eventDate, 1, 4))]
stopifnot(nrow(ev) == 120L, uniqueN(ev$locationID) == 60L, ev[, .N, by = .(locationID, yr)][, all(N == 1L)], setequal(ev$yr, 2021:2022),
          nrow(oc) == 2760L, all(ev$sampleSizeValue == "15"), ev[, uniqueN(paste(decimalLatitude, decimalLongitude, habitat, locationRemarks)), by = locationID][, all(V1 == 1L)])
oc[, cx := gsub(" +", " ", trimws(sub("^.*following taxa, (.*?),+ *was determined.*$", "\\1", identificationRemarks)))]
oc[, sci := trimws(sub("^([A-Z][a-z]+( [a-z]+)?).*$", "\\1", scientificName))]
oc[, key := fifelse(nzchar(cx), cx, sci)]
CL <- fread(text = "key|taxon|name|rank|flag|remark
Tadarida teniotis|TADTEN|Tadarida teniotis|species||
Pipistrellus kuhlii|PIPKUH|Pipistrellus kuhlii|species||
Pipistrellus pipistrellus|PIPPIP|Pipistrellus pipistrellus|species||
Pipistrellus pygmaeus|PIPPYG|Pipistrellus pygmaeus|species||
Miniopterus schreibersii|MINSCH|Miniopterus schreibersii|species||
Myotis daubentonii|MYODAU|Myotis daubentonii|species||
Barbastella barbastellus|BARBAR|Barbastella barbastellus|species||
Nyctalus leisleri|NYCLEI|Nyctalus leisleri|species||
Nyctalus lasiopterus|NYCLAS|Nyctalus lasiopterus|species||
Rhinolophus ferrumequinum|RHIFER|Rhinolophus ferrumequinum|species||
Rhinolophus hipposideros|RHIHIP|Rhinolophus hipposideros|species||
Hypsugo savii|HYPSAV|Hypsugo savii|species||
Plecotus|PLESPP|Plecotus|genus||genus-level class
Myotis|MYOSPP|Myotis|genus||genus-level class
Myotis myotis/M. blythii|MYOMB|Myotis|genus||complex: Myotis myotis / M. blythii
Myotis bechsteinii/M. emarginatus|MYOBE|Myotis|genus||complex: Myotis bechsteinii / M. emarginatus
Nyctalus noctula/N. lasiopterus|NYCNL|Nyctalus|genus|1|complex: Nyctalus noctula / N. lasiopterus
Pipistrellus pipistrellus/P. pygmaeus|PIPPP|Pipistrellus|genus||complex: Pipistrellus pipistrellus / P. pygmaeus
Rhinolophus euryale/Rhinolophus mehelyi|RHIEM|Rhinolophus|genus|1|complex: Rhinolophus euryale / R. mehelyi
Eptesicus sp./Nyctalus leisleri|EPTNYC|Vespertilionidae|family||complex: Eptesicus sp. / Nyctalus leisleri
Pipistrellus pygmaeus/Miniopterus schreibersii|PIPMIN|Chiroptera|order|1|complex: Pipistrellus pygmaeus / Miniopterus schreibersii
Pipistrellus pipistrellus/P. pygmaeus/Miniopterus schreibersii|PIPPM|Chiroptera|order|1|complex: Pipistrellus pipistrellus / P. pygmaeus / Miniopterus schreibersii", sep = "|", na.strings = "")
stopifnot(setequal(setdiff(oc$key, "Eptesicus"), CL$key), oc[, .N, by = key][, all(N == 120L)],
          oc[key == "Eptesicus", all(individualCount == "Vespertilionidae" & occurrenceStatus == "present")])
oc <- merge(oc[key != "Eptesicus"], CL[, .(key, taxon)], by = "key"); oc[, y := as.integer(individualCount)]
stopifnot(!anyNA(oc$y), oc[, all((y > 0) == (occurrenceStatus == "present"))], !anyDuplicated(oc[, .(eventID, taxon)]))
cat("records:", sum(oc$y), "\n")
num <- function(x, k) as.numeric(sub(paste0("^.*", k, "[^0-9:]*: *([0-9.]+).*$"), "\\1", x))
long <- merge(oc[, .(eventID, taxon, y)], ev[, .(eventID, unit = locationID, period = yr - 2020L, date = eventDate,
  obs_temperature_C = num(dynamicProperties, "TemperatureInCelcius"), obs_humidity_pct = num(dynamicProperties, "RelativeHumidity"), obs_wind_ms = num(dynamicProperties, "WindInMetersSecond"),
  unit_habitat = habitat, unit_control = as.integer(grepl("control", locationRemarks)), unit_decimalLatitude = as.numeric(decimalLatitude), unit_decimalLongitude = as.numeric(decimalLongitude))], by = "eventID")
stopifnot(!anyNA(long$obs_temperature_C), uniqueN(long[unit_control == 1L, unit]) == 30L, nrow(long) == 120L * 22L)
long[, `:=`(eventID = NULL, unit_coordinateUncertaintyInMeters = 5L)]
taxa <- make_taxa(CL$taxon, CL$name, taxonRank = CL$rank, taxonRemarks = CL$remark, no_key = CL[rank != "species", taxon])
for (i in which(CL$rank != "species")) { h <- gbif_taxon_hinted(CL$name[i], list(kingdom = "Animalia", class = "Mammalia"))
  stopifnot(identical(h$rank, CL$rank[i]), identical(h$canonicalName, CL$name[i])); taxa[i, `:=`(taxonID = h$taxonID, gbifMatchType = h$matchType)] }
taxa[, taxon_iucnCategory := NA_character_]; k <- which(CL$rank == "species")
taxa[k, taxon_iucnCategory := unname(mapply(iucn_category, taxonID, scientificName))]
print(taxa[, .(taxon, scientificName, taxonRank, taxon_iucnCategory)])
fl <- union(taxa[taxon_iucnCategory %in% c("CR", "EN", "VU"), taxon], CL[!is.na(flag), taxon])
flag <- paste(taxa[taxon %in% fl, fifelse(is.na(taxonRemarks), scientificName, sub("complex: ", "", taxonRemarks))], collapse = "; ")
cite <- "Cabral J A, Barros P, Faria S, Carvalho D, Vale-Gonçalves H, Mestre V, Múrias T (2024). Movhera Baixo Sabor: Bat Feeding Habitats [acoustic sampling] - Compensatory Measures Programs (PMC, MC5.7): Operation Phase (2021-2022). Version 1.0. Movhera - Hidroelétricas do Norte, S.A. Samplingevent dataset. https://doi.org/10.15468/rpee8h"
emit <- function(name, exact) {
  lt <- copy(long); tt <- copy(taxa)
  if (exact) { lt <- lt[!taxon %in% fl]; tt <- tt[!taxon %in% fl] } else {
    cc <- coarsen_coords(lt$unit_decimalLatitude, lt$unit_decimalLongitude); lt[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon, unit_coordinateUncertaintyInMeters = as.integer(5 + cc$uncertainty_m))] }
  n <- nrow(tt); ttl <- sprintf("Acoustic counts of %d bat classes at 60 points in feeding habitats, lower Sabor valley, Portugal, 2021-2022", n)
  dataset <- list(title = paste0(ttl, if (exact) " (without threatened species; coordinates as published)" else ""),
    creator = "Cabral, João Alexandre; Barros, Paulo; Faria, Sandra; Carvalho, Diogo; Vale-Gonçalves, Hélia; Mestre, Verónica; Múrias, Tiago (for Movhera)", pubDate = "2024",
    doi = "10.15468/rpee8h", sourceURL = "https://doi.org/10.15468/rpee8h", citation = cite, intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/legalcode"),
    abstract = "Bat activity at 30 points in habitats restored to compensate for the Baixo Sabor dams and 30 control points, one 15-minute detector session per point in each of two summers. y counts the bat records assigned to each species, genus or species complex.",
    samplingProtocol = "One 15-minute session per point and year, starting at sunset, with a Pettersson D240X detector and time-expanded recordings identified in BatSound Pro.",
    samplingProtocolCode = "acoustic", surveyEvidence = "sample_table", responseType = "count", unitKind = "site", closure = "none", closureNote = "one session per point and year",
    periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "target", geographicCoverage = "Lower Sabor river valley, Bragança district, northeast Portugal",
    temporalCoverage = sprintf("%s/%s", substr(min(lt$date), 1, 7), substr(max(lt$date), 1, 7)),
    coordinatesCoarsened = if (exact) list(value = FALSE, method = sprintf("Point coordinates as published (5 m). Classes that are or may hold an IUCN-threatened species are not in this table (E7 scope, 3): %s; %s has them, coarsened.", flag, TABLE)) else
      list(value = TRUE, rule = "taxon", method = sprintf("coarsen_coords(): points snapped to their 0.1-degree cell centre, because classes that are or may hold an IUCN-threatened species are in the table (E7): %s. %s keeps the others as published.", flag, EXACT)),
    covariateNote = "obs_temperature_C, obs_humidity_pct and obs_wind_ms measured at the session; unit_habitat = restored habitat type; unit_control = 1 for a control point.",
    notShipped = c(list(Eptesicus = "genus class: a column shift in the archive replaced all 120 counts with the family name"), if (exact) list(`threatened classes` = paste0(flag, ": in ", TABLE, " only"))),
    notes = "y counts bat records, not individuals, although the archive labels them individuals. Calls that could not be told apart are in complexes, which overlap the species classes: do not add across taxa as if they were distinct species.")
  ds <- write_table(lt, name, dataset, taxa = tt, periods = data.table(period = 1:2, year = 2021:2022), script = "data/cabral_2024_sabor_bats_count.R")
  stage_dict_row(name, description = paste0(ttl, "."), url = "https://doi.org/10.15468/rpee8h", reference = cite, doi_paper = "", doi_data = "10.15468/rpee8h", original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
    notes = if (exact) "E7 sibling without threatened species; coordinates as published." else "Coordinates coarsened to 0.1 degree; Eptesicus class lost to a column shift in the source.", source_via = "GBIF (GBIF Portugal IPT)")
  stage_tag_row(name, ds, taxon_group = "Mammals", model_family = "Annual count index (multi-species)", sampling_protocol = "acoustic", design = "Multi-season (2 years, one session a year)",
    realm = "Terrestrial", country = "PRT", coordinates = if (exact) "As published" else "Coarsened (0.1 deg)", notes = "30 restored and 30 control points; includes species complexes.")
}
emit(TABLE, FALSE); emit(EXACT, TRUE)
