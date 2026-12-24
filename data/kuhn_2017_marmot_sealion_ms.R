#!/usr/bin/env Rscript
# Table:  kuhn_2017_marmot_sealion_ms
# Source: S1 Table of the paper (PLOS, doi:10.1371/journal.pone.0189061.s001), licence CC BY 4.0 (PLOS ONE).
# Paper:  Kuhn, C. E., Chumbley, K., Fritz, L. & Johnson, D. (2017). Estimating dispersal rates of Steller sea lion
#         (Eumetopias jubatus) mother-pup pairs from a natal rookery using mark-resight data. PLoS ONE 12, e0189061.
#         doi:10.1371/journal.pone.0189061 (open access, PMC5718514; read).
# Data:   s001 (a CSV): 586 rows, one per branded animal and season: Brand, Home (beach 4 or 7 of Marmot Island: where a
#         pup was branded or an adult female was first seen with a pup), Year (11 seasons, 2000-2013 without 2001, 2003
#         and 2006), Age (P pup, A adult female), st.date (24 May), ch (69 daily characters, 24 May to 31 July: 0 not
#         seen, H seen at the home beach, U seen at another beach), P_A (copy of Age). Column k = 24 May + k - 1:
#         asserted against Table 1, whose last observation dates equal the last day with a detection in every season.
# Mapping (multistate, daily, responseType state): unit = brand x season ("T250_2004"), because the authors treated a
#   female seen in several years as independent observations and fitted within-season models (E4.4, independent sessions);
#   unit_brand links them. taxon = EUMJUB, period = survey day over all seasons (date in the core and __periods),
#   y = 0 not seen, 1 = H, 2 = U; y_raw = the letter. unit_age_class, unit_home_beach, unit_year.
#   Survey evidence: `inferred`. The strings carry 0 on days without observers (the authors fixed detection at 0 there),
#   and the daily effort is not deposited, only its total per season (Table 1). A day is a survey if any animal of the
#   season was seen that day, the pups' release excepted. That gives 473 days against Table 1's 499 resight days; the
#   missing ones are days when observers saw none of these animals, mostly before pups were branded (asserted per season:
#   within 6 days, and never more than Table 1).
#   At risk: adults from the first survey day of the season; pups from their branding, not before (E4.4). Every pup of a
#   season starts with H on one common day (2 July 2000; 4 July 2002, 2004, 2010; 6 July 2008), including pups not seen
#   again for days: the authors' release at branding, flagged obs_release = 1. In all but 2010 no adult was seen that day,
#   and it is then a period for the pups only.
#   No coordinates (the island's position is in the paper only). IUCN Near Threatened.
# Overlap: none. hastings_2018_* are south-east Alaska rookeries (Forrester, Hazy, White Sisters, Graves).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "kuhn_2017_marmot_sealion_ms"
f <- download_cached("https://journals.plos.org/plosone/article/file?type=supplementary&id=10.1371/journal.pone.0189061.s001", TABLE, filename = "s001")
d <- fread(f, colClasses = "character")
stopifnot(identical(names(d), c("Brand", "Home", "Year", "Age", "st.date", "ch", "P_A")), nrow(d) == 586L, all(nchar(d$ch) == 69L),
          all(grepl("^[0HU]+$", d$ch)), all(d$Home %in% c("4", "7")), all(d$Age == d$P_A), d[Age == "P", all(Home == "4")],
          all(d$st.date == paste0(d$Year, "-05-24")), !anyDuplicated(d[, .(Brand, Year)]))
d[, `:=`(row = .I, year = as.integer(Year))]
M <- do.call(rbind, strsplit(d$ch, ""))
# Table 1 of the paper: end date, resight days, pups, adult females
T1 <- data.table(year = c(2000L, 2002L, 2004L, 2005L, 2007:2013), end = c("07-23", "07-27", "07-28", "07-22", "07-31", "07-27", "07-26", "07-28", "07-25", "07-25", "07-24"),
                 days = c(21L, 30L, 42L, 38L, 53L, 42L, 53L, 59L, 54L, 53L, 54L), pups = c(92L, 78L, 70L, 0L, 0L, 83L, 0L, 78L, 0L, 0L, 0L),
                 ad = c(1L, 2L, 3L, 7L, 18L, 15L, 26L, 24L, 24L, 27L, 38L))
