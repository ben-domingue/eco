#!/usr/bin/env Rscript
# Tables: jayanth_2025_andaman_birds_count (all 54 species, coordinates coarsened)
#         jayanth_2025_andaman_birds_exact_count (without the three IUCN VU species, coordinates as published)
# Source: Zenodo, doi:10.5281/zenodo.14762448, published 2025-01-29, licence as shown on the record: CC BY-NC 4.0
#         (record JSON, `license.id` cc-by-nc-4.0). The NC clause propagates to derived_license.
#   Jayanth, A., Patel, Z., Mubeen, M., M, K. & Naniwadekar, R. Data from: Deciduous forests hold conservation value for
#   birds within South Andaman Island, India.
# Paper:  same authors and title, Ecological Applications 35 (2025), doi:10.1002/eap.70014. Abstract read (Europe PMC),
#         full text not opened; the design is from the deposit's ReadMe.
# Data:   Andaman_birds.csv: 9,921 rows, one per detection (a bird or group, seen or heard) on a line-transect walk: site,
#           transect, date, year (Y1 Mar-May 2022, Y2 Dec 2022-May 2023), replicate within the year, start and end time,
#           observers, weather, length (500 m throughout), detection time, species code, cluster_size, seen, heard,
#           session (AM/PM), effort_rep (walks of the transect over the study). 269 walks of 27 transects: 7 per
#           transect in Y1, 8 more at 10 of them in Y2.
#         species_list.csv (54 codes and names), transects_veg.csv (habitat per transect), data_hmsc.csv (269 walks x 33
#           species: "total number of detections"; UTM centroid of each transect), traits_all.csv, birdtraits_hmsc.csv
#           (AVONET / EltonTraits), all_birds.nex, bird_P.nex (birdtree.org), two R scripts.
# Mapping: unit = transect, cluster_id = the source's two-letter site code, taxon = species code, period = project year
#   (1 = Y1, 2 = Y2), occasion = replicate within the year, y = number of detections of the species on the walk. That is
#   the authors' own response: y rebuilt from the records equals every cell of data_hmsc.csv (asserted), whose rep8-rep15
#   are Y2's replicates 1-8. obs_n_individuals = sum of cluster_size, which the source records only "if visible" (a heard
#   detection is entered as 1); empty for the three walk x species with a group entered as "FLOCK".
#   Survey set: a walk is a (transect, year, replicate) with at least one record; every transect has all its replicates
#   (7, or 7 + 8 = effort_rep, asserted) and data_hmsc.csv lists the same 269, so no walk is missing: row_presence.
#   Zeros: every species recorded in the study was looked for on every walk (flying birds and nocturnal species excluded
#   by protocol).
#   Coordinates: transect centroids, "UTM format" (zone not stated; zone 46N, EPSG:32646, puts them on South Andaman).
#   Andaman Woodpecker, Andaman Serpent-Eagle and Long-tailed Parakeet are IUCN VU, so the whole table is coarsened to
#   the 10 km cell centre and the _exact sibling leaves those three out (E7 scope 1 and 3).
# Not shipped: trait tables and phylogenies (third-party), the time of each detection.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "jayanth_2025_andaman_birds_count"; EXACT <- "jayanth_2025_andaman_birds_exact_count"
get <- function(f) fread(download_cached(paste0("https://zenodo.org/api/records/14762448/files/", f, "/content"), TABLE, filename = f))
b <- get("Andaman_birds.csv"); sp <- get("species_list.csv"); veg <- get("transects_veg.csv"); h <- get("data_hmsc.csv")

stopifnot(nrow(b) == 9921L, nrow(sp) == 54L, setequal(b$sp_id, sp$sp_id), nrow(veg) == 27L, setequal(b$transect, veg$transect),
          all(b$length == 500L), all(b$seen + b$heard >= 1L), sum(b$cluster_size == "FLOCK") == 3L)
