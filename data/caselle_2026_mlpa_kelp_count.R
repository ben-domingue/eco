#!/usr/bin/env Rscript
# Tables: caselle_2026_mlpa_kelp_fish_count (coarsened) and caselle_2026_mlpa_kelp_fish_exact_count
#         (E7.3 sibling without the flagged taxa); caselle_2026_mlpa_kelp_swath_count (coarsened) and
#         caselle_2026_mlpa_kelp_swath_exact_count. One script, one deposit, two protocols (fish
#         transects and benthic swaths) x the E7.3 pair.
# Source: DataONE / California Ocean Protection Council member node (urn:node:CA_OPC),
#         "Monitoring and Evaluation of Kelp Forest Ecosystems in the MLPA Marine Protected Area
#         Network", doi:10.25494/P6/MLPA_kelpforest.16 (EML pubDate 2026-12-01, uploaded 2026-12-04;
#         the newest version that resolves on 2026-12-19: .13 (2026-11-29) -> .14 -> urn:uuid:d2f5ca21
#         -> .15 -> .16, each obsoleting the last; the PIs named .13, the first with the 2025 season
#         and the explicit zero rows; .14-.16 change only the EML file names and URLs).
#         Living dataset; landing page https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.12.
#         Creators: Caselle (UCSB), Carr (UCSC), Craig (Cal Poly Humboldt), Pondella (VRG, Occidental),
#         Malone (UCSC), Parsons-Field (UCSB), Seeto (UCSB), Williams (VRG).
#         Licence as shown in the EML intellectualRights: "This information is released under the
#         Creative Commons license - Attribution - CC BY (https://creativecommons.org/licenses/by/4.0/)"
#         followed by data-use requests (cite; coordinate to avoid duplicate publication; contact the
#         authors with questions; consider collaboration or co-authorship). The abstract asks users to
#         contact the dataset authors to minimise duplicative efforts, which the 2026-11-06 intake
#         ruling treats as unclear terms; held until the authors replied.
# PERMISSION: D. Malone, for the PIs M. Carr and J. Caselle, email to B. Domingue, 2026-11-26: eco may
#         redistribute these data provided this statement ships with them, verbatim (it is in
#         __dataset.json intellectualRights.note and notes, and in the dictionary notes):
#         "We strongly encourage collaboration with the scientists who collect and manage these data
#         and co-authorship when appropriate, and request that data users contact the dataset authors
#         to minimize duplicative efforts. The Data users should realize that these data are likely
#         being actively used by others for ongoing research and that coordination may be necessary to
#         prevent duplicate publication. Contact info and more details available here:
#         https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.12"
#         Their preferred citation (used as `citation`): Caselle, Carr, Craig, Pondella, Malone,
#         Parsons-Field, Seeto & Williams 2026, doi:10.25494/P6/MLPA_kelpforest.13. Malone also said:
#         sites are georeferenced with one waypoint per site; transects are placed at random along
#         isobaths in 3-4 depth zones per site, afresh each year.
# Paper:  none; the methods document deposited with the data (MLPA_kelpforest_methods.16.pdf) and the
#         EML attribute definitions are the protocol.
# Data:   (EML numberOfRecords asserted for each file)
#   MLPA_kelpforest_fish.16.csv (2.17 GB, 15,232,771 rows): one row per transect x level x classcode
#     (x total length x sex where fish were seen): campus (UCSB, UCSC, CPH = Cal Poly Humboldt, VRG),
#     method (SBTL_FISH_PISCO / CRANE / CPH / VRG), survey_year (the designated season; a few surveys
#     finish early the next calendar year), year / month / day, site, zone (INNER, INMID, MID, OUTMID,
#     OUTER, DEEP, and 'OUTER MIDDLE' on 1,876 rows, not in the EML code list), level (BOT bottom, MID
#     midwater, CAN canopy, CNMD canopy-midwater where an inner transect is too shallow for both),
#     transect (1-8, or '1 E', '2 N', ...), observer (diver name), depth, vis (m), temp, surge
#     (LIGHT / MODERATE / HIGH), pctcnpy (kelp in the transect volume, class 0-3, PISCO only),
#     site_name_old, classcode, count, fish_tl / min_tl / max_tl (cm), sex (FEMALE, MALE,
#     TRANSITIONAL, JUVENILE, NA), notes, row_biomass_kgt (from length-weight equations).
#     From version .13 every transect has a count row (0 when not seen) for every classcode of the
#     union of the programmes' fish lists; the taxon table's LOOKED<year> columns say which of those
#     each programme looked for that year (asserted: every positive count is on a looked-for code,
#     every looked-for code has a row on every transect, and the 3,266,004 rows of codes not looked
#     for are all 0).
#   MLPA_kelpforest_swath.16.csv (515 MB, 4,387,580 rows): one row per transect x classcode (x size or
#     Macrocystis stipe count, x disease state where recorded): campus, method, dates, site, zone,
#     transect ('1', '2', '1 E', ...), observer, depth, site_name_old, classcode, count, size, disease,
#     notes. Count is NA on the 722,966 rows of codes not looked for that campus-year and on 19 rows
#     of looked-for codes marked "PROTOCOL NOT FOLLOWED, COUNT PURPOSELY ENTERED AS NA" (2014-2015,
#     CPH). Zero rows are repeated for every distinct observer / depth sub-record of a transect, so a
#     transect x code can have several rows; y is their sum (the count is "per transect" on each row).
#     4,166 rows carry classcode DELETE (VRG; all 0; not in the taxon table).
#   MLPA_kelpforest_taxon_table.16.csv (1,665 rows): campus (incl. OREGON, for PISCO's Oregon
#     surveys) x sample_type (FISH, SWATH, UPC, SIZEFREQ) x classcode, with WoRMS names and ids,
#     common names, notes, size cut-offs and LOOKED1999..LOOKED2025 ('yes' = looked for).
#   MLPA_kelpforest_site_table.16.csv (11,775 rows): campus x method x survey_year x site, with
#     latitude / longitude (8 decimals; a site waypoint), MPA name, designation (SMR, SMCA, ...),
#     status (mpa / reference), baseline and long-term regions.
#   MLPA_kelpforest_upc.16.csv (uniform point contact, percent cover) and
#     MLPA_kelpforest_sizefreq.16.csv (size measurements, partly at random locations): not built
#     (see notShipped); MLPA_kelpforest_methods.16.pdf (protocol).
# Mapping (standard E1-E8; community repeated counts, N-mixture family):
#   Sites are fixed (one waypoint each) but transects are not: each year 2-4 depth zones per site are
#   sampled with transects laid at random along the zone's isobath. The unit is the site x depth zone
#   (the stratum within which transects are placed at random, as faria_2026_azores_patella_count
#   took the location x shore level for haphazard quadrats), cluster_id = the site, period = the
#   survey_year (1999 = 1 ... 2025 = 27; the calendar year is in __periods), occasion = a transect of
#   that unit-year, numbered by date, level (fish), transect label and campus: transects are spatial
#   replicates of one zone in one season (occasionKind = spatial, closure = closed). Fish: each level
#   (BOT, MID, CAN, CNMD) of a transect is its own occasion with obs_level (the bottom and midwater
#   counts of a transect are made side by side by two divers; the authors sum them for analysis).
#   taxon = the source classcode; y = individuals of that code counted on the transect (sum of
#   `count` over its size / sex / sub-record rows). The rows are the source's own rows: zeros are its
#   explicit zero rows, kept only for codes looked for that campus-year (surveyEvidence =
#   row_presence); __survey_taxa lists, per unit x period, the codes the campus looked for that year
#   (LOOKED<year>), because the lists differ by campus and year (E4.2).
#   Codes that are life stages or size classes recorded separately on the same transect are their
#   own taxa with lifeStage in __taxa (E6): kelp adult / sub-canopy adult / juvenile / recruit
#   (EISARBAD, EISARBADSUB, ...; the ADSUB counts include plants also counted as AD, as the taxon
#   table says), urchin adult / recruit, rockfish young of year, shark egg cases. Multi-species
#   groups are species complexes with no taxonID; family / genus codes are their own taxa.
#   Covariates (constant within a transect, asserted for fish): fish obs_depth_m, obs_visibility_m,
#   obs_temperature_c, obs_surge, obs_kelp_class (pctcnpy 0-3), observer (a pseudonymous diver id),
#   obs_program (the programme: the campus, UCSB_CRANE for the CRANE surveys), obs_transect (the source's transect label), and the counts
#   by recorded sex class (obs_n_female, obs_n_male, obs_n_transitional, obs_n_juvenile; E8: counts
#   split by sex within a visit ship as obs_ columns, y is the total). Swath: obs_depth_min_m /
#   obs_depth_max_m (depth is recorded per sub-record), observer (the pseudonymous ids of the
#   transect's divers joined by '+'), obs_program, obs_transect. Site facts in __units.
#   Taxa looked for differ between the two campuses that both surveyed SBI_ARCH_POINT in 2008 (fish:
#   UCSB and VRG); that unit-year keeps the codes both looked for (rows of the other codes at its
#   surveys are dropped and counted in notShipped).
#   Transects with a looked-for code entered as NA (protocol not followed) are dropped for every code
#   (shared-detector ruling, 2026-11-06), counted in notShipped.
#   E7: coordinates are 8-decimal site waypoints, and several taxa are IUCN CR / EN / VU in their
#   native range (rockfish, sharks, abalone, sunflower star; looked up through GBIF at build time),
#   so each protocol ships coarsened (0.1 degree cell centres, sequential site codes instead of the
#   site names, no MPA names) under its own name, and an _exact sibling without the flagged taxa at
#   the published waypoints with the site names (E7.3, E7.4). A genus or complex is flagged when any
#   member species named in the taxon table is.
#   Not shipped: fish lengths and the authors' biomass estimates (row_biomass_kgt, derived from
#   lengths by length-weight equations); swath sizes, Macrocystis stipe counts and disease states;
#   site_name_old and notes; NO_ORG rows (a marker, not a taxon); dead remains (TEST whole urchin
#   tests, LAMSTUMP kelp stumps); ACAHIP and HEDSES (no name in the taxon table); DELETE; the UPC and
#   size-frequency files.
#   Swath counts of select species (urchins) at high density are spatially subsampled and
#   extrapolated to the transect by the field protocol; the deposit gives only the transect count and
#   does not mark which counts were extrapolated, so no flag is set (E2 estimated-count ruling).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
DEP <- "caselle_2026_mlpa_kelp"
VER <- 16L
BASE <- "https://cn.dataone.org/cn/v2/resolve/doi:10.25494/P6/MLPA_kelpforest"
fget <- function(stem, ext = "csv") download_cached(sprintf("%s_%s.%d", BASE, stem, VER), DEP,
                                                     sprintf("MLPA_kelpforest_%s.%d.%s", stem, VER, ext))
