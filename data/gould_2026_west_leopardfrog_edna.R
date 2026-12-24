#!/usr/bin/env Rscript
# Table:  gould_2026_west_leopardfrog_edna
# Source: Zenodo doi:10.5281/zenodo.24845818 (version v1.1.0 of concept doi:10.5281/zenodo.17955529, published
#         2026-12-04; licence CC BY 4.0 as shown on the Zenodo record and in the deposited README.md). The record is
#         a GitHub release zip, philip-gould/NLF-Declines-v1.1.0.zip.
#   Gould, P. R. (2026). Northern leopard frog rangewide and historical occupancy: survey data and JAGS models
#   (v1.1.0). Zenodo.
# Paper:  Hossack, B. R., P. R. Gould, K. M. Stemp, B. J. Tornabene, B. L. Christman, N. G. Clancy, W. Estes-Zumpf,
#         C. S. Goldberg, E. Gomez, B. Holton, P. T. J. Johnson, M. Lucid, A. K. Owens, J. C. Rorabaugh,
#         B. H. Sigafus, K. K. Wheeler & E. Muths. In press. Multi-decadal changes in occurrence of an iconic
#         amphibian linked with regional drought and invasive bullfrogs. Ecosphere (ECS25-0921). No DOI yet.
# Data:   "HistoricalData_no location.csv": 244 rows x 63 columns, one row per site of the targeted 2022-2024
#         survey of historically occupied ("historical", 119) and paired reference ("control", 125) sites in ten
#         western US states. Each site was visited once. Up to four eDNA water samples per site were assayed for
#         northern leopard frog (NLF_detect_edna_1..4) and American bullfrog (Bullfrog_detect_edna_1..4), with the
#         volume filtered (FieldFilter1..4_mL) and a PCR inhibition score (Inhibition_1..4) per sample; at 236
#         sites (VES_yn = 1) a timed visual encounter survey gave NLF_detect_VES and Bullfrog_detect_VES, with
#         SurvMins and Perimeter_m. NA marks a sample or survey not attempted or not scored (README, "Reuse
#         notes": "NA is meaningful and is not interchangeable with 0"); the authors' script turns the NA pattern
#         of each species x method into the effort indicators ef1-ef4 of their model. Bullfrog was scored on fewer
#         samples and surveys than the leopard frog (eDNA at 221 of 225 sites, VES at 131 of 236), and
#         Bullfrog_detect_edna_4 is all NA. Coordinates are withheld by the source (file name "_no location";
#         Start_Lat / Start_Lon removed in v1.1.0); state, ecoregions and elevation are kept as coarse context.
#         "RangewideData_no location.csv": 2,260 site records compiled from 15 survey programmes, 1985-2024.
#         HistoricalOccupancyModel.txt, RangewideOccupancyModel.txt (JAGS), NLF_OccupancyModels.R, Metadata.xlsx
#         (the column dictionary the README is generated from), README.md.
#
# Mapping (standard E9 experimental, multi-method paired design, E4 ruling #31: both methods at the same unit on
#   the same visit are one table with obs_method; as dougherty_2016_rustycrayfish_edna):
#   unit = Site.code (244 sites, each visited once; no period). taxon = LITPIP (northern leopard frog), LITCAT
#   (American bullfrog). occasion 1-4 = eDNA water sample 1-4 as numbered in the source (obs_method = "eDNA",
#   obs_volume_ml, obs_inhibition), occasion 5 = the visual encounter survey (obs_method = "VES",
#   obs_duration_min, obs_perimeter_m). y = the source's 0/1 detection call. date = Surv_Date.
#   Survey evidence = deposited_matrix: a row exists where the source's cell is 0 or 1; an NA cell is no row.
#   The taxa scored differ between surveys (bullfrog NA where the leopard frog is scored; never scored at 9 sites), so __survey_taxa
#   lists the taxa per unit x occasion (E4.2); the leopard frog is scored at every survey (asserted).
#   Site covariates (unit_): state, historical / control class, year of the last leopard frog record and years
#   since, elevation, lentic / lotic, waterbody type, depth class, dominant substrate, emergent vegetation,
#   EPA ecoregions, the authors' scaled drought (SPI) and land-use covariates as deposited, bullfrog documented
#   in the HUC-8, the data source (field crew and year), survey year, start and end time, the source's site name.
#   Not shipped: the ten other amphibian species' *_detect_VES columns (the README calls them incidental
#   detections; their NA pattern is not explained and they have one VES per site, so no replication);
#   NLF_detect_any / _eDNAany and Bullfrog_detect_any / _eDNAany (aggregates of the shipped cells, asserted);
#   jday and jday.s (derived from the date); SurvMins / Perimeter_m of the 8 sites with no VES; the rangewide
#   compilation (one 0/1 per site over nvisits surveys pooled from 15 third-party programmes: an aggregate
#   across surveys, E1); the JAGS models and script (no estimates are deposited).
#   E7: no coordinates in the deposit (withheld by the source); Lithobates pipiens and L. catesbeianus are IUCN LC.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "gould_2026_west_leopardfrog_edna"
zip <- download_cached("https://zenodo.org/api/records/24845818/files/philip-gould/NLF-Declines-v1.1.0.zip/content", TABLE,
                       "NLF-Declines-v1.1.0.zip")