walks <- unique(b[, .(site, transect, date, year, replicate, start_time, end_time, observers, weather, session, effort_rep)])
stopifnot(nrow(walks) == 269L, !anyDuplicated(walks[, .(transect, year, replicate)]))
wn <- walks[, .(n = .N, mx = max(replicate)), by = .(transect, year)]
stopifnot(wn[year == "Y1", all(n == 7L & mx == 7L) && .N == 27L], wn[year == "Y2", all(n == 8L & mx == 8L) && .N == 10L],
          walks[, .N == effort_rep[1], by = transect][, all(V1)])
walks[, iso := as.IDate(date, format = "%d-%b-%y")]
setorder(walks, transect, year, replicate)
stopifnot(!anyNA(walks$iso), walks[, all(diff(iso) >= 0), by = .(transect, year)]$V1,
          walks[year == "Y1", range(iso)] == as.IDate(c("2022-03-11", "2022-05-16")),
          walks[year == "Y2", range(iso)] == as.IDate(c("2022-12-23", "2023-05-02")))
mins <- function(x) { p <- tstrsplit(x, ":", type.convert = as.integer); p[[1]] * 60L + p[[2]] }
walks[, dur := mins(end_time) - mins(start_time)]
# one walk (MH05, 2022-04-13) has an end time before its start (15:38-14:27, detections to 16:20): duration left empty
stopifnot(sum(walks$dur <= 0L) == 1L, walks[dur <= 0L, transect == "MH05" & date == "13-Apr-22"])
walks[dur <= 0L, dur := NA_integer_]
walks[weather %in% c("", "-"), weather := NA]

b[, size := suppressWarnings(as.integer(cluster_size))]
cnt <- b[, .(y = .N, obs_n_individuals = sum(size), obs_n_seen = sum(seen), obs_n_heard = sum(heard)), by = .(transect, year, replicate, sp_id)]
long <- CJ(k = seq_len(nrow(walks)), sp_id = sp$sp_id)
long <- cbind(walks[long$k], sp_id = long$sp_id)
long <- merge(long, cnt, by = c("transect", "year", "replicate", "sp_id"), all.x = TRUE)
long[is.na(y), `:=`(y = 0L, obs_n_individuals = 0L, obs_n_seen = 0L, obs_n_heard = 0L)]
stopifnot(nrow(long) == 269L * 54L, sum(long$y) == 9921L, sum(is.na(long$obs_n_individuals)) == 3L)

# y equals the authors' own count matrix
m <- melt(h[, c(2L, 3L, 4:36), with = FALSE], id.vars = c("transect", "rep"), variable.name = "sp_tree", value.name = "n", variable.factor = FALSE)
m <- merge(m, sp[, .(sp_id, sp_tree)], by = "sp_tree")
long[, rep := paste0("rep", fifelse(year == "Y1", replicate, replicate + 7L))]
z <- merge(m, long[, .(transect, rep, sp_id, y)], by = c("transect", "rep", "sp_id"))
stopifnot(nrow(h) == 269L, nrow(m) == 269L * 33L, nrow(z) == nrow(m), all(z$n == z$y))

xy <- unique(h[, .(transect, long, lat)])
stopifnot(nrow(xy) == 27L)
u <- merge(veg, xy, by = "transect")
units <- u[, .(unit = transect, unit_x = long, unit_y = lat, unit_habitat = habitat, unit_tree_density_ha = density_ha, unit_basal_area_m2_ha = BA_per_ha,
               unit_n_large_trees = large_trees, unit_cut_logs = cut_logs, unit_cut_poles = cut_poles, unit_cut_adults = cut_adults,
               unit_prop_cane = prop_cane, unit_prop_bamboo_runners = prop_RB, unit_prop_bamboo_stands = prop_SB, unit_canopy_cover = avg_canopy,
               unit_prop_deciduous = prop_D, unit_dist_village_m = dist_village_m)]
core <- merge(long[, .(unit = transect, taxon = sp_id, y, period = fifelse(year == "Y1", 1L, 2L), occasion = replicate, date = format(iso),
                       observer = observers, cluster_id = site, obs_duration_min = dur, obs_start_time = start_time, obs_session = session,
                       obs_weather = weather, obs_n_individuals, obs_n_seen, obs_n_heard)], units, by = "unit")

