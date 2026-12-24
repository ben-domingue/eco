#!/usr/bin/env Rscript
# Table:  johns_2021_farallon_auklet_cjs
# Source: Dryad doi:10.5061/dryad.9kd51c5j9, version 150332 (published 2021-11-17), licence CC0 1.0 (asserted).
# Paper:  Johns, M. E., Warzybok, P., Jahncke, J., Doak, P., Lindberg, M. & Breed, G. A. (2022). Episodes of high
#         recruitment buffer against climate-driven mass mortality events in a North Pacific seabird population.
#         Journal of Animal Ecology 91, 345-355. doi:10.1111/1365-2656.13630. NOT READ (closed access). Used: the
#         abstract, the deposited ReadMe, the authors' model code (Zenodo 10.5281/zenodo.5703368, read, not run), and
#         Johns, M. E. et al. (2018) Proc. R. Soc. B (PMC6125915) for the field protocol of the same study: boxes
#         visited every year from mid-March and the birds using them recaptured. The site, Southeast Farallon Island,
#         California, is that of Johns' University of Alaska dissertation, of which the paper is a chapter; the deposit
#         itself does not name it.
# Data:   raw.dat.csv: one row per capture (year, id = band number, recap = 1, year1, yearmax), 2,680 rows, 942 birds,
#         1981-2019. predictors.csv: annual nest-box use and climate, 1981-2019. ReadMe.xlsx: the column definitions.
#         n / occ = 44 boxes in every year (asserted).
# Mapping (CJS / Pradel, not multistate: no breeding state per bird is deposited): unit = band, taxon = PTYALE, period =
#   year (1 = 1981 .. 39 = 2019), y = 1 if the bird was caught in a followed box that year. Birds are first caught as
#   breeders, age unknown: rows from 1981 (E4.4). 12 bird-years have two rows; obs_n_records keeps the count.
#   Survey evidence: `inferred`. The file holds captures only; a year is a survey because predictors.csv reports the
#   boxes occupied in every year 1981-2019 and birds were caught in each. The authors build zeros the same way.
#   __periods: n_boxes_used, prop_double_brood, prop_boxes_occupied, sea surface temperature, upwelling, NPGO, MEI, SOI.
# Not shipped: `new` and `recruits` (counts of first captures, computed from these histories; `new` asserted equal),
#   db.lag3 / db.lag4 (lags of `prop`).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "johns_2021_farallon_auklet_cjs"; DOI <- "10.5061/dryad.9kd51c5j9"
dir <- download_dryad(DOI, TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), attr(dir, "version") == "150332")
d <- fread(file.path(dir, "raw.dat.csv"), colClasses = list(character = "id"))
p <- fread(file.path(dir, "predictors.csv"))
YEARS <- 1981:2019
stopifnot(identical(names(d), c("year", "id", "recap", "year1", "yearmax")), nrow(d) == 2680L, uniqueN(d$id) == 942L,
          all(d$recap == 1L), setequal(d$year, YEARS),
          d[, .(min(year) == year1[1] & max(year) == yearmax[1]), by = id][, all(V1)])
u <- d[, .(n = .N), by = .(id, year)]
stopifnot(u[n > 1, .N] == 12L, max(u$n) == 2L)
P <- p[!is.na(time)]
stopifnot(identical(P$time, YEARS), all(round(P$n / P$occ) == 44))
nw <- d[, .(year = min(year)), by = id][, .N, keyby = year]
new_ok <- merge(P[, .(year = time, new)], nw, by = "year", all.x = TRUE)[, new - fcoalesce(N, 0L)]
cat("  years where predictors$new differs from the first captures:", paste(P$time[new_ok != 0], collapse = ", "), "\n")
stopifnot(sum(new_ok != 0) == 0L)
long <- CJ(id = unique(d$id), year = YEARS)
long <- merge(long, u, by = c("id", "year"), all.x = TRUE)
long[is.na(n), n := 0L]
long <- long[, .(unit = paste0("b", id), taxon = "PTYALE", y = as.integer(n > 0L), period = year - 1980L, obs_n_records = n)]
long <- order_eco(long)
stopifnot(nrow(long) == 942L * 39L, sum(long$y) == 2668L)
taxa <- make_taxa("PTYALE", "Ptychoramphus aleuticus", vernacularName = "Cassin's auklet")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
stopifnot(identical(taxa$taxon_iucnCategory, "NT"))
periods <- P[, .(period = time - 1980L, year = time, n_boxes_used = n, prop_double_brood = prop, prop_boxes_occupied = occ,
                 beuti_spring = beuti.sp, beuti_winter = beuti.winter, sst_spring_C = sst.sp, sst_winter_C = sst.winter,
                 npgo_spring = npgo.sp, npgo_winter = npgo.winter, mei_spring = mei.spr, mei_winter = mei.winter,
                 soi_spring = soi.sp, soi_winter = soi.win)]
