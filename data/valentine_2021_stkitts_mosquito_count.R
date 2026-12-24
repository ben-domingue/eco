#!/usr/bin/env Rscript
# Table:  valentine_2021_stkitts_mosquito_count
# Source: Dryad doi:10.5061/dryad.02v6wwq19 (CC0 1.0), version 5 (2021-03-16)
#   Valentine, M., Murdock, C., Ciraola, B., Jacobs, G., Kelly, P. & Arnot, C. (2021). St Kitts Mosquito Survey and
#   Model November 2017 to March 2019.
# Paper:  Valentine, M.J., Ciraola, B., Jacobs, G.R., Arnot, C., Kelly, P.J. & Murdock, C.C. (2020). Parasites &
#         Vectors 13, 543, doi:10.1186/s13071-020-04421-7 (open access, read with Additional files 3 and 4).
# Data:   dat7.csv: 5,488 rows = 392 trap runs x 14 species, long, explicit zeros: site (1-30), lat, lon, td (date),
#         fMonth, Year, landuse, precip_in (monthly airport rainfall), spp ("Ae.ae.female"), Trap.type (BGS only),
#         seven land-cover fractions within 565 m, ct. lc.csv: the land-cover fractions again. Scripts: not run.
#         Every species code ends in ".female": the file holds females only, one trap type. The paper's totals are
#         larger (Ae. taeniorhynchus 3,861 against 3,508 here): its tables cover adults of both sexes, and also
#         list unidentified Aedes and Culex, which are not in the deposit. The Dryad abstract mentions CDC light
#         traps; the paper and the file have BG-Sentinel 2 traps only.
#         The abbreviations are resolved from the 14 species of the paper's Additional file 3 (one match each).
# Mapping: unit = site, taxon = species code, y = females caught in a 48-hour run, period = monthly trapping event
#   (14 dates; April and December 2018 missed for weather), no occasion (one trap run per site and event).
#   A survey exists where the file has a run (row_presence). Rainfall is one value per event: in __periods.
#   Four species never caught (known from the island, listed by the source with zeros) stay: taxonInclusion = target.
# Coordinates: the paper says final site selection depended on "accessibility and landowner consent", with no
#   statement that landowners agreed to publication, so under the E7 private-land ruling all sites are 0.1 degree cells.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "valentine_2021_stkitts_mosquito_count"
dir <- download_dryad("10.5061/dryad.02v6wwq19", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
d <- fread(file.path(dir, "dat7.csv"))
sp <- data.table(
  spp = c("Ae.ae", "An.al", "Cu.ba", "Ae.bu", "Ae.ta", "Ae.to", "Cu.de", "Cu.ni", "Cu.qu", "Cu.ma", "Cu.bi", "De.ma", "Ps.py", "To.gu"),
  sci = c("Aedes aegypti", "Anopheles albimanus", "Culex bahamensis", "Aedes busckii", "Aedes taeniorhynchus", "Aedes tortilis",
          "Culex declarator", "Culex nigripalpus", "Culex quinquefasciatus", "Culex madininensis", "Culex bisulcatus",
          "Deinocerites magnus", "Psorophora pygmaea", "Toxorhynchites guadeloupensis"),
  paper = c(443, 4, 0, 2, 3861, 28, 0, 34, 1663, 0, 0, 1577, 178, 1))
sp[, code := toupper(paste0(substr(sci, 1, 3), substr(sub("^\\S+ ", "", sci), 1, 3)))]
stopifnot(!anyDuplicated(sp$code), setequal(paste0(sp$spp, ".female"), d$spp), nrow(d) == 5488, !anyNA(d),
          all(d$Trap.type == "BGS"), !anyDuplicated(d[, .(site, td, spp)]), setequal(d$site, 1:30),
          nrow(unique(d[, .(site, td)])) == 392, all(d[, .N, by = .(site, td)]$N == 14), all(d$ct >= 0))
tot <- d[, .(n = sum(ct)), by = spp][match(paste0(sp$spp, ".female"), spp), n]
stopifnot(all(tot <= sp$paper), all((tot == 0) == (sp$paper == 0)), sum(tot == 0) == 4)   # females <= the paper's adults
d[, date := as.IDate(td, format = "%m/%d/%Y")]
stopifnot(!anyNA(d$date), all(month(d$date) == d$fMonth), all(year(d$date) == d$Year), uniqueN(d$date) == 14)
lcv <- c("Agricultural", "Mangrove", "Pond", "Rainforest", "Ocean", "Scrub", "Urban")
u <- unique(d[, c("site", "lat", "lon", "landuse", lcv), with = FALSE]); stopifnot(nrow(u) == 30)
per <- unique(d[, .(date, precip_in)])[order(date)]; stopifnot(nrow(per) == 14)
per[, period := .I]

cc <- coarsen_coords(u$lat, u$lon)
units <- data.table(unit = as.character(u$site), unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon,
                    unit_coordinateUncertaintyInMeters = cc$uncertainty_m, unit_landuse = u$landuse)
for (v in lcv) units[, paste0("unit_cover_", tolower(v)) := u[[v]]]
long <- d[, .(unit = as.character(site), taxon = sp$code[match(sub("\\.female$", "", spp), sp$spp)], y = as.integer(ct),
              period = match(date, per$date), date = format(date))]
long <- order_eco(merge(long, units, by = "unit", sort = FALSE))
stopifnot(nrow(long) == 5488)
taxa <- make_taxa(sp$code, sp$sci, taxonRemarks = paste0("Source code ", sp$spp, ".female",
  ifelse(tot == 0, "; known from St Kitts and listed by the source, never caught", "")))
periods <- per[, .(period, date = format(date), year = year(date), month = month(date), precip_in)]

dataset <- list(
  title = "Monthly counts of female mosquitoes of 14 species in BG-Sentinel traps at 30 sites on St Kitts, November 2017 to March 2019",
  creator = "Valentine, Matthew; Murdock, Courtney; Ciraola, Brenda; Jacobs, Greg; Kelly, Patrick; Arnot, Charlie", pubDate = "2021",
  doi = "10.5061/dryad.02v6wwq19", sourceURL = "https://doi.org/10.5061/dryad.02v6wwq19",
  citation = "Valentine, M., Murdock, C., Ciraola, B., Jacobs, G., Kelly, P., & Arnot, C. (2021). St Kitts Mosquito Survey and Model November 2017 to March 2019 [Dataset]. Dryad. https://doi.org/10.5061/dryad.02v6wwq19",
  paperDOI = "10.1186/s13071-020-04421-7",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Island-wide mosquito survey on St Kitts: six sites at least 1 km apart in each of five land covers (agricultural, mangrove, rainforest, scrub, urban), trapped monthly from November 2017 to March 2019, used to model species richness and the effects of land cover and rainfall on relative abundance.",
  samplingProtocol = "One Biogents Sentinel 2 trap per site and month, baited with BG lure and yeast-generated CO2, run for 48 hours with bait, batteries and catch bag replaced at 24 hours; adults identified by morphology. The deposited counts are of females.",
  samplingProtocolCode = "suction_trap", surveyEvidence = "row_presence",
  responseType = "count", unitKind = "site", closure = "none", occasionKind = "none", periodKind = "session", taxonInclusion = "target",
  temporalCoverage = "2017-11/2019-03", geographicCoverage = "St Kitts, Saint Kitts and Nevis (17.3 N, 62.75 W)",
  coordinatesCoarsened = list(value = TRUE, rule = "private_land",
    method = "All 30 sites replaced by 0.1 degree cell centres (coarsen_coords): the paper's methods say 'Final site selection was ultimately dependent on accessibility and landowner consent' and do not say that landowners agreed to the locations being published (E7 private-land ruling)."),
  notShipped = list(exact_coordinates = "site coordinates to about 1 m, coarsened under E7",
    males_and_unidentified = "the paper's totals include males and unidentified Aedes and Culex; they are not in the deposit",
    lc.csv = "the same land-cover fractions as in the main file"),
  notes = "Females only. Of the 14 taxa, 10 were caught; Culex bahamensis, C. declarator, C. madininensis and C. bisulcatus are the source's zeros for species recorded earlier on the island. No trapping in April and December 2018 (weather). __periods$precip_in is the source's monthly rainfall at the airport, as deposited. unit_cover_* are fractions of the 1 km2 around the trap. The August 2018 event is dated 15 August in the deposit and 13 August in the paper's Additional file 4.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/valentine_2021_stkitts_mosquito_count.R")
stage_dict_row(TABLE,
  description = "Female mosquitoes of 14 species caught in monthly 48-hour BG-Sentinel trap runs at 30 sites in five land covers on St Kitts, November 2017 to March 2019, with land-cover fractions and rainfall.",
  url = "https://doi.org/10.5061/dryad.02v6wwq19",
  reference = "Valentine, M. J., Ciraola, B., Jacobs, G. R., Arnot, C., Kelly, P. J., & Murdock, C. C. (2020). Effects of seasonality and land use on the diversity, relative abundance, and distribution of mosquitoes on St. Kitts, West Indies. Parasites & Vectors, 13, 543.",
  doi_paper = "10.1186/s13071-020-04421-7", doi_data = "10.5061/dryad.02v6wwq19", original_license = "CC0 1.0",
  notes = "Dryad version zip. Sites coarsened to 0.1 degree (landowner consent, E7).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Invertebrates", model_family = "N-mixture (open, community)", sampling_protocol = "suction_trap",
  design = "Multi-session (14 monthly trapping events)", realm = "Terrestrial", country = "KNA", coordinates = "Coarsened (0.1 deg)",
  notes = "One trap run per site and month; females only.")
