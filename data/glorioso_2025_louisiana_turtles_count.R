#!/usr/bin/env Rscript
# Table:  glorioso_2025_louisiana_turtles_count
# Source: USGS ScienceBase, doi:10.5066/P9EQTSTQ (item 63d28aadd34e06fef1500c7d), CC0 1.0 as stated in the item's rights field.
#         Glorioso, B. M. & Waddle, J. H. (2025). No paper is named in the deposit.
# Data:   Hoop Net Data.csv: 405 net sets (set and retrieval date, water body, parish, net number, net type, bait, comments,
#           personnel), 25 to 29 nets at each of 16 water bodies, every net out for three nights.
#         Turtle Captures Data.csv: 328 captures (water body, date, species code, net number, id, recapture, sex, measures).
#         Water Data.csv: 64 rows, one per water body on the set day and each of the three check days.
#         Sternotherus carinatus Metadata.xml: codes and methods ("Trapping sessions consisted of three days of effort",
#           "Hoop net bait was replaced daily"; only Sternotherus carinatus and Macrochelys temminckii were marked).
#         Facts asserted below: net number is unique within a water body; every capture falls on a check day of a listed net;
#           the comments say three nets at one site were found stolen at the second check, and one net at another site was
#           missing from the first check on and found floating with a hole on the last day.
# Mapping (community counts, repeated trapping nights; responseType count, unitKind site):
#   unit = one net set (<water body code>_N<net number>), cluster_id = water body, occasion = daily check 1-3 (date), taxon =
#   the source's species code, y = turtles of the species in the net at the check. Water bodies were trapped once each, so
#   there is no period. obs_n_recaptured = how many of y were already marked (the two marked species; 0 for the others is
#   not known, so it is NA there). Water measures are per water body and day (obs_water_*, obs_air_temp_c).
#   surveyEvidence = effort_table: the net log. Checks lost to theft have no rows: 6 (three nets, checks 2 and 3) and 3 (one
#   net, all checks). That net has no rows and is kept in __units.
#   E7: Macrochelys temminckii is IUCN EN and native, and the deposit locates captures by water body name only (no
#   coordinates). As in roesch_2026_praslin_gecko_dobs, the names are replaced by codes (S01-S16, in order of trapping);
#   the parish is kept. With no coordinates to protect, there is no _exact sibling.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "glorioso_2025_louisiana_turtles_count"; DOI <- "10.5066/P9EQTSTQ"
ITEM <- "https://www.sciencebase.gov/catalog/item/63d28aadd34e06fef1500c7d"
meta <- fromJSON(download_cached(paste0(ITEM, "?format=json"), TABLE, "meta.json"))
stopifnot(grepl("Creative Commons Zero v1.0 Universal (CC0-1.0)", meta$rights, fixed = TRUE), nrow(meta$files) == 4L)
get_csv <- function(f) {
  u <- meta$files; u <- (if ("downloadUri" %in% names(u)) u$downloadUri else u$url)[u$name == f]
  x <- fread(download_cached(u, TABLE, f), encoding = "UTF-8", na.strings = NULL); setnames(x, sub("^\ufeff", "", names(x))); x }
n <- get_csv("Hoop Net Data.csv"); k <- get_csv("Turtle Captures Data.csv"); w <- get_csv("Water Data.csv")
dt <- function(x) as.IDate(x, "%m/%d/%Y"); nul <- function(x) { x[toupper(trimws(x)) %in% c("NULL", "")] <- NA; x }
stopifnot(nrow(n) == 405L, nrow(k) == 328L, nrow(w) == 64L)
n <- n[, .(site = Location, unit_parish = Parish, net = `Net Number`, unit_net_type = `Net Size`, unit_bait = `Bait Type`,
           unit_net_comment = nul(Comments), set = dt(`Date Set`), ret = dt(`Date Retrieved`))]
stopifnot(all(n$ret - n$set == 3L), !anyDuplicated(n[, .(site, net)]), uniqueN(n$site) == 16L, all(n[, uniqueN(set), by = site]$V1 == 1L),
          setequal(n$unit_net_type, c("Catfish Net", "Drasry", "3 ft. Fiberglass")), setequal(n$unit_bait, c("Sardines in Soybean Oil", "Shad")))