ex <- file.path(dirname(zip), "unzipped")
if (!dir.exists(ex)) unzip(zip, exdir = ex)
root <- list.dirs(ex, recursive = FALSE)
stopifnot(length(root) == 1L,
          setequal(list.files(root), c("HistoricalData_no location.csv", "HistoricalOccupancyModel.txt", "Metadata.xlsx",
                                       "NLF_OccupancyModels.R", "RangewideData_no location.csv", "RangewideOccupancyModel.txt",
                                       "README.md")),
          any(grepl("**License:** CC BY 4.0", readLines(file.path(root, "README.md"), warn = FALSE), fixed = TRUE)))
d <- fread(file.path(root, "HistoricalData_no location.csv"), na.strings = c("NA", ""))
nlf_e <- paste0("NLF_detect_edna_", 1:4); bf_e <- paste0("Bullfrog_detect_edna_", 1:4)
vol <- paste0("FieldFilter", 1:4, "_mL"); inh <- paste0("Inhibition_", 1:4)
other <- c("Ambystoma.macrodactylum", "Ambystoma.mavortium", "Anaxyrus.boreas", "Rana.luteiventris", "Spea.intermontana",
           "Pseudacris.maculata", "Anaxyrus.woodhousii", "Lithobates.sylvaticus", "Anaxyrus.cognatus", "Lithobates.blairi")
M <- function(cols) as.matrix(d[, ..cols])
anyrow <- function(m) { a <- suppressWarnings(apply(m, 1, max, na.rm = TRUE)); a[is.infinite(a)] <- NA; a }
stopifnot(nrow(d) == 244L, ncol(d) == 63L, !anyDuplicated(d$Site.code), !anyDuplicated(d$Site.full.name), !anyNA(d$Site.code),
          all(paste0(other, "_detect_VES") %in% names(d)),
          # value sets: every detection cell is 0, 1 or NA
          all(unlist(d[, c(nlf_e, bf_e, "NLF_detect_VES", "Bullfrog_detect_VES"), with = FALSE]) %in% c(0L, 1L, NA)),
          # eDNA: a leopard frog cell exists exactly where the sample has a volume and an inhibition score
          all(is.na(M(nlf_e)) == is.na(M(vol))), all(is.na(M(nlf_e)) == is.na(M(inh))),
          all(M(vol)[!is.na(M(vol))] > 0), all(M(inh)[!is.na(M(inh))] %in% 0:3),
          # bullfrog is scored only where the leopard frog is, and on fewer samples; sample 4 never
          all(is.na(M(nlf_e))[!is.na(M(bf_e))] == FALSE), all(is.na(d$Bullfrog_detect_edna_4)),
          sum(!is.na(M(nlf_e))) == 453L, sum(!is.na(M(bf_e))) == 442L,
          sum(rowSums(!is.na(M(nlf_e))) > 0) == 225L, sum(rowSums(!is.na(M(bf_e))) > 0) == 221L,
          # VES: conducted at 236 sites (VES_yn); the leopard frog is scored at each, the bullfrog at 131 of them
          identical(d$VES_yn == 1L, !is.na(d$NLF_detect_VES)), sum(d$VES_yn) == 236L,
          all(d$VES_yn[!is.na(d$Bullfrog_detect_VES)] == 1L), sum(!is.na(d$Bullfrog_detect_VES)) == 131L,
          # every site has at least one survey
          all(rowSums(!is.na(M(nlf_e))) > 0 | d$VES_yn == 1L),
          # the site-level aggregates are rebuilt exactly from the shipped cells (README: 36 and 41 sites, 21 and 38 by eDNA)
          identical(d$NLF_detect_any, as.integer(pmax(anyrow(M(nlf_e)), d$NLF_detect_VES, na.rm = TRUE))), sum(d$NLF_detect_any) == 36L,
          identical(d$Bullfrog_detect_any, as.integer(pmax(anyrow(M(bf_e)), d$Bullfrog_detect_VES, na.rm = TRUE))),
          sum(d$Bullfrog_detect_any, na.rm = TRUE) == 41L, sum(is.na(d$Bullfrog_detect_any)) == 9L,   # 9 sites: bullfrog never scored
          sum(anyrow(M(nlf_e)), na.rm = TRUE) == 21L, sum(anyrow(M(bf_e)), na.rm = TRUE) == 38L,
          identical(sort(unique(d$Control_Historical)), c("control", "historical")), sum(d$Control_Historical == "historical") == 119L,
          all(d$year %in% 2022:2024), !anyNA(d$Surv_Date), uniqueN(d$State) == 10L,
          all(d$Lentic_Lotic2 %in% c("lentic", "lotic")), all(d$maxdepth_m %in% c("<1", ">1", NA)), all(d$RACA_Invade %in% 0:1))
