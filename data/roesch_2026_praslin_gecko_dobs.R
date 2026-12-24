#!/usr/bin/env Rscript
# Tables: roesch_2026_praslin_gecko_dobs        (three Ailuronyx species; location names replaced by codes, E7)
#         roesch_2026_praslin_gecko_exact_dobs  (the two species that are not flagged; location names as published)
# Source: Zenodo doi:10.5281/zenodo.19885647 (published 2026-04-29; concept doi 10.5281/zenodo.19885646),
#         licence CC BY 4.0 as shown on the Zenodo record (metadata.license.id = cc-by-4.0, asserted from the
#         record JSON). One file, DDO_monitoring_dataset_&_code.zip.
#   Roesch, M. A., Kaiser-Bunbury, C. N., Harris, D. J., Rocha, S., Monthy, M., Constance, A., Jean-Baptiste, M.,
#   Fleischer-Dogley, F. & Bunbury, N. (2026). Dataset: Dependent double-observer surveys reduce abundance bias
#   and identify priority habitat for cryptic arboreal geckos. Zenodo.
# Paper:  Roesch et al. (2026). Dependent double-observer surveys reduce abundance bias and identify priority
#         habitat for cryptic arboreal geckos. Biodiversity and Conservation, doi:10.1007/s10531-026-03547-x
#         (not read: the publisher's page redirects scripted requests to a login). The design below is read from
#         the deposited data and from the authors' R scripts, which document it.
# Data:   Data/DDOP_transect_data.csv: 426 section-visits, one row each. date, session (1-3), island (Praslin),
#         location (three), survey_type (Dependent double-observer), protocol (Path), observer_1 (primary),
#         observer_2 (secondary), transect (T01P-T03P within location), direction, section (1-8), visit (1-3),
#         interval (Morning / Afternoon / Night), season (wet / dry), weather at the start and end of the section
#         (temp, hum, wind_mean, wind_max, cc = cloud cover, weather), rain_24h, rain_7d, time_start, effort
#         (hh:mm:ss), time_end, time (= time_end but for five rows), area (ha) and cdm_count (coco de mer palms;
#         the scripts derive cdm_density = cdm_count / area, "ind./ha") of the section.
#         Data/Praslin_DDOP_data.csv: 3,951 records, one per animal, with the same visit columns plus genus,
#         species, observation (Primary observer / Secondary observer) and distance (m; primary-observer
#         Ailuronyx records only). 2,292 Ailuronyx records of three species; 1,659 records of genus "Other",
#         species "Other", all by the primary observer, which the deposit does not define.
#         R/: nine scripts (NIMBLE model, checks, figures). Script_2 and Script_3 give the structure: site =
#         location x transect x section; abundance N[site, session, species]; each visit to a site yields
#         y1 = records by the primary observer and y2 = records by the secondary observer (animals the primary
#         missed), y[j, 1:2] ~ multinomial with cell probabilities p1 and (1 - p1) * delta; target_species =
#         seychellensis, tachyscopaeus, trachygaster.
#         59 sections: 24 surveyed in session 1 (December 2023), all 59 in sessions 2 (May-June 2024) and 3
#         (October-November 2024), three visits per session, one each in the morning, afternoon and night.
#
# Mapping (E9 declared stretch, dependent double-observer, multinomialType = dep_double_observer): unit =
#   section (<location code>_<transect>_<section>), cluster_id = transect (<location code>_<transect>), period =
#   session, occasion = visit x cell: (visit rank - 1) * 2 + cell, cell 1 = primary observer, cell 2 = secondary
#   observer (occasionKind = time, cell). The visit rank is chronological within section x session; the source's
#   visit number (obs_visit) differs from it in 7 of 142 section-sessions. y = number of records in the cell,
#   y_raw = "primary" / "secondary". A survey is a row of DDOP_transect_data.csv (surveyEvidence = sample_table;
#   every one of the 426 has records, 26 have no Ailuronyx). observer = the cell's observer; obs_observer_primary
#   and obs_observer_secondary on both rows. date, obs_time_of_day, obs_direction, obs_start_hour, obs_end_hour,
#   obs_effort_min and the weather columns per visit; unit_area_ha, unit_cdm_count per section; season and
#   dates per session in __periods.
#   E7: Ailuronyx trachygaster is IUCN CR (GBIF, asserted), endemic to the Seychelles. The deposit has no
#   coordinates, but its `location` names three forest sites of 20 to 80 ha, far finer than a 0.1 degree cell.
#   Following E7.3 / E7.4 as applied to buhl_2023_ndmt_grassbirds_count (locators without coordinates): the table
#   with all three species carries location codes (L1-L3, in order of first appearance) and no place name, and
#   the _exact sibling carries the two unflagged species with unit_location as published. Both use the same
#   unit ids.
#   Not shipped: the 1,659 "Other" records (undefined; primary observer only, so outside the double-observer
#   record); per-record distances (1,546, primary-observer records only) and record times, which have no
#   place in a cell count; `time` (= time_end in 421 of 426 rows); cdm_density (count / area); the R scripts.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SCRIPT <- "data/roesch_2026_praslin_gecko_dobs.R"
T_ALL <- "roesch_2026_praslin_gecko_dobs"; T_EXACT <- "roesch_2026_praslin_gecko_exact_dobs"
rec_f <- download_cached("https://zenodo.org/api/records/19885647", T_ALL, "zenodo_record.json")
rec <- fromJSON(rec_f)
stopifnot(identical(rec$metadata$license$id, "cc-by-4.0"), identical(rec$doi, "10.5281/zenodo.19885647"))
zip <- download_cached("https://zenodo.org/api/records/19885647/files/DDO_monitoring_dataset_%26_code.zip/content", T_ALL, "ddo.zip")
stopifnot(unname(tools::md5sum(zip)) == "a9a6726258355b28b8b512aa83157b3b")
ex <- file.path(dirname(zip), "unz"); if (!dir.exists(file.path(ex, "Data"))) unzip(zip, exdir = ex)
tr <- fread(file.path(ex, "Data", "DDOP_transect_data.csv"), na.strings = c("NA", ""))
x <- fread(file.path(ex, "Data", "Praslin_DDOP_data.csv"), na.strings = c("NA", ""))

