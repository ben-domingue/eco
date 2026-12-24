#!/usr/bin/env Rscript
# Tables: frishkoff_2019_dr_anolis_count (11 species, coordinates coarsened) and
#         frishkoff_2019_dr_anolis_exact_count (E7.3 sibling without the three IUCN-threatened species, coordinates as
#         published)
# Source: figshare, doi:10.6084/m9.figshare.7476413.v1, "anthropogenic_anolis_abundance_DR" (Frishkoff, 2019), licence
#         CC BY 4.0 from the DataCite record of the DOI (figshare's own API record has an empty licence field).
# Paper:  Frishkoff, L. O., Gabot, E., Sandler, G., Marte, C. & Mahler, D. L. (2019). Elevation shapes the reassembly of
#         Anthropocene lizard communities. Nature Ecology & Evolution 3: 638-646. doi:10.1038/s41559-019-0819-0.
#         Not openly readable; the design below is from the deposited read_me.rtf, model.R and analysis.R.
# Data:   packaged_data.rdata, a list `data` ("Complete raw data used in analysis"):
#         - NC, RC, NEWMARKS, PC: 56 plots x 11 species x 6 visits. NC = newly observed individuals, seen or caught,
#           with no evidence of a mark; NEWMARKS = those of them that were marked; RC = individuals seen with evidence of
#           a previous mark; PC = animals marked before the visit (the running sum of NEWMARKS, asserted). "NC + RC would
#           supply the total number of individuals observed during a given sampling session" (read_me.rtf).
#         - nrep: visits per plot, "6 unless bad weather, or other unfavorable conditions prevented 6 visits": 47 plots
#           with 6, six with 5, three with 3. The count arrays hold 0, not NA, at visits that did not happen; obs,
#           date.mat and night are NA exactly there (asserted).
#         - obs (observer code 1-12), night (-1 day, +1 night), date.mat (date of the visit), site.df (coordinates,
#           elevation, canopy openness, temperature, precipitation, closed canopy, habitat), region.names, strata.
#         model_output.rdata is the fitted model; model.R, functions.R, analysis.R are code. analysis.R spells out the
#         species names in the order of the codes.
# Mapping (community counts, multi-species mark-resight; responseType count, unitKind site):
#   unit = plot (the source's code), cluster_id = region / landscape (13), occasion = visit 1-6 in the source's order,
#   date = date of the visit; no period: each plot was visited over two to four days in one year (14 plots in 2016, 42
#   in 2017), so no plot recurs. taxon = species code.
#   y = NC + RC, the individuals observed at the visit. Its parts ship as obs_n_new (NC), obs_n_resighted (RC),
#   obs_n_newly_marked (NEWMARKS) and obs_n_marked_before (PC): the authors' mark-resight likelihood
#   (NC ~ Bin(p, N - PC), RC ~ Bin(p, PC)) is written from them.
#   surveyEvidence = effort_table: a visit exists where visit <= nrep; the zeros the arrays hold beyond that are padding.
#   E7: three species are IUCN EN or VU and native, and the coordinates are exact.
# Not shipped: see notShipped.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "frishkoff_2019_dr_anolis_count"; EXACT <- "frishkoff_2019_dr_anolis_exact_count"
SCRIPT <- "data/frishkoff_2019_dr_anolis_count.R"
dc <- fromJSON(download_cached("https://api.datacite.org/dois/10.6084/m9.figshare.7476413.v1", TABLE, "datacite_7476413.json"))
stopifnot(identical(dc$data$attributes$rightsList$rightsIdentifier, "cc-by-4.0"))
e <- new.env(); load(download_cached("https://ndownloader.figshare.com/files/13848176", TABLE, "packaged_data.rdata"), e)
d <- e$data
an <- readLines(download_cached("https://ndownloader.figshare.com/files/14370503", TABLE, "analysis.R"), warn = FALSE)
stopifnot(any(grepl('spp.full<-c("aliniger", "baleatus", "chlorocyanus", "christophei", "cybotes", "distichus", "etheridgei", "fowleri", "insolitus", \'olsoni\', \'semilineatus\')', an, fixed = TRUE)))
SP <- c("AL", "BA", "CHL", "CHR", "CY", "DI", "ET", "FO", "IN", "OL", "SE")
NM <- paste("Anolis", c("aliniger", "baleatus", "chlorocyanus", "christophei", "cybotes", "distichus", "etheridgei",
                        "fowleri", "insolitus", "olssoni", "semilineatus"))
