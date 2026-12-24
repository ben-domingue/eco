#!/usr/bin/env Rscript
# Table:  flint_2016_ykd_eider_cjs
# Source: USGS Alaska Science Center data release, doi:10.5066/F74B2ZCK, version 2.0 (May 2023), ScienceBase item
#         570d87bfe4b0ef3b7ca14ebf, CC0 1.0 / public domain (the item's rights field, asserted; no use constraints).
# Papers: Flint, P. L. et al. (2016). Effects of lead exposure, environmental conditions, and metapopulation processes on
#         population dynamics of Spectacled Eiders. North American Fauna 81, 1-41. doi:10.3996/nafa.81.0001 (not opened).
#         Flint, P. L. (2023) USGS Open-File Report 2023-1052, doi:10.3133/ofr20231052 (read): the 2022 season.
# Data:   captureResight csv: 2,895 capture or resight records 1992-2022 (Study_Area, Band_ID = last five digits of the
#         metal band, date, tarsal and nasal marker codes, nest, position, age, sex, measurements, comments).
#         nestVisits csv: 2,344 nest records 1991-2022. metadata xml: column definitions and field methods.
# Mapping (annual CJS, responseType detection): unit = study area + Band_ID, taxon = SOMFIS, period = the 14 years with
#   records (1 = 1992 .. 13 = 2004, 14 = 2022), y = 1 if the bird has any capture or resight record that year.
#   Unit identity: Band_ID drops the band prefix (the comments show two, 1347- and 3617-), so five digits can recur. Three
#   numbers are held by two birds: 76537 (adult female in one area 2000, duckling in the other 2002), 76669 and 76670
#   (nesting female in June 2000 and male duckling in July 2000). The ducklings of the last two are units with the
#   suffix _L; the first pair is separate because the area is in the unit. So 1,909 numbers give 1,912 units.
#   Survey set (`inferred`): the release lists records only. A year is a survey of a study area iff the area has any record
#   that year: 1992-2002 and 2022 in one, 1992-2004 in the other. Nest searches went on in the first area in 2003-2004
#   without a capture or resight record; those years are not surveys here.
#   At risk (E4.4): a bird first recorded as a flightless duckling (Age L) from that year; any other from 1992 (unknown
#   age). Eight birds died at capture or were found dead (comments): obs_removed = 1 on that year, no rows after.
#   One of them (57630, found dead 1995-07-08) has a 2002 record with the same nasal code and another tarsal code: the
#   death is believed and the 2002 record, a misattributed marker, is dropped.
#   Columns: unit_study_area, unit_sex (female if any record says F: a nesting bird; else male; else unknown),
#   unit_marked_as_duckling, obs_n_records, obs_first_date, obs_age (first aged record of the year), obs_weight_g (first
#   weight of the year), obs_decimalLatitude / Longitude (first located record of the year).
#   Coordinates coarsened to the 0.1 degree cell. IUCN category is NT, but the author's report on these data says the
#   species is listed as threatened under the US Endangered Species Act (E7 a). Study-area names are replaced by codes
#   (E7 scope 4), and nest numbers are not shipped. Six positions far outside both areas (about 62.9 N, or 168.6 W) are
#   entry errors and left empty.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "flint_2016_ykd_eider_cjs"; DOI <- "10.5066/F74B2ZCK"
it <- fromJSON(download_cached("https://www.sciencebase.gov/catalog/item/570d87bfe4b0ef3b7ca14ebf?format=json", TABLE, filename = "meta.json"))
stopifnot(grepl("CC0-1.0", it$rights, fixed = TRUE), grepl("ver 2.0, May 2023", it$title, fixed = TRUE))
fl <- setNames(it$files$url, it$files$name)
dl <- function(n) fread(download_cached(fl[[n]], TABLE, filename = n), colClasses = "character", encoding = "UTF-8")
e <- dl("spectacledEider_captureResight_YKD_flint_1992-2022.csv")
n <- dl("spectacledEider_nestVisits_YKD_flint_1991-2022.csv")
stopifnot(nrow(e) == 2895L, uniqueN(e$Band_ID) == 1909L, setequal(e$Study_Area, c("Kashunuk", "Kigigak")), all(grepl("^\\d{4}-\\d\\d-\\d\\d$", e$Date)),
          all(e$Sex %in% c("F", "M", "UNK")), all(e$Age %in% c("ASY", "AHY", "L", "ATY", "TY", "SY", "UNK", "")), nrow(n) == 2344L)
