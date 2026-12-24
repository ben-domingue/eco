#!/usr/bin/env Rscript
# Tables: shitikov_2021_vologda_bootedwarbler_cjs, shitikov_2021_vologda_whinchat_cjs, shitikov_2021_vologda_wagtail_cjs
# Source: Dryad doi:10.5061/dryad.44j0zpc9h, version 99365 (published 2021-01-09), licence CC0 1.0 (asserted).
# Paper:  Shitikov, D., Grudinskaya, V., Makarova, T., Vaytina, T., Fedotova, S., Samsonov, S., & Grabovsky, A. (2020). Low first-year apparent survival of passerines in abandoned fields in
#         northwestern Russia. The Condor 122, duaa008. doi:10.1093/condor/duaa008. NOT READ: the publisher and BioOne
#         refuse scripted requests. Used: the abstract, and for the field protocol the same group's earlier paper on
#         the same three species, Shitikov, D. et al. (2012) Ornis Fennica 89, 53-62 (open access; Russian North
#         National Park, Kirillov district, Vologda region; nestlings of 5-8 days ringed in the nest with a metal and
#         one colour ring; colour-ringed birds looked for in territory censuses and mist-netted each breeding season).
# Data:   Condor_Raw_data.xlsx, sheet MARK: one row per nestling (3,457): Bird ID, a 0/1 column for each year 2002-2018,
#         three species indicators, fledge date (day 1 = 1 June), and a MARK ";" column. No missing cells.
# Mapping (CJS, one table per species, ruling #20): unit = bird ("vb<Bird ID>"), period = 1..17 (2002-2018), y = the
#   cell. All were ringed as nestlings, so rows begin in the hatching year (E4.4), the first 1 of the history.
#   unit_fledge_doy_june (day 1 = 1 June), unit_hatch_year. surveyEvidence = deposited_matrix. No coordinates.
# Checks against the abstract: 1,363 / 1,699 / 395 nestlings; 12 / 29 / 13 birds ever seen again.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
suppressMessages(library(readxl))
SCRIPT <- "data/shitikov_2021_vologda_passerine_cjs.R"; DOI <- "10.5061/dryad.44j0zpc9h"
dir <- download_dryad(DOI, "shitikov_2021_vologda_passerine_cjs")
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"), attr(dir, "version") == "99365")
x <- as.data.table(read_excel(file.path(dir, "Condor_Raw_data.xlsx"), sheet = "MARK", .name_repair = "minimal"))
YEARS <- 2002:2018
stopifnot(nrow(x) == 3457L, ncol(x) == 23L, identical(names(x)[1:21], c("Bird ID", YEARS, "Iduna caligata", "Saxicola rubetra", "Motacilla flava")))
setnames(x, c("id", YEARS, "ic", "sr", "mf", "fledge", "semi"))
H <- as.matrix(x[, 2:18]); storage.mode(H) <- "integer"
stopifnot(!anyNA(H), all(H %in% 0:1), all(rowSums(H) >= 1L), !anyDuplicated(x$id), all(x$ic + x$sr + x$mf == 1),
          !anyNA(x$fledge), all(x$semi == ";"))
x[, `:=`(first = apply(H, 1, function(r) which(r == 1L)[1]), n = rowSums(H), row = .I)]
CIT <- "Shitikov, D. (2021). Low first-year apparent survival of passerines in abandoned fields in northwestern Russia [Dataset]. Dryad. https://doi.org/10.5061/dryad.44j0zpc9h"
REF <- "Shitikov, D., Grudinskaya, V., Makarova, T., Vaytina, T., Fedotova, S., Samsonov, S., & Grabovsky, A. (2020). Low first-year apparent survival of passerines in abandoned fields in northwestern Russia. The Condor, 122, duaa008."
SP <- list(list(col = "ic", t = "bootedwarbler", code = "IDUCAL", sci = "Iduna caligata", vern = "Booted warbler", n = 1363L, re = 12L),
           list(col = "sr", t = "whinchat", code = "SAXRUB", sci = "Saxicola rubetra", vern = "Whinchat", n = 1699L, re = 29L),
           list(col = "mf", t = "wagtail", code = "MOTFLA", sci = "Motacilla flava", vern = "Western yellow wagtail", n = 395L, re = 13L))
