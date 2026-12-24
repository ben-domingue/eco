#!/usr/bin/env Rscript
# Table:  bendiksen_2026_roa_veg_binom  (and bendiksen_2026_roa_veg_exact_binom when a taxon is IUCN-threatened, E7.3)
# Source: GBIF sampling-event dataset doi:10.15468/vgxn27 (dataset key 8e7cfbea-a39a-458f-bd96-a2103041df2b), NINA IPT
#         resource macrofungi-roa, version 1.5 (published 2026-12-14). Licence CC BY 4.0 (GBIF registry and the EML:
#         "This work is licensed under a Creative Commons Attribution (CC-BY 4.0) License").
#   Bendiksen E, Andreasen M, Cantù N (2026). Macrofungi and vegetation along nutrient and post-clearcut succession
#   gradients at Roa, Lunner, Norway. Version 1.5. Norwegian Institute for Nature Research. Samplingevent dataset.
#   Companion documentation (read, not shipped): figshare doi:10.6084/m9.figshare.35076562 (README_Roa.md,
#   Roa_historical_sampling_protocol_1978-1982.md).
# Paper:  none published (a data paper is in review at Biodiversity Data Journal per the figshare README; the study is
#         Bendiksen's unpublished 1998 manuscript).
# Data:   DwC-A with event.txt (118 events: 1 dataset parent; 27 "biodiversity survey summaries" = 9 permanent
#         0.15 ha macroplots x {fungi in the macroplot 1978-1981, fungi in ten 25 m2 microplots 1979-1981, vegetation
#         1982}; 90 soil-sample events), occurrence.txt (2,793 presence records: 1,314 macroplot fungi, 785 microplot
#         fungi, 694 vegetation) and extendedmeasurementorfact.txt (2,160 soil-chemistry values on the soil events).
#         A vegetation record's organismQuantity is the number of the macroplot's ten permanent microplots in which
#         the taxon was recorded (1-10; protocol: "count occupied 25 m2 microplots (integer 1-10 per taxon and
#         recorded layer)"; "Vegetation occupancy is a count, not percentage cover"). The source table (Table 4 of the
#         manuscript) is a taxon x macroplot matrix, of which the archive holds the non-empty cells. Species records
#         "cannot be reconstructed at individual microplot or visit resolution" (figshare README).
#
# Mapping (E2 binomial_count, ruling #34; spatial replicates collapsed by the source, as
#   jimenezfranco_2019_murcia_birds_binom): unit = macroplot (A1 ... D2b, the source's plot code), taxon = the
#   source's name, y = microplots with the taxon, obs_trials = 10 (the microplots of every macroplot, from the
#   events' dynamicProperties). No period (one survey, 1982) and no occasion. A macroplot x taxon cell with no
#   record is y = 0: the protocol records every vascular plant, bryophyte and macrolichen in the microplots, and
#   all nine macroplots have a vegetation event (surveyEvidence = sample_table; taxonInclusion = recorded).
#   Each taxon is recorded in one vegetation layer and one organism group (asserted): __taxa carries both.
#   unit_ covariates from the event: successional stage and its description, nutrient status, coordinates.
#   Not shipped (see notShipped): the two fungal tables (macroplot peak growing-site counts; microplot counts
#   pooled over 1979-1981) and the soil chemistry.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "bendiksen_2026_roa_veg_binom"; EXACT <- "bendiksen_2026_roa_veg_exact_binom"
zip <- download_cached("https://ipt.nina.no/archive.do?r=macrofungi-roa&v=1.5", TABLE, "dwca.zip")
dwca <- file.path(dirname(zip), "dwca")
if (!file.exists(file.path(dwca, "event.txt"))) unzip(zip, exdir = dwca)
stopifnot(setequal(list.files(dwca), c("event.txt", "occurrence.txt", "extendedmeasurementorfact.txt", "eml.xml", "meta.xml")))
eml <- paste(readLines(file.path(dwca, "eml.xml"), warn = FALSE, encoding = "UTF-8"), collapse = " ")
stopifnot(grepl("Creative Commons Attribution (CC-BY 4.0) License", eml, fixed = TRUE),
          grepl("8e7cfbea-a39a-458f-bd96-a2103041df2b/v1.5", eml, fixed = TRUE))