s <- as.data.table(d$site.df); plots <- s$site.code
stopifnot(nrow(s) == 56L, !anyDuplicated(plots), !anyNA(s))
for (a in c("NC", "RC", "PC", "NEWMARKS"))
  stopifnot(identical(dim(d[[a]]), c(56L, 11L, 6L)), identical(dimnames(d[[a]])$plot, plots),
            identical(dimnames(d[[a]])$sp, SP), !anyNA(d[[a]]), all(d[[a]] >= 0 & d[[a]] == round(d[[a]])))
nrep <- as.integer(d$nrep); surv <- outer(1:56, 1:6, function(i, j) j <= nrep[i])
dates <- sapply(d$date.mat, as.numeric)                         # days since 1970-01-01 (origin attribute asserted)
stopifnot(identical(names(d$nrep), plots), identical(rownames(d$obs), plots), identical(rownames(d$night), plots),
          identical(rownames(d$date.mat), plots), identical(as.numeric(attr(d$date.mat[[1]], "origin")), c(1, 1, 1970)),
          identical(as.integer(table(nrep)), c(3L, 6L, 47L)), sum(nrep) == 321L,
          identical(unname(!is.na(d$obs)), surv), identical(unname(!is.na(dates)), surv),
          identical(unname(!is.na(d$night)), surv), all(d$night[surv] %in% c(-1, 1)))
for (k in 1:11) stopifnot(all((d$NC + d$RC + d$NEWMARKS)[, k, ][!surv] == 0),       # padding beyond nrep is 0
                          all(d$NEWMARKS[, k, ] <= d$NC[, k, ]), all(d$RC[, k, ] <= d$PC[, k, ]))
for (i in 1:56) for (k in 1:11) stopifnot(all(d$PC[i, k, 1:nrep[i]] == c(0, cumsum(d$NEWMARKS[i, k, ]))[1:nrep[i]]))
span <- apply(dates, 1, function(z) diff(range(z, na.rm = TRUE)) + 1); yr <- format(as.Date(dates[, 1]), "%Y")
stopifnot(all(apply(dates, 1, function(z) all(diff(z[!is.na(z)]) >= 0))), min(span) == 2, max(span) == 4, sum(yr == "2016") == 14L, sum(yr == "2017") == 42L)

g <- CJ(j = 1:6, k = 1:11, i = 1:56)[surv[cbind(i, j)]]
ix <- as.matrix(g[, .(i, k, j)]); ij <- as.matrix(g[, .(i, j)])
long <- data.table(unit = plots[g$i], taxon = SP[g$k], y = as.integer(d$NC[ix] + d$RC[ix]), occasion = g$j,
  date = format(as.Date(dates[ij])), observer = paste0("O", d$obs[ij]), cluster_id = as.character(d$region.names)[g$i],
  unit_decimalLatitude = s$Y[g$i], unit_decimalLongitude = s$X[g$i], unit_elevation_m = s$elev[g$i],
  unit_canopy_open_pct = round(s$CC[g$i], 4), unit_canopy_closed = as.integer(s$closed[g$i]), unit_habitat = s$habitat[g$i],
  unit_mean_temp_c = s$MAT[g$i], unit_precip_mm = s$MAP[g$i], obs_night = as.integer(d$night[ij] == 1),
  obs_n_new = as.integer(d$NC[ix]), obs_n_resighted = as.integer(d$RC[ix]),
  obs_n_newly_marked = as.integer(d$NEWMARKS[ix]), obs_n_marked_before = as.integer(d$PC[ix]))
