#!/usr/bin/env Rscript
# Tables: chen_2019_ntaiwan_fish_trammel_count, chen_2019_ntaiwan_fish_uvc_count
# Source: Dryad doi:10.5061/dryad.7hf2j (CC0 1.0), version 1 (published 2019-04-11)
#   Chen, H., Chen, C.-Y. & Shao, K.-T. (2019). Data from: Time series dataset of fish assemblages near thermal
#   discharges at nuclear power plants in northern Taiwan.
# Paper:  Chen, H., Chen, C.-Y. & Shao, K.-T. (2018). Scientific Data 5, 180085, doi:10.1038/sdata.2018.85 (open, read).
# Data:   four species x sample count matrices (trammel net and underwater visual census, Plant I Shihmen and Plant II
#         Yehliu), columns named Plant_Station_Month_Year; no NA; "Reference of species.xlsx" gives each name's authority;
#         README.txt. Individuals sum to the paper's totals (1,816; 1,173; 46,219; 154,655; asserted).
# Quirk:  in the Plant I census file the station-b columns run ..., Nov_13, May_12, Jun_12, Aug_12, Oct_12, Apr_15, ...:
#         the second set of "12" labels sits where 2014 belongs, station b has no 2014 column, and station a was
#         surveyed in May, Jun, Aug and Oct 2014. They are read as 2014 (asserted). "Jul1_06" is a second July 2006 census.
# Mapping: two methods at different stations = two tables (E4, ruling #31). unit = plant and station (trammel: A 300 m,
#   B 800 m from the outlet bay; census: a = outlet-bay jetty, b = control jetty), taxon = species code, period = year,
#   occasion = the year's sample in date order (about quarterly), obs_month. A survey exists where the file has a
#   column (row_presence); columns of zeros are samples with no fish (the paper reports a minimum of 0 species).
# Coordinates: none in the deposit; the paper prints one position per station. They are not added: the
#   assemblages include CR/EN/VU species, and with four stations a 0.1 degree cell adds nothing to geographicCoverage.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
dir <- download_dryad("10.5061/dryad.7hf2j", "chen_2019_ntaiwan_fish")
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
ref <- as.data.table(readxl::read_excel(file.path(dir, "Reference of species.xlsx")))
setnames(ref, c("sci", "authority")); ref <- unique(ref)

read_one <- function(f, n_sp, n_col, total) {
  d <- fread(file.path(dir, f), header = TRUE)
  m <- as.matrix(d[, -1]); sci <- gsub("_", " ", d[[1]])
  stopifnot(dim(m) == c(n_sp, n_col), !anyNA(m), all(m >= 0), all(m == round(m)), sum(m) == total,
            !anyDuplicated(sci), all(sci %in% ref$sci), all(rowSums(m) > 0))
  p <- tstrsplit(colnames(m), "_")
  s <- data.table(j = seq_len(ncol(m)), plant = p[[1]], st = p[[2]], month = match(substr(p[[3]], 1, 3), month.abb), year = 2000L + as.integer(p[[4]]))
  if (f == "Underwater visual census_Plant I.csv") {
    k <- s[st == "b" & year == 2012][5:8, j]
    stopifnot(s[st == "b" & year == 2012, .N] == 8, s[st == "b" & year == 2014, .N] == 0,
              s[j == min(k) - 1, year] == 2013, s[j == max(k) + 1, year] == 2015, identical(s[j %in% k, month], s[st == "a" & year == 2014, month]))
    s[j %in% k, year := 2014L]
  }
  s[, date_i := year * 12L + month]
  stopifnot(!anyNA(s), s[, all(diff(date_i) >= 0), by = st]$V1)            # columns are in date order at each station
  s[, occasion := seq_len(.N), by = .(st, year)]
  stopifnot(s$occasion <= 4)
  s[, .(unit = paste(plant, st, sep = "_"), sci = sci, y = as.integer(m[, j]), year, occasion, obs_month = month), by = j][, j := NULL]
}
# six-letter codes (genus 3 + species 3), one more species letter at a time where two names collide
code_of <- function(sci) {
  g <- sub(" .*", "", sci); e <- sub("^\\S+ ", "", sci); n <- rep(3L, length(sci)); gn <- rep(3L, length(sci))
  mk <- function() toupper(paste0(substr(g, 1, gn), substr(gsub(" ", "", e), 1, n)))
  while (any(dup <- mk() %in% mk()[duplicated(mk())])) { n[dup] <- n[dup] + 1L; gn[dup & n > 6L] <- gn[dup & n > 6L] + 1L }
  mk()
}
codes <- ref[, .(sci = unique(sci))][, code := code_of(sci)]
stopifnot(!anyDuplicated(codes$code))