VK <- c("location", "transect", "section", "session", "visit")                      # a section-visit
FULL <- c("date", "session", "island", "location", "survey_type", "protocol", "observer_1", "observer_2", "transect",
          "direction", "section", "visit", "interval", "season")                    # the authors' own join key
stopifnot(nrow(tr) == 426, !anyNA(tr), !anyDuplicated(tr[, ..VK]), all(tr$island == "Praslin"),
          all(tr$survey_type == "Dependent double-observer"), all(tr$protocol == "Path"),
          identical(unique(tr$location), c("Vallee de Mai", "Fond Ferdinand", "Fond Peper")),
          uniqueN(tr[, .(location, transect, section)]) == 59, uniqueN(tr[, .(location, transect)]) == 8,
          identical(tr[, uniqueN(paste(location, transect, section)), keyby = session]$V1, c(24L, 59L, 59L)),
          tr[, .N, by = .(location, transect, section, session)][, all(N == 3)],
          tr[, setequal(interval, c("Morning", "Afternoon", "Night")), by = .(location, transect, section, session)][, all(V1)],
          identical(tr[, unique(season), keyby = session]$V1, c("wet", "dry", "wet")),
          tr[, uniqueN(area) == 1 && uniqueN(cdm_count) == 1, by = .(location, transect, section)][, all(V1)],
          tr[, all(observer_1 != observer_2)], sum(tr$time == tr$time_end) == 421,
          setequal(tr$weather_start, c("Clear", "Overcast", "Rainy")), setequal(tr$rain_24h, c("yes", "no")))
stopifnot(nrow(x) == 3951, !anyNA(x[, ..FULL]), nrow(unique(x[, ..FULL])) == 426, nrow(fsetdiff(unique(x[, ..FULL]), tr[, ..FULL])) == 0,
          setequal(x$genus, c("Ailuronyx", "Other")), x[genus == "Other", .N == 1659 && all(species == "Other") && all(observation == "Primary observer")],
          setequal(x[genus == "Ailuronyx", species], c("seychellensis", "tachyscopaeus", "trachygaster")),
          setequal(x$observation, c("Primary observer", "Secondary observer")),
          x[genus == "Ailuronyx", .N, keyby = .(species, observation)]$N == c(111L, 49L, 1374L, 674L, 61L, 23L),
          x[!is.na(distance), .N == 1546 && all(genus == "Ailuronyx") && all(observation == "Primary observer")])