e[, `:=`(year = as.integer(substr(Date, 1, 4)), area = fifelse(Study_Area == "Kashunuk", "A", "B"))]
e[, unit := paste0(area, "_", Band_ID)]
dup <- e$area == "A" & e$Band_ID %in% c("76669", "76670") & e$Age == "L"
stopifnot(sum(dup) == 2L, all(e$Date[dup] == "2000-07-30"), all(e$Sex[dup] == "M"))
e[dup, unit := paste0(unit, "_L")]
setorder(e, unit, Date)
stopifnot(uniqueN(e$unit) == 1912L, !anyDuplicated(e[, .(unit, Date)]))
e[, duck := Age[1] == "L", by = unit]
stopifnot(e[duck == FALSE, all(Age != "L")])
yrs <- e[, .N, keyby = .(area, year)]
stopifnot(identical(yrs[area == "A", year], c(1992:2002, 2022L)), identical(yrs[area == "B", year], 1992:2004))
YEARS <- c(1992:2004, 2022L)
num <- function(x) suppressWarnings(as.numeric(x)); fst <- function(x) { x <- x[!is.na(x)]; if (length(x)) x[1] else x[NA_integer_] }
e[, `:=`(la = num(Latitude), lo = num(Longitude), w = num(Weight), age = fifelse(Age %in% c("", "UNK"), NA_character_, Age))]
stopifnot(e[is.na(la) != is.na(lo), .N] == 0L)
bad <- !is.na(e$la) & (e$la > 62 | e$lo < -168)
stopifnot(sum(bad) == 6L); e[bad, `:=`(la = NA_real_, lo = NA_real_)]
dead <- grepl("KILLED IN MISTNET|MORTALITY|FOUND DEAD|hen died", e$Comments)
stopifnot(sum(dead) == 8L)
e[, dead := dead]
ghost <- e$unit == "A_57630" & e$Date == "2002-06-10"      # nasal disk 176 read seven years after that hen was found dead
stopifnot(sum(ghost) == 1L, e[unit == "A_57630" & dead, Date] == "1995-07-08", e$Tarsal[ghost] == "V8")
e <- e[!ghost]
stopifnot(e[, !any(dead) || which(dead)[1] == .N, by = unit][, all(V1)])     # no record after a death
rec <- e[, .(y = 1L, obs_n_records = .N, obs_first_date = Date[1], obs_age = fst(age), obs_weight_g = fst(w), la = fst(la), lo = fst(lo),
             obs_removed = as.integer(any(dead))), by = .(unit, year)]
U <- e[, .(area = area[1], duck = duck[1], first = min(year), sex = if (any(Sex == "F")) "female" else if (any(Sex == "M")) "male" else "unknown",
           end = if (any(dead)) max(year) else 9999L), by = unit]
long <- merge(U, yrs[, .(area, year)], by = "area", allow.cartesian = TRUE)
long <- long[(!duck | year >= first) & year <= end]
long <- merge(long, rec, by = c("unit", "year"), all.x = TRUE)
long[is.na(y), `:=`(y = 0L, obs_n_records = 0L, obs_removed = 0L)]
stopifnot(sum(long$y) == nrow(rec), sum(long$obs_n_records) == 2894L, sum(long$obs_removed) == 8L)
cc <- coarsen_coords(long$la, long$lo)
out <- long[, .(unit, taxon = "SOMFIS", y, period = match(year, YEARS), unit_study_area = area, unit_sex = sex, unit_marked_as_duckling = as.integer(duck),
                obs_n_records, obs_first_date, obs_age, obs_weight_g, obs_removed)]
