#!/usr/bin/env Rscript
# Tables: carr_2026_pisco_oregon_fish_count (coarsened) and carr_2026_pisco_oregon_fish_exact_count
#         (E7.3 sibling without the flagged taxa); carr_2026_pisco_oregon_swath_count (coarsened) and
#         carr_2026_pisco_oregon_swath_exact_count. The Oregon surveys of the PISCO kelp forest deposit.
# Source: DataONE / PISCO member node (urn:node:PISCO), "PISCO Kelp Forest Community Surveys",
#         doi:10.6085/AA/PISCO_kelpforest.1.11 (EML pubDate 2026-01-15; the newest version on
#         2026-12-19, nothing obsoletes it), Carr, Caselle, Malone, Parsons-Field, Seeto.
#         https://data.piscoweb.org/metacatui/view/doi%3A10.6085%2FAA%2FPISCO_kelpforest.1.11
#         Licence as shown in the EML intellectualRights: "This information is released under the
#         Creative Commons license - Attribution - CC BY (https://creativecommons.org/licenses/by/4.0/)",
#         with the same data-use requests as the MLPA dataset; the abstract asks users to "discuss your
#         analyses with the dataset authors", held (2026-11-06) until the authors replied.
# PERMISSION: D. Malone, for the PIs M. Carr and J. Caselle, email to B. Domingue, 2026-11-26: inclusion
#         is fine provided this statement ships with the data, verbatim (in __dataset.json
#         intellectualRights.note and notes, and the dictionary notes):
#         "We strongly encourage collaboration with the scientists who collect and manage these data
#         and co-authorship when appropriate, and request that data users contact the dataset authors
#         to minimize duplicative efforts. The Data users should realize that these data are likely
#         being actively used by others for ongoing research and that coordination may be necessary to
#         prevent duplicate publication. Contact info and more details available here:
#         https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.12"
#         Malone: the PISCO dataset is frozen; it covers UCSC and UCSB, including Oregon 2002-2012
#         (the files hold Oregon surveys in 2001-2004 and 2010-2011); everything Californian in it is
#         superseded by the integrated MLPA dataset (caselle_2026_mlpa_kelp_*), so only the Oregon
#         surveys are built here.
# Paper:  none; the deposited methods document (PISCO_kelpforest_methods.1.11.pdf) and EML.
# Data:   (Oregon rows: method SBTL_FISH_OREGON / SBTL_SWATH_OREGON, campus UCSC)
#   PISCO_kelpforest_fish.1.11.csv (446,881 rows; 2,027 Oregon): a record table, one row per transect x
#     level x classcode x length x sex where fish were seen; empty transects carry a NO_ORG row ("no
#     organisms present"). Columns as the MLPA fish file, with row_weight_g for biomass. Oregon: 717
#     transect keys (site x zone x level x transect x date) on 28 sites; 38 keys hold two divers' rows
#     with different visibility / depth (two transects sharing a label), so a transect is the key x
#     diver; 5 canopy rows of 2002 have no zone.
#   PISCO_kelpforest_swath.1.11.csv (285,808 rows; 2,303 Oregon): one row per transect x classcode (x
#     size) with a count > 0 (2 Oregon rows are 0); 186 Oregon transects on 30 sites; 68 hold two divers'
#     rows (algae and invertebrates counted by different divers on one transect).
#   PISCO_kelpforest_taxon_table.1.11.csv: names, WoRMS ids and LOOKED<year> for the UCSC and UCSB
#     programmes; it has no Oregon list, and lacks some codes of the Oregon lists, so names are taken from
#     the integrated table too. The Oregon lists (campus OREGON, LOOKED1999-2025) are in the
#     same PIs' integrated taxon table, MLPA_kelpforest_taxon_table.16.csv (doi:10.25494/P6/
#     MLPA_kelpforest.16), which is read for them; every Oregon code is on the Oregon list of its year
#     (asserted).
#   PISCO_kelpforest_site_table.1.11.csv: campus x method x year x site, latitude / longitude (4-6
#     decimals), MPA name, type and status. UPC, size-frequency and quadrat files: not built.
# Mapping: as data/caselle_2026_mlpa_kelp_count.R. unit = site x depth zone, cluster_id = site,
#   period = survey_year (2001 = 1 ... 2011 = 11; only 2001-2004 and 2010-2011 have surveys), occasion =
#   a transect (fish: key x diver, ordered by date, level, transect, diver) of the unit-year, spatial,
#   closed. taxon = classcode, y = individuals (sum over length / sex rows); zeros for every code on the
#   Oregon list of that year at every transect: the deposit is a record table, a transect exists where
#   it has rows (NO_ORG included), so surveyEvidence = row_presence; the list is the PIs' LOOKED record
#   (taxonInclusion = target). The Oregon list is the same for all Oregon surveys of a year, so no
#   __survey_taxa is needed unless the year's lists differ (they do: 2010-2011 add a code; the table is
#   one protocol, so __survey_taxa keyed by period carries them, E4.2). Swath transects with no row at
#   all would be missing (no NO_ORG marker in the Oregon swath rows).
#   E7: site coordinates to 4-6 decimals and flagged taxa on the lists (IUCN CR / EN / VU via GBIF:
#   e.g. sunflower star, pinto abalone, bocaccio), so each protocol ships coarsened under its own name
#   with sequential site codes, and an _exact sibling without the flagged taxa (E7.3, E7.4).
#   Not shipped: lengths and row_weight_g (biomass derived from lengths); sizes; site_name_old, notes;
#   NO_ORG; ACAHIP and HEDSES (on the Oregon swath lists, no name in the taxon table); the 5 fish rows with no zone (their transects: the unit is unknown); Californian surveys
#   (superseded by the MLPA dataset, per the PIs); UPC, size-frequency and quadrat files.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
DEP <- "carr_2026_pisco_kelp"
P_BASE <- "https://cn.dataone.org/cn/v2/resolve/doi:10.6085/AA/PISCO_kelpforest"
pget <- function(stem, ext = "csv") download_cached(sprintf("%s_%s.1.11", P_BASE, stem), DEP, sprintf("PISCO_kelpforest_%s.1.11.%s", stem, ext))
eml_f <- download_cached("https://cn.dataone.org/cn/v2/object/doi:10.6085%2FAA%2FPISCO_kelpforest.1.11", DEP, "PISCO_kelpforest.1.11.eml.xml")
eml <- paste(readLines(eml_f, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
eml_flat <- gsub("\\s+", " ", eml)
stopifnot(grepl("Creative Commons license - Attribution - CC BY (https://creativecommons.org/licenses/by/4.0/)", eml_flat, fixed = TRUE),
          grepl("<pubDate>2026-01-15</pubDate>", eml, fixed = TRUE))
nrec <- function(obj) as.integer(sub(".*?<numberOfRecords>([0-9]+)</numberOfRecords>.*", "\\1",
                                     regmatches(eml, regexpr(sprintf("<objectName>%s</objectName>.*?</dataTable>", obj), eml, perl = TRUE)), perl = TRUE))
mlpa_tx_f <- download_cached("https://cn.dataone.org/cn/v2/resolve/doi:10.25494/P6/MLPA_kelpforest_taxon_table.16", DEP,
                             "MLPA_kelpforest_taxon_table.16.csv")

STATEMENT <- paste("We strongly encourage collaboration with the scientists who collect and manage these data and co-authorship",
  "when appropriate, and request that data users contact the dataset authors to minimize duplicative efforts. The Data",
  "users should realize that these data are likely being actively used by others for ongoing research and that",
  "coordination may be necessary to prevent duplicate publication. Contact info and more details available here:",
  "https://opc.dataone.org/view/doi:10.25494/P6/MLPA_kelpforest.12")
PERMISSION <- paste0("Redistributed with the permission of the dataset's PIs (D. Malone for M. Carr and J. Caselle, email to B. Domingue, 2026-11-26), ",
                     "on condition that this statement ships with the data: \"", STATEMENT, "\"")
CITATION <- paste("Carr, M. H., Caselle, J. E., Malone, D. P., Parsons-Field, A., & Seeto, K. D. (2026). PISCO Kelp Forest Community",
                  "Surveys. Partnership for Interdisciplinary Studies of Coastal Oceans (PISCO). doi:10.6085/AA/PISCO_kelpforest.1.11")

# ---------------------------------------------------------------- lookups
ptx <- fread(pget("taxon_table"), na.strings = c("NA", ""), encoding = "UTF-8")
mtx <- fread(mlpa_tx_f, na.strings = c("NA", ""), encoding = "UTF-8")
for (dt in list(ptx, mtx)) for (cc in names(dt)) if (is.character(dt[[cc]])) set(dt, which(dt[[cc]] == "NA"), cc, NA_character_)   # quoted "NA" = missing
stopifnot(nrow(ptx) == nrec("PISCO_kelpforest_taxon_table.1.11.csv"), nrow(mtx) == 1665L, !"OREGON" %in% ptx$campus)
yrs <- 1999:2025
looked_or <- function(type) {
  l <- melt(mtx[campus == "OREGON" & sample_type == type], id.vars = "classcode", measure.vars = paste0("LOOKED", yrs), value.name = "looked")
  stopifnot(all(l$looked %in% c("yes", "no")))
  l[looked == "yes", .(classcode, survey_year = as.integer(sub("LOOKED", "", variable)))]
}
pst <- fread(pget("site_table"), na.strings = c("NA", ""), encoding = "UTF-8")
stopifnot(nrow(pst) == nrec("PISCO_kelpforest_site_table.1.11.csv"))
pst <- pst[grepl("OREGON", method)]
stopifnot(pst[, uniqueN(paste(latitude, longitude)), by = site][, all(V1 == 1)],
          pst[, .(a = uniqueN(MPA_Name), b = uniqueN(mpa_type), c = uniqueN(site_status)), by = site][, all(a == 1 & b == 1 & c == 1)])
sites <- unique(pst[, .(site, lat = latitude, lon = longitude, mpa = MPA_Name, mpa_type, status = site_status)])

# ---------------------------------------------------------------- taxa (as the MLPA script; names from the PISCO table)
DROP_CODES <- c(NO_ORG = "the 'no organisms present' marker of an empty transect, not a taxon",
                ACAHIP = "no name in the taxon table (an unidentified alga recorded once in Oregon, 2002)",
                HEDSES = "no name in the taxon table ('looked for only on Oregon surveys ~2003')")
taxa_for <- function(type, codes) {
  # names from the Oregon rows of the PIs' integrated taxon table (the Oregon lists include codes the PISCO
  # table does not hold); where the PISCO table has the code, its name is the same (asserted)
  t <- mtx[sample_type == type & campus == "OREGON" & classcode %in% codes]
  stopifnot(setequal(t$classcode, codes), !anyDuplicated(t$classcode))
  p2 <- unique(ptx[sample_type == type & classcode %in% codes, .(classcode, sd2 = species_definition)])
  p2 <- p2[, .SD[1], by = classcode]
  chk <- merge(t[, .(classcode, species_definition)], p2, by = "classcode")
  cat(sprintf("  %s: %d of %d codes also in the PISCO taxon table; %d with a different name: %s\n", type, nrow(chk), length(codes),
              chk[species_definition != sd2, .N], paste(chk[species_definition != sd2, sprintf("%s (%s / %s)", classcode, species_definition, sd2)], collapse = "; ")))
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
  members <- function(d) {
    if (!grepl("/", d)) return(character())
    parts <- strsplit(d, "/")[[1]]; g <- sub(" .*", "", parts[1])
    vapply(parts, function(p) if (grepl("^[A-Z]", p)) p else paste(g, p), "")
  }
  t[, memb := lapply(def, members)]
  nokey <- t[rank %in% c("unranked", "species complex", "genus complex"), classcode]
  rem <- t[, fifelse(rank %in% c("species complex", "genus complex"),
                     sprintf("Recorded by the source as one group (%s); no single GBIF taxon", def),
                     fifelse(rank == "unranked", sprintf("%s: the source's code for records not identified further; no GBIF taxon", def), NA_character_))]
  out <- make_taxa(t$classcode, t$sci, vernacularName = t$common_name, taxonRank = t$rank, lookupName = t$look,
                   exact = FALSE, no_key = nokey, taxonRemarks = rem, lifeStage = t$stage,
                   taxon_worms_id = t$taxonomic_id, taxon_kingdom = t$Kingdom, taxon_phylum = t$Phylum,
                   taxon_class = t$Class, taxon_order = t$Order, taxon_family = t$Family)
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
    m <- m[lengths(strsplit(m, " ")) == 2]
    if (!length(m)) return(NA_character_)
    k <- vapply(m, function(s) { g <- gbif_taxon(s); if (identical(g$matchType, "EXACT") && identical(g$rank, "species")) iucn_category(g$taxonID, s) else NA_character_ }, "")
    hit <- !is.na(k) & k %in% c("CR", "EN", "VU")
    if (any(hit)) paste(sprintf("%s %s", m[hit], k[hit]), collapse = "; ") else NA_character_
  }
  out[, member_flag := vapply(t$memb[match(taxon, t$classcode)], memb_cat, "")]
  out[]
}
flag_of <- function(taxa) {
  f <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU") | !is.na(member_flag), taxon]
  if ("HALSPP" %in% taxa$taxon) f <- union(f, "HALSPP")
  f
}

# ---------------------------------------------------------------- data
read_or <- function(type) {
  f <- fread(pget(tolower(type)), na.strings = c("NA", ""), encoding = "UTF-8")
  stopifnot(nrow(f) == nrec(sprintf("PISCO_kelpforest_%s.1.11.csv", tolower(type))))
  f <- f[method == sprintf("SBTL_%s_OREGON", type)]
  stopifnot(nrow(f) == if (type == "FISH") 2027L else 2303L, all(f$campus == "UCSC"), !anyNA(f$count))
  f
}
obs_all <- sort(unique(na.omit(c(read_or("FISH")$observer, read_or("SWATH")$observer))))
obs_id <- setNames(sprintf("d%02d", seq_along(obs_all)), obs_all)
all_sites <- NULL
site_code <- function(s) sprintf("s%02d", match(s, all_sites))
zone_tok <- function(z) gsub(" ", "_", z)

prepare <- function(d, type) {
  lk <- looked_or(type)
  d <- merge(d, lk[, .(classcode, survey_year, looked = TRUE)], by = c("classcode", "survey_year"), all.x = TRUE)
  stopifnot(all(d$looked %in% TRUE))           # every Oregon row is on its year's Oregon list
  ns <- list()
  if (type == "FISH") {
    stopifnot(d[is.na(zone), .N] == 5L, d[is.na(zone), all(level == "CAN" & survey_year == 2002)])
    key <- c("survey_year", "year", "month", "day", "site", "zone", "level", "transect", "observer")
    stopifnot(!anyNA(d$observer))
  } else key <- c("survey_year", "year", "month", "day", "site", "zone", "transect")
  d[, tid := .GRP, by = key]
  nozone <- unique(d[is.na(zone), tid])
  ns$nozone <- list(transects = length(nozone), rows = d[tid %in% nozone, .N], fish = d[tid %in% nozone, sum(count)])
  d <- d[!tid %in% nozone]
  if (type == "FISH") {
    stopifnot(d[, lapply(.SD, uniqueN), by = tid, .SDcols = c("depth", "vis", "temp", "surge", "pctcnpy")][, all(depth == 1 & vis == 1 & temp == 1 & surge == 1 & pctcnpy == 1)])
    sv <- d[!duplicated(tid), c("tid", key, "depth", "vis", "temp", "surge", "pctcnpy"), with = FALSE]
    sv[, observer := unname(obs_id[observer])]
  } else {
    sv <- d[!duplicated(tid), c("tid", key), with = FALSE]
    o <- d[, .(observer = paste(sort(unique(obs_id[observer[!is.na(observer)]])), collapse = "+"),
               dmin = suppressWarnings(min(depth, na.rm = TRUE)), dmax = suppressWarnings(max(depth, na.rm = TRUE))), by = tid]
    o[!is.finite(dmin), `:=`(dmin = NA_real_, dmax = NA_real_)]; o[observer == "", observer := NA_character_]
    sv <- merge(sv, o, by = "tid")
  }
  ag <- d[!classcode %in% names(DROP_CODES),
          c(list(y = sum(count)),
            if (type == "FISH") list(n_female = sum(count[sex %in% "FEMALE"]), n_male = sum(count[sex %in% "MALE"]),
                                     n_transitional = sum(count[sex %in% "TRANSITIONAL"]), n_juvenile = sum(count[sex %in% "JUVENILE"]))),
          by = .(tid, classcode)]
  ns$dropped <- d[classcode %in% c("ACAHIP", "HEDSES"), .(rows = .N, total = sum(count)), by = classcode]
  ns$no_org <- d[classcode == "NO_ORG", .(rows = .N, transects = uniqueN(tid), only_row = sum(!tid %in% ag$tid))]
  sv[, date := as.IDate(sprintf("%04d-%02d-%02d", year, month, day))]
  stopifnot(!anyNA(sv$date), all(sv$year == sv$survey_year), all(sv$site %in% sites$site))
  sv[, period := survey_year - 2000L]
  sv[, `:=`(unit_x = paste(site, zone_tok(zone), sep = "_"), unit_c = paste(site_code(site), zone_tok(zone), sep = "_"))]
  ord <- if (type == "FISH") c("unit_x", "period", "date", "level", "transect", "observer") else c("unit_x", "period", "date", "transect")
  setorderv(sv, ord)
  sv[, occasion := seq_len(.N), by = .(unit_x, period)]
  stopifnot(!anyDuplicated(sv[, .(unit_x, period, occasion)]))
  lk <- lk[!classcode %in% names(DROP_CODES) & survey_year %in% sv$survey_year]
  list(sv = sv, ag = ag, lk = lk, ns = ns, type = type)
}

make_long <- function(P, exact, codes) {
  lk <- P$lk[classcode %in% codes]
  long <- merge(P$sv, lk, by = "survey_year", allow.cartesian = TRUE)
  long <- merge(long, P$ag, by = c("tid", "classcode"), all.x = TRUE)
  stopifnot(nrow(P$ag[classcode %in% codes & tid %in% P$sv$tid]) == nrow(long[!is.na(y)]))
  for (c in intersect(c("y", "n_female", "n_male", "n_transitional", "n_juvenile"), names(long))) set(long, which(is.na(long[[c]])), c, 0L)
  out <- long[, .(unit = if (exact) unit_x else unit_c, taxon = classcode, y = as.integer(y), period, occasion,
                  date = as.character(date), observer, cluster_id = if (exact) site else site_code(site))]
  if (P$type == "FISH") {
    out[, `:=`(obs_level = long$level, obs_transect = as.character(long$transect), obs_depth_m = long$depth,
               obs_visibility_m = long$vis, obs_temperature_c = long$temp, obs_surge = tolower(long$surge),
               obs_kelp_class = long$pctcnpy, obs_n_female = as.integer(long$n_female), obs_n_male = as.integer(long$n_male),
               obs_n_transitional = as.integer(long$n_transitional), obs_n_juvenile = as.integer(long$n_juvenile))]
  } else out[, `:=`(obs_transect = as.character(long$transect), obs_depth_min_m = long$dmin, obs_depth_max_m = long$dmax)]
  out
}

emit <- function(P, label) {
  codes <- sort(unique(P$lk$classcode))
  taxa <- taxa_for(P$type, codes)
  flagged <- flag_of(taxa)
  ftab <- taxa[taxon %in% flagged, .(taxon, scientificName, why = fifelse(taxon_iucnCategory %in% c("CR", "EN", "VU"), taxon_iucnCategory,
                                                                          fifelse(is.na(member_flag), "Haliotis spp.: congeners CR/EN", member_flag)))]
  cat(sprintf("  %s flagged (%d): %s\n", label, nrow(ftab), paste(sprintf("%s %s (%s)", ftab$taxon, ftab$scientificName, ftab$why), collapse = "; ")))
  stopifnot(nrow(ftab) >= 1)
  per <- P$sv[, .(period_year = survey_year[1], period_n_units = uniqueN(unit_x), period_n_transects = .N), by = period][order(period)]
  is_fish <- P$type == "FISH"
  for (exact in c(FALSE, TRUE)) {
    TABLE <- sprintf("carr_2026_pisco_oregon_%s_%scount", label, if (exact) "exact_" else "")
    tx_k <- copy(if (exact) taxa[!taxon %in% flagged] else taxa)[, member_flag := NULL]
    long <- make_long(P, exact, tx_k$taxon)
    u <- merge(unique(P$sv[, .(unit_c, unit_x, site, zone)]), sites, by = "site")
    units <- if (exact) u[, .(unit = unit_x, unit_site = site, unit_zone = zone, unit_mpa_name = mpa, unit_mpa_type = mpa_type,
                              unit_mpa_status = status, unit_decimalLatitude = lat, unit_decimalLongitude = lon)][order(unit)]
             else { cc <- coarsen_coords(u$lat, u$lon)
                    u[, .(unit = unit_c, unit_site = site_code(site), unit_zone = zone, unit_mpa_type = mpa_type, unit_mpa_status = status,
                          unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon, unit_coordinateUncertaintyInMeters = cc$uncertainty_m)][order(unit)] }
    st <- unique(long[, .(period, taxon)])
    one_list <- P$lk[classcode %in% tx_k$taxon, uniqueN(paste(sort(classcode), collapse = ",")), by = survey_year][, uniqueN(V1)] == 1 &&
                P$lk[classcode %in% tx_k$taxon, .N, by = survey_year][, uniqueN(N)] == 1
    coarse <- if (exact) list(value = FALSE, method = sprintf("Site coordinates as published (4-6 decimals); the %d flagged taxa (%s) are not in this table (E7.3); site and MPA names kept", nrow(ftab), paste(ftab$taxon, collapse = ", ")))
              else list(value = TRUE, rule = "taxon", method = sprintf("Site coordinates (4-6 decimals) generalised to the 0.1 degree cell centre with coarsen_coords(), uncertainty = cell half-diagonal; site names replaced by sequential codes s01-s%02d and MPA names not shipped (E7.4). Flagged taxa: %s", length(all_sites),
                                                                       paste(sprintf("%s %s (%s)", ftab$taxon, ftab$scientificName, ftab$why), collapse = "; ")))
    dataset <- list(
      title = sprintf("Kelp forest %s counts on transects at %d sites on the southern and central Oregon coast, 2001-2011 (PISCO)%s",
                      if (is_fish) "fish" else "macroinvertebrate and macroalga", uniqueN(P$sv$site),
                      if (exact) " (without IUCN-threatened taxa, coordinates as published)" else ""),
      creator = "Carr, Mark H.; Caselle, Jennifer E.; Malone, Daniel P.; Parsons-Field, Avrey; Seeto, Katelin D.",
      pubDate = "2026", doi = "10.6085/AA/PISCO_kelpforest.1.11",
      sourceURL = "https://data.piscoweb.org/metacatui/view/doi%3A10.6085%2FAA%2FPISCO_kelpforest.1.11",
      citation = CITATION,
      intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/", note = PERMISSION),
      abstract = sprintf("The Oregon surveys of PISCO's kelp forest monitoring (UC Santa Cruz), 2001-2004 and 2010-2011, from the frozen PISCO deposit (its Californian surveys are superseded by the integrated MLPA dataset, built as caselle_2026_mlpa_kelp_*). %s Depth zones per site are sampled with transects laid at random along the zone's isobath. %d transects%s, %d site x zone units, %d codes on the Oregon lists. One row per transect x code on the Oregon list of that year, y = individuals counted.%s",
                         if (is_fish) "SCUBA counts of conspicuous fishes on bottom, midwater and canopy transects." else "SCUBA counts of conspicuous macroinvertebrates and kelps on benthic swaths.",
                         nrow(P$sv), if (is_fish) " x levels" else "", uniqueN(P$sv$unit_x), uniqueN(tx_k$taxon),
                         if (exact) sprintf(" This table omits the %d flagged taxa so that site coordinates and names ship as published.", nrow(ftab)) else ""),
      samplingProtocol = if (is_fish) "Fish transects: 2 m wide x 2 m tall x 30 m long volumes counted by SCUBA divers along the reef surface (BOT), in midwater (MID) and under the canopy (CAN); transects end to end along isobaths in two to four depth zones per site; total length to 1 cm, depth, visibility, temperature and surge recorded (PISCO methods document)."
                         else "Benthic swaths: conspicuous macroinvertebrates and kelps (> 2.5 cm) counted by SCUBA divers in 2 m x 30 m bands along isobaths in two to three depth zones per site; urchins subsampled at high density; kelps counted above size cut-offs (PISCO methods document).",
      samplingProtocolCode = "visual_census",
      surveyEvidence = "row_presence",
      surveyEvidenceNote = sprintf("A record table: a transect exists where it has rows%s. Zeros are the codes on the Oregon list of that year (LOOKED<year> of campus OREGON in the PIs' integrated taxon table, doi:10.25494/P6/MLPA_kelpforest.16) not recorded on the transect; every Oregon record is of a listed code (asserted).%s",
                                   if (is_fish) sprintf(" (the source marks an empty transect with a NO_ORG row: %d transects)", P$ns$no_org$only_row) else "",
                                   if (is_fish) "" else " The Oregon swath rows carry no empty-transect marker, so a transect on which nothing was counted would be missing (unlikely: the median transect has 11 records)."),
      responseType = "count", unitKind = "site", closure = "closed",
      closureNote = sprintf("period = survey year; occasion = a transect%s of the site x depth-zone unit in that year, placed at random along the zone's isobath (not fixed between years); spatial replicates of one zone in one season.%s",
                            if (is_fish) " level (two divers' rows under one transect label are two transects)" else "",
                            if (is_fish) " Bottom and midwater levels of a transect are counted side by side (obs_level)." else ""),
      occasionKind = "spatial", periodKind = "year_or_season", taxonInclusion = "target",
      geographicCoverage = sprintf("Southern and central Oregon coast, USA (Redfish Rocks / Port Orford and Otter Rock / Depoe Bay areas); %d sites, %s", uniqueN(P$sv$site),
                                   if (exact) "coordinates as published" else "coordinates coarsened to 0.1 degree cells"),
      temporalCoverage = sprintf("%s/%s", format(min(P$sv$date), "%Y-%m"), format(max(P$sv$date), "%Y-%m")),
      coordinatesCoarsened = coarse,
      covariateNote = if (is_fish) "obs_level BOT / MID / CAN; obs_transect the source's label; obs_depth_m, obs_visibility_m, obs_temperature_c, obs_surge, obs_kelp_class (0-3: 0, 1-33, 34-66, 67-100 percent of the volume occupied by kelp); obs_n_female / male / transitional / juvenile: individuals of the code in each recorded sex class; observer: pseudonymous diver id. __units: zone, MPA name (exact only), type and status, coordinates."
                      else "obs_transect the source's label; obs_depth_min_m / obs_depth_max_m: depths recorded on the transect's rows; observer: pseudonymous ids of the transect's divers joined by '+'. __units: zone, MPA name (exact only), type and status, coordinates.",
      notShipped = c(
        list(`Californian surveys` = "superseded by the integrated MLPA dataset (caselle_2026_mlpa_kelp_*), as the PIs said; only method SBTL_*_OREGON rows are used",
             NO_ORG = sprintf("%d rows: the empty-transect marker, not a taxon (the transects are kept)", P$ns$no_org$rows)),
        if (!is_fish) list(`ACAHIP, HEDSES` = sprintf("codes on the Oregon swath lists with no name in the taxon table (no rows, no zeros); records: %s",
                                        if (nrow(P$ns$dropped)) paste(sprintf("%s %d rows, %d counted", P$ns$dropped$classcode, P$ns$dropped$rows, P$ns$dropped$total), collapse = "; ") else "none")),
        if (P$ns$nozone$transects) list(`rows with no zone` = sprintf("%d canopy rows of 2002 (%d transects, %d fish) have no zone, so no unit", P$ns$nozone$rows, P$ns$nozone$transects, P$ns$nozone$fish)),
        if (is_fish) list(`fish_tl, min_tl, max_tl, row_weight_g` = "lengths and the biomass derived from them; at the source")
        else list(`size, disease` = "sizes, stipe counts and disease states; at the source"),
        list(`site_name_old, notes` = "historical site names and free text", observer = "diver names replaced by pseudonymous ids",
             `UPC, size-frequency, quadrat files` = "not built (percent cover; size measurements; quadrats only in southern California)"),
        if (!exact) list(`unit_mpa_name, site names` = sprintf("place names (E7.4); in %s", sub("_count$", "_exact_count", TABLE)))
        else list(`flagged taxa` = sprintf("%s: in %s only, whose coordinates are coarsened", paste(ftab$taxon, collapse = ", "), sub("_exact_count$", "_count", TABLE)))),
      notes = paste0(if (exact) sprintf("E7.3 sibling of %s without the flagged taxa. ", sub("_exact_count$", "_count", TABLE)) else "",
                     "Author condition: ", PERMISSION, " ",
                     "Unit = site x depth zone, transects as spatial replicates. The Oregon taxon lists come from the PIs' integrated MLPA taxon table (version .16), since the PISCO taxon table has none."))
    ds <- write_table(long, TABLE, dataset, taxa = tx_k, periods = per, units = units,
                      survey_taxa = if (one_list) NULL else st, script = "data/carr_2026_pisco_oregon_count.R")
    stage_dict_row(TABLE,
      description = sprintf("Diver %s counts on random transects within depth zones of %d kelp forest sites on the Oregon coast (PISCO, UC Santa Cruz), 2001-2004 and 2010-2011; site x zone units, transects as spatial replicates%s.",
                            if (is_fish) "fish" else "benthic swath (macroinvertebrate and kelp)", uniqueN(P$sv$site),
                            if (exact) ", IUCN-threatened taxa omitted, coordinates as published" else ", coordinates coarsened"),
      url = "https://data.piscoweb.org/metacatui/view/doi%3A10.6085%2FAA%2FPISCO_kelpforest.1.11",
      reference = CITATION, doi_data = "10.6085/AA/PISCO_kelpforest.1.11",
      original_license = "CC BY 4.0 (EML intellectualRights) with data-use requests; redistribution permitted by the PIs on condition that their statement ships with the data",
      derived_license = "CC-BY-4.0",
      notes = paste("Author condition:", PERMISSION, "Oregon surveys only; Californian surveys are in caselle_2026_mlpa_kelp_*."),
      source_via = "DataONE PISCO member node (cn.dataone.org resolve), version 1.11; Oregon taxon lists from doi:10.25494/P6/MLPA_kelpforest.16; anonymous")
    stage_tag_row(TABLE, ds, taxon_group = if (is_fish) "Fish" else "Multiple",
      model_family = "N-mixture (community counts, multi-season)", sampling_protocol = "visual_census",
      design = sprintf("Multi-season (6 years x random transects per site x depth zone)%s", if (is_fish) "; bottom, midwater and canopy levels" else ""),
      realm = "Marine", country = "USA", coordinates = if (exact) "As published" else "Coarsened (0.1 deg)",
      notes = paste0("Author condition: the PIs' collaboration / contact statement ships with the data. Oregon only. ",
                     if (is_fish) "Kelp forest fish UVC." else "Kelp forest benthic swaths."),
      status = "tagged")
  }
}

fish <- read_or("FISH"); swath <- read_or("SWATH")
all_sites <- sort(unique(c(fish$site, swath$site)))
PF <- prepare(fish, "FISH"); PS <- prepare(swath, "SWATH")
stopifnot(nrow(PS$sv) == 186L, nrow(PF$sv) == 717L + 38L - PF$ns$nozone$transects)
emit(PS, "swath")
emit(PF, "fish")