long <- order_eco(long)
stopifnot(nrow(long) == 321L * 11L, uniqueN(long$unit) == 56L, uniqueN(long$cluster_id) == 13L,
          all(substr(long$unit, 1, 4) == long$cluster_id), sum(long$y) == sum(d$NC) + sum(d$RC),
          all(long[, max(y), by = taxon]$V1 > 0))
strata <- c("ground", "mid-story/trunk", "canopy")[as.integer(d$strata[SP])]
taxa <- make_taxa(SP, NM, taxon_stratum = strata)
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
taxa[taxon == "OL", taxonRemarks := "spelled 'olsoni' in the deposited analysis.R"]
fl <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU")]
stopifnot(!anyNA(taxa$taxon_iucnCategory), setequal(fl$taxon, c("ET", "FO", "IN")))       # Hispaniolan endemics, native here
fltxt <- paste(sprintf("%s (IUCN %s)", fl$scientificName, fl$taxon_iucnCategory), collapse = ", ")
cc <- coarsen_coords(long$unit_decimalLatitude, long$unit_decimalLongitude)
coarse <- copy(long)[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon,
                            unit_coordinateUncertaintyInMeters = as.integer(cc$uncertainty_m),
                            unit_elevation_m = round(unit_elevation_m, -2))]
coarse <- order_eco(coarse); exact <- long[!taxon %in% fl$taxon]
stopifnot(all(coarse[, uniqueN(unit_elevation_m), by = unit]$V1 == 1L))

base <- list(
  creator = "Frishkoff, Luke O.", pubDate = "2019-02-25", doi = "10.6084/m9.figshare.7476413.v1",
  sourceURL = "https://doi.org/10.6084/m9.figshare.7476413.v1",
  citation = "Frishkoff, L. (2019). anthropogenic_anolis_abundance_DR [Data set]. figshare. https://doi.org/10.6084/m9.figshare.7476413.v1",
  paperDOI = "10.1038/s41559-019-0819-0",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  samplingProtocol = "Mark-resight visual surveys of Anolis lizards: up to six visits to a plot by day and by night over two to four days; at each visit the observer counts individuals with a mark (resighted) and without one (new), and marks new animals that are caught.",
  samplingProtocolCode = "visual_encounter", responseType = "count", unitKind = "site", closure = "closed",
  closureNote = "the visits to a plot fall within two to four days and the authors' model holds abundance constant across them. Visits are not independent draws of one unmarked population: animals are marked as the visits proceed (obs_n_marked_before), and an individual seen but not marked can be counted as new again.",
  occasionKind = "time", surveyEvidence = "effort_table",
  surveyEvidenceNote = "a visit exists where the visit number is at most the source's nrep (visits made to the plot); observer and date are given for exactly those visits. The source's count arrays hold 0 at the 15 visits not made, and those cells have no rows.",
  taxonInclusion = "recorded", temporalCoverage = "2016-07-18/2017-08-20",
  covariateNote = "obs_n_new + obs_n_resighted = y. obs_n_new: individuals with no evidence of a mark; obs_n_resighted: individuals with evidence of a previous mark; obs_n_newly_marked: new animals marked at the visit; obs_n_marked_before: animals of the species marked at the plot before the visit. obs_night: 1 for a night visit, 0 for a day visit. unit_canopy_open_pct: average of 20 densiometer readings; unit_canopy_closed: 1 for a closed canopy; unit_habitat: Forest (natural forest) or Anthro (pasture, agriculture or otherwise disturbed); unit_mean_temp_c and unit_precip_mm: mean annual temperature and precipitation. observer: the source's code. taxon_stratum (in __taxa): the vegetation stratum the authors assign to the species.",
  notes = "The paper was not readable by script; the design is from the deposited read_me and code. The authors fit a multi-species mark-resight model with a day/night effect, an observer effect and canopy openness on detection. cluster_id is the source's region (landscape) code; plot codes are the source's.")
base$samplingProtocolCode <- "visual_encounter"
ns <- list(model_output = "model_output.rdata, the fitted model (abundance estimates)",
  average_mass = "avmass: average body mass per species and plot predicted by a model",
  standardised_covariates = "centred and scaled copies of canopy openness, elevation, temperature and precipitation, and the scaling constants (the unscaled values ship)")