eml_f <- download_cached(sprintf("https://cn.dataone.org/cn/v2/object/doi:10.25494%%2FP6%%2FMLPA_kelpforest.%d", VER),
                         DEP, sprintf("MLPA_kelpforest.%d.eml.xml", VER))
eml <- paste(readLines(eml_f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
stopifnot(grepl(sprintf('packageId="doi:10.25494/P6/MLPA_kelpforest.%d"', VER), eml, fixed = TRUE),
          grepl("Creative Commons license - Attribution - CC BY (https://creativecommons.org/licenses/by/4.0/)", eml, fixed = TRUE),
          grepl("<pubDate>2026-12-01</pubDate>", eml, fixed = TRUE))
nrec <- function(obj) as.integer(sub(".*?<numberOfRecords>([0-9]+)</numberOfRecords>.*", "\\1",
                                     regmatches(eml, regexpr(sprintf("<objectName>%s</objectName>.*?</dataTable>", obj), eml, perl = TRUE)), perl = TRUE))
DIR <- dirname(eml_f)

STATEMENT <- paste("We strongly encourage collaboration with the scientists who collect and manage these data and co-authorship",
  "when appropriate, and request that data users contact the dataset authors to minimize duplicative efforts. The Data",
  "users should realize that these data are likely being actively used by others for ongoing research and that",
  "coordination may be necessary to prevent duplicate publication. Contact info and more details available here:",
  "https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.12")
PERMISSION <- paste0("Redistributed with the permission of the dataset's PIs (D. Malone for M. Carr and J. Caselle, email to B. Domingue, 2026-11-26), ",
                     "on condition that this statement ships with the data: \"", STATEMENT, "\"")
CITATION <- paste("Jennifer E. Caselle, Mark H. Carr, Sean F. Craig, Daniel J. Pondella, Daniel P. Malone, Avrey Parsons-Field,",
                  "Katelin D. Seeto, and Jonathan P. Williams. 2026. Monitoring and Evaluation of Kelp Forest Ecosystems in the MLPA",
                  "Marine Protected Area Network. doi:10.25494/P6/MLPA_kelpforest.13 (eco built from version .16, the newest on 2026-12-19)")

# ---------------------------------------------------------------- lookup tables
tx <- fread(fget("taxon_table"), na.strings = c("NA", ""), encoding = "UTF-8")
for (cc in names(tx)) if (is.character(tx[[cc]])) set(tx, which(tx[[cc]] == "NA"), cc, NA_character_)   # quoted "NA" = missing (EML)
stopifnot(nrow(tx) == nrec(sprintf("MLPA_kelpforest_taxon_table.%d.csv", VER)), nrow(tx) == 1665L,
          !anyDuplicated(tx[, .(campus, sample_type, classcode)]))
yrs <- 1999:2025
stopifnot(identical(grep("^LOOKED", names(tx), value = TRUE), paste0("LOOKED", yrs)),
          all(unlist(tx[, paste0("LOOKED", yrs), with = FALSE]) %in% c("yes", "no")))
looked_for <- function(type) {
  l <- melt(tx[sample_type == type], id.vars = c("campus", "classcode"), measure.vars = paste0("LOOKED", yrs),
            value.name = "looked")
  l[looked == "yes", .(campus, classcode, survey_year = as.integer(sub("LOOKED", "", variable)))]
}

st <- fread(fget("site_table"), na.strings = c("NA", ""), encoding = "UTF-8")
stopifnot(nrow(st) == nrec(sprintf("MLPA_kelpforest_site_table.%d.csv", VER)), nrow(st) == 11775L)
st[LongTermRegion == "south Coast", LongTermRegion := "South Coast"]   # 16 rows in lower case
stopifnot(st[, .N, by = LongTermRegion][LongTermRegion == "South Coast", N] == 6856L,
          setequal(unique(st$LongTermRegion), c("North Coast", "Central Coast", "South Coast")))
# one status, designation, MPA and region per site (asserted); a waypoint per site except 4 sites whose
# second campus recorded its own (LECHUZA 2010-2013 UCSB, ~700 m from VRG's; POINT_ARENA_REFERENCE_2
# 2025 CPH, ~2 km from UCSC's; two sites with a 1e-5 degree difference): the waypoint of the most
# site-table rows is used, and the others are listed in notes
stopifnot(st[, .(a = uniqueN(site_status), b = uniqueN(site_designation), c = uniqueN(CA_MPA_Name_Short),
                 d = uniqueN(LongTermRegion), e = uniqueN(BaselineRegion)), by = site][, all(a == 1 & b == 1 & c == 1 & d == 1 & e == 1)])
ll <- st[, .N, by = .(site, latitude, longitude)][order(site, -N)]
stopifnot(ll[, uniqueN(paste(latitude, longitude)), by = site][V1 > 1, sort(site)] ==
            c("LECHUZA", "POINT_ARENA_REFERENCE_2", "POINT_ARENA_REFERENCE_3", "SAUNDERS_REFERENCE_1"))
alt_ll <- ll[, .SD[-1], by = site]
sites <- merge(ll[, .SD[1], by = site][, .(site, lat = latitude, lon = longitude)],
               unique(st[, .(site, mpa = CA_MPA_Name_Short, status = site_status, designation = site_designation,
                             region = LongTermRegion, baseline = BaselineRegion)]), by = "site")
stopifnot(!anyDuplicated(sites$site))

# ---------------------------------------------------------------- taxa
DROP_CODES <- c(NO_ORG = "the 'no organisms present' marker of an empty transect, not a taxon",
                TEST = "whole dead urchin tests (remains, recorded from 2018 to track wasting mortality), not a living taxon",
                LAMSTUMP = "Laminariales stumps presumably grazed by urchins (remains), not a living taxon",
                ACAHIP = "no name in the taxon table (an unidentified alga recorded once in Oregon, 2002)",
                HEDSES = "no name in the taxon table ('looked for only on Oregon surveys ~2003')",
                DELETE = "a code not in the taxon table, every row 0 (VRG)")
taxa_for <- function(type, codes) {
  t <- tx[sample_type == type & classcode %in% codes]
  stopifnot(t[, uniqueN(species_definition), by = classcode][, all(V1 == 1)])
  t <- t[, .SD[1], by = classcode]
  t[, def := trimws(species_definition)]
  t[, stage := fcase(grepl("EGG$", classcode), "egg case",
                     grepl("ADSUB$", classcode), "adult (sub-canopy count, includes plants also counted as adult)",
                     grepl("AD$", classcode) & classcode != "GORGAD", "adult",
                     grepl("JUV$", classcode), "juvenile",
                     grepl("REC$", classcode), "recruit",
                     grepl("young of", common_name, ignore.case = TRUE) | classcode == "RFYOY", "young of year",
                     default = NA_character_)]
  t[, look := sub(" \\(.*\\) ", " ", sub(" EGG$", "", def))]
  t[, rank := fcase(classcode %in% c("UNID", "UNIDSP", "GORGAD"), "unranked",
                    grepl("/", def) & grepl("^[A-Z][a-z]+/[A-Z]", def), "genus complex",
                    grepl("/|,", def) | grepl("/|,", Species), "species complex",
                    !is.na(Species) & !Species %in% c("spp", "sp") & lengths(strsplit(look, " ")) == 3, "subspecies",
                    !is.na(Species) & !Species %in% c("spp", "sp"), "species",
                    grepl("idae$", look), "family",
                    grepl("ales$|iformes$|^Actiniaria$", look), "order",
                    look == "Asteroidea", "class",
                    default = "genus")]
  t[, look := sub(" spp$| sp$", "", look)]
  t[, sci := sub(" spp$| sp$", "", sub(" EGG$", "", def))]
  # members of complexes, for remarks and the E7 flag: "Sebastes a/b/c" or "Genus a/Genus2 b"
  members <- function(d) {
    if (!grepl("/", d)) return(character())
    parts <- strsplit(d, "/")[[1]]; g <- sub(" .*", "", parts[1])
    vapply(parts, function(p) if (grepl("^[A-Z]", p)) p else paste(g, p), "")
  }
  t[, memb := lapply(def, members)]
  nokey <- t[rank %in% c("unranked", "species complex", "genus complex"), classcode]
  rem <- t[, fifelse(rank %in% c("species complex", "genus complex"),
                     sprintf("Recorded by the source as one group (%s); no single GBIF taxon", def),
                     fifelse(rank == "unranked", sprintf("%s: the source's code for records not identified further; no GBIF taxon", def),
                             NA_character_))]
  out <- make_taxa(t$classcode, t$sci, vernacularName = t$common_name, taxonRank = t$rank, lookupName = t$look,
                   exact = FALSE, no_key = nokey, taxonRemarks = rem, lifeStage = t$stage,
                   taxon_worms_id = t$taxonomic_id, taxon_kingdom = t$Kingdom, taxon_phylum = t$Phylum,
                   taxon_class = t$Class, taxon_order = t$Order, taxon_family = t$Family)
  # repair: homonyms and names the strict match misses, with the taxon table's classification as hints
  bad <- out[!taxon %in% nokey & (gbifMatchType != "EXACT" | kingdom_taxonID(taxonID)), taxon]
  for (b in bad) {
    r <- t[classcode == b]
    h <- gbif_taxon_hinted(r$look, list(kingdom = r$Kingdom, phylum = r$Phylum, class = r$Class, order = r$Order, family = r$Family))
    ok <- identical(h$canonicalName, r$look) && identical(tolower(h$rank), r$rank) && !kingdom_taxonID(h$taxonID)
    if (ok) out[taxon == b, `:=`(taxonID = h$taxonID, gbifMatchType = paste0(h$matchType, " (hinted)"),
                                 taxonRemarks = "GBIF strict match failed (homonym or name variant); matched with the source's classification as hints")]
    else out[taxon == b, `:=`(taxonID = NA_character_, gbifMatchType = "NONE",
                              taxonRemarks = sprintf("No GBIF backbone match for %s at rank %s; WoRMS AphiaID %s in taxon_worms_id", r$look, r$rank, r$taxonomic_id))]
  }
  stopifnot(!any(kingdom_taxonID(out$taxonID), na.rm = TRUE))
  out[taxon == "SACLAT", taxonRemarks := "The source's codes SACLAT and LAMSAC (Cal Poly Humboldt's code, Laminaria saccharina) both name Saccharina latissima in its taxon table and are never on one campus's list in the same year: merged (E6 synonym ruling)"]
  # IUCN (E7b): species rows directly; a group is flagged when a named member species is
  out[, taxon_iucnCategory := NA_character_]
  sp <- out$taxonRank %in% c("species", "subspecies") & !is.na(out$taxonID)
  out[sp, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
  # iucn_category() returns NA where GBIF's assessed name differs from the backbone name; accept the record's code
  # when it is the source's own binomial or differs only in the epithet's gender ending (Myliobatis californica /
  # californicus), and say so; any other NA species stops the build
  raw_code <- function(id, nm) {
    f <- file.path(GBIF_DIR, paste0("iucn_", sub(".*/", "", id), ".json"))
    r <- fromJSON(f); w <- strsplit(r$scientificName %||% "", " ")[[1]]; v <- strsplit(nm, " ")[[1]]
    stem <- function(x) sub("(us|um|a|is|e)$", "", x)
    same <- length(w) >= 2 && w[1] == v[1] && stem(w[2]) == stem(v[2])
    if (same) r$code %||% NA_character_ else NA_character_
  }
  na_sp <- out[sp & is.na(taxon_iucnCategory), taxon]
  for (k in na_sp) {
    code <- raw_code(out[taxon == k, taxonID], out[taxon == k, scientificName])
    stopifnot(!is.na(code))
    out[taxon == k, `:=`(taxon_iucnCategory = code, taxonRemarks = paste0(fifelse(is.na(taxonRemarks), "", paste0(taxonRemarks, "; ")),
        "IUCN category from GBIF's record for the same species under a variant name"))]
  }
  memb_cat <- function(m) {
    if (!length(m)) return(NA_character_)
    m <- m[lengths(strsplit(m, " ")) == 2]
    if (!length(m)) return(NA_character_)
    k <- vapply(m, function(s) { g <- gbif_taxon(s); if (identical(g$matchType, "EXACT") && identical(g$rank, "species")) iucn_category(g$taxonID, s) else NA_character_ }, "")
    k <- k[!is.na(k)]
    if (any(k %in% c("CR", "EN", "VU"))) paste(sprintf("%s %s", m[!is.na(k)][k %in% c("CR", "EN", "VU")], k[k %in% c("CR", "EN", "VU")]), collapse = "; ") else NA_character_
  }
  out[, member_flag := vapply(t$memb[match(taxon, t$classcode)], memb_cat, "")]
  out[]
}

# California Haliotis (taxon table: black, flat, green, pink, pinto, red, white abalone) are all
# assessed CR or EN; HALSPP (abalone not identified to species) is flagged with them (asserted below).
INTRODUCED <- c("UNDPIN", "SARHOR", "SARMUT")   # Undaria pinnatifida, Sargassum horneri, S. muticum: not native (E7 non-native ruling)

flag_of <- function(taxa) {
  f <- taxa[(taxon_iucnCategory %in% c("CR", "EN", "VU") | !is.na(member_flag)) & !taxon %in% INTRODUCED, taxon]
  if ("HALSPP" %in% taxa$taxon) {
    stopifnot(all(taxa[grepl("^Haliotis [a-z]", scientificName), taxon_iucnCategory] %in% c("CR", "EN")))
    f <- union(f, "HALSPP")
  }
  f
}

# ---------------------------------------------------------------- shared helpers
obs_names <- sort(unique(c(fread(file.path(DIR, sprintf("MLPA_kelpforest_fish.%d.csv", VER)), select = "observer", na.strings = c("NA", ""))$observer,
                           fread(file.path(DIR, sprintf("MLPA_kelpforest_swath.%d.csv", VER)), select = "observer", na.strings = c("NA", ""))$observer)))
obs_names <- obs_names[!is.na(obs_names)]
obs_id <- setNames(sprintf("d%03d", seq_along(obs_names)), obs_names)
all_sites <- NULL   # filled once both files are read: one sequential code per site across the two protocols

site_code <- function(s) sprintf("s%03d", match(s, all_sites))
zone_tok <- function(z) gsub(" ", "_", z)

units_table <- function(sv, exact) {
  u <- unique(sv[, .(unit_c, unit_x, site, zone)])
  u <- merge(u, sites, by = "site", all.x = TRUE, sort = FALSE)
  stopifnot(!anyNA(u$lat), !anyDuplicated(u$unit_c))
  if (exact) return(u[, .(unit = unit_x, unit_site = site, unit_zone = zone, unit_region = region, unit_baseline_region = baseline,
                          unit_mpa_status = status, unit_mpa_designation = designation, unit_mpa_name = mpa,
                          unit_decimalLatitude = lat, unit_decimalLongitude = lon)][order(unit)])
  cc <- coarsen_coords(u$lat, u$lon)
  u[, .(unit = unit_c, unit_site = site_code(site), unit_zone = zone, unit_region = region, unit_baseline_region = baseline,
        unit_mpa_status = status, unit_mpa_designation = designation,
        unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon, unit_coordinateUncertaintyInMeters = cc$uncertainty_m)][order(unit)]
}

# ---------------------------------------------------------------- read the two protocols
read_fish <- function() {
  f <- fread(file.path(DIR, sprintf("MLPA_kelpforest_fish.%d.csv", VER)), na.strings = c("NA", ""), encoding = "UTF-8",
             select = c("campus", "method", "survey_year", "year", "month", "day", "site", "zone", "level", "transect",
                        "observer", "depth", "vis", "temp", "surge", "pctcnpy", "classcode", "count", "sex"))
  stopifnot(nrow(f) == nrec(sprintf("MLPA_kelpforest_fish.%d.csv", VER)), nrow(f) == 15232771L, !anyNA(f$count),
            setequal(unique(f$level), c("BOT", "MID", "CAN", "CNMD")),
            setequal(unique(f$zone), c("INNER", "INMID", "MID", "OUTMID", "OUTER", "DEEP", "OUTER MIDDLE")),
            all(f$sex %in% c(NA, "FEMALE", "MALE", "TRANSITIONAL", "JUVENILE")),
            setequal(unique(f$campus), c("UCSB", "UCSC", "CPH", "VRG")), all(f$survey_year %in% yrs))
  f
}
read_swath <- function() {
  s <- fread(file.path(DIR, sprintf("MLPA_kelpforest_swath.%d.csv", VER)), na.strings = c("NA", ""), encoding = "UTF-8",
             select = c("campus", "method", "survey_year", "year", "month", "day", "site", "zone", "transect",
                        "observer", "depth", "classcode", "count", "notes"))
  stopifnot(nrow(s) == nrec(sprintf("MLPA_kelpforest_swath.%d.csv", VER)), nrow(s) == 4387580L,
            setequal(unique(s$zone), c("INNER", "MID", "OUTER", "DEEP", "OUTER MIDDLE")),
            setequal(unique(s$campus), c("UCSB", "UCSC", "CPH", "VRG")), all(s$survey_year %in% yrs))
  s
}

# survey table + per-transect aggregation for one protocol
prepare <- function(d, type) {
  key <- c("campus", "method", "survey_year", "year", "month", "day", "site", "zone", if (type == "FISH") "level", "transect")
  lk <- looked_for(type)
  if (type == "SWATH") {
    # synonyms (E6 ruling): LAMSAC (CPH's code, Laminaria saccharina) and SACLAT (the other campuses') are both
    # Saccharina latissima in the taxon table, never on one campus's list in one year (asserted): one taxon, SACLAT
    stopifnot(!nrow(lk[classcode %in% c("LAMSAC", "SACLAT"), .N, by = .(campus, survey_year)][N > 1]),
              setequal(lk[classcode == "LAMSAC", unique(campus)], "CPH"))
    lk[classcode == "LAMSAC", classcode := "SACLAT"]; d[classcode == "LAMSAC", classcode := "SACLAT"]
  }
  d <- merge(d, lk[, .(campus, classcode, survey_year, looked = TRUE)], by = c("campus", "classcode", "survey_year"), all.x = TRUE)
  d[is.na(looked), looked := FALSE]
  ns <- list()
  # evidence facts
  stopifnot(d[!looked & !is.na(count), all(count == 0)], d[count > 0, all(looked)])
  if (type == "SWATH") {
    stopifnot(d[classcode == "DELETE", .N] == 4166L, d[!looked & !classcode %in% names(DROP_CODES), all(is.na(count) | count == 0)],
              d[is.na(count) & !looked, .N] == 722966L, d[is.na(count) & looked, .N] == 19L,
              d[is.na(count) & looked, all(grepl("PROTOCOL NOT FOLLOWED", notes))])
  } else stopifnot(d[looked == FALSE, .N] == 3266004L)
  ns$not_looked <- d[looked == FALSE, .N]
  d[, tid := .GRP, by = key]
  sv <- d[!duplicated(tid), c("tid", key, if (type == "FISH") c("depth", "vis", "temp", "surge", "pctcnpy", "observer")), with = FALSE]
  if (type == "FISH") {
    stopifnot(d[, lapply(.SD, uniqueN), by = tid, .SDcols = c("observer", "depth", "vis", "temp", "surge", "pctcnpy")][, all(observer == 1 & depth == 1 & vis == 1 & temp == 1 & surge == 1 & pctcnpy == 1)])
    sv[, observer := unname(obs_id[observer])]
  } else {
    o <- d[, .(observer = paste(sort(unique(obs_id[observer[!is.na(observer)]])), collapse = "+"),
               dmin = suppressWarnings(min(depth, na.rm = TRUE)), dmax = suppressWarnings(max(depth, na.rm = TRUE))), by = tid]
    o[!is.finite(dmin), `:=`(dmin = NA_real_, dmax = NA_real_)]; o[observer == "", observer := NA_character_]
    sv <- merge(sv, o, by = "tid")
  }
  # every looked-for code has a row on every transect (the version-13 zero rows)
  exp <- merge(sv[, .(tid, campus, survey_year)], lk, by = c("campus", "survey_year"), allow.cartesian = TRUE)
  have <- unique(d[looked == TRUE & !is.na(count), .(tid, classcode)])
  miss <- fsetdiff(exp[, .(tid, classcode)], have)
  bad_t <- unique(d[looked == TRUE & is.na(count), tid])     # protocol-not-followed transects (swath)
  stopifnot(setequal(unique(miss$tid), bad_t))
  ns$protocol_dropped <- length(bad_t)
  sv <- sv[!tid %in% bad_t]
  # counts per transect x code (looked-for codes only; dropped codes removed)
  ag <- d[looked == TRUE & !is.na(count) & !tid %in% bad_t & !classcode %in% names(DROP_CODES),
          c(list(y = sum(count)),
            if (type == "FISH") list(n_female = sum(count[sex %in% "FEMALE"]), n_male = sum(count[sex %in% "MALE"]),
                                     n_transitional = sum(count[sex %in% "TRANSITIONAL"]), n_juvenile = sum(count[sex %in% "JUVENILE"]))),
          by = .(tid, classcode)]
  ns$dropped_codes <- d[classcode %in% names(DROP_CODES) & !tid %in% bad_t, .(rows = .N, positive_rows = sum(count > 0, na.rm = TRUE), total = sum(count, na.rm = TRUE)), by = classcode]
  if (type == "SWATH") {
    two <- d[looked == TRUE & !is.na(count) & count > 0 & !is.na(observer), .(nob = uniqueN(observer)), by = .(tid, classcode)][nob > 1]
    stopifnot(nrow(two) == 71L)
  }
  ns$total_kept_check <- d[looked == TRUE & !is.na(count) & !tid %in% bad_t & !classcode %in% names(DROP_CODES), sum(count)]
  stopifnot(sum(ag$y) == ns$total_kept_check)
  # survey fields
  sv[, date := as.IDate(sprintf("%04d-%02d-%02d", year, month, day))]
  stopifnot(!anyNA(sv$date), sv[, all(year %in% c(survey_year, survey_year + 1L))])
  sv[, period := survey_year - 1998L]
  # the programme as a short code: the campus, with CRANE marked (the method suffix is PISCO for UCSB and UCSC)
  sfx <- sub(sprintf("^SBTL_%s_", type), "", sv$method)
  stopifnot(all(sfx %in% c("PISCO", "CRANE", "CPH", "VRG")), all(sfx[sfx %in% c("CPH", "VRG")] == sv$campus[sfx %in% c("CPH", "VRG")]),
            all(sv$campus[sfx %in% c("PISCO", "CRANE")] %in% c("UCSB", "UCSC")))
  sv[, program := fifelse(sfx == "CRANE", paste0(campus, "_CRANE"), campus)]
  sv[, `:=`(unit_x = paste(site, zone_tok(zone), sep = "_"), unit_c = paste(site_code(site), zone_tok(zone), sep = "_"))]
  ord <- if (type == "FISH") c("unit_x", "period", "date", "level", "transect", "campus") else c("unit_x", "period", "date", "transect", "campus")
  setorderv(sv, ord)
  sv[, occasion := seq_len(.N), by = .(unit_x, period)]
  stopifnot(!anyDuplicated(sv[, .(unit_x, period, occasion)]), all(sv$site %in% sites$site))
  # taxa surveyed for per unit x period: the campus's LOOKED list; two campuses at one unit-year keep the intersection
  up <- unique(sv[, .(unit_x, unit_c, period, survey_year, campus)])
  stl <- merge(up, lk, by = c("campus", "survey_year"), allow.cartesian = TRUE)
  stl <- stl[!classcode %in% names(DROP_CODES)]
  ncamp <- up[, .(nc = uniqueN(campus)), by = .(unit_x, period)]
  stl <- merge(stl, ncamp, by = c("unit_x", "period"))
  stl <- stl[, .(keep = uniqueN(campus) == nc[1]), by = .(unit_x, unit_c, period, classcode)][keep == TRUE, !"keep"]
  ns$multi_campus_unit_years <- ncamp[nc > 1]
  list(sv = sv, ag = ag, st = stl, ns = ns, type = type)
}

# core rows for a set of periods (one part); exact = site names, flagged taxa dropped
make_long <- function(P, periods, exact, flagged, taxa_codes) {
  sv <- P$sv[period %in% periods]
  st <- P$st[period %in% periods & classcode %in% taxa_codes]
  if (exact) st <- st[!classcode %in% flagged]
  long <- merge(sv, st[, .(unit_x, period, classcode)], by = c("unit_x", "period"), allow.cartesian = TRUE)
  long <- merge(long, P$ag, by = c("tid", "classcode"), all.x = TRUE)
  stopifnot(!anyNA(long$y))      # every surveyed code has a source row (zero rows included)
  out <- long[, .(unit = if (exact) unit_x else unit_c, taxon = classcode, y = as.integer(y), period, occasion,
                  date = as.character(date), observer, cluster_id = if (exact) site else site_code(site))]
  if (P$type == "FISH") {
    out[, `:=`(obs_level = long$level, obs_transect = long$transect, obs_program = long$program,
               obs_depth_m = long$depth, obs_visibility_m = long$vis, obs_temperature_c = long$temp,
               obs_surge = tolower(long$surge), obs_kelp_class = long$pctcnpy,
               obs_n_female = as.integer(long$n_female), obs_n_male = as.integer(long$n_male),
               obs_n_transitional = as.integer(long$n_transitional), obs_n_juvenile = as.integer(long$n_juvenile))]
  } else {
    out[, `:=`(obs_transect = long$transect, obs_program = long$program, obs_depth_min_m = long$dmin, obs_depth_max_m = long$dmax)]
  }
  out
}

# dropped-at-intersection detections (SBI_ARCH_POINT 2008 fish): rows and individuals not shipped
intersection_loss <- function(P) {
  if (!nrow(P$ns$multi_campus_unit_years)) return(NULL)
  sv <- merge(P$sv, P$ns$multi_campus_unit_years[, .(unit_x, period)], by = c("unit_x", "period"))
  a <- merge(P$ag[tid %in% sv$tid], sv[, .(tid, unit_x, period)], by = "tid")
  a <- a[!P$st, on = .(unit_x, period, classcode)]
  list(rows = nrow(a), individuals = sum(a$y), units = paste(unique(sv$unit_x), collapse = ", "))
}

# ---------------------------------------------------------------- build one protocol x {coarse, exact}
emit <- function(P, label) {
  codes <- sort(unique(P$st$classcode))
  taxa <- taxa_for(P$type, codes)
  stopifnot(setequal(taxa$taxon, codes))
  flagged <- flag_of(taxa)
  ftab <- taxa[taxon %in% flagged, .(taxon, scientificName, why = fifelse(!is.na(taxon_iucnCategory) & taxon_iucnCategory %in% c("CR", "EN", "VU"),
                                                                          taxon_iucnCategory, fifelse(is.na(member_flag), "congeners CR/EN", member_flag)))]
  cat(sprintf("  %s flagged (%d): %s\n", label, nrow(ftab), paste(sprintf("%s %s (%s)", ftab$taxon, ftab$scientificName, ftab$why), collapse = "; ")))
  stopifnot(nrow(ftab) >= 1)
  loss <- intersection_loss(P)
  periods_all <- sort(unique(P$sv$period))
  per <- P$sv[, .(period_year = survey_year[1], period_n_units = uniqueN(unit_x), period_n_transects = .N), by = period][order(period)]
  first_last <- range(P$sv$date)
  for (exact in c(FALSE, TRUE)) {
    TABLE <- sprintf("caselle_2026_mlpa_kelp_%s_%scount", label, if (exact) "exact_" else "")
    tx_k <- if (exact) taxa[!taxon %in% flagged] else taxa
    tx_k <- copy(tx_k)[, member_flag := NULL]
    units <- units_table(P$sv, exact)
    st <- P$st[classcode %in% tx_k$taxon, .(unit = if (exact) unit_x else unit_c, period, taxon = classcode)]
    setorder(st, unit, period, taxon)
    is_fish <- P$type == "FISH"
    n_tr <- nrow(P$sv)
    coarse <- if (exact) list(value = FALSE, method = sprintf("Site waypoints as published (8 decimals); the %d flagged taxa (%s) are not in this table (E7.3); site and MPA names kept", nrow(ftab), paste(ftab$taxon, collapse = ", ")))
              else list(value = TRUE, rule = "taxon", method = sprintf("Site waypoints (8 decimals) generalised to the 0.1 degree cell centre with coarsen_coords(), uncertainty = cell half-diagonal; site names replaced by sequential codes s001-s%03d and MPA names not shipped (E7.4). Flagged taxa: %s", length(all_sites),
                                                                       paste(sprintf("%s %s (%s)", ftab$taxon, ftab$scientificName, ftab$why), collapse = "; ")))
    proto <- if (is_fish) "Fish transects: in pairs, one diver counts all conspicuous fishes (adults > 10 cm) in a 2 m wide x 2 m tall x 30 m long volume along the reef surface (BOT) while a second counts the same volume one third to one half up the water column (MID); canopy transects (CAN; CNMD where an inner transect is too shallow for both) count the top 2 m under the kelp canopy at a subset of sites. Typically three 30 m transects end to end, 5-10 m apart, per level at each of the 5, 10, 15 and 20 m isobaths (VRG also 25 m); two zones with four transects each at narrow beds; only with >= 3 m horizontal visibility. Total length to 1 cm, transect depth, visibility, temperature, surge and kelp volume (PISCO) recorded. Annual, June to late October."
             else "Benthic swaths: conspicuous, individually distinguishable macroalgae and macroinvertebrates (> 2.5 cm) counted in a 2 m x 30 m (60 m2) band; at high densities select species (urchins) are counted in subsamples and extrapolated to the transect. Typically two 30 m transects end to end, 5-10 m apart, at each of the 5, 12.5 and 20 m isobaths (VRG also 25 m); two zones with two transects each at narrow beds. Giant and bull kelp counted when > 1 m stipe height; size cut-offs for other algae and invertebrates in the taxon table. Annual, June to late October."
    notShipped <- c(
      list(`codes not looked for` = sprintf("%s source rows (0, or NA in swath) of codes the campus did not look for that year (LOOKED<year> = no, or the code is not on the campus's list): not surveyed for, no rows", format(P$ns$not_looked, big.mark = ",")),
           `dropped codes` = paste(sprintf("%s (%s rows, %s with a count > 0, %s counted): %s", P$ns$dropped_codes$classcode, format(P$ns$dropped_codes$rows, big.mark = ","),
                                           P$ns$dropped_codes$positive_rows, P$ns$dropped_codes$total, DROP_CODES[P$ns$dropped_codes$classcode]), collapse = "; ")),
      if (P$ns$protocol_dropped) list(`protocol not followed` = sprintf("%d transects with a looked-for code entered as NA ('PROTOCOL NOT FOLLOWED, COUNT PURPOSELY ENTERED AS NA', CPH 2014-2015): dropped for every code (shared-detector ruling)", P$ns$protocol_dropped)),
      if (!is.null(loss)) list(`two campuses at one unit-year` = sprintf("%s (2008): surveyed by UCSB and VRG, whose fish lists differ; the unit-year keeps the codes both looked for, so %d transect x code rows with %d fish of codes on one list only are not shipped", loss$units, loss$rows, loss$individuals)),
      if (is_fish) list(`fish_tl, min_tl, max_tl, row_biomass_kgt` = "lengths, and biomass the authors derived from them with length-weight equations (a derived quantity); at the source",
                        `site_name_old, notes` = "historical site names (place names) and free-text notes")
      else list(`size, disease` = "invertebrate sizes, Macrocystis stipe counts per plant and echinoderm disease states; at the source",
                `site_name_old, notes` = "historical site names (place names) and free-text notes"),
      list(`UPC and size-frequency files` = "uniform point contact cover (a percent-cover response the standard does not yet admit) and size measurements (partly at random locations): not built",
           observer = sprintf("diver names replaced by pseudonymous ids d001-d%03d (one map across fish and swath)", length(obs_id))),
      if (!exact) list(`unit_mpa_name, site names` = sprintf("place names (E7.4); in %s", sub("_count$", "_exact_count", TABLE)))
      else list(`flagged taxa` = sprintf("%s: in %s only, whose coordinates are coarsened", paste(ftab$taxon, collapse = ", "), sub("_exact_count$", "_count", TABLE))))
    dataset <- list(
      title = sprintf("Kelp forest %s counts on transects at %d sites of California's MPA network, 1999-2025: %s%s",
                      if (is_fish) "fish" else "macroinvertebrate and macroalga", uniqueN(P$sv$site),
                      if (is_fish) "SCUBA fish transects" else "SCUBA benthic swaths",
                      if (exact) " (without IUCN-threatened taxa, site waypoints as published)" else ""),
      creator = "Caselle, Jennifer E.; Carr, Mark H.; Craig, Sean F.; Pondella, Daniel J.; Malone, Daniel P.; Parsons-Field, Avrey; Seeto, Katelin D.; Williams, Jonathan P.",
      pubDate = "2026", doi = "10.25494/P6/MLPA_kelpforest.16",
      sourceURL = "https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.16",
      citation = CITATION,
      intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/", note = PERMISSION),
      abstract = sprintf("Integrated long-term kelp forest monitoring of California's Marine Protected Area network by PISCO (UC Santa Cruz, UC Santa Barbara), the Vantuna Research Group (Occidental College) and Cal Poly Humboldt, 1999-2025: %s. Each year two to four depth zones per site are sampled with transects laid at random along the zone's isobath. %s %s, %d site x zone units, %d codes looked for. One row per transect x code looked for by the surveying campus that year, y = individuals counted.%s",
                         if (is_fish) "diver counts of all conspicuous fishes on bottom, midwater and canopy transects" else "diver counts of conspicuous macroinvertebrates and kelps on benthic swaths",
                         format(n_tr, big.mark = ","), if (is_fish) "fish transect levels" else "swath transects", uniqueN(P$sv$unit_x), length(codes),
                         if (exact) sprintf(" This table omits the %d flagged taxa so that the site waypoints and names ship as published; %s has all of them with coarsened coordinates.", nrow(ftab), sub("_exact_count$", "_count", TABLE)) else ""),
      samplingProtocol = proto,
      samplingProtocolCode = "visual_census",
      surveyEvidence = "row_presence",
      surveyEvidenceNote = "From version .13 the source carries a row for every transect x code on its programme lists, 0 where not seen; the taxon table's LOOKED<year> columns say which codes each campus looked for each year. A survey is a transect with rows; the taxa surveyed for at it are its campus-year's looked-for codes (asserted: each has a row on every transect, and rows of codes not looked for are all 0).",
      responseType = "count", unitKind = "site",
      closure = "closed",
      closureNote = sprintf("period = survey year; occasion = a transect%s of the site x depth-zone unit in that year, placed at random along the zone's isobath (transects are not fixed between years). The transects of a unit-year are spatial replicates of one zone, usually sampled on one or a few days of the summer-autumn season.%s",
                            if (is_fish) " level" else "", if (is_fish) " Bottom and midwater levels of one transect are counted side by side by two divers (obs_level); the authors sum them for analysis." else ""),
      occasionKind = "spatial", periodKind = "year_or_season",
      taxonInclusion = "target",
      geographicCoverage = sprintf("California coast, USA, Oregon border to the Mexican border incl. the Channel Islands (MLPA North, Central and South Coast regions); %d sites, %s", uniqueN(P$sv$site),
                                   if (exact) "site waypoints as published" else "site waypoints coarsened to 0.1 degree cells"),
      temporalCoverage = sprintf("%s/%s", format(first_last[1], "%Y-%m"), format(first_last[2], "%Y-%m")),
      coordinatesCoarsened = coarse,
      covariateNote = if (is_fish) "obs_level BOT / MID / CAN / CNMD; obs_transect the source's transect label within site x zone x level; obs_program the surveying programme (UCSB, UCSC: PISCO; UCSB_CRANE: the 2004 CRANE surveys; CPH; VRG), from the source's campus and method codes; obs_depth_m, obs_visibility_m (horizontal, m), obs_temperature_c, obs_surge (light / moderate / high), obs_kelp_class (percent of the transect volume occupied by kelp: 0 = 0, 1 = 1-33, 2 = 34-66, 3 = 67-100; PISCO only); obs_n_female, obs_n_male, obs_n_transitional, obs_n_juvenile: individuals of the row's code recorded in each sex / phase class (only for dimorphic species such as sheephead; the rest of y is unsexed). observer: pseudonymous diver id. __units: zone, MLPA long-term and baseline region, MPA status and designation, coordinates."
                      else "obs_transect the source's transect label within site x zone; obs_program the surveying programme (UCSB, UCSC: PISCO; CPH; VRG), from the source's campus and method codes; obs_depth_min_m / obs_depth_max_m: the range of depths recorded on the transect's sub-records; observer: pseudonymous ids of the transect's divers joined by '+'. __units: zone, MLPA long-term and baseline region, MPA status and designation, coordinates.",
      notShipped = notShipped,
      notes = paste0(if (exact) sprintf("E7.3 sibling of %s without the flagged taxa. ", sub("_exact_count$", "_count", TABLE)) else "",
                     "Author condition: ", PERMISSION, " ",
                     "Built from DataONE version .16 (pubDate 2026-12-01); the PIs cite version .13, the first with the 2025 season and explicit zero rows. ",
                     "Unit = site x depth zone; zone 'OUTER MIDDLE' (not in the EML code list) kept as the source gives it. ",
                     if (is_fish) "Codes are the source's classcodes: species, genus / family codes, rockfish young-of-year complexes (lifeStage), and shark egg cases (lifeStage 'egg case'; looked for by UCSB from 2022 only). "
                     else "Codes are the source's classcodes: species, genus / family codes, kelp and urchin life-stage codes (lifeStage; ADSUB counts include plants also counted as AD), species groups. Urchin counts at high density are subsampled and extrapolated to the transect by protocol; the deposit does not mark which. In 71 transect x code cases (mostly UCSC) two divers' rows both carry counts of one code; y is their sum, as the source defines count per transect. ",
                     sprintf("Four sites have a second waypoint from a second campus (%s); the waypoint of most site-table rows is used.", paste(sprintf("%s %.5f, %.5f", alt_ll$site, alt_ll$latitude, alt_ll$longitude), collapse = "; "))))
    taxa_rows <- tx_k
    if (exact) dataset$surveyEvidenceNote <- dataset$surveyEvidenceNote
    nrow_est <- nrow(merge(P$sv[, .(unit_x, period)], P$st[classcode %in% tx_k$taxon, .(unit_x, period)], by = c("unit_x", "period"), allow.cartesian = TRUE))
    cat(sprintf("  %s: about %s rows\n", TABLE, format(nrow_est, big.mark = ",")))
    if (nrow_est > 5e6) {
      # period parts of about 2 million rows each, whole periods (standard E4, Q3)
      pr <- merge(P$sv[, .N, by = .(unit_x, period)], P$st[classcode %in% tx_k$taxon, .(k = .N), by = .(unit_x, period)],
                  by = c("unit_x", "period"))[, .(n = sum(N * k)), by = period][order(period)]
      grp <- integer(nrow(pr)); g <- 1L; acc <- 0
      for (i in seq_len(nrow(pr))) { if (acc > 0 && acc + pr$n[i] > 2e6) { g <- g + 1L; acc <- 0 }; grp[i] <- g; acc <- acc + pr$n[i] }
      parts <- unname(lapply(split(pr$period, grp), as.integer))
      ds <- write_table_parts(parts, function(p) make_long(P, p, exact, flagged, tx_k$taxon), TABLE, dataset, taxa = taxa_rows,
                              periods = per, units = units, survey_taxa = st, script = "data/caselle_2026_mlpa_kelp_count.R")
      # standard E4 partitions ruling: a table over 1 GB as CSV (the form under its own name, the coarsened one) ships
      # split by region; this one stays whole while under it (asserted, so growth of the living dataset fails loudly)
      sz <- sum(file.size(list.files(file.path(OUT_DIR, paste0(TABLE, ".parts")), full.names = TRUE)))
      cat(sprintf("  %s: %s bytes as CSV\n", TABLE, format(sz, big.mark = ",")))
      if (!exact) stopifnot(sz < 1e9)
    } else {
      long <- make_long(P, periods_all, exact, flagged, tx_k$taxon)
      stopifnot(nrow(long) == nrow_est)
      ds <- write_table(long, TABLE, dataset, taxa = taxa_rows, periods = per, units = units, survey_taxa = st,
                        script = "data/caselle_2026_mlpa_kelp_count.R")
      rm(long)
    }
    stage_dict_row(TABLE,
      description = sprintf("Diver %s counts on random transects within depth zones of %d kelp forest sites in California's MPA network (PISCO, VRG, Cal Poly Humboldt), 1999-2025; site x zone units, transects as spatial replicates%s.",
                            if (is_fish) "fish" else "benthic swath (macroinvertebrate and kelp)", uniqueN(P$sv$site),
                            if (exact) ", IUCN-threatened taxa omitted, waypoints as published" else ", coordinates coarsened"),
      url = "https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.16",
      reference = CITATION, doi_data = "10.25494/P6/MLPA_kelpforest.16",
      original_license = "CC BY 4.0 (EML intellectualRights) with data-use requests; redistribution permitted by the PIs on condition that their statement ships with the data",
      derived_license = "CC-BY-4.0",
      notes = paste("Author condition:", PERMISSION, "Do not include an email address; contact via the landing page."),
      source_via = "DataONE CA_OPC member node (cn.dataone.org resolve), version .16; anonymous")
    stage_tag_row(TABLE, ds, taxon_group = if (is_fish) "Fish" else "Multiple",
      model_family = "N-mixture (community counts, multi-season)", sampling_protocol = "visual_census",
      design = sprintf("Multi-season (27 years x random transects per site x depth zone)%s", if (is_fish) "; bottom, midwater and canopy levels" else ""),
      realm = "Marine", country = "USA", coordinates = if (exact) "As published" else "Coarsened (0.1 deg)",
      notes = paste0("Author condition: the PIs' collaboration / contact statement ships with the data (notes, intellectualRights.note). ",
                     if (is_fish) "Kelp forest fish UVC." else "Kelp forest benthic swaths (invertebrates and kelps)."),
      status = "tagged")
    rm(units, st); gc(FALSE)
  }
}

# ---------------------------------------------------------------- run
fish <- read_fish()
swath <- read_swath()
all_sites <- sort(unique(c(fish$site, swath$site)))
stopifnot(length(all_sites) <= 999, all(all_sites %in% sites$site))
PF <- prepare(fish, "FISH"); rm(fish); gc(FALSE)
PS <- prepare(swath, "SWATH"); rm(swath); gc(FALSE)
stopifnot(nrow(PF$sv) == 96570L, nrow(PS$sv) + PS$ns$protocol_dropped == 19457L)
emit(PS, "swath")
emit(PF, "fish")
