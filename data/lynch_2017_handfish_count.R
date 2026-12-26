#!/usr/bin/env Rscript
# Table:  lynch_2017_handfish_count
# Source: CSIRO Data Access Portal, doi:10.4225/08/58db30b73f14c (collection csiro:22218, v1, published 2017-03-29).
#         Licence as shown in the record: Creative Commons Attribution 4.0 International (asserted).
# Paper:  none cited in the record.
# Data:   handfish-data-2015-2016.zip: transects.csv (204 GPS-tracked dive transects: site, date, dive, start and end
#         time, length, dive team size, swathed area = team x length x 1.5 m, asserted), observations.csv (162 fish, each
#         tied to a transect, with length, depth, position and stress response), sites.csv (11 sites), a code list
#         and readme.txt.
# Mapping (repeated counts): unit = site, period = year (2015, 2016), occasion = transect within the site-year in order of
#   date and start time, y = handfish seen on the transect. A transect with no row in observations.csv has y = 0.
#   surveyEvidence = sample_table (transects.csv lists every transect). Effort = obs_area_m2.
#   Occasions are spatial replicates (several transects per visit) over several dates in a year.
#   Critically Endangered (source and IUCN): coordinates coarsened to 0.1 degree and the site names replaced by codes,
#   since a name alone would locate the fish (roesch_2026 precedent).
# Not shipped: fish positions, lengths and stress codes; site names; the per-hectare densities of the record.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "lynch_2017_handfish_count"; DOI <- "10.4225/08/58db30b73f14c"
rec <- fromJSON(download_cached("https://data.csiro.au/dap/ws/v2/collections/22293", TABLE, "record.json", headers = c(Accept = "application/json")))
stopifnot(identical(rec$doi, DOI), identical(rec$licence, "Creative Commons Attribution 4.0 International Licence"))
z <- download_cached("https://data.csiro.au/dap/ws/v2/collections/22293/data/49688031", TABLE, "handfish.zip")
ex <- file.path(dirname(z), "x"); if (!dir.exists(ex)) unzip(z, exdir = ex)
rd <- function(f) fread(list.files(ex, pattern = paste0("^", f, "$"), recursive = TRUE, full.names = TRUE)[1])
tr <- rd("transects.csv"); ob <- rd("observations.csv"); st <- rd("sites.csv")
st[, Site := c("Ralph Bay" = "Ralphs Bay", "Simpsons Point" = "Simpson Point")[Site] |> fcoalesce(Site)]   # two spellings differ between files
tr[, date := as.IDate(as.character(UVC_Date), "%Y-%m-%d")]
stopifnot(nrow(tr) == 204L, !anyDuplicated(tr$Transect_ID), nrow(ob) == 162L, !anyDuplicated(ob$Fish_Obs_ID),
          all(ob$Transect_ID %in% tr$Transect_ID), nrow(st) == 11L, setequal(st$Site, tr$Site_Name), !anyNA(tr$date),
          all(year(tr$date) %in% 2015:2016), all(tr$Transect_Length_m > 0),
          all(abs(tr$Dive_Team_Size * tr$Transect_Length_m * 1.5 - tr$Total_Swathed_Area_m_2) < 1))
setorder(st, Site); st[, unit := sprintf("HF%02d", .I)]
tr[, mins := { a <- as.POSIXct(paste("2015-01-01", Time_Start), format = "%Y-%m-%d %I:%M:%S %p", tz = "UTC"); as.numeric(a) }]
stopifnot(!anyNA(tr$mins))
tr <- merge(tr, st[, .(Site_Name = Site, unit, Region, Lat, Long)], by = "Site_Name")
tr <- merge(tr, ob[, .(y = .N), by = Transect_ID], by = "Transect_ID", all.x = TRUE)
tr[is.na(y), y := 0L]
setorder(tr, unit, date, mins, Transect_ID)
tr[, period := year(date) - 2014L][, occasion := seq_len(.N), by = .(unit, period)]
cc <- coarsen_coords(tr$Lat, tr$Long)
long <- tr[, .(unit, taxon = "BRAHIR", y, period, occasion, date = format(date), obs_area_m2 = Total_Swathed_Area_m_2,
               obs_length_m = Transect_Length_m, obs_divers = Dive_Team_Size, unit_region = Region,
               unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon,
               unit_coordinateUncertaintyInMeters = as.integer(cc$uncertainty_m))]