d[, date := format(as.Date(Surv_Date, "%m/%d/%Y"))]
stopifnot(!anyNA(d$date), identical(as.integer(substr(d$date, 1, 4)), d$year),
          identical(as.integer(format(as.Date(d$date), "%j")), d$jday))

covs <- d[, .(unit = Site.code, date,
              unit_site_name = as.character(Site.full.name), unit_state = State, unit_site_class = Control_Historical,
              unit_last_record_year = as.integer(Year.of.Last.NLF.Record_New), unit_years_since_last_record = as.integer(yslobs),
              unit_survey_year = year, unit_time_start = Time.start, unit_time_end = Time.end,
              unit_elevation_m = Elev_m_EPQS, unit_lentic_lotic = Lentic_Lotic2, unit_waterbody_type = Waterbody.type,
              unit_maxdepth_class = maxdepth_m, unit_dom_substrate = Dom_Substrate, unit_aquatic_veg_pct = AquaticVeg_Per,
              unit_data_source = Data.Source, unit_ecoregion_l1 = EcoregionL1, unit_ecoregion_l2 = EcoregionL2,
              unit_ecoregion_l3 = EcoregionL3, unit_spi_diff_scaled = SPI_Diff_Scaled, unit_spi_historical_scaled = SPI_Historical_Scale,
              unit_spi_current_scaled = SPI_Current_Scale, unit_landuse_change_to_developed = LandUseChange_ToDeveloped,
              unit_landuse2023_developed = LandUse2023_Developed, unit_bullfrog_in_huc8 = RACA_Invade)]
cell <- function(col, k, sp, method) {
  x <- d[, .(unit = Site.code, taxon = sp, y = get(col), occasion = k, obs_method = method)]
  if (method == "eDNA") x[, `:=`(obs_volume_ml = d[[vol[k]]], obs_inhibition = d[[inh[k]]])]
  else x[, `:=`(obs_duration_min = as.numeric(d$SurvMins), obs_perimeter_m = d$Perimeter_m)]
  x[!is.na(y)]
}
long <- rbindlist(c(lapply(1:4, function(k) cell(nlf_e[k], k, "LITPIP", "eDNA")), lapply(1:4, function(k) cell(bf_e[k], k, "LITCAT", "eDNA")),
                    list(cell("NLF_detect_VES", 5L, "LITPIP", "VES"), cell("Bullfrog_detect_VES", 5L, "LITCAT", "VES"))), fill = TRUE)
