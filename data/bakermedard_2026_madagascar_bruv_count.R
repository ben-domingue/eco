#!/usr/bin/env Rscript
# Table:  bakermedard_2026_madagascar_bruv_count
# Source: figshare, doi:10.6084/m9.figshare.35470519.v1, published 2026-12-22. The figshare API returns an empty licence field;
#         DataCite's record for the DOI gives CC BY 4.0.
#   Environmental and Seasonal Drivers of Reef Fish Diversity in Marine Protected Areas of Madagascar Data & Metadata.
# Paper:  the article the deposit accompanies was not found in Crossref by title (2026-12-23); design from the deposit's
#         workbook (README, Methods, Variables, Codes) and abstract.
# Data:   one CSV of 8,571 records (one per sighting: time stamp in the video, taxon, Number of individuals, certainty and photo
#         quality scores) with date, region, village, site, drop, reserve, depth, SST, Secchi visibility and camera; one workbook
#         of metadata.
# Survey set (row_presence): a drop with no fish has its own row, Taxon "No species" (7 drops). Drops are numbered from 1
#   within a village-day, and the numbers have no gap except at Antaravy (2024-01-31 drop 6; 2024-02-01 drops 1-3; asserted),
#   so elsewhere no drop is missing between recorded ones. 270 drops. The abstract analyses 252 drops of
#   2023-2024 at 82 sites in 130 sampling events; 2023-2024 here holds 262 drops, all shipped.
# Mapping: unit = village x site (the README: the same site name occurs in several villages); period = survey month (14
#   months); occasion = the site's drops in that month, in order of day and drop number; taxon = the source's `Taxon`; y = MaxN, the
#   largest Number in any record of the taxon in the drop (the source's own definition of MaxN). A taxon in no record of a drop is
#   y = 0. For three taxon-drops the only record has no count or a count of 0; the taxon was seen, so y = 1 with
#   obs_count_unrecorded = 1.
#   Source slips resolved here (asserted): region NW on five Ambavarano drops and NE on six Maromena drops, which contradict the
#   villages' other drops (unit_region is the village's majority); site "Plaque be" is "Plaque Be" (same village and day); depth,
#   SST or visibility that change within a drop (two or three drops each, spreadsheet fill-down) take the drop's most frequent
#   value. Near-identical site names (Anadovoky / Anadovoke and four other pairs) are kept apart, as the source does.
#   Taxa: fish only, the group the methods say was identified and counted. Names as deposited; letter case fixed in one.
#   Humphead wrasse (Cheilinus undulatus, IUCN EN) is recorded and the units are named fishing spots, so units are coded
#   village + number (in alphabetical order of site name) and site names are not shipped. No coordinates are deposited.
# Not shipped: site names; records of turtles, octopus, mantis shrimp, a shrimp and people; one "Mucous cocoon"; per-sighting
#   time stamps, certainty and quality scores; camera and video numbers.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "bakermedard_2026_madagascar_bruv_count"
f <- download_cached("https://ndownloader.figshare.com/files/72930139", TABLE,
                     filename = "Baker-Médard et al. 2026 Environmental Seasonal Drivers Reef Fish Diversity in MPA Madagascar_BRUV Raw.csv")
d <- fread(f, encoding = "UTF-8"); setnames(d, make.names(names(d)))
stopifnot(nrow(d) == 8571L, !anyNA(d[, .(Year, Month, Day, Region, Village, Site, Drop, Reserve, Depth)]), all(d$Reserve %in% c("Inside", "Outside")))
stopifnot(d[Site == "Plaque be", uniqueN(paste(Village, Year, Month, Day))] == 1L)
d[Site == "Plaque be", Site := "Plaque Be"]
d[, Taxon := sub("^PLect", "Plect", Taxon)]
mode1 <- function(x) { x <- x[!is.na(x)]; if (!length(x)) x[NA_integer_] else { u <- unique(x); u[which.max(tabulate(match(x, u)))] } }
d[, date := sprintf("%d-%02d-%02d", Year, Month, Day)]
drops <- d[, .(reg = Region[1], nr = uniqueN(Region), nres = uniqueN(Reserve), ndep = uniqueN(Depth), nsst = uniqueN(SST), nvis = uniqueN(Visibility.Secchi),
               depth = mode1(Depth), sst = mode1(SST), vis = mode1(Visibility.Secchi), inside = as.integer(Reserve[1] == "Inside")), by = .(Village, Site, date, Drop)]
