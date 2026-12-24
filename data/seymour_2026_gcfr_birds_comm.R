#!/usr/bin/env Rscript
# Table:  seymour_2026_gcfr_birds_comm
# Source: Zenodo, doi:10.5281/zenodo.25573198 (v1, published 2026-12-23), licence as shown on the record: CC BY 4.0.
#   Seymour, C., Salas, L., Clark, M., Adegbola, F. O., Snyder, R., Turner, A. & Lee, A. T. K. Data and R code for: Sound
#   advice? A comparison of AI-based acoustic monitoring devices and point counts by humans for estimating survey-level
#   species richness in the Greater Cape Floristic Region, South Africa.
# Paper:  Seymour et al. (in press), Ostrich, doi:10.2989/00306525.2026.2754465. Not opened (publisher 403); the design is
#         from the deposit's README, and the meaning of the survey ids from the guide of the recordings' own dataset
#         (BioSoundSCape, ORNL DAAC, https://daac.ornl.gov/BIOSCAPE/guides/Acoustic_Data_Cape_Floristic.html).
# Data:   one zip. pc.spp.site.n633.csv and birdnet.spp.site.n633.csv: 67 focal species x 633 paired surveys, 0/1, one
#         file per method (same species and surveys in the same order, asserted); pc.birdnet.tog.n633.csv the two side by
#         side; pc.birdnet.csv season and richness per survey; species_comparison_n633.csv totals per species; "spp correct
#         list.csv" expert listening to randomly selected BirdNET detections of 43 species; "spp list with xc in.csv" names
#         of 58 species with xeno-canto counts; README.md; four R scripts.
# Survey ids are not site ids: "s2lam001_230725" is an AudioMoth's number (s2lam001) and the date its recording began at a
#   site (ORNL guide), and recorders moved between sites. The 633 ids hold 126 recorders, but the README says 478 sites,
#   so some sites were surveyed in both seasons and the deposit does not say which surveys share a site.
# Mapping (paired methods, one table with obs_method: ruling #31 as clarified 2026-11-04): unit = the survey (site visit),
#   taxon = the source's code, occasion = method (1 = human point count, 2 = BirdNET on the recorder's audio), y = 0/1 as
#   deposited. occasionKind = method. The replication is the two methods at each survey, which is how the authors compare
#   them (McNemar's tests). unit_season = Campaign; unit_recorder and unit_recording_start are read from the id.
#   BirdNET rows are the source's automated call (E9 ruling 2026-11-06): BirdNET-Analyzer v2.4, 2-second overlap, zero
#   confidence threshold (README), the same for every survey. No scores are deposited. They hold false positives: the
#   authors' listening checks go in __taxa (taxon_birdnet_checked_true / _false / _uncertain).
#   surveyEvidence deposited_matrix: every survey x species x method cell is 0 or 1, no NA.
#   Species codes are the first three letters of genus and species. Names come from "spp list with xc in.csv" where it
#   has one that yields the code (asserted); the rest are expanded here by the same rule and say so in taxonRemarks.
# Not shipped: richness per survey (sums; the all-species richness and the "Quantrich" estimate have no species rows),
#   xeno-canto counts.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "seymour_2026_gcfr_birds_comm"
ZIP <- "BirdNET-PointCounts-GCFR-South Africa.zip"
zf <- download_cached(paste0("https://zenodo.org/api/records/25573198/files/", URLencode(ZIP), "/content"), TABLE, filename = ZIP)
ex <- file.path(dirname(zf), "unzipped"); unzip(zf, exdir = ex)
rd <- function(f, ...) fread(list.files(ex, paste0("^", gsub(".", "\\.", f, fixed = TRUE), "$"), recursive = TRUE, full.names = TRUE)[1], header = TRUE, ...)
pc <- rd("pc.spp.site.n633.csv"); bn <- rd("birdnet.spp.site.n633.csv"); tog <- rd("pc.birdnet.tog.n633.csv")
su <- rd("pc.birdnet.csv"); chk <- rd("spp correct list.csv"); xc <- rd("spp list with xc in.csv", encoding = "Latin-1"); cmp <- rd("species_comparison_n633.csv")
ids <- names(pc)[-1]
stopifnot(identical(dim(pc), c(67L, 634L)), identical(names(pc), names(bn)), identical(pc$WMshort, bn$WMshort), !anyDuplicated(ids),
          all(grepl("^s2lam[0-9]{3}_[0-9]{6}$", ids)), setequal(ids, su$SiteID), nrow(su) == 633L,
          identical(names(tog)[-1], c(paste0("pc_", ids), paste0(sub("_.*", "", names(tog)[635]), "_", ids))))