# taxa: the source's latest names; three GBIF does not hold under that spelling take the same species' older combination
look <- sp$sp_latest
look[sp$sp_id == "ANBU"] <- "Pycnonotus fuscoflavescens"
look[sp$sp_id == "OBSU"] <- "Cinnyris jugularis"
rem <- rep(NA_character_, nrow(sp))
rem[sp$sp_id == "ANBU"] <- "GBIF key is that of Pycnonotus fuscoflavescens, the same species in its older genus."
rem[sp$sp_id == "OBSU"] <- "The backbone has no strict match for Cinnyris ornatus (split from C. jugularis); the key is that of Cinnyris jugularis."
taxa <- make_taxa(sp$sp_id, sp$sp_latest, vernacularName = sp$common_name, lookupName = look, taxonRemarks = rem)
iu <- iucn_category(taxa$taxonID, taxa$scientificName)
# assessed under another genus or as a synonym, which iucn_category() refuses; read from the same GBIF endpoint 2026-12-23
by_hand <- c(ABFL = "LC", ALPA = "LC", LTPA = "VU")
stopifnot(setequal(taxa$taxon[is.na(iu)], names(by_hand)))
iu[match(names(by_hand), taxa$taxon)] <- by_hand
taxa[, taxon_iucnCategory := iu]
flagged <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU"), taxon]
stopifnot(setequal(flagged, c("ANWO", "ASEA", "LTPA")))

periods <- data.table(period = 1:2, source_year = c("Y1", "Y2"), start_date = c("2022-03-11", "2022-12-23"), end_date = c("2022-05-16", "2023-05-02"),
                      n_transects = c(27L, 10L), n_walks_per_transect = c(7L, 8L))
snap <- function(v) floor(v / 10000) * 10000 + 5000
coarse <- copy(core)
coarse[, `:=`(unit_x = snap(unit_x), unit_y = snap(unit_y), unit_coordinateUncertaintyInMeters = 7071L)]
exact <- core[!taxon %in% flagged]
stopifnot(exact[, sum(y), by = taxon][, all(V1 > 0L)])

CIT <- "Jayanth, A., Patel, Z., Mubeen, M., M, K., & Naniwadekar, R. (2025). Data from: Deciduous forests hold conservation value for birds within South Andaman Island, India [Data set]. Zenodo. https://doi.org/10.5281/zenodo.14762448"
REF <- "Jayanth, A., Patel, Z., Mubeen, M., M, K., & Naniwadekar, R. (2025). Deciduous forests hold conservation value for birds within South Andaman Island, India. Ecological Applications, 35. https://doi.org/10.1002/eap.70014"
meta <- function(ns, cc, extra) list(
  title = sprintf("Repeated line-transect counts of %d forest bird species on 27 transects in evergreen and deciduous forest, South Andaman Island, India, 2022-2023", ns),
  creator = "Jayanth, Arpitha; Patel, Zankhna; Mubeen, Mohammed; M, Karthikayan; Naniwadekar, Rohit",
  pubDate = "2025", doi = "10.5281/zenodo.14762448", sourceURL = "https://doi.org/10.5281/zenodo.14762448", citation = CIT, paperDOI = "10.1002/eap.70014",
  intellectualRights = list(spdx = "CC-BY-NC-4.0", url = "https://creativecommons.org/licenses/by-nc/4.0/"),
  abstract = "Twenty-seven 500 m transects in evergreen and deciduous forest on South Andaman Island were walked seven times in March-May 2022, and ten of them eight more times between December 2022 and May 2023. Every bird seen or heard was recorded, except flying birds and nocturnal species. One row per walk and species with the number of detections, and habitat measured on each transect.",
  samplingProtocol = "Line-transect walks of 500 m in the morning or afternoon by one to three observers; species, group size (if visible), time, and whether seen or heard noted for every detection. Flying birds and nocturnal species (owls and nightjars) excluded.",
  samplingProtocolCode = "line_transect", surveyEvidence = "row_presence", effortColumn = "obs_duration_min",
  responseType = "count", unitKind = "site", periodKind = "year_or_season", closure = "closed",
  closureNote = "seven or eight walks within one season (March-May 2022; December 2022-May 2023); the source gives no statement on closure.",
  occasionKind = "time", taxonInclusion = "recorded", crs = "EPSG:32646", coordinatesCoarsened = cc,
  geographicCoverage = "South Andaman Island, Andaman and Nicobar Islands, India", temporalCoverage = "2022-03/2023-05",
  covariateNote = "cluster_id: the source's two-letter code for the site within the island. unit_ habitat values are the source's transect measurements (transects_veg.csv): unit_habitat is the authors' clustering of the vegetation variables; unit_cut_adults cut logs of DBH >= 30 cm, unit_cut_poles of 10-30 cm, in a 20 m belt; unit_prop_* proportions of point-centred-quarter points (or, for unit_prop_deciduous, of measured trees). observer: the source's team codes. obs_n_individuals: sum of group sizes, a heard detection counted as 1; empty where a group was entered as FLOCK. obs_n_seen, obs_n_heard: detections by cue.",
  notes = paste0("y is the number of detections (birds or groups), the authors' own response; it equals their data_hmsc.csv for the 33 species in it. ", extra,
                 " The UTM zone is not stated in the source; zone 46N is inferred from the island's position. One walk (MH05, 2022-04-13) has an end time before its start time in the source, so its obs_duration_min is empty. Fewer than 30 units."),
  notShipped = list(traits = "traits_all.csv and birdtraits_hmsc.csv (AVONET and EltonTraits values)", phylogeny = "all_birds.nex and bird_P.nex (birdtree.org)",
                    detection_time = "sp_time, the clock time of each detection"))