build <- function(name, files, n_rows_src, units, title, abstract, protocol, code, cov, notes, desc, tagnote, notShipped) {
  long <- rbindlist(lapply(files, function(a) do.call(read_one, a)))
  sp <- sort(unique(long$sci)); smp <- unique(long[, .(unit, year, occasion, obs_month)])
  stopifnot(nrow(smp) == n_rows_src, setequal(smp$unit, units$unit))
  y0 <- min(smp$year) - 1L
  full <- smp[rep(seq_len(.N), each = length(sp))][, sci := rep(sp, nrow(smp))]
  full <- merge(full, long[, .(unit, year, occasion, sci, y)], by = c("unit", "year", "occasion", "sci"), all.x = TRUE)
  full[is.na(y), y := 0L]      # a species only ever recorded at the other plant (same protocol, complete list): not seen here
  stopifnot(sum(full$y) == sum(long$y), nrow(full) == nrow(smp) * length(sp))
  full[, `:=`(taxon = codes$code[match(sci, codes$sci)], period = year - y0)]
  full <- order_eco(merge(full[, .(unit, taxon, y, period, occasion, obs_month)], units, by = "unit"))
  txn <- codes[match(sp, sci)]
  taxa <- make_taxa(txn$code, sp, taxonRemarks = ref$authority[match(sp, ref$sci)])
  setnames(taxa, "taxonRemarks", "sourceNameWithAuthority")
  yrs <- sort(unique(smp$year)); stopifnot(yrs == seq(min(yrs), max(yrs)))
  dataset <- list(
    title = title, creator = "Chen, Hungyen; Chen, Ching-Yi; Shao, Kwang-Tsao", pubDate = "2019",
    doi = "10.5061/dryad.7hf2j", sourceURL = "https://doi.org/10.5061/dryad.7hf2j",
    citation = "Chen, H., Chen, C.-Y., & Shao, K.-T. (2019). Data from: Time series dataset of fish assemblages near thermal discharges at nuclear power plants in northern Taiwan [Dataset]. Dryad. https://doi.org/10.5061/dryad.7hf2j",
    paperDOI = "10.1038/sdata.2018.85",
    intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = abstract, samplingProtocol = protocol, samplingProtocolCode = code, surveyEvidence = "row_presence",
    responseType = "count", unitKind = "site", closure = "open",
    closureNote = "Occasions are the up to four samples of a calendar year, months apart; the source describes seasonal species.",
    occasionKind = "time", periodKind = "year_or_season", taxonInclusion = "recorded",
    temporalCoverage = sprintf("%d/%d", min(yrs), max(yrs)),
    geographicCoverage = "Coastal waters off the 1st (Shihmen, about 25.3 N 121.6 E) and 2nd (Yehliu, about 25.2 N 121.7 E) nuclear power plants, northern Taiwan",
    notShipped = notShipped, notes = notes)
  ds <- write_table(full, name, dataset, taxa = taxa, periods = data.table(period = yrs - y0, year = yrs), script = "data/chen_2019_ntaiwan_fish.R")
  stage_dict_row(name, description = desc, url = "https://doi.org/10.5061/dryad.7hf2j",
    reference = "Chen, H., Chen, C.-Y., & Shao, K.-T. (2018). Time series dataset of fish assemblages near thermal discharges at nuclear power plants in northern Taiwan. Scientific Data, 5, 180085.",
    doi_paper = "10.1038/sdata.2018.85", doi_data = "10.5061/dryad.7hf2j", original_license = "CC0 1.0",
    notes = "Dryad version zip; two tables from one deposit (trammel net, underwater visual census).", source_via = "Dryad")
  stage_tag_row(name, ds, taxon_group = "Fish", model_family = "N-mixture (community, open)", sampling_protocol = code,
    design = "Multi-season (quarterly samples within years)", realm = "Marine", country = "TWN", coordinates = "None in source", notes = tagnote)
  invisible(ds)
}
coord_note <- "station positions are printed in the paper, not deposited; not added because the assemblage includes species listed CR, EN or VU"