stopifnot(sum(long$y) == 162L, sum(long$y > 0) == 103L)
taxa <- make_taxa("BRAHIR", "Brachionichthys hirsutus", vernacularName = "spotted handfish")
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
print(taxa)
cite <- "Lynch, Tim; Green, Mark; Davies, Claire; & Wong, Lincoln (2017): Density estimates of Spotted Handfish (Brachionichthys hirsutus) - GPS Underwater Visual Census. 2015-2016. v1. CSIRO. Data Collection. https://doi.org/10.4225/08/58db30b73f14c"
ttl <- "Spotted handfish counts on 204 dive transects at 11 sites, Derwent Estuary and D'Entrecasteaux Channel, Tasmania, 2015-2016"
dataset <- list(title = ttl, creator = "Lynch, Tim; Green, Mark; Davies, Claire; Wong, Lincoln (CSIRO)", pubDate = "2017",
  doi = DOI, sourceURL = paste0("https://doi.org/", DOI), citation = cite,
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Baseline monitoring of the critically endangered spotted handfish: divers swam GPS-tracked transects of variable length at 11 sites and recorded every handfish seen. One row per transect, y the fish counted, with the area searched.",
  samplingProtocol = "Underwater visual census: 2 or more divers side by side along a GPS-tracked transect, each searching a 1.5 m swath.",
  samplingProtocolCode = "underwater_visual_census", surveyEvidence = "sample_table", responseType = "count", unitKind = "site",
  closure = "open", closureNote = "occasion = transect within the site-year, in time order: several transects on each of several dates, so replicates are partly spatial and partly temporal",
  periodKind = "year_or_season", occasionKind = "spatial", effortColumn = "obs_area_m2", taxonInclusion = "single",
  geographicCoverage = "Derwent Estuary and D'Entrecasteaux Channel, Tasmania, Australia",
  temporalCoverage = sprintf("%s/%s", substr(min(long$date), 1, 7), substr(max(long$date), 1, 7)),
  coordinatesCoarsened = list(value = TRUE, rule = "taxon", method = "coarsen_coords(): site coordinates snapped to their 0.1-degree cell centre, because Brachionichthys hirsutus is Critically Endangered (E7); site names replaced by codes HF01 to HF11."),
  covariateNote = "obs_area_m2 = divers x length x 1.5 m, as deposited; obs_length_m = transect length; obs_divers = team size; unit_region = the source's region name.",
  notShipped = list(`fish positions, lengths, depths, stress codes` = "per-fish records; positions would undo the coarsening",
                    `site names` = "replaced by codes, as a name would locate a Critically Endangered species",
                    `densities` = "fish per hectare, computed from y and the area"),
  notes = "Transects differ in length, so use obs_area_m2 as effort. The same fish may be seen on several dates.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = data.table(period = 1:2, year = 2015:2016), script = "data/lynch_2017_handfish_count.R")
stage_dict_row(TABLE, description = "Counts of the Critically Endangered spotted handfish (Brachionichthys hirsutus) on 204 dive transects with searched area at 11 sites in southeast Tasmania, 2015-2016.",
  url = paste0("https://doi.org/", DOI), reference = cite, doi_paper = "", doi_data = DOI, original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "Coordinates coarsened to 0.1 degree and site names coded.", source_via = "CSIRO Data Access Portal")
stage_tag_row(TABLE, ds, taxon_group = "Fish", model_family = "N-mixture (open, spatial replicates)", sampling_protocol = "underwater_visual_census",
  design = "Multi-season (2 years, 5-15 transects per site-year)", realm = "Marine", country = "AUS", coordinates = "Coarsened (0.1 deg)",
  notes = "Critically Endangered single species; searched area as effort.")