stopifnot(nrow(drops) == 270L, all(drops$nr == 1L), all(drops$nres == 1L), sum(drops$ndep > 1L) == 3L, sum(drops$nsst > 1L) == 2L, sum(drops$nvis > 1L) == 2L,
          sum(drops$date >= "2023") == 262L)
gap <- drops[, .(miss = list(setdiff(seq_len(max(Drop)), Drop))), by = .(Village, date)][lengths(miss) > 0L]
gap <- gap[!(Village == "Anakao" & date == "2023-05-05")]   # numbering carried on from Sarodrano the same day (drops 1-3 there)
stopifnot(nrow(gap) == 2L, all(gap$Village == "Antaravy"), identical(gap[date == "2024-01-31", miss[[1]]], 6L), identical(gap[date == "2024-02-01", miss[[1]]], 1:3))

# region: the village's majority
vr <- drops[, .N, by = .(Village, reg)][order(-N)][, .(region = reg[1], other = sum(N[-1])), by = Village]
stopifnot(vr[other > 0L, setequal(paste(Village, region, other), c("Ambavarano NE 5", "Maromena SW 6"))])

# units: village + number
su <- unique(drops[, .(Village, Site)])
setorder(su, Village, Site)
su[, unit := sprintf("%s_%02d", toupper(gsub("[^A-Za-z]", "", Village)), seq_len(.N)), by = Village]
stopifnot(nrow(su) == 94L, !anyDuplicated(su$unit))
drops <- merge(drops, su, by = c("Village", "Site"))
drops[, ym := substr(date, 1, 7)]
yms <- sort(unique(drops$ym)); stopifnot(length(yms) == 14L)
drops[, period := match(ym, yms)]
setorder(drops, unit, period, date, Drop)
drops[, occasion := seq_len(.N), by = .(unit, period)]
drops[, key := .I]
stopifnot(uniqueN(drops[date >= "2023", .(unit, period)]) == 129L)

# taxa: fish only
other <- c("Chelonia mydas", "Eretmochelys imbricata", "Cheloniidae", "Homo sapiens", "Odontodactylus scyllarus", "Octopus macropus", "Octopus sp.", "Periclimenes sp.", "Mucous cocoon")
stopifnot(all(other %in% d$Taxon), sum(d$Taxon %in% other) == 25L, sum(d$Taxon == "No species") == 7L, all(is.na(d[Taxon == "No species", Number])))
none <- merge(d[Taxon == "No species"], drops, by = c("Village", "Site", "date", "Drop"))$key
r <- merge(d[!Taxon %in% c(other, "No species")], drops[, .(Village, Site, date, Drop, key)], by = c("Village", "Site", "date", "Drop"))
stopifnot(!any(none %in% r$key), nrow(r) == 8571L - 25L - 7L)
cnt <- r[, .(y = suppressWarnings(max(Number, 0L, na.rm = TRUE)), n_records = .N), by = .(key, Taxon)]
cnt[, unrec := as.integer(y == 0L)]
stopifnot(sum(cnt$unrec) == 3L)
cnt[unrec == 1L, y := 1L]

tx <- data.table(sci = sort(unique(cnt$Taxon)))
tx[, rank := fifelse(grepl(" sp\\.$", sci), "genus", fifelse(grepl(" ", sci), "species", "family"))]
w <- function(x, i) vapply(strsplit(x, " "), function(z) if (length(z) >= i) z[i] else "", "")
tx[, taxon := fcase(rank == "species", toupper(paste0(substr(w(sci, 1), 1, 4), substr(w(sci, 2), 1, 4))),
                    rank == "genus", paste0(toupper(w(sci, 1)), "_SP"), default = toupper(sci))]