long <- merge(long, covs, by = "unit")
long[, y := as.integer(y)]
long <- order_eco(long)
survey_taxa <- unique(long[, .(taxon, unit, occasion)])
stopifnot(nrow(long) == 453L + 442L + 236L + 131L, uniqueN(long$unit) == 244L, !anyDuplicated(long[, .(unit, taxon, occasion)]),
          # the leopard frog has a row at every survey; the bullfrog at a subset
          nrow(unique(long[, .(unit, occasion)])) == long[taxon == "LITPIP", .N], long[taxon == "LITPIP", .N] == 689L,
          long[taxon == "LITPIP", uniqueN(unit[y == 1L])] == 36L, long[taxon == "LITCAT", uniqueN(unit[y == 1L])] == 41L,
          long[, uniqueN(unit), by = taxon][order(taxon), V1] |> identical(c(235L, 244L)),   # LITCAT at 235 sites, LITPIP at all
          long[obs_method == "VES", all(occasion == 5L)], long[obs_method == "eDNA", !anyNA(obs_volume_ml) && !anyNA(obs_inhibition)])
cat(sprintf("  %d rows, %d sites, %d surveys (%d eDNA samples, %d VES); leopard frog detected at %d sites, bullfrog at %d\n",
            nrow(long), uniqueN(long$unit), nrow(unique(long[, .(unit, occasion)])), nrow(unique(long[occasion < 5L, .(unit, occasion)])),
            long[occasion == 5L, uniqueN(unit)], long[taxon == "LITPIP", uniqueN(unit[y == 1L])], long[taxon == "LITCAT", uniqueN(unit[y == 1L])]))

taxa <- make_taxa(c("LITPIP", "LITCAT"), c("Lithobates pipiens", "Lithobates catesbeianus"),
                  vernacularName = c("Northern leopard frog", "American bullfrog"))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
# iucn_category() returns NA for the bullfrog because IUCN assesses it under the synonym Aquarana catesbeianus
# (the same species; category LC in GBIF's answer for this key). Checked by hand and set here.
stopifnot(identical(taxa$taxon_iucnCategory, c("LC", NA)))
taxa[taxon == "LITCAT", `:=`(taxon_iucnCategory = "LC", taxonRemarks = "IUCN assesses this species as Aquarana catesbeianus")]
print(taxa)
stopifnot(!any(taxa$taxon_iucnCategory %in% c("CR", "EN", "VU")))