build("chen_2019_ntaiwan_fish_trammel_count",
  list(list("Trammel net sampling_Plant I.csv", 124, 131, 1816), list("Trammel net sampling_Plant II.csv", 140, 130, 1173)), 261,
  data.table(unit = c("I_A", "I_B", "II_A", "II_B"), unit_plant = c("I", "I", "II", "II"), unit_station_type = c("experimental", "control", "experimental", "control"),
             unit_distance_from_outlet_m = c(300, 800, 300, 800)),
  title = "Quarterly trammel-net catches of fish at four stations off two nuclear power plants, northern Taiwan, 2001-2017",
  abstract = "Long-term monitoring of whether thermal discharge affects fish assemblages: bottom-set trammel nets fished about four times a year at an experimental and a control station off each of two nuclear power plants in northern Taiwan.",
  protocol = "Three-layer bottom-set trammel net (500 m x 3 m per layer, 15 cm outer and 5 cm inner mesh) set by fishermen for about 12 hours overnight at 300 m (experimental) and 800 m (control) from the outlet bay, about four times a year; all fish identified and counted in the laboratory.",
  code = "gill_net",
  notes = "Months per sample are as deposited (no days). Fifteen samples caught no fish and are kept. The paper says sampling began in January 2001 at Station 1A; the deposit has that sample (no fish) under station I_B. Below the sample floor (4 stations).",
  desc = "Fish caught in trammel nets at experimental and control stations off two nuclear power plants in northern Taiwan, about four samples a year, 2001-2017.",
  tagnote = "Trammel net; four stations, long series.", notShipped = list(station_coordinates = coord_note))

build("chen_2019_ntaiwan_fish_uvc_count",
  list(list("Underwater visual census_Plant I.csv", 159, 112, 46219), list("Underwater visual census_Plant II.csv", 180, 135, 154655)), 247,
  data.table(unit = c("I_a", "I_b", "II_a", "II_b"), unit_plant = c("I", "I", "II", "II"), unit_station_type = c("experimental", "control", "experimental", "control"),
             unit_transect_length_m = c(120, 110, 120, 110)),
  title = "Quarterly underwater visual census counts of reef fish at four stations off two nuclear power plants, northern Taiwan, 2000-2017",
  abstract = "Long-term monitoring of whether thermal discharge affects fish assemblages: divers counted reef fish about four times a year along a transect at the outlet-bay jetty and at a control jetty of each of two nuclear power plants in northern Taiwan.",
  protocol = "Two divers recorded species and abundance along a 120 m (outlet-bay jetty) or 110 m (control jetty) transect for 40-50 minutes per census, about four times a year, at 4-8 m depth at Plant I and 3-6 m at Plant II.",
  code = "visual_census",
  notes = "The paper says schools of more than about 50 individuals were counted in units of 15 or 25, so large counts are estimates; the deposit does not mark them and no flag is added. Four Plant I station-b columns labelled 2012 a second time (May, Jun, Aug, Oct) are read as 2014 from their position and months. Station I_b was surveyed from 2007. Two July 2006 censuses at I_a are occasions 3 and 4. Below the sample floor (4 stations).",
  desc = "Reef fish counted by divers along transects at outlet and control jetties of two nuclear power plants in northern Taiwan, about four censuses a year, 2000-2017.",
  tagnote = "Large schools counted in units of 15 or 25, unmarked.", notShipped = list(station_coordinates = coord_note))