for (s in SP) {
  TABLE <- sprintf("shitikov_2021_vologda_%s_cjs", s$t)
  d <- x[get(s$col) == 1]
  stopifnot(nrow(d) == s$n, sum(d$n > 1) == s$re)
  long <- d[, .(period = first:17L), by = .(row, id, first, fledge)]
  long[, y := H[cbind(row, period)]]
  stopifnot(all(long[period == first, y] == 1L), sum(long$y) == sum(H[d$row, ]))
  P0 <- min(d$first)
  long <- long[, .(unit = paste0("vb", id), taxon = s$code, y, period, unit_hatch_year = YEARS[first], unit_fledge_doy_june = as.integer(fledge))]
  long <- order_eco(long)
  taxa <- make_taxa(s$code, s$sci, vernacularName = s$vern)
  taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
  stopifnot(identical(taxa$taxon_iucnCategory, "LC"))
  pr <- sort(unique(long$period)); periods <- data.table(period = pr, year = YEARS[pr])
  periods[, n_ringed := sapply(period, function(t) sum(d$first == t))]
  dataset <- list(
    title = sprintf("Annual histories of %s %s ringed as nestlings in abandoned fields, northwestern Russia, %d-2018", format(s$n, big.mark = ","), tolower(s$vern), YEARS[P0]),
    creator = "Shitikov, Dmitry", pubDate = "2021", doi = DOI, sourceURL = paste0("https://doi.org/", DOI), citation = CIT,
    paperDOI = "10.1093/condor/duaa008",
    intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = sprintf("Mark-resight histories of %s ringed as nestlings in abandoned agricultural fields of northwestern Russia and looked for on the breeding grounds in later years; used with two other passerines to estimate first-year apparent survival (Cormack-Jolly-Seber). %d of the %s birds were ever seen again.", s$sci, s$re, format(s$n, big.mark = ",")),
    samplingProtocol = "Nestlings ringed in the nest each breeding season; ringed birds resighted or recaptured on the study fields in later breeding seasons; one record per year.",
    samplingProtocolCode = "ring_resight", surveyEvidence = "deposited_matrix",
    responseType = "detection", unitKind = "individual", closure = "none", closureNote = "one annual occasion per year",
    periodKind = "year_or_season", occasionKind = "none", taxonInclusion = "single",
    geographicCoverage = "Abandoned agricultural fields, northwestern Russia (Vologda region according to the group's earlier papers); no coordinates deposited",
    temporalCoverage = sprintf("%d/2018", YEARS[P0]),
    covariateNote = "unit_hatch_year: year of hatching and ringing. unit_fledge_doy_june: fledge date, day 1 = 1 June.",
    notes = "Rows begin in the hatching year (marked as nestlings, E4.4); the first y = 1 of each bird is its ringing. The first year with rows is the first year a nestling of this species was ringed. The paper could not be opened; the protocol is from its abstract and the group's 2012 paper (Ornis Fennica 89, 53-62). The deposit's sibling tables hold the other two species.",
    notShipped = list(adults = "birds ringed as adults are not in the deposit"))
  ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = SCRIPT)
  stage_dict_row(TABLE,
    description = sprintf("Annual CJS histories of %s %s (%s) ringed as nestlings in abandoned fields of northwestern Russia, %d-2018, with fledge date; %d birds were ever seen again.", format(s$n, big.mark = ","), tolower(s$vern), s$sci, YEARS[P0], s$re),
    url = paste0("https://doi.org/", DOI), reference = REF, doi_paper = "10.1093/condor/duaa008", doi_data = DOI,
    original_license = "CC0 1.0", derived_license = "CC0 1.0", notes = "One table per species (ruling #20). Paper not opened (publisher refuses scripts).", source_via = "Dryad")
  stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "CJS capture-recapture",
    sampling_protocol = "ring_resight", design = sprintf("Multi-season (%d years, %d-2018)", ds$summary$n_periods, YEARS[P0]),
    realm = "Terrestrial", country = "RUS", coordinates = "None in source", notes = "Marked as nestlings: rows from the hatching year (E4.4). Very low return rate.")
}