mk <- function(ex) c(list(title = sprintf("Mark-resight counts of %s Anolis species at 56 plots over up to six visits, Dominican Republic, 2016-2017%s",
    if (ex) "eight" else "11", if (ex) " (without threatened species, coordinates as published)" else " (coordinates coarsened)")), base, list(
  abstract = paste("Repeated counts of Anolis lizards at 56 plots in natural forest and human-modified habitat in 13 landscapes of the Dominican Republic, along elevation gradients from sea level to above 2,300 m: 321 visits, with new and resighted individuals told apart by marks.",
    if (ex) sprintf("The E7.3 sibling of %s without %s.", TABLE, fltxt) else sprintf("Coordinates coarsened for three threatened species; %s has the other eight at the published coordinates.", EXACT)),
  geographicCoverage = paste("Dominican Republic: 56 plots in 13 landscapes, 18.3 to 19.9 N, 68.3 to 71.3 W", if (ex) "" else "(0.1 degree cells)"),
  coordinatesCoarsened = if (ex) list(value = FALSE, method = sprintf("as published; the flagged species are not in this table (they are in %s, coarsened): %s", TABLE, fltxt)) else
    list(value = TRUE, rule = "taxon", method = sprintf("plot coordinates replaced by 0.1 degree cell centres (coarsen_coords) and elevation rounded to 100 m because these species, native here, are in the table: %s", fltxt)),
  notShipped = c(ns, if (ex) list(threatened_species = sprintf("%s: in %s only", fltxt, TABLE)) else list(exact_coordinates = sprintf("exact plot coordinates and elevations (in %s, without the flagged species)", EXACT)))))
stopifnot(all(s$Y > 18.3 & s$Y < 19.9), all(s$X > -71.3 & s$X < -68.3), min(s$elev) == 0, max(s$elev) > 2300)
ds1 <- write_table(coarse, TABLE, mk(FALSE), taxa = taxa, script = SCRIPT)
ds2 <- write_table(exact, EXACT, mk(TRUE), taxa = taxa[!taxon %in% fl$taxon], script = SCRIPT)
for (ex in c(FALSE, TRUE)) {
  t0 <- if (ex) EXACT else TABLE
  stage_dict_row(t0, description = sprintf("Counts of %s Anolis lizard species, new and resighted by mark, on up to six day and night visits to 56 forest and farmland plots in the Dominican Republic, 2016-2017.%s", if (ex) "eight" else "11", if (ex) " Without the three threatened species; coordinates as published." else " Coordinates coarsened to 0.1 degree."),
    url = "https://doi.org/10.6084/m9.figshare.7476413.v1",
    reference = "Frishkoff, L. O., Gabot, E., Sandler, G., Marte, C. & Mahler, D. L. (2019). Elevation shapes the reassembly of Anthropocene lizard communities. Nature Ecology & Evolution, 3, 638-646. https://doi.org/10.1038/s41559-019-0819-0",
    doi_paper = "10.1038/s41559-019-0819-0", doi_data = "10.6084/m9.figshare.7476413.v1", original_license = "CC BY 4.0 (DataCite record)",
    derived_license = "CC BY 4.0", notes = "y = new + resighted individuals per visit; the parts and the number marked before the visit are obs_ columns, so the authors' mark-resight model can be fitted.", source_via = "figshare")
  stage_tag_row(t0, if (ex) ds2 else ds1, taxon_group = "Reptiles", model_family = "Community abundance (N-mixture, mark-resight)",
    sampling_protocol = "visual_encounter", design = "Single-season (56 plots, 3 to 6 visits over two to four days; mark-resight)", realm = "Terrestrial",
    country = "DOM", coordinates = if (ex) "As published" else "Coarsened (0.1 deg)",
    notes = if (ex) "Exact sibling without A. etheridgei, A. fowleri and A. insolitus." else "Coarsened for A. etheridgei, A. fowleri and A. insolitus.", status = "tagged")
}