ev <- fread(file.path(dwca, "event.txt"), sep = "\t", quote = "", colClasses = "character", na.strings = "", encoding = "UTF-8")
oc <- fread(file.path(dwca, "occurrence.txt"), sep = "\t", quote = "", colClasses = "character", na.strings = "", encoding = "UTF-8")
kind <- function(id) fifelse(grepl("_VEGETATION_1982$", id), "veg", fifelse(grepl("_FUNGI_MICROPLOT_1979_1981$", id), "micro",
                     fifelse(grepl("_FUNGI_MACROPLOT_1978_1981$", id), "macro", fifelse(grepl("SOIL", id), "soil", "parent"))))
ev[, kind := kind(eventID)]; oc[, kind := kind(eventID)]
stopifnot(nrow(ev) == 118L, identical(ev[, .N, keyby = kind]$N, c(9L, 9L, 1L, 90L, 9L)), nrow(oc) == 2793L,
          identical(oc[, .N, keyby = kind]$N, c(1314L, 785L, 694L)), all(oc$occurrenceStatus == "present"),
          all(oc$eventID %in% ev$eventID),
          # the fungal tables: why they are not built (asserted so a changed archive is noticed)
          oc[kind == "macro", sum(is.na(organismQuantity))] == 108L, oc[kind == "micro", all(as.integer(organismQuantity) %in% 1:10)])
ve <- ev[kind == "veg"]; v <- oc[kind == "veg"]
dp <- rbindlist(lapply(ve$dynamicProperties, function(j) as.data.table(fromJSON(j))))
ve <- cbind(ve, dp)
stopifnot(nrow(ve) == 9L, !anyDuplicated(ve$locationID), all(ve$eventDate == "1982"), all(ve$microplotCount == "10"),
          all(ve$microplotAreaSquareMetersEach == "25"), all(ve$sampleSizeValue == "250"), all(ve$sampleSizeUnit == "square metre"),
          identical(paste0("P1_ROA_", ve$originalPlotCode), ve$locationID),
          setequal(ve$originalPlotCode, c("A1", "A2", "B1", "B2", "C1", "C2", "D1", "D2a", "D2b")),
          all(ve$coordinateUncertaintyInMeters == "15"), all(ve$geodeticDatum == "WGS84"),
          all(grepl("count occupied 25 m2 microplots (integer 1–10 per taxon and recorded layer)", ve$samplingProtocol, fixed = TRUE)),
          all(v$eventID %in% ve$eventID), all(ve$eventID %in% v$eventID),
          all(v$organismQuantityType == "count"), all(v$organismQuantity %in% as.character(1:10)),
          !anyDuplicated(v[, .(eventID, verbatimIdentification)]), !anyDuplicated(v[, .(eventID, scientificName)]),
          all(grepl("^Source: Table 4; organism group=[^;]+; vegetation layer=[^;]+; original plot header=", v$occurrenceRemarks)))
v[, `:=`(grp = sub("^.*organism group=([^;]+);.*$", "\\1", occurrenceRemarks), layer = sub("^.*vegetation layer=([^;]+);.*$", "\\1", occurrenceRemarks))]
sp <- unique(v[, .(name = verbatimIdentification, accepted = scientificName, rank = taxonRank, qual = identificationQualifier,
                   family, kingdom, grp, layer)])
setorder(sp, name)
stopifnot(nrow(sp) == 194L, !anyDuplicated(sp$name), !anyDuplicated(sp$accepted),          # one layer, group and accepted name per taxon
          setequal(sp$grp, c("vascular plants", "bryophytes", "lichenized fungi")),
          setequal(sp$layer, c("tree/shrub layer", "field layer", "bottom layer")),
          identical(sp[, .N, keyby = rank]$N, c(6L, 186L, 2L)))                                 # genus, species, subspecies