ship <- function(d, name, ns, cc, extra, coords, tagnote) {
  tx <- taxa[taxon %in% d$taxon]
  uc <- unique(d[, c("unit", grep("^unit_", names(d), value = TRUE)), with = FALSE])
  stopifnot(nrow(uc) == 27L, uniqueN(d$taxon) == ns)
  ds <- write_table(d, name, meta(ns, cc, extra), taxa = tx, periods = periods, script = "data/jayanth_2025_andaman_birds_count.R")
  stage_dict_row(name,
    description = sprintf("Repeated line-transect counts of %d forest bird species on 27 transects of 500 m on South Andaman Island, India: seven walks each in March-May 2022 and eight more at ten transects in December 2022-May 2023, with transect habitat.", ns),
    url = "https://doi.org/10.5281/zenodo.14762448", reference = REF, doi_paper = "10.1002/eap.70014", doi_data = "10.5281/zenodo.14762448",
    original_license = "CC BY-NC 4.0", derived_license = "CC BY-NC 4.0", notes = tagnote, source_via = "Zenodo")
  stage_tag_row(name, ds, taxon_group = "Birds", model_family = "Community abundance (N-mixture)", sampling_protocol = "line_transect",
    design = "Multi-season (2 seasons, 7 and 8 walks; 27 and 10 transects)", realm = "Terrestrial", country = "IND", coordinates = coords, notes = tagnote)
}
ship(coarse, TABLE, 54L,
     list(value = TRUE, rule = "taxon", method = "Transect centroids (UTM 46N) snapped to the centre of their 10 km grid cell, uncertainty 7,071 m, because Dryocopus hodgei, Spilornis elgini and Psittacula longicauda are IUCN VU. The sibling jayanth_2025_andaman_birds_exact_count omits these three and keeps the published coordinates."),
     "The same surveys without the three flagged species, at the published coordinates, are jayanth_2025_andaman_birds_exact_count.",
     "Coarsened (10 km cell centre, UTM 46N)", "Whole community, coordinates coarsened for three IUCN VU species; _exact sibling without them. Non-commercial licence.")
ship(exact, EXACT, 51L,
     list(value = FALSE, method = "Transect centroids as published. The three IUCN VU species (Dryocopus hodgei, Spilornis elgini, Psittacula longicauda) are omitted; they are in jayanth_2025_andaman_birds_count with coarsened coordinates."),
     "Omits Andaman Woodpecker, Andaman Serpent-Eagle and Long-tailed Parakeet (IUCN VU), which are in jayanth_2025_andaman_birds_count.",
     "As published (UTM 46N)", "Sibling of jayanth_2025_andaman_birds_count without three IUCN VU species, published coordinates. Non-commercial licence.")
