#!/usr/bin/env Rscript
# Tables: baeldejansen_2026_collinsbay_rov_count   (megafauna counts per video frame)
#         baeldejansen_2026_collinsbay_algae_occ   (seaweeds and diatom films, present or absent, per video frame)
# Source: GBIF sampling-event dataset doi:10.15468/wqmzyd (key c11ae69d-2a88-45c2-8a27-41377a21388c), IPT archive version 1.0 of
#   2026-11-26, licence CC BY 4.0 (EML, asserted).
#   Baelde Jansen D. F. B., González-Aravena M., Santa Cruz F., Landaeta M. F., Hinojosa Saez A., Cárdenas C. A. (2026). Benthic
#   megafauna and seaweeds from ROV video surveys in Collins Bay (King George Island, Antarctica), December 2024. Version 1.0.
# Paper:  Baelde Jansen et al. 2026, Scientific Reports 16:20204, doi:10.1038/s41598-026-49555-3. Not read; design from the EML.
# Data:   event.txt: 14 ROV dives at 12 stations (A4 on three dates, at different depths and slightly different positions);
#         occurrence.txt: 132,888 rows = 678 frames x 196 morphotypes, absences included; extendedmeasurementorfact.txt:
#         weather and distance to the glacier per dive.
# Survey set (deposited_matrix): every frame has a row for every one of the 155 animal and 41 seaweed morphotypes (asserted), and
#   the EML says the list was closed and absences explicit (taxonInclusion target).
# Mapping: unit = dive (station and date); cluster_id = station; occasion = annotated frame, in the source's frame order;
#   the frames are separate views along two radial transects within 50 m of the deployment point, so they are spatial
#   replicates within the dive (occasionKind spatial), like quadrats: a frame is not a second look at the same animals. No period.
#   Animals: y = individualCount (occurrenceStatus = present exactly where it is above 0, asserted). Seaweeds: y = 1 where
#   occurrenceStatus is present (no counts in the source). Two response types, two tables, same frames.
#   Morphotypes are the source's verbatimIdentification; several share a higher-rank scientificName ("Porifera sp. 4").
#   Frame depth and dominant substrate are obs_ columns (one frame has no substrate).
#   Coordinates as published: no taxon matched to a species is IUCN CR, EN or VU.
# Not shipped: wind direction, boat, recorder names.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "baeldejansen_2026_collinsbay_rov_count"; ALGAE <- "baeldejansen_2026_collinsbay_algae_occ"
f <- download_cached("https://gbif-chile.mma.gob.cl/ipt/archive.do?r=collins_benthos", TABLE, filename = "dwca.zip")
ex <- file.path(tempdir(), "rov"); utils::unzip(f, files = c("eml.xml", "event.txt", "occurrence.txt", "extendedmeasurementorfact.txt"), exdir = ex)
stopifnot(grepl("Creative Commons Attribution (CC-BY 4.0) License", gsub("<[^>]+>", "", paste(readLines(file.path(ex, "eml.xml"), warn = FALSE), collapse = " ")), fixed = TRUE))
rd <- function(n) fread(file.path(ex, n), quote = "", encoding = "UTF-8")
o <- rd("occurrence.txt"); e <- rd("event.txt"); m <- rd("extendedmeasurementorfact.txt")
o[, algae := kingdom != "Animalia"]
o[, frame := sub(ifelse(algae[1], "_ALG[0-9]+$", "_[0-9]+$"), "", occurrenceID), by = algae]
stopifnot(nrow(o) == 132888L, nrow(e) == 14L, uniqueN(o$frame) == 678L, all(o$occurrenceStatus %in% c("present", "absent")),
          all(o[algae == FALSE, (individualCount > 0L) == (occurrenceStatus == "present")]), all(is.na(o[algae == TRUE, individualCount])),
          uniqueN(o[algae == FALSE, verbatimIdentification]) == 155L, uniqueN(o[algae == TRUE, verbatimIdentification]) == 41L,
          !anyDuplicated(o[, .(frame, verbatimIdentification)]), nrow(o) == 678L * 196L)
