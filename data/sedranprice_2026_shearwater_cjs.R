#!/usr/bin/env Rscript
# Table:  sedranprice_2026_shearwater_cjs
# Source: CSIRO Data Access Portal doi:10.25919/18ah-ba55 (collection 74919, v1, 2026), "Fisher Island Short-tailed
#         Shearwater dataset: 1947-2017". Licence CC BY-NC 4.0 (asserted): the NC clause propagates.
# Paper:  none linked; the workbook's data dictionary, source table and list of known problems were read.
# Data:   260828_STSH_Database_Masterfile_CSIRO_clean.xlsx: SEXBAND (3,591 birds: bands, sex, parents), Resights (15,874
#         rows: bird, season, burrow, status, age class, breeding status, ...), and documentation sheets. season = the
#         breeding season, September to July, labelled by the year it ends. All_TFB.xlsx: the banding scheme's file, unused.
# Mapping (CJS): unit = bird_id, period = season (1 = 1948 .. 70 = 2017), y = 1 if the bird was recorded alive that season.
#   Rows (E4.4): from the first season for a bird first met as a breeder or adult; from its first season for a bird
#   first recorded as a chick or egg. A history ends before the season in which the bird was found dead, unless it was
#   also seen alive then (obs_removed = 1 on its last row).
#   Seasons 2013 and 2014: the source says no breeding adults were recorded, so they are not surveys. Only birds
#   recorded then (nearly all chicks being banded) have a row.
#   Survey evidence: `inferred` (records only; the source describes yearly burrow inspections).
# Not shipped: burrow, mate, egg, chick and morphometric fields; parents.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "sedranprice_2026_shearwater_cjs"; DOI <- "10.25919/18ah-ba55"; B <- "https://data.csiro.au/dap/ws/v2/collections/74919"
rec <- fromJSON(download_cached(B, TABLE, "record.json", headers = c(Accept = "application/json")))
stopifnot(identical(rec$doi, DOI), grepl("Noncommercial 4.0", rec$licence))
f <- download_cached(paste0(B, "/data/104212613"), TABLE, "masterfile.xlsx")
rd <- function(s) as.data.table(suppressMessages(readxl::read_excel(f, sheet = s, col_types = "text")))
r <- rd("Resights"); b <- rd("SEXBAND")
r[, s := as.integer(as.numeric(season))]
stopifnot(nrow(r) == 15874L, nrow(b) == 3591L, setequal(r$s, 1948:2017), all(r$status %in% c("A", "D")), !anyNA(r$bird_id), uniqueN(r$bird_id) == 3573L)
SE <- 1948:2017; GAP <- c(2013L, 2014L)
dead <- r[status == "D", .(dead = min(s)), by = bird_id]
al <- r[status == "A", .(obs_n_records = .N, obs_breeding = { k <- unique(na.omit(br_status)); if ("B" %in% k) "B" else if ("NB" %in% k) "NB" else NA_character_ }), by = .(bird_id, s)]
stopifnot(nrow(merge(al, dead, by = "bird_id")[s > dead]) == 0L)
nodet <- setdiff(r$bird_id, al$bird_id); cat("birds only ever found dead:", length(nodet), "\n")
fs <- r[status == "A"][, first := min(s), by = bird_id][s == first, .(first = first[1], young = any(age_class %in% c("Chick", "Egg")), adult = any(age_class %in% "Adult")), by = bird_id]
fs <- merge(fs, dead, by = "bird_id", all.x = TRUE)
fs <- merge(fs, r[, .(moved = as.integer(any(!is.na(trans_col)))), by = bird_id], by = "bird_id")
long <- CJ(bird_id = fs$bird_id, s = SE); long <- merge(long, fs, by = "bird_id"); long <- merge(long, al, by = c("bird_id", "s"), all.x = TRUE)
long[is.na(obs_n_records), obs_n_records := 0L]
long <- long[!(young & s < first)][!(!is.na(dead) & (s > dead | (s == dead & obs_n_records == 0L)))][!(s %in% GAP & obs_n_records == 0L)]
sx <- b[, .(k = uniqueN(sex), sex = sex[1]), by = bird_id]; long <- merge(long, sx, by = "bird_id", all.x = TRUE)
long[, last := max(s), by = bird_id]
long <- long[, .(unit = paste0("b", bird_id), taxon = "ARDTEN", y = as.integer(obs_n_records > 0), period = s - 1947L, obs_breeding, obs_n_records,
                 obs_removed = as.integer(!is.na(dead) & s == last), unit_sex = fifelse(k == 1L & sex %in% c("M", "F"), sex, NA_character_),
                 unit_marked_young = as.integer(young), unit_translocated = moved)]