out[, `:=`(obs_decimalLatitude = cc$lat, obs_decimalLongitude = cc$lon, obs_coordinateUncertaintyInMeters = cc$uncertainty_m)]
out <- order_eco(out)
taxa <- make_taxa("SOMFIS", "Somateria fischeri", vernacularName = "Spectacled eider")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "NT"))
periods <- data.table(period = seq_along(YEARS), year = YEARS)
ra <- e[, .N, by = .(area, year)]
for (a in c("A", "B")) periods[, (paste0("n_records_area_", a)) := fcoalesce(ra[area == a][match(periods$year, year), N], 0L)]
cat(sprintf("  %d birds (%d as ducklings), %d bird-years recorded, %d birds recorded in 2+ years\n", nrow(U), sum(U$duck), nrow(rec), rec[, .N, by = unit][N > 1, .N]))
dataset <- list(
  title = "Annual capture and resight histories of 1,912 spectacled eiders at two study areas, Yukon-Kuskokwim Delta, Alaska, 1992-2004 and 2022",
  creator = "Flint, Paul L. (U.S. Geological Survey, Alaska Science Center)", pubDate = "2016", doi = DOI, sourceURL = "https://doi.org/10.5066/F74B2ZCK",
  citation = "Flint, P. L. (2016). Spectacled Eider (Somateria fischeri) nest, capture, and resight records, Yukon-Kuskokwim Delta, Alaska (ver 2.0, May 2023). U.S. Geological Survey data release. https://doi.org/10.5066/F74B2ZCK",
  paperDOI = "10.3996/nafa.81.0001",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Captures and resightings of marked spectacled eiders, mostly nesting females and ducklings, at two study areas of the Yukon-Kuskokwim Delta, collected to estimate nest success, duckling and adult survival and the effect of lead poisoning. Records are pooled here to one detection per bird and year.",
  samplingProtocol = "Study areas searched on foot for nests in June; females captured on nests, some birds in spring and females with ducklings after hatch; metal bands plus coded tarsal bands and nasal disks; later captures and marker readings recorded with date. Pooled to one record per bird and year.",
  samplingProtocolCode = "tag_resight", surveyEvidence = "inferred",
  surveyEvidenceNote = "The release lists captures and resights only. A year counts as a survey of a study area iff that area has any record in it: area A 1992-2002 and 2022, area B 1992-2004. Nest records show area A was also searched for nests in 2003-2004, with no capture or resight recorded; those years have no rows. Every bird of an area is taken as surveyed for in each of its years.",
  responseType = "detection", unitKind = "individual", closure = "none",
  closureNote = "One pooled annual record. Birds are at risk only in the study area where they were recorded; no bird was recorded in both.",
  periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Two study areas on the Yukon-Kuskokwim Delta, Alaska, USA (about 61.35 N 165.55 W and 60.85 N 164.95 W, 0.1 degree cells)",
  temporalCoverage = "1992/2022",
  coordinatesCoarsened = list(value = TRUE, rule = "taxon", method = "coarsen_coords(): 0.1-degree cell centre of the first located record of the bird that year, because the author's report on these data (USGS OFR 2023-1052) states that the species is listed as threatened under the US Endangered Species Act (E7 a); IUCN category NT. Study-area names replaced by codes."),
  covariateNote = "unit_study_area: A or B. unit_sex: female if any record says so (seven birds have conflicting or later-determined sex), male, or unknown. unit_marked_as_duckling: 1 if first recorded as a flightless young. On rows with y = 1: obs_n_records, obs_first_date, obs_age (source classes L, SY, TY, ASY, ATY, AHY), obs_weight_g and the coarsened position are from the first record of the year that has them. obs_removed: 1 in the year a bird died at capture or was found dead.",
  notes = "Survival by sex needs care: males leave after mating and were rarely caught again. In 2022 only 34 percent of area A was searched and no bird banded earlier was seen (USGS OFR 2023-1052), 20 years after the previous period. Band numbers are the last five digits; three numbers belong to two birds each and are separate units (two ducklings carry the suffix _L). The source deleted marker readings that matched no captured bird.",
  notShipped = list(`nestVisits csv` = "2,344 nest records (nest fate): a nest-survival design, not a capture history",
                    `study-area names, nest numbers, comments, observers, marker codes` = "place locators (E7 scope 4) or marker bookkeeping",
                    `culmen, tarsus, wing, time` = "measurements of single captures, left at the source",
                    `one 2002 record` = "band 57630, found dead in 1995, recorded again in 2002 by its nasal code with a different tarsal code: a misattributed marker",
                    `within-year records` = "2,894 dated records pooled to one per bird and year; count in obs_n_records",
                    `six positions` = "entry errors far outside both study areas"))
ds <- write_table(out, TABLE, dataset, taxa = taxa, periods = periods, script = "data/flint_2016_ykd_eider_cjs.R")
stage_dict_row(TABLE,
  description = "Annual capture and resight histories of 1,912 spectacled eiders (Somateria fischeri) at two study areas on the Yukon-Kuskokwim Delta, Alaska, 1992-2004 and 2022, with sex, age class and weight; coordinates coarsened.",
  url = "https://doi.org/10.5066/F74B2ZCK", reference = "Flint, P. L., Grand, J. B., Petersen, M. R., & Rockwell, R. F. (2016). Effects of lead exposure, environmental conditions, and metapopulation processes on population dynamics of Spectacled Eiders. North American Fauna, 81(1), 1-41.",
  doi_paper = "10.3996/nafa.81.0001", doi_data = DOI, original_license = "CC0 1.0 / US public domain (USGS data release)", derived_license = "CC0 1.0",
  notes = "Surveyed years per study area inferred from the records. Point of contact: USGS Alaska Science Center data managers.", source_via = "USGS ScienceBase")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture", sampling_protocol = "tag_resight",
  design = "Multi-season (14 years, 1992-2004 and 2022)", realm = "Terrestrial", country = "USA", coordinates = "Coarsened (0.1 deg)",
  notes = "Listed as threatened under the US ESA. Two study areas with different surveyed years; ducklings from their marking year.")