tx[, k := seq_len(.N), by = taxon]; tx[k > 1L, taxon := paste0(taxon, k)]
stopifnot(!anyDuplicated(tx$taxon))
nm <- sub(" sp\\.$", "", tx$sci)
taxa <- make_taxa(tx$taxon, tx$sci, taxonRank = tx$rank, lookupName = nm, exact = FALSE)
fam <- r[!is.na(Family) & Family != "Unknown", .N, by = .(Taxon, Family)][order(-N)][!duplicated(Taxon)]
taxa[, `:=`(taxon_family = fam$Family[match(scientificName, fam$Taxon)], taxonRemarks = NA_character_)]
# repairs: genera with homonyms by classification hint; spelling differences GBIF resolves to the same epithet; the rest stay without a key
near <- c("Halichoeres hovenii" = "Halichoeres hoeveni")
for (i in which(taxa$gbifMatchType != "EXACT")) {
  sci <- nm[i]
  if (taxa$gbifMatchType[i] == "FUZZY") { taxa[i, taxonRemarks := "GBIF match on a spelling variant of the epithet."]; next }
  h <- gbif_taxon_hinted(sci, list(kingdom = "Animalia", phylum = "Chordata"))
  ok <- identical(h$canonicalName, sci) || (sci %in% names(near) && identical(h$canonicalName, near[[sci]]))
  if (ok && identical(h$rank, tx$rank[i])) taxa[i, `:=`(taxonID = h$taxonID, gbifMatchType = h$matchType, gbifAcceptedName = h$acceptedName,
                                 taxonRemarks = if (sci %in% names(near)) "GBIF match on a spelling variant of the epithet." else NA_character_)]
  else taxa[i, `:=`(taxonID = NA_character_, gbifMatchType = "NONE", gbifAcceptedName = NA_character_, taxonRemarks = "Name as in the source; the GBIF backbone has no match at this rank.")]
}
cat("  no GBIF key:", paste(taxa[is.na(taxonID), scientificName], collapse = "; "), "\n")
stopifnot(sum(is.na(taxa$taxonID)) <= 13L, taxa[gbifMatchType == "FUZZY", .N] <= 17L)

long <- CJ(key = drops$key, Taxon = tx$sci)
long <- merge(long, cnt, by = c("key", "Taxon"), all.x = TRUE)
long[is.na(y), `:=`(y = 0L, n_records = 0L, unrec = 0L)]
long <- cbind(long, drops[long$key, .(unit, period, occasion, date, Village, Drop, inside, depth, sst, vis)])
long[, taxon := tx$taxon[match(Taxon, tx$sci)]]
vis <- suppressWarnings(as.numeric(sub("\\+$", "", long$vis)))
stopifnot(all(long$vis[is.na(vis)] %in% c("*", NA)))
core <- long[, .(unit, taxon, y, period, occasion, date, unit_village = Village, unit_region = vr$region[match(Village, vr$Village)],
                 obs_drop = Drop, obs_in_reserve = inside, obs_depth_m = depth, obs_sst_c = sst, obs_visibility_m = vis,
                 obs_visibility_at_least = as.integer(grepl("\\+$", long$vis)), obs_n_records = n_records, obs_count_unrecorded = unrec)]