codes <- unique(n[order(set), .(site)])[, cluster_id := sprintf("S%02d", .I)]
n[codes, on = "site", cluster_id := i.cluster_id]
n[, unit := sprintf("%s_N%d", cluster_id, net)]
stolen <- n[grepl("^During the second check the net was discovered stolen, it was not replaced", unit_net_comment), unit]
gone <- n[grepl("^During the first check the trap was discovered missing, it was not replaced, it was found the last day floating", unit_net_comment), unit]
stopifnot(length(stolen) == 3L, uniqueN(substr(stolen, 1, 3)) == 1L, length(gone) == 1L)
sv <- n[, .(occasion = 1:3, day = set + 1:3), by = .(unit, site)]
sv <- sv[!(unit %in% gone) & !(unit %in% stolen & occasion > 1L)]
stopifnot(nrow(sv) == 405L * 3L - 9L)
# captures
k <- k[, .(site = Site, day = dt(Date), taxon = Species, net = `Trap Number`, recap = nul(Recap), id = nul(ID))]
k[n, on = .(site, net), unit := i.unit]
SP <- c(SCAR = "Sternotherus carinatus", SODO = "Sternotherus odoratus", TSCR = "Trachemys scripta", MTEM = "Macrochelys temminckii",
        PCON = "Pseudemys concinna", GSAB = "Graptemys sabinensis", KSUB = "Kinosternon subrubrum", ASPI = "Apalone spinifera")
MARKED <- c("SCAR", "MTEM")
stopifnot(!anyNA(k$unit), nrow(fsetdiff(unique(k[, .(unit, day)]), sv[, .(unit, day)])) == 0L, setequal(k$taxon, names(SP)),
          all(is.na(k$recap) == !k$taxon %in% MARKED), sum(k$recap == "Y", na.rm = TRUE) == 7L, all(k[recap == "Y"]$taxon == "SCAR"))
long <- sv[, .(taxon = names(SP)), by = .(unit, site, occasion, day)]
long[k[, .(n = .N, r = sum(recap == "Y")), by = .(unit, day, taxon)], on = .(unit, day, taxon), `:=`(y = i.n, r = i.r)]
long[is.na(y), y := 0L]
long[, obs_n_recaptured := fifelse(taxon %in% MARKED, fcoalesce(as.integer(r), 0L), NA_integer_)]
stopifnot(sum(long$y) == 328L, nrow(long) == 1206L * 8L, sum(long$obs_n_recaptured, na.rm = TRUE) == 7L)
# water measures: two water bodies are spelled differently in the water file
w[Site == "Wauksha Bayou", Site := "Bayou Wauksha"]; w[grepl("^Tangip", Site), Site := "Tangipahoa River"]
num <- function(x) as.numeric(nul(as.character(x)))
w <- w[, .(site = Site, day = dt(Date), obs_air_temp_c = num(`Air Temperature`), obs_water_temp_c = num(`Water Temperature`),
           obs_water_salinity_ppt = num(Salinity), obs_water_ph = num(pH), obs_water_turbidity_ntu = nul(as.character(Turbidity)))]