fr <- unique(o[, .(frame, eventID, habitat, depth = minimumDepthInMeters)])
stopifnot(nrow(fr) == 678L, sum(fr$habitat == "") == 1L, !anyNA(fr$depth))
fr[habitat == "", habitat := NA_character_]
fr[, `:=`(part = as.integer(sub("^.*_V([0-9]+)_R[0-9]+$", "\\1", frame)), num = as.integer(sub("^.*_R([0-9]+)$", "\\1", frame)))]
stopifnot(!anyNA(fr$part), !anyNA(fr$num))
setorder(fr, eventID, part, num); fr[, occasion := seq_len(.N), by = eventID]
e[, unit := sub("^COLLINS_ROV_", "", eventID)]
stopifnot(!anyDuplicated(e$unit), all(e$geodeticDatum == "WGS84"))
# the extension repeats every measurement (asserted identical)
m <- unique(m[, .(id, measurementType, measurementValue)])
stopifnot(!anyDuplicated(m[, .(id, measurementType)]))
mw <- dcast(m, id ~ measurementType, value.var = "measurementValue")
e <- merge(e, mw, by.x = "eventID", by.y = "id")
stopifnot(nrow(e) == 14L)
units <- e[, .(unit, unit_station = locationID, unit_decimalLatitude = round(decimalLatitude, 6), unit_decimalLongitude = round(decimalLongitude, 6),
               unit_glacier_distance_km = as.numeric(`distance from glacier front`), unit_min_depth_m = minimumDepthInMeters, unit_max_depth_m = maximumDepthInMeters,
               unit_camera = sub("^ROV video survey, (.*) camera system$", "\\1", samplingProtocol), unit_video_effort = samplingEffort,
               unit_air_temp_c = as.numeric(`air temperature`), unit_wind_speed_kmh = as.numeric(`wind speed`), unit_cloud_oktas = as.numeric(`cloud cover`))]
stopifnot(!anyNA(units$unit_glacier_distance_km), all(units$unit_glacier_distance_km <= 3), uniqueN(units$unit_glacier_distance_km) > 3L)
nfr <- fr[, .N, by = eventID]
x <- merge(o, fr[, .(frame, occasion, sub = habitat, depth)], by = "frame")
x <- merge(x, e[, .(eventID, unit, day = as.character(eventDate), station = locationID)], by = "eventID")