# codes: three letters of the genus + three of the epithet ("SPP" for a genus-level record), numbered where they collide
w <- strsplit(sp$accepted, " ")
ep <- vapply(w, function(x) { x <- x[!x %in% c("subsp.", "agg.")]; if (length(x) < 2) "spp" else x[length(x)] }, "")
sp[, base := toupper(paste0(substr(vapply(w, `[`, "", 1), 1, 3), substr(gsub("[^A-Za-z]", "", ep), 1, 3)))]
sp[, taxon := if (.N == 1L) base else paste0(base, seq_len(.N)), by = base]
stopifnot(!anyDuplicated(sp$taxon), all(grepl("^[A-Z]{4,6}[0-9]?$", sp$taxon)))

units <- ve[, .(unit = originalPlotCode, unit_successional_stage = successionalStage, unit_stage_description = successionalStageDescription,
                unit_nutrient_status = nutrientStatus, unit_decimalLatitude = as.numeric(decimalLatitude),
                unit_decimalLongitude = as.numeric(decimalLongitude), unit_coordinateUncertaintyInMeters = 15L)]
obs <- merge(v[, .(eventID, name = verbatimIdentification, y = as.integer(organismQuantity))], sp[, .(name, taxon)], by = "name")
obs <- merge(obs, ve[, .(eventID, unit = originalPlotCode)], by = "eventID")
long <- CJ(unit = units$unit, taxon = sp$taxon)
long[obs, y := i.y, on = .(unit, taxon)][is.na(y), y := 0L]
long[, obs_trials := 10L]
long <- merge(long, units, by = "unit")
setcolorder(long, c("unit", "taxon", "y"))
setorder(long, unit, taxon)
stopifnot(nrow(long) == 9L * 194L, sum(long$y > 0) == 694L, sum(long$y) == sum(as.integer(v$organismQuantity)), all(long$y <= long$obs_trials),
          !anyDuplicated(long[, .(unit, taxon)]))
cat(sprintf("  %d rows: %d macroplots x %d taxa; %d cells with the taxon in at least one microplot\n", nrow(long), uniqueN(long$unit),
            uniqueN(long$taxon), sum(long$y > 0)))

# __taxa: the source's names with its accepted (Nortaxa) names as the GBIF lookup; a name GBIF does not hold as a
# plant or fungus keeps no taxonID
rem <- ifelse(sp$name != sp$accepted, sprintf("recorded as '%s'; accepted name per the source (Nortaxa v1.292)", sp$name), NA_character_)
rem <- ifelse(is.na(sp$qual), rem, paste0(ifelse(is.na(rem), "", paste0(rem, "; ")), "source qualifier: ", sp$qual))
look <- sub(" agg\\.$", "", sp$accepted)
taxa <- make_taxa(sp$taxon, sp$accepted, taxonRank = sp$rank, lookupName = look, exact = FALSE, taxonRemarks = rem,
                  taxon_group = sp$grp, taxon_layer = sp$layer)
KINGDOMS <- c("Plantae", "Fungi")
taxa[, kingdom := vapply(look, gbif_kingdom, "")]
fix <- taxa[!(gbifMatchType == "EXACT" & kingdom %in% KINGDOMS), taxon]
for (tk in fix) {
  h <- sp[taxon == tk]; nm <- sub(" agg\\.$", "", h$accepted)
  r <- gbif_taxon_hinted(nm, list(kingdom = h$kingdom, family = h$family, rank = toupper(h$rank)))   # rank: Taraxacum has a homonym
  if (identical(r$canonicalName, nm) && r$kingdom %in% KINGDOMS) {
    taxa[taxon == tk, `:=`(taxonID = r$taxonID, gbifMatchType = paste0(r$matchType, " (hinted)"), gbifAcceptedName = r$acceptedName)]
  } else {
    taxa[taxon == tk, `:=`(taxonID = NA_character_, gbifMatchType = r$matchType,
         taxonRemarks = paste0(fifelse(is.na(taxonRemarks), "", paste0(taxonRemarks, "; ")),
                               "no match of this name among plants or fungi on the GBIF backbone (source family as a hint), so taxonID is empty"))]
  }
}
cat(sprintf("  GBIF: %d of %d names EXACT; %d re-matched with the source's family as a hint; %d without a key\n",
            nrow(taxa) - length(fix), nrow(taxa), taxa[taxon %in% fix & !is.na(taxonID), .N], taxa[is.na(taxonID), .N]))