stopifnot(sum(long$y) == nrow(al), !anyDuplicated(long[, .(unit, period)]))
nb <- uniqueN(long$unit); once <- long[, sum(y), by = unit][V1 == 1, .N]; cat("birds", nb, "seen in one season only", once, "marked young", uniqueN(long[unit_marked_young == 1, unit]), "\n")
taxa <- make_taxa("ARDTEN", "Ardenna tenuirostris", vernacularName = "short-tailed shearwater"); taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
# iucn_category() returns NA when GBIF files the species under an older synonym; take the category when the assessed
# name is exactly the name used here.
iucn_same_name <- function(id, nm) { f <- file.path(GBIF_DIR, paste0("iucn_", sub(".*/", "", id), ".json"))
  j <- if (file.exists(f)) fromJSON(f) else NULL
  if (length(j) && identical(paste(head(strsplit(j$scientificName %||% "", " ")[[1]], 2), collapse = " "), nm)) j$code else NA_character_ }
if (is.na(taxa$taxon_iucnCategory)) taxa[, taxon_iucnCategory := iucn_same_name(taxonID, scientificName)]
print(taxa)
stopifnot(taxa$taxon_iucnCategory %in% c("LC", "NT"))
cite <- "Sedran-Price, Cassandra (2026): Fisher Island Short-tailed Shearwater dataset: 1947-2017. v1. CSIRO. Data Collection. https://doi.org/10.25919/18ah-ba55"
dataset <- list(title = sprintf("Seasonal resighting histories of %s short-tailed shearwaters, Fisher Island, Tasmania, 1947-2017", format(nb, big.mark = ",")),
  creator = "Sedran-Price, Cassandra", pubDate = "2026", doi = DOI, sourceURL = paste0("https://doi.org/", DOI), citation = cite,
  intellectualRights = list(spdx = "CC-BY-NC-4.0", url = "https://creativecommons.org/licenses/by-nc/4.0/"),
  abstract = "One of the longest individual-based seabird studies: banded short-tailed shearwaters recorded in their burrows on Fisher Island, Bass Strait, every breeding season since 1947-48. The table gives, for each bird and season, whether it was recorded alive, and its breeding status when it was.",
  samplingProtocol = "Burrow inspections through the breeding season (mostly November-December, and January-April for chicks): birds caught, bands read, unbanded birds and chicks banded.",
  samplingProtocolCode = "burrow_inspection", surveyEvidence = "inferred",
  surveyEvidenceNote = "The source lists records of birds, not inspections. Every season 1948-2017 is taken as a survey of every banded bird, as the source describes yearly inspections and each season has records, except 2013 and 2014, when it says no breeding adults were recorded: those seasons have rows only for the birds recorded (nearly all chicks being banded).",
  responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one record per bird and season", periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Fisher Island, Furneaux Group, Bass Strait, Tasmania, Australia", temporalCoverage = "1947/2017",
  covariateNote = "obs_breeding = B (breeder) if any record that season says so, else NB, else empty (unknown, or not seen); obs_n_records = records that season; obs_removed = 1 on the last row of a bird later found dead; unit_sex from the source's register, empty when unknown; unit_marked_young = 1 for a bird first recorded as a chick or egg; unit_translocated = 1 for a bird moved from another colony (1960-1971 experiment).",
  notShipped = list(`burrow, mate, egg and chick fields; parents; morphometrics` = "in the source workbook", `birds only found dead` = sprintf("%d birds with no live record", length(nodet)), `All_TFB.xlsx` = "banding-scheme records for a wider area", `zeros in 2013 and 2014` = "no breeding adults were recorded, so not surveys"),
  notes = "season is labelled by the calendar year in which it ends. The source warns that 113 birds hold a chick band that appears in no resighting, that some early bands were reused (ids with a suffix), that birds that left the island are under-represented, and that these records are not a complete history of each bird. Non-commercial licence.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = data.table(period = seq_along(SE), year = SE, season = sprintf("%d/%02d", SE - 1L, SE %% 100L)), script = "data/sedranprice_2026_shearwater_cjs.R")
stage_dict_row(TABLE, description = sprintf("Alive or not recorded, per season, for %s banded short-tailed shearwaters (Ardenna tenuirostris) on Fisher Island, Tasmania, 70 breeding seasons 1947/48-2016/17, with breeding status when seen.", format(nb, big.mark = ",")),
  url = paste0("https://doi.org/", DOI), reference = cite, doi_paper = "", doi_data = DOI, original_license = "CC BY-NC 4.0", derived_license = "CC BY-NC 4.0",
  notes = "Seasons 2013 and 2014 are not surveys of adults. Non-commercial clause propagates.", source_via = "CSIRO Data Access Portal")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture", sampling_protocol = "burrow_inspection", design = "Multi-season (70 seasons, 1948-2017)", realm = "Marine", country = "AUS",
  coordinates = "None in source", notes = "Breeding status when seen in obs_breeding; chicks and adults both marked.")