dataset <- list(
  title = "Annual capture histories of 942 Cassin's auklets breeding in 44 nest boxes, Southeast Farallon Island, California, 1981-2019",
  creator = "Johns, Michael; Warzybok, Pete; Jahncke, Jaime; Doak, Patricia; Lindberg, Mark; Breed, Greg",
  pubDate = "2021", doi = DOI, sourceURL = paste0("https://doi.org/", DOI),
  citation = "Johns, M., Warzybok, P., Jahncke, J., Doak, P., Lindberg, M., & Breed, G. (2021). Episodes of high recruitment buffer against climate-driven mass mortality events in a North Pacific seabird population [Dataset]. Dryad. https://doi.org/10.5061/dryad.9kd51c5j9",
  paperDOI = "10.1111/1365-2656.13630",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Yearly captures of banded Cassin's auklets using a fixed set of nest boxes, with annual box occupancy, the proportion of boxes double-brooding and ocean climate indices. The authors fitted temporal-symmetry (Pradel) models to explain variation in per-capita recruitment.",
  samplingProtocol = "Followed nest boxes visited every breeding season from about mid-March; birds using them captured, banded if new, and their bands read; one record per bird and year.",
  samplingProtocolCode = "nest_box", surveyEvidence = "inferred",
  surveyEvidenceNote = "The source lists captures only. Every year 1981-2019 is taken as a survey of every bird, because the source's annual table reports the occupancy of the 44 boxes in each of those years and birds were caught in each; a bird with no capture in a year has y = 0, as in the authors' own code.",
  responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one annual record per bird",
  periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
  geographicCoverage = "Southeast Farallon Island, California, USA (no coordinates deposited)", temporalCoverage = "1981/2019",
  covariateNote = "obs_n_records: rows for the bird in that year (2 in 12 bird-years). __periods: n_boxes_used (boxes used by a breeding pair), prop_double_brood, prop_boxes_occupied, spring and winter upwelling (BEUTI), sea surface temperature (C), NPGO, MEI and SOI means, as deposited.",
  notShipped = list(`new, recruits` = "counts and proportion of first captures per year, computed from these histories (new asserted equal)",
                    `db.lag3, db.lag4` = "prop_double_brood lagged three and four years"),
  notes = "Birds first caught as breeders of unknown age: rows from 1981 (E4.4). Only 2 birds were caught in 1981, when banding began, though 42 boxes were used. The authors' models use birds first caught after 1988. The deposit does not name the island; it is taken from the lead author's dissertation, of which the paper is a chapter. The paper itself could not be opened.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/johns_2021_farallon_auklet_cjs.R")
stage_dict_row(TABLE,
  description = "Annual capture histories of 942 Cassin's auklets (Ptychoramphus aleuticus) breeding in 44 followed nest boxes on Southeast Farallon Island, California, 1981-2019, with annual box use and ocean climate in __periods.",
  url = paste0("https://doi.org/", DOI), reference = "Johns, M. E., Warzybok, P., Jahncke, J., Doak, P., Lindberg, M., & Breed, G. A. (2022). Episodes of high recruitment buffer against climate-driven mass mortality events in a North Pacific seabird population. Journal of Animal Ecology, 91, 345-355.",
  doi_paper = "10.1111/1365-2656.13630", doi_data = DOI, original_license = "CC0 1.0", derived_license = "CC0 1.0",
  notes = "Captures-only file; all 39 years taken as surveys on the evidence of the annual nest-box table. Paper not opened (closed access).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture (Pradel recruitment)",
  sampling_protocol = "nest_box", design = "Multi-season (39 years, 1981-2019)", realm = "Marine", country = "USA",
  coordinates = "None in source", notes = "Breeders only; annual climate covariates in __periods.")