P <- as.matrix(pc[, -1]); B <- as.matrix(bn[, -1])
stopifnot(all(P %in% 0:1), all(B %in% 0:1), all(as.matrix(tog[, 2:634]) == P), all(as.matrix(tog[, 635:1267]) == B), identical(tog$species, pc$WMshort),
          all(cmp$n_sites_pc[match(pc$WMshort, cmp$species)] == rowSums(P)), all(cmp$n_sites_birdnet[match(pc$WMshort, cmp$species)] == rowSums(B)))

mk <- function(m, occ, lab) data.table(unit = rep(ids, each = nrow(m)), taxon = rep(pc$WMshort, length(ids)), y = as.integer(m), occasion = occ, obs_method = lab)
long <- rbind(mk(P, 1L, "point_count"), mk(B, 2L, "birdnet"))
long[, unit_season := su$Campaign[match(unit, su$SiteID)]]
long[, `:=`(unit_recorder = sub("_.*", "", unit), unit_recording_start = format(as.IDate(sub(".*_", "", unit), format = "%y%m%d")))]
stopifnot(nrow(long) == 633L * 67L * 2L, !anyNA(long), uniqueN(long$unit_recorder) == 126L,
          range(long$unit_recording_start) == c("2023-06-05", "2023-12-03"),
          su[, .N, keyby = Campaign]$N == c(326L, 307L))

names(xc)[2] <- "sci"
code3 <- function(s) tolower(paste0(substr(sub(" .*", "", s), 1, 3), substr(sub(".* ", "", s), 1, 3)))
xc[, code := code3(sci)]
exp_names <- c(cercor = "Cercotrichas coryphoeus", chrkla = "Chrysococcyx klaas", corcae = "Coracina caesia", corcap = "Corvus capensis",
  halalb = "Halcyon albiventris", maccap = "Macronyx capensis", motcap = "Motacilla capensis", ptecap = "Pternistis capensis",
  tchtch = "Tchagra tchagra", trileu = "Tricholaema leucomelas")
exp_vern <- c(cercor = "Karoo Scrub Robin", chrkla = "Klaas's Cuckoo", corcae = "Grey Cuckooshrike", corcap = "Cape Crow", halalb = "Brown-hooded Kingfisher",
  maccap = "Cape Longclaw", motcap = "Cape Wagtail", ptecap = "Cape Spurfowl", tchtch = "Southern Tchagra", trileu = "Acacia Pied Barbet")
tx <- data.table(taxon = pc$WMshort)
tx[, sci := xc$sci[match(taxon, xc$code)]][, vern := xc$common_name[match(taxon, xc$code)]]
tx[, own := is.na(sci)]
tx[own == TRUE, `:=`(sci = exp_names[taxon], vern = exp_vern[taxon])]
if (anyNA(tx$sci)) stop("no name for: ", paste(tx[is.na(sci), taxon], collapse = ", "))
stopifnot(all(code3(tx$sci) == tx$taxon))
stopifnot(setequal(tx[own == TRUE, taxon], names(exp_names)), identical(xc[!code %in% tx$taxon, sci], "Certhilauda subcoronata"))
i <- match(tx$vern, chk$common_name)
# checked species with no row here: the long-billed lark, which has no detections matrix row
stopifnot(identical(setdiff(chk$common_name, tx$vern), "Karoo Long-billed Lark"), all(chk$false_n + chk$not_certain + chk$true_n == chk$total))
taxa <- make_taxa(tx$taxon, tx$sci, vernacularName = tx$vern,
  taxonRemarks = fifelse(tx$own, "Species name expanded here from the source's code (three letters of genus, three of species); the deposit does not spell it out.", NA_character_),
  taxon_birdnet_checked_true = chk$true_n[i], taxon_birdnet_checked_false = chk$false_n[i], taxon_birdnet_checked_uncertain = chk$not_certain[i])
stopifnot(long[, max(y), by = taxon]$V1 == 1L, long[taxon == "tytalb" & occasion == 1L, sum(y)] == 0L)