# visits in time order within section x session
tr[, d := as.Date(date, "%d.%m.%Y")]
tr[, start := as.POSIXct(paste(d, time_start), tz = "UTC")]
stopifnot(!anyNA(tr$start), !anyDuplicated(tr[, .(location, transect, section, session, start)]))
tr[, k := frank(start), by = .(location, transect, section, session)]
stopifnot(tr[, any(k != visit), by = .(location, transect, section, session)][, sum(V1)] == 7)
LOC <- c("Vallee de Mai" = "L1", "Fond Ferdinand" = "L2", "Fond Peper" = "L3")
tr[, `:=`(unit = paste(LOC[location], transect, section, sep = "_"), cluster_id = paste(LOC[location], transect, sep = "_"))]
hrs <- function(s) { p <- tstrsplit(s, ":"); round(as.integer(p[[1]]) + as.integer(p[[2]]) / 60 + as.integer(p[[3]]) / 3600, 4) }

sp <- c(AILSEY = "seychellensis", AILTAC = "tachyscopaeus", AILTRA = "trachygaster")
cnt <- x[genus == "Ailuronyx", .(n = .N), by = c(VK, "species", "observation")]
grid <- CJ(v = seq_len(nrow(tr)), taxon = names(sp), cell = 1:2)
grid <- cbind(grid, tr[grid$v, ..VK])
grid[, `:=`(species = sp[taxon], observation = c("Primary observer", "Secondary observer")[cell])]
grid <- merge(grid, cnt, by = c(VK, "species", "observation"), all.x = TRUE)
grid[is.na(n), n := 0L]
stopifnot(sum(grid$n) == 2292)
vis <- tr[, .(v = .I, unit, cluster_id, period = session, k, date = format(d), obs_visit = visit, obs_observer_primary = observer_1,
              obs_observer_secondary = observer_2, obs_time_of_day = tolower(interval), obs_direction = tolower(direction),
              obs_start_hour = hrs(time_start), obs_end_hour = hrs(time_end), obs_effort_min = round(hrs(effort) * 60, 2),
              obs_temp_start_c = temp_start, obs_temp_end_c = temp_end, obs_humidity_start_pct = hum_start, obs_humidity_end_pct = hum_end,
              obs_wind_mean_start = wind_mean_start, obs_wind_mean_end = wind_mean_end, obs_wind_max_start = wind_max_start,
              obs_wind_max_end = wind_max_end, obs_cloud_cover_start_pct = cc_start, obs_cloud_cover_end_pct = cc_end,
              obs_weather_start = tolower(weather_start), obs_weather_end = tolower(weather_end),
              obs_rain_24h = as.integer(rain_24h == "yes"), obs_rain_7d = as.integer(rain_7d == "yes"),
              unit_location = location, unit_location_code = unname(LOC[location]), unit_area_ha = area, unit_cdm_count = cdm_count)]
long <- merge(grid[, .(v, taxon, cell, y = n)], vis, by = "v")
long[, `:=`(occasion = (k - 1L) * 2L + cell, y_raw = c("primary", "secondary")[cell], obs_cell = cell,
            observer = ifelse(cell == 1L, obs_observer_primary, obs_observer_secondary))]
long[, c("v", "k", "cell") := NULL]
long <- order_eco(long)
stopifnot(nrow(long) == 426L * 3L * 2L, sum(long$y) == 2292L, long[y_raw == "secondary", sum(y)] == 746L,
          uniqueN(long$unit) == 59, uniqueN(long$cluster_id) == 8, all(long$occasion %in% 1:6), !anyNA(long),
          all(long$obs_effort_min > 13 & long$obs_effort_min < 34))

