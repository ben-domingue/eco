#!/usr/bin/env Rscript
# Table:  kabota_2025_morogoro_hoverfly_count
# Source: Dryad doi:10.5061/dryad.4xgxd25q6 (CC0 1.0), version 4 (2025-12-04)
#   Kabota, S.A., Tairo, J.C., Kudra, A.B., Majubwa, R., De Meyer, M., Virgilio, M., Jordaens, K. & Mwatawala, M.
#   (2025). Comparison of hand netting and pan trapping methods for estimating hover fly diversity ...
# Paper:  Kabota et al. (2025). Agricultural and Forest Entomology 28(2), 245-258, doi:10.1111/afe.70026 (not openly
#         readable). Design read from the Dryad record and README and from the open companion paper on the same 11,520
#         samples, Kabota et al. (2025) PLoS ONE 20, e0327126, doi:10.1371/journal.pone.0327126.
# Data:   Meta_data.xlsx, 11,520 rows = 20 fields x 3 crops x 32 weeks x 2 methods x 3 replicates (complete), with field
#         covariates and 55 species columns of counts (0-34), no NA; total_catch equals their sum (asserted).
# Mapping: unit = subplot (field x crop), cluster_id = field, period = weekly sampling (1-32; 8 weeks in each of 4
#   seasons), occasion 1-3 = the three hand-net transects, 4-6 = the three pan traps (obs_method, obs_replicate).
#   Both methods were applied in every subplot in every week: a paired design, so one table with obs_method
#   (E4 ruling #31, E9 experimental). Pan traps were re-placed at random, so a pan replicate is not a fixed point.
# Coordinates: NOT SHIPPED. The file holds 20 positions that follow the sampling week and not the field: a week has one
#   or two positions, one of them shared by all 20 fields, and each field takes all 20 over the study (asserted; it
#   looks like blocks of 576 rows filled down the date-sorted sheet). They locate nothing.
#   This also leaves nothing to coarsen under E7.
# Taxa: 55 columns; misspellings resolved to the GBIF spelling (lookup below), the source's name kept. "aff." names are
#   not the named species: genus rank.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "kabota_2025_morogoro_hoverfly_count"
dir <- download_dryad("10.5061/dryad.4xgxd25q6", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
d <- as.data.table(readxl::read_excel(file.path(dir, "Meta_data.xlsx"), guess_max = 20000))
cols <- names(d)[18:72]
m <- as.matrix(d[, cols, with = FALSE])
stopifnot(nrow(d) == 11520, ncol(d) == 72, !anyNA(d), all(m >= 0), all(m == round(m)), max(m) == 34, all(rowSums(m) == d$total_catch),
          all(colSums(m) > 0), !anyDuplicated(d[, .(Trapping, field, crop, replicate, season_1_4, week_n)]),
          uniqueN(d$field) == 20, uniqueN(d$crop) == 3, setequal(d$replicate, 1:3), setequal(d$Trapping, c("pan_trap", "sweep_net")))
d[, date := as.Date(collection_date)]
d[, pos := paste(latitude, longitude)]
pp <- d[, .(nf = uniqueN(field)), by = .(date, pos)][, .(n = .N, shared = max(nf)), by = date]
stopifnot(uniqueN(d$pos) == 20, d[, uniqueN(pos), by = field]$V1 == 20, pp$n <= 2, pp$shared == 20)   # one position common to all 20 fields every week
wk <- unique(d[, .(date, year = Year, season = season_nested_in_year, week_in_season = as.integer(sub("W", "", week_n)))])[order(date)][, period := .I]
stopifnot(nrow(wk) == 32, wk[, all(week_in_season == 1:8), by = .(year, season)]$V1)
stopifnot(nrow(unique(d[, .(field, altitude, altitude_masl, management)])) == 20)

g <- sub("_.*", "", cols); e <- sub("^[^_]+_", "", cols)
g_ok <- c(Allobanccha = "Allobaccha", Eupeoedes = "Eupeodes")
e_ok <- c(hypoxanthus = "hypoxantha", calopus = "calopa", puctifrons = "punctifrons", triagulifera = "triangulifera",
          striglatus = "strigilatus", dibaphus = "dibapha")
stopifnot(all(names(g_ok) %in% g), all(names(e_ok) %in% e))
gl <- ifelse(g %in% names(g_ok), g_ok[g], g); el <- ifelse(e %in% names(e_ok), e_ok[e], e)
is_g <- e == "sp" | grepl("^aff", e)
code <- toupper(paste0(substr(g, 1, 3), substr(sub("^aff\\.?_", "AF", e), 1, 3)))
code[e == "sp"] <- toupper(paste0(substr(g[e == "sp"], 1, 6), "SP"))
dup <- code %in% code[duplicated(code)]
code[dup] <- toupper(paste0(substr(g[dup], 1, 3), substr(sub("^aff\\.?_", "AF", e[dup]), 1, 5)))
stopifnot(!anyDuplicated(code), sum(is_g) == 7)
src <- gsub("_", " ", cols)
rem <- ifelse(e == "sp", "Identified to genus only", ifelse(is_g, "The source's 'aff.' name: related to, not identified as, the named species; keyed to the genus",
       ifelse(gl != g | el != e, paste("Source spelling; matched as", gl, el), "")))
taxa <- make_taxa(code, src, lookupName = ifelse(is_g, gl, paste(gl, el)), taxonRank = ifelse(is_g, "genus", "species"), taxonRemarks = rem, exact = FALSE)
for (i in which(is_g)) {
  h <- gbif_taxon_hinted(gl[i], list(kingdom = "Animalia", order = "Diptera", family = "Syrphidae"))
  stopifnot(identical(h$canonicalName, gl[i]), identical(h$rank, "genus"), identical(h$kingdom, "Animalia"))
  taxa[i, `:=`(taxonID = h$taxonID, gbifMatchType = h$matchType, gbifAcceptedName = NA_character_)]
}
stopifnot(all(taxa$gbifMatchType[!is_g] == "EXACT"), !anyNA(taxa$taxonID))

long <- melt(d, id.vars = c("field", "crop", "date", "Trapping", "replicate", "altitude", "altitude_masl", "management"), measure.vars = cols,
             variable.name = "col", value.name = "y", variable.factor = FALSE)
long <- long[, .(unit = paste(field, crop, sep = "_"), taxon = code[match(col, cols)], y = as.integer(y), period = wk$period[match(date, wk$date)],
                 occasion = as.integer(replicate) + 3L * (Trapping == "pan_trap"), date = format(date), cluster_id = field,
                 unit_crop = crop, unit_management = fifelse(management == "agro_ISeBAF", "agroecological", management),
                 unit_zone = fifelse(altitude == "low", "plateau", "mountainous"), unit_elevation_m = altitude_masl,
                 obs_method = fifelse(Trapping == "pan_trap", "pan_trap", "hand_net"), obs_replicate = as.integer(replicate))]
stopifnot(setequal(d$altitude, c("low", "high")), setequal(d$management, c("agro_ISeBAF", "conventional")),
          nrow(long) == 11520 * 55, uniqueN(long$unit) == 60, sum(long$y) == sum(m))
long <- order_eco(long)
periods <- wk[, .(period, date = format(date), year, season, week_in_season)]

dataset <- list(
  title = "Weekly hand-net and pan-trap counts of 55 hoverfly taxa in 60 cucurbit subplots, Morogoro, Tanzania, 2022-2023",
  creator = "Kabota, Sija Amos; Tairo, Jenipher C.; Kudra, Abdul B.; Majubwa, Ramadhani; De Meyer, Marc; Virgilio, Massimiliano; Jordaens, Kurt; Mwatawala, Maulid", pubDate = "2025",
  doi = "10.5061/dryad.4xgxd25q6", sourceURL = "https://doi.org/10.5061/dryad.4xgxd25q6",
  citation = "Kabota, S. A., Tairo, J. C., Kudra, A. B., Majubwa, R., De Meyer, M., Virgilio, M., Jordaens, K., & Mwatawala, M. (2025). Comparison of hand netting and pan trapping methods for estimating hover fly (Diptera: Syrphidae) diversity in the tropical agroecosystems of East Africa [Dataset]. Dryad. https://doi.org/10.5061/dryad.4xgxd25q6",
  paperDOI = "10.1111/afe.70026",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Hoverflies were sampled weekly for eight weeks in the rainy and the dry season of 2022 and 2023 in 20 cucurbit fields in two landscapes (plateau and mountainous) of the Morogoro region, Tanzania, with hand nets and yellow pan traps side by side, to compare the two methods and conventional with agroecological management.",
  samplingProtocol = "In each 15 x 45 m subplot (one of three cucurbit crops per field) and week, three permanent 15 m transects were hand-netted for 15 minutes each within a 2 m belt, and three yellow pan traps (15 cm, soapy water) were placed at random between the transects for 48 hours.",
  samplingProtocolCode = "hand_net_pan_trap", surveyEvidence = "row_presence",
  responseType = "count", unitKind = "site", closure = "closed",
  closureNote = "Occasions are the six samples of one subplot in one week: three transects and three pan traps.",
  occasionKind = c("method", "spatial"), periodKind = "session", taxonInclusion = "recorded",
  designNote = "Experimental list of E9 (paired multi-method design): obs_method separates two observation processes with different effort; do not pool occasions across methods.",
  temporalCoverage = "2022-04/2023-10", geographicCoverage = "Morogoro region, Tanzania (about 6.9 S, 37.6 E)",
  notShipped = list(coordinates = "latitude and longitude as deposited follow the sampling date, not the field (every field has the same 20 positions), so they do not locate the units",
    total_catch = "the sum of the species columns"),
  notes = "The method-comparison paper was not readable; the design is from the Dryad record and the open companion paper on the same samples (doi:10.1371/journal.pone.0327126). The companion paper gives the farms as land of Sokoine University of Agriculture and Sustainable Agriculture Tanzania. collection_date is one date per week for all fields and both methods, as deposited. The season labelled April-June 2023 has dates from 18 May to 6 July.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/kabota_2025_morogoro_hoverfly_count.R")
stage_dict_row(TABLE,
  description = "Weekly counts of 55 hoverfly taxa from three hand-net transects and three pan traps in each of 60 cucurbit subplots (20 fields) in Morogoro, Tanzania, over four seasons of 2022-2023.",
  url = "https://doi.org/10.5061/dryad.4xgxd25q6",
  reference = "Kabota, S., Tairo, J. C., Kudra, A., Majubwa, R., de Meyer, M., Virgilio, M., Jordaens, K., & Mwatawala, M. (2025). Comparison of hand-netting and pan-trapping methods for estimating hover fly (Diptera: Syrphidae) diversity in the tropical agroecosystems of East Africa. Agricultural and Forest Entomology, 28(2), 245-258.",
  doi_paper = "10.1111/afe.70026", doi_data = "10.5061/dryad.4xgxd25q6", original_license = "CC0 1.0",
  notes = "Dryad version zip. Deposited coordinates unusable (follow the date, not the field).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Invertebrates", model_family = "N-mixture (community, multi-method)", sampling_protocol = "hand_net_pan_trap",
  design = "Multi-session (32 weekly samplings in 4 seasons, 6 samples each)", realm = "Terrestrial", country = "TZA", coordinates = "None in source (deposited values unusable)",
  notes = "Experimental E9 (multi-method): occasions 1-3 hand net, 4-6 pan trap.")