dataset <- list(
  title = "Paired human point counts and BirdNET recordings of 67 bird species at 633 surveys in the Greater Cape Floristic Region, South Africa, 2023",
  creator = "Seymour, Colleen; Salas, Leonardo; Clark, Matthew; Adegbola, Festus O; Snyder, Rose; Turner, Andrew; Lee, Alan Tristram Kenneth",
  pubDate = "2026", doi = "10.5281/zenodo.25573198", sourceURL = "https://doi.org/10.5281/zenodo.25573198",
  citation = "Seymour, C., Salas, L., Clark, M., Adegbola, F. O., Snyder, R., Turner, A., & Lee, A. T. K. (2026). Data and R code for: Sound advice? A comparison of AI-based acoustic monitoring devices and point counts by humans for estimating survey-level species richness in the Greater Cape Floristic Region, South Africa (v1) [Data set]. Zenodo. https://doi.org/10.5281/zenodo.25573198",
  paperDOI = "10.2989/00306525.2026.2754465",
  intellectualRights = list(spdx = "CC-BY-4.0", url = "https://creativecommons.org/licenses/by/4.0/"),
  abstract = "Human observers made point counts at sites in the Greater Cape Floristic Region where an autonomous recorder was also deployed, in winter and summer 2023, and BirdNET was run on the recordings. For each of 633 paired surveys and 67 focal species the table says whether the point count detected the species and whether BirdNET did.",
  samplingProtocol = "Point count by a human observer paired with an AudioMoth recorder at the same site; BirdNET-Analyzer v2.4 (2-second overlap, zero confidence threshold) applied to the recordings. Point-count duration and radius are not in the deposit.",
  samplingProtocolCode = "point_count", surveyEvidence = "deposited_matrix", responseType = "detection", unitKind = "site",
  closure = "closed", closureNote = "the two occasions of a unit are the two methods of one paired survey; the deposit gives the recording's start date but not the date of the point count.",
  occasionKind = "method", taxonInclusion = "target",
  geographicCoverage = "Greater Cape Floristic Region, South Africa", temporalCoverage = "2023-06/2023-12",
  covariateNote = "obs_method: point_count (occasion 1) or birdnet (occasion 2). unit_season: the source's Campaign (surveys from June to early September are Wet season, from October Dry season, with six September surveys Dry). unit_recorder: AudioMoth number, not a site. unit_recording_start: date the recorder began at the site, from the survey id. __taxa: taxon_birdnet_checked_true, _false and _uncertain are the authors' listening checks of randomly selected BirdNET detections (empty where a species was not checked).",
  designNote = "Unit = survey, not site: the README gives 478 sites for the 633 surveys, so some sites are in the table twice or more, and the deposit does not link them. Units are therefore not all independent.",
  notes = "BirdNET rows are unverified classifier calls at a zero confidence threshold and contain false positives: for seven species none of the checked detections was correct (taxon_birdnet_checked_* in __taxa). Filter on obs_method for the human point counts alone. Barn Owl (tytalb) was never detected by a point count. The deposit has no coordinates.",
  notShipped = list(richness = "pc.birdnet.csv: richness per survey (sums over species, and estimates over species not deposited individually)",
                    xeno_canto = "xeno-canto recording counts per species", lark_checks = "listening checks of Karoo Long-billed Lark, which has no rows in the detection matrices"))
stopifnot(sum(chk$true_n == 0) == 7L, su[Campaign == "Dry season" & grepl("_2309", SiteID), .N] == 6L)
ds <- write_table(long, TABLE, dataset, taxa = taxa, script = "data/seymour_2026_gcfr_birds_comm.R")
stage_dict_row(TABLE,
  description = "Paired detection of 67 bird species by human point counts and by BirdNET on autonomous recordings at 633 surveys in the Greater Cape Floristic Region, South Africa, winter and summer 2023.",
  url = "https://doi.org/10.5281/zenodo.25573198",
  reference = "Seymour, C. L., Salas, L., Clark, M., Adegbola, F. O., Snyder, R., Turner, A., & Lee, A. T. K. (in press). Sound advice? A comparison of AI-based acoustic monitoring devices and point counts by humans for estimating survey-level species richness in the Greater Cape Floristic Region, South Africa. Ostrich. https://doi.org/10.2989/00306525.2026.2754465",
  doi_paper = "10.2989/00306525.2026.2754465", doi_data = "10.5281/zenodo.25573198", original_license = "CC BY 4.0", derived_license = "CC BY 4.0",
  notes = "Unit = survey (sites not identified in the deposit); occasion = method; BirdNET rows are unverified classifier calls.", source_via = "Zenodo")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "Community occupancy (two methods)", sampling_protocol = "point_count",
  design = "Single-season (633 paired surveys x 2 methods; two seasons of 2023, sites not linked)", realm = "Terrestrial", country = "ZAF",
  coordinates = "None in source", notes = "obs_method separates human point counts from BirdNET calls (zero confidence threshold, not verified).")