emit <- function(T, alg) {
  z <- x[algae == alg]
  sp <- unique(z[, .(verb = verbatimIdentification, sci = scientificName, rank = tolower(taxonRank), kingdom, phylum, class, lsid = scientificNameID)])
  sp[rank == "phylum (division)", rank := "phylum"]
  stopifnot(!anyDuplicated(sp$verb))
  setorder(sp, verb)
  sp[, taxon := toupper(gsub("[^A-Za-z0-9]+", "_", trimws(sub("\\.$", "", gsub("spp?\\.", "SP", verb)))))]
  stopifnot(!anyDuplicated(sp$taxon))
  hit <- lapply(seq_len(nrow(sp)), function(i) {
    if (sp$rank[i] == "kingdom") return(gbif_taxon(sp$sci[i]))
    nm <- sub(" \\([A-Z][a-z]+\\) ", " ", sp$sci[i])
    alias <- c("Cryolaternula elliptica" = "Laternula elliptica", "Parborlasia corrugata" = "Parborlasia corrugatus")   # names GBIF holds
    if (nm %in% names(alias)) nm <- alias[[nm]]
    h <- gbif_taxon_hinted(nm, Filter(nzchar, list(kingdom = sp$kingdom[i], phylum = sp$phylum[i])))
    if (identical(tolower(h$rank), sp$rank[i]) && identical(h$canonicalName, nm)) h else list(taxonID = NA_character_, matchType = "NONE", acceptedName = NA_character_)
  })
  g <- function(k) vapply(hit, function(h) as.character(h[[k]] %||% NA_character_), "")
  taxa <- data.table(taxon = sp$taxon, scientificName = sp$sci, vernacularName = NA_character_, taxonRank = sp$rank, taxonID = g("taxonID"),
                     gbifMatchType = g("matchType"), gbifAcceptedName = g("acceptedName"), scientificNameID = sp$lsid, verbatimIdentification = sp$verb,
                     taxon_kingdom = sp$kingdom, taxon_phylum = fifelse(nzchar(sp$phylum), sp$phylum, NA_character_),
                     taxon_class = fifelse(nzchar(sp$class), sp$class, NA_character_))
  taxa[, taxonRemarks := fifelse(is.na(taxonID), "GBIF backbone has no match for this name at this rank; the WoRMS LSID the source gives is in scientificNameID", NA_character_)]
  cat("  no GBIF key:", paste(unique(taxa[is.na(taxonID), scientificName]), collapse = "; "), "\n")
  ii <- which(taxa$taxonRank == "species" & !is.na(taxa$taxonID))
  cat_i <- iucn_category(taxa$taxonID[ii], taxa$scientificName[ii]); print(table(cat_i, useNA = "ifany"))
  stopifnot(!any(cat_i %in% c("CR", "EN", "VU")))
  z[, taxon := sp$taxon[match(verbatimIdentification, sp$verb)]]
  long <- z[, .(unit, taxon, y = if (alg) as.integer(occurrenceStatus == "present") else individualCount, occasion, date = day, cluster_id = station,
                obs_depth_m = depth, obs_substrate = sub)]
  long <- order_eco(long)
  stopifnot(nrow(long) == 678L * nrow(sp), !anyNA(long$y), long[, sum(y), by = taxon][, all(V1 > 0L)])
  title <- if (alg) sprintf("Presence of %d seaweed and diatom-film taxa in 678 seabed video frames from 14 ROV dives in Collins Bay, Antarctica, December 2024", nrow(sp))
    else sprintf("Counts of %d megafauna morphotypes in 678 seabed video frames from 14 ROV dives in Collins Bay, Antarctica, December 2024", nrow(sp))
  dataset <- list(title = title,
    creator = "Baelde Jansen, Djoeke F. B.; González-Aravena, Marcelo; Santa Cruz, Francisco; Landaeta, Mauricio F.; Hinojosa Saez, Antonia; Cárdenas, César A.",
    pubDate = "2026", doi = "10.15468/wqmzyd", sourceURL = "https://doi.org/10.15468/wqmzyd",
    citation = "Baelde Jansen, D. F. B., González-Aravena, M., Santa Cruz, F., Landaeta, M. F., Hinojosa Saez, A., & Cárdenas, C. A. (2026). Benthic megafauna and seaweeds from ROV video surveys in Collins Bay (King George Island, Antarctica), December 2024. Version 1.0. Instituto de Biodiversidad de Ecosistemas Antárticos y Subantárticos (BASE). https://doi.org/10.15468/wqmzyd",
    paperDOI = "10.1038/s41598-026-49555-3", intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
    abstract = paste("A remotely operated vehicle filmed the seabed in 14 dives, three of them at one station, between the front of Collins Glacier and 3 km from it, 7 to 79 m deep, in December 2024.",
      if (alg) "Seaweeds and diatom films were recorded as present or absent in each annotated frame." else "All animals larger than about 1 cm were counted in each annotated frame.", "One row per frame and taxon, absences included."),
    samplingProtocol = "ROV flown about 0.5 m above the seafloor along two radial transects about 60 degrees apart, within 50 m of the deployment point; at least 35 frames per station extracted from the video and annotated by one observer.",
    samplingProtocolCode = "underwater_video", surveyEvidence = "deposited_matrix", responseType = if (alg) "detection" else "count", unitKind = "site",
    closure = "closed", closureNote = "frames are taken along the transects of one dive: spatial replicates of the station, not repeat views of the same seabed.",
    occasionKind = "spatial", taxonInclusion = "target",
    coordinatesCoarsened = list(value = FALSE, method = "dive positions as published (WGS84). No taxon identified to species is IUCN CR, EN or VU (GBIF IUCN record)."),
    geographicCoverage = "Collins Bay, Maxwell Bay, King George Island, South Shetland Islands, Antarctica", temporalCoverage = "2024-12-09/2024-12-31",
    covariateNote = "cluster_id: station. obs_depth_m, obs_substrate: depth of the frame and its dominant substrate (mud, pebble, cobble, boulders). __units: station, position, distance from the glacier front, depth range, camera, video effort, air temperature, wind speed and cloud cover of the dive.",
    notes = paste0("occasion is the frame number within the dive in the source's order. Dives have 20 to 94 frames. Station A4 has three dives at different depths and positions, kept as three units; at station C1 the ROV was redeployed within the dive. Frame area is not in the deposit. Each dive is a single pass and each frame shows a different patch of seabed, so detection probability here mostly reflects how patchily a taxon is spread within the dive, not how often an animal or seaweed in view is missed; neighbouring frames on a transect may be alike. ",
      if (alg) "Encrusting coralline algae were annotated by the authors but left out of the deposit." else "Colonial animals were counted as one unless physically separate. Many taxa are morphotypes at a higher rank; verbatimIdentification in __taxa has the source's label."),
    notShipped = list(event_detail = "wind direction, boat and glacier-distance category", other = if (alg) sprintf("animal counts: in %s", TABLE) else sprintf("seaweed presence: in %s", ALGAE)))
  ds <- write_table(long, T, dataset, taxa = taxa, units = units, script = "data/baeldejansen_2026_collinsbay_rov_count.R")
  stage_dict_row(T, description = paste0(title, ", with depth and substrate per frame."), url = "https://doi.org/10.15468/wqmzyd",
    reference = "Baelde Jansen, D. F. B., González-Aravena, M., Santa Cruz, F., Landaeta, M. F., Hinojosa Saez, A., & Cárdenas, C. A. (2026). Benthic biodiversity in Collins Bay (King George Island), Antarctica: evidence for small-scale community structuring. Scientific Reports, 16, 20204. https://doi.org/10.1038/s41598-026-49555-3",
    doi_paper = "10.1038/s41598-026-49555-3", doi_data = "10.15468/wqmzyd", original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
    notes = "Frames are spatial replicates within a dive.", source_via = "GBIF (IPT archive)")
  stage_tag_row(T, ds, taxon_group = if (alg) "Plants" else "Multiple", model_family = if (alg) "Community occupancy (spatial replicates)" else "Community abundance (N-mixture, spatial replicates)",
    sampling_protocol = "underwater_video", design = "Single-season (14 dives, 20-94 frames each)", realm = "Marine", country = "ATA", coordinates = "As published",
    notes = if (alg) "Below 30 units." else "Below 30 units. Mostly invertebrates, with a few fish.")
}
stopifnot(identical(range(nfr$N), c(20L, 94L)))
emit(TABLE, FALSE); emit(ALGAE, TRUE)