core[is.na(obs_visibility_m), obs_visibility_at_least := NA_integer_]
stopifnot(nrow(core) == 270L * nrow(tx), core[, sum(y), by = .(unit, period, occasion)][, sum(V1 == 0L)] == length(none) + length(only_other <- setdiff(drops$key, c(r$key, none))))
cat(sprintf("  %d drops, %d without fish (%d of them with other animals only), %d taxa\n", nrow(drops), length(none) + length(only_other), length(only_other), nrow(tx)))
periods <- data.table(period = seq_along(yms), year = as.integer(substr(yms, 1, 4)), month = as.integer(substr(yms, 6, 7)))
periods <- merge(periods, drops[, .(n_units = uniqueN(unit), n_drops = .N), by = period], by = "period")
NTAX <- nrow(tx)
title <- sprintf("MaxN of %d reef fish taxa in 270 baited remote underwater video drops at 94 sites in Madagascar, 2022-2024", NTAX)
dataset <- list(title = title,
  creator = "Baker-Médard, Merrill; White, Easton; Gyory, Joanna; Haidodiado, Herdinand", pubDate = "2026",
  doi = "10.6084/m9.figshare.35470519.v1", sourceURL = "https://doi.org/10.6084/m9.figshare.35470519.v1",
  citation = "Baker-Médard, M., White, E., Gyory, J., & Haidodiado, H. (2026). Environmental and Seasonal Drivers of Reef Fish Diversity in Marine Protected Areas of Madagascar Data & Metadata [Data set]. figshare. https://doi.org/10.6084/m9.figshare.35470519.v1",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Baited remote underwater video cameras were dropped at reef sites inside and outside marine reserves in the southwest, northeast and northwest of Madagascar between August 2022 and September 2024, to compare fish diversity and abundance by reserve status, season, depth and region. One row per drop and fish taxon, with the largest number of the taxon recorded at one moment (MaxN).",
  samplingProtocol = "Baited remote underwater video (sardine bait used most consistently), 65-minute deployments with the first 5 minutes left out, drops about 200 m apart; fish identified and counted at each appearance; MaxN is the maximum number of a taxon in one frame.",
  samplingProtocolCode = "baited_video", surveyEvidence = "row_presence", responseType = "count", unitKind = "site",
  periodKind = "session", closure = "closed", closureNote = "drops at a site within a month, on the same day at nearly every site: spatial replicates about 200 m apart.",
  occasionKind = "spatial", taxonInclusion = "recorded",
  geographicCoverage = "Coastal reefs near 22 villages in southwest, northeast and northwest Madagascar; no coordinates deposited", temporalCoverage = "2022-08/2024-09",
  covariateNote = "unit: village and a number (site names not shipped). obs_drop: the source's drop number within the day. obs_in_reserve: 1 inside a marine reserve; it varies between drops at some sites. obs_depth_m, obs_sst_c, obs_visibility_m: depth, sea surface temperature, Secchi visibility; obs_visibility_at_least = 1 where the source gives a lower bound (\"8.2+\"). obs_n_records: records of the taxon in the drop. obs_count_unrecorded: 1 where the source records the taxon without a usable count and y is set to 1.",
  notes = sprintf("y is MaxN, not a total count. %d drops have no fish. For three taxon-drops the taxon is recorded with no count (or 0) and y = 1, flagged by obs_count_unrecorded. Drop numbers show drops missing from the deposit on two village-days (Antaravy, 2024-01-31 drop 6 and 2024-02-01 drops 1-3). The authors analyse 252 drops of 2023-2024; all recorded drops are shipped. Some near-identical site names in the source may be the same site and are kept apart. Taxon names are the source's; %d have no GBIF match.", length(none) + length(only_other), sum(is.na(taxa$taxonID))),
  notShipped = list(site_names = "names of the fishing spots (an IUCN EN species, Cheilinus undulatus, is recorded at them)",
                    other_animals = "24 records of turtles, octopus, mantis shrimp, a shrimp and people: the methods describe counts of fish only",
                    cocoon = "one record of a mucous cocoon", records = "time stamp, certainty score, photo quality, camera and video number of each record"))
ds <- write_table(core, TABLE, dataset, taxa = taxa, periods = periods, script = "data/bakermedard_2026_madagascar_bruv_count.R")
stage_dict_row(TABLE, description = paste0(title, ", with reserve status, depth, temperature and visibility per drop."), url = "https://doi.org/10.6084/m9.figshare.35470519.v1",
  reference = "", doi_data = "10.6084/m9.figshare.35470519.v1", original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "MaxN built from per-sighting records. Licence from DataCite (the figshare API field is empty). Site names coded.", source_via = "figshare")
stage_tag_row(TABLE, ds, taxon_group = "Fish", model_family = "Community abundance (N-mixture)", sampling_protocol = "baited_video",
  design = "Multi-session (94 sites, 14 survey months, 1-8 drops per site-month)", realm = "Marine", country = "MDG", coordinates = "None in source",
  notes = "y is MaxN. Most sites are surveyed in one month only.")