stopifnot(identical(d[, .N, keyby = year]$N, T1$pups + T1$ad))
d[, first := as.integer(regexpr("[^0]", ch))]
days <- list(); rel <- integer()
for (i in seq_len(nrow(T1))) {
  k <- which(d$year == T1$year[i]); P <- k[d$Age[k] == "P"]
  stopifnot(length(P) == T1$pups[i])
  S <- M[k, , drop = FALSE] != "0"
  r <- NA_integer_
  if (length(P)) { r <- unique(d$first[P]); stopifnot(length(r) == 1L, all(M[P, r] == "H")); S[d$Age[k] == "P", r] <- FALSE }
  sv <- which(colSums(S) > 0)
  stopifnot(format(as.Date(paste0(T1$year[i], "-05-24")) + max(sv) - 1, "%m-%d") == T1$end[i], length(sv) <= T1$days[i], length(sv) >= T1$days[i] - 6L)
  days[[i]] <- data.table(year = T1$year[i], k = sort(union(sv, if (is.na(r)) integer() else r)))
  days[[i]][, `:=`(surveyed = k %in% sv, release_day = as.integer(!is.na(r) & k == r))]
}
days <- rbindlist(days); stopifnot(sum(days$surveyed) == 473L, sum(T1$days) == 499L)
days[, `:=`(period = .I, date = as.Date(paste0(year, "-05-24")) + k - 1L)]
cat(sprintf("  %d inferred survey days (Table 1: %d), %d further branding-release days\n", sum(days$surveyed), sum(T1$days), sum(!days$surveyed)))
long <- merge(d[, .(row, Brand, Home, year, Age, first)], days, by = "year", allow.cartesian = TRUE)
long <- long[(Age == "A" & surveyed) | (Age == "P" & k >= first)]
long[, y_raw := M[cbind(row, k)]]
long[, `:=`(y = fcase(y_raw == "0", 0L, y_raw == "H", 1L, y_raw == "U", 2L), obs_release = as.integer(Age == "P" & k == first))]
stopifnot(!anyNA(long$y), sum(long$y > 0) == sum(M != "0"), sum(long$obs_release) == sum(T1$pups))
long <- long[, .(unit = paste0(Brand, "_", year), taxon = "EUMJUB", y, y_raw, period, date = format(date),
                 unit_brand = Brand, unit_year = year, unit_age_class = fifelse(Age == "P", "pup", "adult_female"),
                 unit_home_beach = paste0("beach_", Home), obs_release)]