dataset <- list(
  title = "Northern leopard frog and American bullfrog eDNA samples and visual encounter surveys at 244 historical and control sites, western United States, 2022-2024",
  creator = "Gould, Philip R.", pubDate = "2026", doi = "10.5281/zenodo.24845818", sourceURL = "https://doi.org/10.5281/zenodo.24845818",
  citation = "Gould, P. R. (2026). Northern leopard frog rangewide and historical occupancy: survey data and JAGS models (v1.1.0) [Data set]. Zenodo. https://doi.org/10.5281/zenodo.24845818",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Targeted 2022-2024 survey of 244 sites in ten western US states for the northern leopard frog (Lithobates pipiens) and the invasive American bullfrog (L. catesbeianus): 119 sites with a documented past leopard frog record and 125 paired control sites, each visited once. Up to four environmental DNA water samples per site (occasions 1-4, 0/1 call per species, volume filtered and PCR inhibition score) and, at 236 of them, a timed visual encounter survey (occasion 5, minutes and perimeter walked). The authors fit a two-species occupancy model with separate eDNA and visual detection processes (Hossack et al., in press, Ecosphere). Site locations are withheld by the source.",
  samplingProtocol = "One visit per site: up to four water samples filtered in the field and assayed by species-specific qPCR for northern leopard frog and American bullfrog eDNA (the source deposits a 0/1 detection per sample and species, the volume filtered and a PCR inhibition score 0-3), and a timed visual encounter survey of the waterbody perimeter recording both species.",
  samplingProtocolCode = "eDNA", surveyEvidence = "deposited_matrix",
  surveyEvidenceNote = "A row exists where the source's detection cell is 0 or 1; NA (sample or survey not attempted, or the species not scored) is no row. A leopard frog eDNA cell exists exactly where the sample has a filtered volume, and a VES cell exactly where VES_yn = 1 (asserted).",
  surveyTaxaNote = "The bullfrog was scored on fewer eDNA samples (442 of 453) and visual surveys (131 of 236) than the leopard frog; __survey_taxa lists the taxa scored at each unit x occasion, as the authors' effort indicators (ef1-ef4) do.",
  responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "all occasions of a site are from its single visit (one date); occasion = eDNA water sample 1-4 or the visual encounter survey (5)",
  occasionKind = c("method", "spatial"), taxonInclusion = "target",
  occasionCodes = list(`1` = "eDNA water sample 1", `2` = "eDNA water sample 2", `3` = "eDNA water sample 3", `4` = "eDNA water sample 4",
                       `5` = "visual encounter survey"),
  designNote = "Experimental list of E9 (multi-method paired design): unit = site, occasion = eDNA sample or the visual survey of the same visit, obs_method distinguishes the two detection processes, which the authors model separately.",
  geographicCoverage = "244 streams, lakes, ponds, wetlands and tanks in Arizona, Colorado, Idaho, Montana, Nevada, New Mexico, Oregon, Utah, Washington and Wyoming, USA (site locations withheld by the source; state, EPA ecoregion and elevation given)",
  temporalCoverage = sprintf("%s/%s", substr(min(long$date), 1, 7), substr(max(long$date), 1, 7)),
  notes = "Each site was visited once, in 2022, 2023 or 2024 (unit_survey_year); there is no period. unit_site_class is the design stratum (historical = a documented past leopard frog record; control = paired reference site). The SPI and land-use covariates are the authors' centred and scaled values; raw values are not deposited. unit_bullfrog_in_huc8 comes from separate records of bullfrog invasion, not from these surveys. Site names and codes are the source's arbitrary identifiers. Occasion numbers are the source's sample numbers (one site has sample 2 without sample 1).",
  notShipped = list(`incidental amphibians` = "0/1/NA columns for ten other amphibian species seen during the visual survey (the README calls them incidental detections; what NA means for them is not stated)",
                    `site-level aggregates` = "NLF_detect_any, NLF_detect_eDNAany, Bullfrog_detect_any, Bullfrog_detect_eDNAany: rebuilt exactly from the shipped cells (asserted)",
                    `derived dates` = "jday and jday.s (day of year and its scaled value; date is shipped)",
                    `effort without a survey` = "SurvMins or Perimeter_m recorded at the 8 sites with no visual survey (VES_yn = 0)",
                    `rangewide compilation` = "RangewideData_no location.csv: 2,260 site records, 1985-2024, pooled from 15 agency, university and published survey programmes, one 0/1 per site over nvisits (1-96) surveys; an aggregate across surveys, not a survey-level response",
                    `models` = "the two JAGS model files and the R script; no estimates are deposited"))
ds <- write_table(long, TABLE, dataset, taxa = taxa, survey_taxa = survey_taxa, script = sprintf("data/%s.R", TABLE))
stage_dict_row(TABLE,
  description = "Northern leopard frog and American bullfrog detections in up to four eDNA water samples and one visual encounter survey at 244 historical and control sites in ten western US states, 2022-2024, one visit per site (multi-method, obs_method), with site, drought and land-use covariates; locations withheld by the source.",
  url = "https://doi.org/10.5281/zenodo.24845818",
  reference = "Hossack, B. R., Gould, P. R., Stemp, K. M., Tornabene, B. J., Christman, B. L., Clancy, N. G., Estes-Zumpf, W., Goldberg, C. S., Gomez, E., Holton, B., Johnson, P. T. J., Lucid, M., Owens, A. K., Rorabaugh, J. C., Sigafus, B. H., Wheeler, K. K., & Muths, E. (in press). Multi-decadal changes in occurrence of an iconic amphibian linked with regional drought and invasive bullfrogs. Ecosphere.",
  doi_paper = "", doi_data = "10.5281/zenodo.24845818", original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "Experimental E9 (multi-method): eDNA samples as occasions 1-4, visual encounter survey as occasion 5 (obs_method); taxa scored per survey in __survey_taxa. The range-wide 1985-2024 compilation in the same deposit is not shipped (one pooled 0/1 per site).",
  source_via = "Zenodo (GitHub release zip)")
stage_tag_row(TABLE, ds, taxon_group = "Amphibians", model_family = "Single-season occupancy (two species, eDNA samples with a visual survey)",
  sampling_protocol = "eDNA", design = "Single-season (244 sites, one visit each, 2022-2024)", realm = "Freshwater",
  country = "USA", coordinates = "None in source",
  notes = "Paired eDNA and visual encounter surveys; bullfrog scored at a subset of surveys (__survey_taxa); locations withheld by the source.")