stopifnot(setequal(w$site, n$site), !anyDuplicated(w[, .(site, day)]), nrow(fsetdiff(unique(sv[, .(site, day)]), w[, .(site, day)])) == 0L)
long <- merge(long, w, by = c("site", "day"))
UC <- c("unit_parish", "unit_net_type", "unit_bait", "unit_net_comment")
long <- merge(long, n[, c("unit", "cluster_id", UC), with = FALSE], by = "unit")
long[, date := format(day)][, c("site", "day", "r") := NULL]
long <- order_eco(long)
stopifnot(nrow(long) == 9648L, uniqueN(long$unit) == 404L, !any(sapply(codes$site, function(s) any(grepl(s, unlist(long), fixed = TRUE)))))
units <- n[order(unit), c("unit", UC), with = FALSE]
stopifnot(nrow(units) == 405L, identical(setdiff(units$unit, long$unit), gone))
taxa <- make_taxa(names(SP), unname(SP))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
fl <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU")]
stopifnot(identical(fl$taxon, "MTEM"))
stopifnot(uniqueN(n$unit_parish) == 12L)
dataset <- list(
  title = "Hoop-net counts of eight turtle species in 404 net sets at 16 water bodies over three nights, Louisiana, 2020-2022",
  creator = "Glorioso, Brad M.; Waddle, J. Hardin", pubDate = "2025-12-18", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Glorioso, B. M., & Waddle, J. H. (2025). Data from a Louisiana trapping effort targeting Razor-backed Musk Turtles (Sternotherus carinatus) from 2020 to 2022 [Data set]. U.S. Geological Survey. https://doi.org/10.5066/P9EQTSTQ",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Baited hoop nets set for three consecutive nights at each of 16 water bodies across Louisiana, September 2020 to June 2022, targeting razor-backed musk turtles. One row per net, daily check and species, for the eight turtle species caught, with net type, bait and daily water measures.",
  samplingProtocol = "Baited hoop nets of three types (3 ft and 1.5 ft fibreglass hoops, 30 cm spring cage), 25 to 29 per water body, set the day before and checked on three consecutive days with fresh bait each day; every turtle caught is identified, measured and released, and two species are marked by shell notches.",
  samplingProtocolCode = "live_trap", responseType = "count", unitKind = "site", closure = "closed",
  closureNote = "the three checks are on consecutive days. Turtles were released after measuring and may be caught again: seven razor-backed musk turtle captures are known recaptures (obs_n_recaptured), and recaptures of unmarked species cannot be told.",
  occasionKind = "time", surveyEvidence = "effort_table",
  surveyEvidenceNote = "The net log lists every net set, with set and retrieval dates three days apart; a survey is a daily check of a net that was in place. The log's comments remove nine checks: three nets stolen by the second check (checks 2 and 3) and one net missing from the first check on (all three; it has no rows and is in __units).",
  taxonInclusion = "recorded", temporalCoverage = "2020-09-16/2022-06-30",
  geographicCoverage = "Louisiana, USA: 16 rivers, bayous and lakes in 12 parishes; 29.65 to 31.54 N, 89.49 to 93.82 W; no net coordinates in the deposit, water bodies given as codes",
  covariateNote = "unit_net_type: Catfish Net (1.5 ft hoops), Drasry (30 cm spring cage), 3 ft. Fiberglass. unit_net_comment: the log's comment (sardine can empty, net out of the water, hole repaired). obs_air_temp_c, obs_water_temp_c, obs_water_salinity_ppt, obs_water_ph, obs_water_turbidity_ntu: one measurement per water body and day; turbidity is text because low values are recorded as ranges (<5). obs_n_recaptured: captures already marked, empty for the six species that were not marked.",
  notes = "Water bodies are coded S01 to S16 in order of trapping because the alligator snapping turtle (Macrochelys temminckii, IUCN EN) is in the table; the names are at the source. Each water body was trapped once, in different months and years. Four extra nets at S09 tested shad as bait, which replaced sardines afterwards. A small razor-backed musk turtle that escaped from one net at S10 at the third check is not in the capture file and not counted.",
  notShipped = list(water_body_names = "Location / Site: named water bodies, replaced by codes for the flagged species",
    capture_records = "individual ids, sex, gravidity, shell measures, mass, leeches and tags of the 328 captures; 209 marked individuals in 15 water bodies gave seven recaptures, too few for a capture-recapture table",
    personnel = "names of the people on each net set", water_on_set_day = "water measures on the day the nets were set (no check that day)"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, units = units, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE, description = "Counts of eight turtle species per net and daily check in 404 baited hoop-net sets at 16 Louisiana water bodies, 2020-2022, with net type, bait and water measures.",
  url = paste0("https://doi.org/", DOI), reference = dataset$citation, doi_data = DOI, original_license = "CC0 1.0 (USGS)", derived_license = "CC0 1.0",
  notes = "Net log gives the survey set; water body names coded for Macrochelys temminckii (EN); individual capture records not shipped.", source_via = "USGS ScienceBase")
stage_tag_row(TABLE, ds, taxon_group = "Reptiles", model_family = "Community abundance (N-mixture)", sampling_protocol = "live_trap",
  design = "Single-season (404 net sets at 16 water bodies x 3 nights; each water body trapped once)", realm = "Freshwater", country = "USA", coordinates = "None in source",
  notes = "Water bodies coded, parish kept.", status = "tagged")
