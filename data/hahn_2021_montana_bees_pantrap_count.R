#!/usr/bin/env Rscript
# Table:  hahn_2021_montana_bees_pantrap_count
# Source: Dryad doi:10.5061/dryad.2z34tmpmd (CC0 1.0), version 3 (2021-04-28)
#   Hahn, P., Kuhlman, M., Burrows, S., Mummey, D. & Ramsey, P. (2021). Data from: Relative bee abundance varies by
#   collection method and flowering richness.
# Paper:  Kuhlman, M.P., Burrows, S., Mummey, D.L., Ramsey, P.W. & Hahn, P.G. (2021). Ecological Solutions and
#         Evidence 2(2), e12071, doi:10.1002/2688-8319.12071. The publisher and NSF PAR refused scripted access; the
#         design here is from the Dryad record and the deposited metadata docx, not from the paper.
# Data:   MK_ESE_BeeAbundFloral_Early20152017.csv (3,852 rows): one row per genus (the nine most common) x plot x week x
#         method (n = net, pt = pan trap), April to mid-July ("Early") 2015-2017, zeros written out; Flower_Richness per
#         plot-week. The other two CSVs hold whole-site weekly totals.
# Mapping: unit = plot, taxon = genus, y = bees in pan traps, period = year, occasion = the year's survey weeks in order
#   (week of year in obs_week_of_year), obs_flower_richness.
# Survey set: inferred. The file has a plot-week only where at least one bee of the nine genera was caught (no all-zero
#   plot-week exists for either method). For pan traps this loses almost nothing: 254 of 20 plots x 13 weeks = 260 plot-weeks are there,
#   smallest catch 3 bees. For nets it does: 174 of 260 plot-weeks (2 to 18 plots a week), 45 of them with a
#   single bee, so empty net samples are missing and cannot be told from plots not netted. Nets are not shipped.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "hahn_2021_montana_bees_pantrap_count"
dir <- download_dryad("10.5061/dryad.2z34tmpmd", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
b <- fread(file.path(dir, "MK_ESE_BeeAbundFloral_Early20152017.csv"))
s <- b[, .(n = .N, t = sum(bee_abund), tot = unique(totnumb), fr = uniqueN(Flower_Richness)), by = .(Year, WOY, Location_Name, CollMeth)]
stopifnot(nrow(b) == 3852, !anyNA(b), !anyDuplicated(b[, .(Year, WOY, Location_Name, CollMeth, GenusName)]), all(b$Season == "Early"),
          all(s$n == 9), all(s$t == s$tot), all(s$t > 0), all(s$fr == 1), all((b$bee_abund > 0) == (b$pres == 1)),
          s[CollMeth == "pt", .N] == 254, s[CollMeth == "pt", min(t)] == 3, all(s[CollMeth == "pt", .N, by = .(Year, WOY)]$N %in% 19:20),
          s[CollMeth == "n", .N] == 174, s[CollMeth == "n", sum(t == 1)] == 45)
genera <- c("Andrena", "Anthophora", "Apis", "Bombus", "Halictus", "Lasioglossum", "Nomada", "Osmia", "Sphecodes")
stopifnot(setequal(b$GenusName, genera))
wk <- unique(b[CollMeth == "pt", .(Year, WOY)])[order(Year, WOY)][, occasion := seq_len(.N), by = Year]
stopifnot(nrow(wk) == 13, identical(wk[, .N, by = Year]$N, c(5L, 5L, 3L)))
p <- merge(b[CollMeth == "pt"], wk, by = c("Year", "WOY"))
long <- order_eco(p[, .(unit = Location_Name, taxon = toupper(substr(GenusName, 1, 6)), y = bee_abund, period = Year - 2014L, occasion,
                        obs_week_of_year = WOY, obs_flower_richness = Flower_Richness)])
stopifnot(nrow(long) == 254 * 9, uniqueN(long$taxon) == 9, uniqueN(long$unit) == 20)

taxa <- make_taxa(toupper(substr(genera, 1, 6)), genera, taxonRank = "genus", exact = FALSE)
for (i in seq_along(genera)) {                       # the strict match drops homonymous genera to the kingdom
  g <- gbif_taxon_hinted(genera[i], list(kingdom = "Animalia", order = "Hymenoptera"))
  stopifnot(identical(g$canonicalName, genera[i]), identical(g$rank, "genus"), identical(g$kingdom, "Animalia"))
  taxa[i, `:=`(taxonID = g$taxonID, gbifMatchType = g$matchType, gbifAcceptedName = NA_character_)]
}
dataset <- list(
  title = "Pan-trap counts of nine bee genera at 20 plots on MPG Ranch, Montana, April to July 2015-2017",
  creator = "Hahn, Philip; Kuhlman, Marirose; Burrows, Skylar; Mummey, Dan; Ramsey, Philip", pubDate = "2021",
  doi = "10.5061/dryad.2z34tmpmd", sourceURL = "https://doi.org/10.5061/dryad.2z34tmpmd",
  citation = "Hahn, P., Kuhlman, M., Burrows, S., Mummey, D., & Ramsey, P. (2021). Data from: Relative bee abundance varies by collection method and flowering richness: implications for understanding patterns in bee community data [Dataset]. Dryad. https://doi.org/10.5061/dryad.2z34tmpmd",
  paperDOI = "10.1002/2688-8319.12071",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Bees were sampled with pan traps and aerial nets at plots on MPG Ranch near Missoula, Montana, to test how the two methods represent the bee community through the season and along a gradient of flowering plant richness. This table holds the pan-trap counts of the nine most common genera.",
  samplingProtocol = "Pan traps set at each plot in three to five survey weeks a year, April to mid-July; bees identified and counted per genus. The number of flowering plant species at the plot was recorded in the same survey. Trap number and exposure are not in the deposit.",
  samplingProtocolCode = "pan_trap", surveyEvidence = "inferred",
  surveyEvidenceNote = "A survey exists where the deposit has a plot-week for pan traps, which it has only where at least one bee of the nine genera was caught; a survey that caught none would be absent. 254 of the 260 plot-weeks (20 plots x 13 weeks) are present and the smallest catch is 3 bees, so at most six surveys are missing.",
  responseType = "count", unitKind = "site", closure = "open",
  closureNote = "Occasions are weeks from April to July, across which the source reports strong seasonal change in abundance.",
  occasionKind = "time", periodKind = "year_or_season", taxonInclusion = "recorded",
  temporalCoverage = "2015/2017", geographicCoverage = "MPG Ranch, near Missoula, Montana, USA (no plot coordinates deposited)",
  notShipped = list(net_counts = "aerial-net counts of the same genera (174 plot-weeks): plot-weeks with no bee are absent, 45 of the 174 hold a single bee and 2 to 18 plots appear per week, so empty samples cannot be told from plots not netted",
    other_genera = "the source deposits only the nine most common genera at plot level",
    bee_richness = "a derived richness per sample, not defined in the metadata",
    site_totals = "weekly bee abundance and richness pooled over the ranch (two files, including the late season and 2014)"),
  notes = "The paper could not be opened by script; the design is from the Dryad record and its metadata file. Weeks are numbered as deposited (obs_week_of_year); no dates are given. Below the sample floor (20 plots).")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = data.table(period = 1:3, year = 2015:2017), script = "data/hahn_2021_montana_bees_pantrap_count.R")
stage_dict_row(TABLE,
  description = "Pan-trap counts of nine bee genera at 20 plots on MPG Ranch, Montana, in three to five weeks from April to July of 2015-2017, with flowering plant richness.",
  url = "https://doi.org/10.5061/dryad.2z34tmpmd",
  reference = "Kuhlman, M. P., Burrows, S., Mummey, D. L., Ramsey, P. W., & Hahn, P. G. (2021). Relative bee abundance varies by collection method and flowering richness: Implications for understanding patterns in bee community data. Ecological Solutions and Evidence, 2(2), e12071.",
  doi_paper = "10.1002/2688-8319.12071", doi_data = "10.5061/dryad.2z34tmpmd", original_license = "CC0 1.0",
  notes = "Dryad version zip. Net counts not shipped (empty samples missing).", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Invertebrates", model_family = "N-mixture (community, open)", sampling_protocol = "pan_trap",
  design = "Multi-season (3 years x 3-5 weeks)", realm = "Terrestrial", country = "USA", coordinates = "None in source",
  notes = "Genus level; survey set inferred.")