taxa[, kingdom := NULL]
stopifnot(!any(taxa$taxonID %in% "https://www.gbif.org/species/1"), !anyNA(taxa$taxonID), !anyDuplicated(taxa$taxonID))
iu <- unname(mapply(iucn_category, taxa$taxonID, taxa$scientificName))
taxa[, taxon_iucnCategory := iu]
# iucn_category() returns NA for fireweed because IUCN assesses it under the synonym Epilobium angustifolium (the same
# species; LC in GBIF's answer for this key). Checked by hand and set here; every other taxon has a category or NE.
stopifnot(identical(taxa[is.na(iu), taxon], "CHAANG"))
taxa[taxon == "CHAANG", taxon_iucnCategory := "LC"]; iu <- taxa$taxon_iucnCategory
fl <- taxa[iu %in% c("CR", "EN", "VU"), taxon]
flag <- taxa[taxon %in% fl, sprintf("%s (%s)", scientificName, taxon_iucnCategory)]
cat("  IUCN CR/EN/VU:", if (length(fl)) paste(flag, collapse = "; ") else "none", "\n")

cite <- "Bendiksen E, Andreasen M, Cantù N (2026). Macrofungi and vegetation along nutrient and post-clearcut succession gradients at Roa, Lunner, Norway. Version 1.5. Norwegian Institute for Nature Research. Samplingevent dataset. https://doi.org/10.15468/vgxn27"
emit <- function(name, exact) {
  lt <- copy(long); tt <- taxa
  if (exact) { lt <- lt[!taxon %in% fl]; tt <- taxa[!taxon %in% fl] }
  else if (length(fl)) {
    cc <- coarsen_coords(lt$unit_decimalLatitude, lt$unit_decimalLongitude, 0.1)
    lt[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon, unit_coordinateUncertaintyInMeters = as.integer(15L + cc$uncertainty_m))]
  }
  nt <- nrow(tt)
  dataset <- list(
    title = paste0(sprintf("Vegetation of nine permanent spruce-forest macroplots at Roa, Lunner, Norway, 1982: number of ten 25 m2 microplots occupied by each of %d plant and lichen taxa", nt),
                   if (exact) " (taxa that are not IUCN-threatened; coordinates as published)" else ""),
    creator = "Bendiksen, Egil; Andreasen, Mathias; Cantù, Niccolò (Norwegian Institute for Nature Research)", pubDate = "2026",
    doi = "10.15468/vgxn27", sourceURL = "https://doi.org/10.15468/vgxn27", citation = cite,
    intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/legalcode"),
    abstract = "Historical vegetation record from nine permanent 0.15 ha macroplots in boreal Norway spruce forest near Roa, Lunner, south-eastern Norway, placed along a nutrient gradient and a post-clearcut succession (clearcut, about 10-year and 20-year plantations, old forest). In 1982 vascular plants, bryophytes and macrolichens were recorded in ten permanent 25 m2 microplots per macroplot, and the source gives, for each macroplot and taxon, the number of microplots in which the taxon was recorded (y of obs_trials = 10). The macroplots were chosen purposively as stand-level units; the same archive holds macrofungal records from the plots (1978-1981), which are not in this table.",
    samplingProtocol = "Nine permanent 0.15 ha macroplots chosen purposively along nutrient and post-clearcut succession gradients; in each, ten permanent 25 m2 microplots chosen by restricted random sampling of numbered stumps or grid cells. In 1982 vascular plants, bryophytes and macrolichens of the tree, shrub, field and bottom layers were recorded in every microplot; the source deposits the number of microplots occupied per taxon and macroplot, not the microplot-level records.",
    samplingProtocolCode = "botanical_survey", surveyEvidence = "sample_table",
    surveyEvidenceNote = "The event core has one vegetation event for each of the nine macroplots (ten microplots each). The archive holds the taxa recorded at each; a macroplot x taxon cell with no record is y = 0 of 10, the taxa being those recorded in any macroplot's vegetation survey.",
    effortColumn = "obs_trials", responseType = "binomial_count", unitKind = "site",
    closure = "none", closureNote = "no occasion column (binomial_count): the replicates are the ten 25 m2 microplots of a macroplot (spatial), recorded in one season (1982)",
    occasionKind = "none", taxonInclusion = "recorded",
    geographicCoverage = "Roa, Lunner municipality, Hadeland, south-eastern Norway (about 60.29 N, 10.69 E; 445-535 m)",
    temporalCoverage = "1982/1982",
    coordinatesCoarsened = if (!length(fl)) list(value = FALSE, method = "Macroplot coordinates as published (15 m); no taxon is IUCN CR, EN or VU (GBIF IUCN records) and the source flags none.") else if (exact)
      list(value = FALSE, method = sprintf("Macroplot coordinates as published (15 m). The IUCN-threatened taxa are not in this table (E7 scope, 3): %s; %s has them, with coordinates coarsened.", paste(flag, collapse = ", "), TABLE)) else
      list(value = TRUE, rule = "taxon", method = sprintf("coarsen_coords(): the published macroplot coordinates snapped to their 0.1-degree cell centre, because IUCN-threatened taxa are in the table (E7): %s. Uncertainty = 15 m plus the cell half-diagonal. %s keeps the other taxa at the published coordinates.", paste(flag, collapse = ", "), EXACT)),
    notes = "Nine units: far below the sample floor, and the macroplots are purposively chosen stands, not a sample. The microplots are spatial replicates within a macroplot, so y / obs_trials is the taxon's microplot frequency; plants are close to perfectly detectable in a 25 m2 plot, so the binomial describes local frequency more than detection. Names are the source's accepted (Nortaxa) names; the name as recorded and the source's qualifier (coll., agg., sp., species pair) are in taxonRemarks, and taxon_group and taxon_layer give the organism group and the vegetation layer the taxon was recorded in. The source notes that the column headed D26 in the historical table was read as D2b.",
    notShipped = c(if (exact && length(fl)) list(`IUCN-threatened taxa` = sprintf("%s: in %s only, with coarsened coordinates (E7 scope, 3)", paste(flag, collapse = ", "), TABLE)), list(
      `macroplot fungi 1978-1981` = "1,314 records: the peak simultaneous number of apparent growing sites per taxon over four seasons (a maximum across about 15-20 visits a year; one value per macroplot, no replication), with 108 presences that have no quantity (wood-only records and the code n)",
      `microplot fungi 1979-1981` = "785 records: the number of the ten microplots in which a fungus was found at any of about 45-60 visits over three seasons; held for a ruling (a kingdom with no table yet, and replicates pooled over three years)",
      `soil chemistry` = "2,160 measurements on 90 composite soil samples; the source does not assert which macroplot each historical soil label belongs to",
      `elevation` = "minimumElevationInMeters / maximumElevationInMeters (445-535 m): the study area's range, the same on every event")))
  ds <- write_table(lt, name, dataset, taxa = tt, script = "data/bendiksen_2026_roa_veg_binom.R")
  stage_dict_row(name,
    description = sprintf("Microplot frequency (y of ten 25 m2 microplots) of %d vascular plant, bryophyte and macrolichen taxa in nine permanent spruce-forest macroplots along nutrient and post-clearcut succession gradients at Roa, Lunner, Norway, 1982.", nt),
    url = "https://doi.org/10.15468/vgxn27", reference = cite, doi_paper = "", doi_data = "10.15468/vgxn27",
    original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
    notes = paste0(if (exact) "E7 sibling without the IUCN-threatened taxa; " else if (length(fl)) "Coordinates coarsened to 0.1 degree (IUCN-threatened taxa); " else "",
                   "binomial_count (ruling #34) with microplots as spatial replicates; NINA IPT DwC-A macrofungi-roa v1.5; the fungal records of the same archive are not shipped."),
    source_via = "GBIF (NINA IPT)")
  stage_tag_row(name, ds, taxon_group = "Plants", model_family = "Community occupancy (binomial counts, spatial replicates)",
    sampling_protocol = "botanical_survey", design = "Single-season (9 macroplots x 10 microplots, 1982)", realm = "Terrestrial", country = "NOR",
    coordinates = if (exact || !length(fl)) "As published" else "Coarsened (0.1 deg)",
    notes = "Historical vegetation frequency in permanent plots; nine purposively chosen stands; includes bryophytes and macrolichens.")
}
emit(TABLE, exact = FALSE)
if (length(fl)) emit(EXACT, exact = TRUE)