long[, unit := sub("^=", "eq", unit)]
long <- order_eco(long)
stopifnot(uniqueN(long$unit) == 586L)
nrec <- d[Age == "A", .N, by = Brand][N > 1, .N]
cat(sprintf("  %d brands, %d adult brands in more than one season\n", uniqueN(d$Brand), nrec))
taxa <- make_taxa("EUMJUB", "Eumetopias jubatus", vernacularName = "Steller sea lion")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "NT"))
periods <- days[, .(period, date = format(date), year, day_of_season = k, surveyed = as.integer(surveyed), release_day)]
nb <- uniqueN(d$Brand)
dataset <- list(
  title = "Daily brand resighting of Steller sea lion pups and mothers, Marmot Island, Alaska: 586 animal-seasons at or away from the home beach, 2000-2013",
  creator = "Kuhn, Carey E.; Chumbley, Kathryn; Fritz, Lowell; Johnson, Devin", pubDate = "2017", doi = "10.1371/journal.pone.0189061.s001",
  sourceURL = "https://doi.org/10.1371/journal.pone.0189061.s001",
  citation = "Kuhn, C. E., Chumbley, K., Fritz, L., & Johnson, D. (2017). S1 Table: Steller sea lion brand resight dataset used for dispersal analysis. PLoS ONE, 12(12), e0189061. https://doi.org/10.1371/journal.pone.0189061.s001",
  paperDOI = "10.1371/journal.pone.0189061",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Daily resighting histories of hot-branded Steller sea lion pups and adult females with pups at two rookery beaches of Marmot Island during the pupping season (24 May to 31 July). Each sighting is at the animal's home beach or at another beach. The authors fitted a multistate mark-recapture model with state uncertainty to estimate when mother-pup pairs leave the rookery for good.",
  samplingProtocol = "Observers on cliff-top overlooks above two rookery beaches read brands daily, weather permitting, between 10:00 and 18:00; one record per animal and day, home if seen at the home beach at any time that day.",
  samplingProtocolCode = "tag_resight", surveyEvidence = "inferred",
  surveyEvidenceNote = "The deposited strings hold 0 on days without observers and the daily effort is not deposited. A day is taken as a survey if any animal of that season's data was seen on it (branding releases excepted), so survey days on which none of them was seen are absent: 473 days against the 499 resight days of the paper's Table 1.",
  responseType = "state", stateKind = "location",
  stateCodes = list(`0` = "not seen", `1` = "seen at the home beach (H)", `2` = "seen at another beach (U): away for the day or for good, not known"),
  unitKind = "individual", closure = "none",
  closureNote = sprintf("One record per day, open between days. Seasons are independent sessions, as the authors treated them: the unit is the brand within a season, unit_brand links seasons, and %d adult females recur.", nrec),
  periodKind = "session", occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Marmot Island, Kodiak archipelago, Alaska, USA (rookery beaches 4 and 7; no coordinates in the data file)", temporalCoverage = "2000/2013",
  covariateNote = "unit_age_class: pup or adult_female. unit_home_beach: branding beach (pups) or beach where the female was first seen with a pup. obs_release: 1 on a pup's branding day, the authors' release, not a resighting.",
  notes = "Only pups seen with a female, and females seen with a pup, at least once in the season are included. Before 2005 beach 7 was visited about once a week, so the 0s of the three adult females with that home beach in 2002 and 2004 mean less than the others'. Seasons 2001, 2003 and 2006 are not in the source. On the branding day of 2000, 2002, 2004 and 2008 only the pups have rows. Brands beginning with = are written eq in unit.",
  notShipped = list(days_without_detection = "days with no detection of any animal of the season: not known to have been surveyed (26 fewer days than the paper's effort total)"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/kuhn_2017_marmot_sealion_ms.R")
stage_dict_row(TABLE,
  description = "Daily multistate brand-resighting histories of Steller sea lion (Eumetopias jubatus) pups and adult females with pups at Marmot Island, Alaska, 11 pupping seasons 2000-2013: 586 animal-seasons, seen at the home beach, at another beach, or not seen.",
  url = "https://doi.org/10.1371/journal.pone.0189061.s001",
  reference = "Kuhn, C. E., Chumbley, K., Fritz, L., & Johnson, D. (2017). Estimating dispersal rates of Steller sea lion (Eumetopias jubatus) mother-pup pairs from a natal rookery using mark-resight data. PLoS ONE, 12(12), e0189061.",
  doi_paper = "10.1371/journal.pone.0189061", doi_data = "10.1371/journal.pone.0189061.s001",
  original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "S1 Table of the paper (CSV). Survey days inferred from detections and checked against the paper's Table 1.", source_via = "PLOS supplementary file")
stage_tag_row(TABLE, ds, taxon_group = "Mammals", model_family = "Multi-state CJS (state uncertainty)",
  sampling_protocol = "tag_resight", design = sprintf("Multi-session (%d survey days in 11 seasons, 2000-2013)", ds$summary$n_periods),
  realm = "Marine", country = "USA", coordinates = "None in source",
  notes = "Unit is an animal within a season; unit_brand links seasons. Survey days inferred.")