taxa <- make_taxa(names(sp), paste("Ailuronyx", sp),
                  vernacularName = c("Seychelles bronze gecko", "Dwarf bronze gecko", "Giant bronze gecko"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
print(taxa[, .(taxon, scientificName, gbifMatchType, taxon_iucnCategory)])
stopifnot(identical(taxa$taxon_iucnCategory, c("LC", "NT", "CR")))                  # trachygaster is the flagged taxon (E7 b)
periods <- tr[, .(season = season[1], first_date = format(min(d)), last_date = format(max(d)), n_sections = uniqueN(unit), n_section_visits = .N), keyby = .(period = session)]
print(periods)

build <- function(TABLE, exact) {
  l <- copy(long); tx <- copy(taxa)
  if (exact) { l <- l[taxon != "AILTRA"]; tx <- tx[taxon != "AILTRA"]; l[, unit_location_code := NULL] } else {
    l[, unit_location := NULL]; setnames(l, "unit_location_code", "unit_location") }
  l <- order_eco(l)
  other <- if (exact) T_ALL else T_EXACT
  where <- if (exact) "Vallee de Mai, Fond Ferdinand and Fond Peper, Praslin, Seychelles (no coordinates deposited)" else
    "Three palm forest sites on Praslin, Seychelles (no coordinates deposited; site names withheld, E7)"
  dataset <- list(
    title = sprintf("Dependent double-observer counts of %s on 59 path sections on Praslin, Seychelles, in three survey sessions, 2023-2024",
                    if (exact) "two bronze geckos (Ailuronyx seychellensis, A. tachyscopaeus)" else "three bronze geckos (Ailuronyx)"),
    creator = "Roesch, Markus A.; Kaiser-Bunbury, Christopher N.; Harris, D. James; Rocha, Sara; Monthy, Maria; Constance, Annabelle; Jean-Baptiste, Marc; Fleischer-Dogley, Frauke; Bunbury, Nancy",
    pubDate = "2026-04-29", doi = "10.5281/zenodo.19885647", sourceURL = "https://doi.org/10.5281/zenodo.19885647",
    citation = "Roesch, M. A., Kaiser-Bunbury, C. N., Harris, D. J., Rocha, S., Monthy, M., Constance, A., Jean-Baptiste, M., Fleischer-Dogley, F., & Bunbury, N. (2026). Dataset: Dependent double-observer surveys reduce abundance bias and identify priority habitat for cryptic arboreal geckos [Dataset]. Zenodo. https://doi.org/10.5281/zenodo.19885647",
    paperDOI = "10.1007/s10531-026-03547-x",
    intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
    abstract = "Dependent double-observer surveys of arboreal bronze geckos (Ailuronyx) along paths in three palm forest sites on Praslin, Seychelles. Eight transects were divided into 59 sections; each section was walked three times per session (morning, afternoon and night) in December 2023 (24 sections), May-June 2024 and October-November 2024 (all 59), a primary observer recording geckos and a secondary observer recording those the primary missed, with weather, effort, section area and the number of coco de mer palms. The authors fitted a multi-species abundance model with a multinomial double-observer observation model.",
    samplingProtocol = "Dependent double-observer path transects: on each visit to a section the primary observer records every gecko seen and the secondary observer records the geckos the primary missed; observers swap roles between sections; three visits per session, one in the morning, one in the afternoon and one at night.",
    samplingProtocolCode = "double_observer",
    responseType = "multinomial_cell", multinomialType = "dep_double_observer", unitKind = "site",
    closure = "closed", closureNote = "The authors' model holds abundance constant within a section x session (N[site, session, species]) across its three visits, which fall within one to four weeks; the two cells of a visit are simultaneous.",
    occasionKind = c("time", "cell"), periodKind = "session", taxonInclusion = "target",
    surveyEvidence = "sample_table",
    geographicCoverage = where, temporalCoverage = "2023-12/2024-11",
    coordinatesCoarsened = if (exact)
      list(value = FALSE, method = "No coordinates deposited. unit_location names the three forest sites as the source publishes them; the IUCN CR species (Ailuronyx trachygaster) is not in this table (E7.3).") else
      list(value = TRUE, rule = "taxon", method = sprintf("No coordinates deposited. The source's location names (three forest sites of 20 to 80 ha) are replaced by codes L1-L3 in unit, cluster_id and unit_location (E7.4), because Ailuronyx trachygaster is IUCN CR (GBIF) in its native range. The names are in %s, without that species.", T_EXACT)),
    notShipped = c(list(
      `"Other" records` = "1,659 records of genus 'Other', species 'Other', all by the primary observer; the deposit does not define them and the authors' model does not use them",
      `distance, record time` = "per-record distance to the animal (1,546 primary-observer Ailuronyx records) and time of each record; the table holds cell counts",
      `time` = "equal to time_end in 421 of 426 transect rows", `cdm_density` = "derived in the authors' scripts as cdm_count / area",
      `R scripts` = "the authors' NIMBLE model and its outputs"),
      if (exact) list(`Ailuronyx trachygaster` = sprintf("IUCN CR; its counts are in %s, which carries no location names", T_ALL)) else
        list(`location names` = sprintf("the three site names (E7.4); in %s", T_EXACT))),
    notes = paste0("occasion = (visit rank - 1) x 2 + cell: occasions 1-2 are the first visit of the session, 3-4 the second, 5-6 the third; the odd occasion is the primary observer's count (y_raw = primary) and the even one the secondary observer's count of animals the primary missed (y_raw = secondary). obs_cell gives the cell and obs_visit the source's visit number, which is not in time order in 7 of 142 section-sessions. ",
      "observer is the observer whose count the row holds. Session 1 covered 24 sections, sessions 2 and 3 all 59 (__periods). unit_cdm_count is the number of coco de mer palms in the section; wind units are not stated in the deposit. ",
      if (exact) sprintf("This is the _exact sibling of %s: the same surveys and unit ids, without Ailuronyx trachygaster and with the location names.", T_ALL) else
        sprintf("unit_location is a code; %s holds the two unflagged species with the location names (same unit ids).", T_EXACT)))
  ds <- write_table(l, TABLE, dataset, taxa = tx, periods = periods, script = SCRIPT)
  stage_dict_row(TABLE,
    description = sprintf("Dependent double-observer counts (primary and secondary observer cells) of %s on 59 path sections in three palm forest sites on Praslin, Seychelles, three visits per session in three sessions (December 2023 to November 2024), with weather, effort, section area and coco de mer counts%s.",
                          if (exact) "Ailuronyx seychellensis and A. tachyscopaeus" else "three Ailuronyx geckos",
                          if (exact) "; location names as published, the Critically Endangered A. trachygaster omitted" else "; location names replaced by codes"),
    url = "https://doi.org/10.5281/zenodo.19885647",
    reference = "Roesch, M. A., Kaiser-Bunbury, C. N., Harris, D. J., Rocha, S., Monthy, M., Constance, A., Jean-Baptiste, M., Fleischer-Dogley, F., & Bunbury, N. (2026). Dependent double-observer surveys reduce abundance bias and identify priority habitat for cryptic arboreal geckos. Biodiversity and Conservation.",
    doi_paper = "10.1007/s10531-026-03547-x", doi_data = "10.5281/zenodo.19885647",
    original_license = "CC BY 4.0", derived_license = "CC-BY-4.0",
    notes = sprintf("Declared stretch (E9): occasion = visit x observer cell, multinomialType = dep_double_observer. E7: A. trachygaster is IUCN CR and the deposit names sites of 20-80 ha, so this deposit ships as a coded table and an _exact sibling (%s). Paper not read; design from the authors' scripts. Fetched as the Zenodo zip.", other),
    source_via = "Zenodo")
  stage_tag_row(TABLE, ds, taxon_group = "Reptiles", model_family = "Multinomial N-mixture (dependent double-observer)",
    sampling_protocol = "double_observer", design = "Multi-session (three sessions x three visits x two observer cells)", realm = "Terrestrial", country = "SYC",
    coordinates = if (exact) "None in source (location names as published)" else "None in source (location names replaced by codes; A. trachygaster CR)",
    notes = sprintf("Declared stretch: occasion = visit x observer cell. Sibling: %s.", other), status = "tagged")
  invisible(ds)
}
build(T_ALL, exact = FALSE)
build(T_EXACT, exact = TRUE)
