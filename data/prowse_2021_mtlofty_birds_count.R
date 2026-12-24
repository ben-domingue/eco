#!/usr/bin/env Rscript
# Table:  prowse_2021_mtlofty_birds_count
# Source: Dryad doi:10.5061/dryad.c2fqz617c (CC0 1.0), version 2 (2021-03-04)
#   Prowse, T., O'Connor, P., Collard, S., Peters, K. & Possingham, H. (2021). Data from: Optimising
#   monitoring for trend detection after 16 years of woodland-bird surveys.
# Paper:  Prowse, T.A.A., O'Connor, P.J., Collard, S.J., Peters, K.J. & Possingham, H.P. (2021). Journal of
#         Applied Ecology 58, 1090-1100, doi:10.1111/1365-2664.13860. Not openly readable: only the abstract was
#         read (151 sites visited 3 times annually over 16 years, 65 species analysed). The field method comes from
#         the program's brochure "What is happening to the woodland birds of the Mount Lofty Ranges?" (Government of
#         South Australia, 2014): 2-ha sites surveyed for 20 minutes by the Birds Australia Atlas method, by expert
#         volunteers and ornithologists, coordinated by the Nature Conservation Society of South Australia.
# Data:   MLR_woodland_birds.csv, one row per year x site x session (7,204 rows; 151 sites, 2001-2016, session 1-3)
#         and 66 columns of counts named by the English name with dots, no NA, 0-199. No readme, no coordinates,
#         no dates, no covariates.
# Mapping: unit = site, taxon = species code (six letters), y = count, period = year (1 = 2001), occasion = session.
#   A survey exists where the file has a row (row_presence): 7,204 of 151 x 16 x 3 = 7,248; site-years not surveyed
#   (12) and single sessions missing (8) have no row. Nine surveys recorded none of the 66 species and are kept.
#   The deposit gives English names only; the scientific names are this script's reading of them.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "prowse_2021_mtlofty_birds_count"
dir <- download_dryad("10.5061/dryad.c2fqz617c", TABLE)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"))
d <- fread(file.path(dir, "MLR_woodland_birds.csv"))

sp <- fread(text = "col|sci|remark
Adelaide.Rosella|Platycercus elegans|Recorded as Adelaide Rosella, the Mount Lofty Ranges form (P. elegans adelaidae) of the Crimson Rosella
Australian.Magpie|Gymnorhina tibicen|
Bassian.Thrush|Zoothera lunulata|
Black.faced.Cuckoo.shrike|Coracina novaehollandiae|
Brown.headed.Honeyeater|Melithreptus brevirostris|
Brown.Thornbill|Acanthiza pusilla|
Brush.Bronzewing|Phaps elegans|
Buff.rumped.Thornbill|Acanthiza reguloides|
Chestnut.rumped.Heathwren|Calamanthus pyrrhopygius|
Common.Bronzewing|Phaps chalcoptera|
Crescent.Honeyeater|Phylidonyris pyrrhopterus|
Crested.Pigeon|Ocyphaps lophotes|
Diamond.Firetail|Stagonopleura guttata|
Dusky.Woodswallow|Artamus cyanopterus|
Eastern.Rosella|Platycercus eximius|
Eastern.Spinebill|Acanthorhynchus tenuirostris|
Elegant.Parrot|Neophema elegans|
Fan.tailed.Cuckoo|Cacomantis flabelliformis|
Galah|Eolophus roseicapilla|
Golden.Whistler|Pachycephala pectoralis|
Grey.Currawong|Strepera versicolor|
Grey.Fantail|Rhipidura albiscapa|
Grey.Shrike.thrush|Colluricincla harmonica|
Hooded.Robin|Melanodryas cucullata|
Horsfield.s.Bronze.Cuckoo|Chrysococcyx basalis|
Laughing.Kookaburra|Dacelo novaeguineae|
Little.Corella|Cacatua sanguinea|
Little.Raven|Corvus mellori|
Magpie.lark|Grallina cyanoleuca|
Mistletoebird|Dicaeum hirundinaceum|
Musk.Lorikeet|Glossopsitta concinna|
New.Holland.Honeyeater|Phylidonyris novaehollandiae|
Noisy.Miner|Manorina melanocephala|
Painted.Button.quail|Turnix varius|
Peaceful.Dove|Geopelia placida|
Purple.crowned.Lorikeet|Glossopsitta porphyrocephala|
Rainbow.Lorikeet|Trichoglossus haematodus|
Red.browed.Finch|Neochmia temporalis|
Red.capped.Robin|Petroica goodenovii|
Red.rumped.Parrot|Psephotus haematonotus|
Red.Wattlebird|Anthochaera carunculata|
Rufous.Whistler|Pachycephala rufiventris|
Sacred.Kingfisher|Todiramphus sanctus|
Scarlet.Robin|Petroica boodang|
Shining.Bronze.Cuckoo|Chrysococcyx lucidus|
Silvereye|Zosterops lateralis|
Spotted.Pardalote|Pardalotus punctatus|
Striated.Pardalote|Pardalotus striatus|
Striated.Thornbill|Acanthiza lineata|
Sulphur.crested.Cockatoo|Cacatua galerita|
Superb.Fairy.wren|Malurus cyaneus|
Tree.Martin|Petrochelidon nigricans|
Varied.Sittella|Daphoenositta chrysoptera|
Weebill|Smicrornis brevirostris|
White.browed.Babbler|Pomatostomus superciliosus|
White.browed.Scrubwren|Sericornis frontalis|
White.naped.Honeyeater|Melithreptus lunatus|
White.plumed.Honeyeater|Lichenostomus penicillatus|
White.throated.Treecreeper|Cormobates leucophaea|
White.winged.Chough|Corcorax melanoramphos|
White.winged.Triller|Lalage tricolor|
Willie.Wagtail|Rhipidura leucophrys|
Yellow.faced.Honeyeater|Lichenostomus chrysops|
Yellow.rumped.Thornbill|Acanthiza chrysorrhoa|
Yellow.tailed.Black.Cockatoo|Calyptorhynchus funereus|
Yellow.Thornbill|Acanthiza nana|", sep = "|", header = TRUE)
sp[, code := toupper(paste0(substr(sci, 1, 3), substr(sub("^\\S+ ", "", sci), 1, 3)))]
sp[sci == "Corcorax melanoramphos", code := "CORCOR"]                       # CORMEL is the Little Raven
stopifnot(!anyDuplicated(sp$code), identical(sp$col, names(d)[-(1:3)]), nrow(sp) == 66)

m <- as.matrix(d[, sp$col, with = FALSE])
stopifnot(nrow(d) == 7204, uniqueN(d$site) == 151, setequal(d$year, 2001:2016), setequal(d$session, 1:3),
          !anyDuplicated(d[, .(year, site, session)]), !anyNA(m), all(m >= 0), all(m == round(m)), max(m) == 199,
          sum(rowSums(m) == 0) == 9, nrow(unique(d[, .(site, year)])) == 151 * 16 - 12,
          sum(d[, .N, by = .(site, year)]$N == 2) == 8)
long <- melt(d, id.vars = c("year", "site", "session"), measure.vars = sp$col, variable.name = "col", value.name = "y", variable.factor = FALSE)
long <- long[, .(unit = as.character(site), taxon = sp$code[match(col, sp$col)], y = as.integer(y),
                 period = year - 2000L, occasion = session)]
stopifnot(nrow(long) == 7204 * 66, sum(long$y) == sum(m))
long <- order_eco(long)
vern <- gsub("Horsfield.s.Bronze.Cuckoo", "Horsfield's Bronze-cuckoo", sp$col, fixed = TRUE)
vern <- gsub(".", " ", vern, fixed = TRUE)
taxa <- make_taxa(sp$code, sp$sci, vernacularName = vern, taxonRemarks = fifelse(is.na(sp$remark), "", sp$remark))
periods <- data.table(period = 1:16, year = 2001:2016)

dataset <- list(
  title = "Counts of 66 woodland bird species at 151 sites in the Mount Lofty Ranges, South Australia, three sessions a year, 2001-2016",
  creator = "Prowse, Thomas; O'Connor, Patrick; Collard, Stuart; Peters, Kristian; Possingham, Hugh", pubDate = "2021",
  doi = "10.5061/dryad.c2fqz617c", sourceURL = "https://doi.org/10.5061/dryad.c2fqz617c",
  citation = "Prowse, T., O'Connor, P., Collard, S., Peters, K., & Possingham, H. (2021). Data from: Optimising monitoring for trend detection after 16 years of woodland-bird surveys [Dataset]. Dryad. https://doi.org/10.5061/dryad.c2fqz617c",
  paperDOI = "10.1111/1365-2664.13860",
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  abstract = "Citizen-science woodland bird monitoring in the Mount Lofty Ranges, South Australia: sites were visited three times annually from 2001 to 2016, and the authors resampled the data to ask how site, session and year effort affect the detection of population trends.",
  samplingProtocol = "Three survey sessions per site and year; the program's brochure describes a 20-minute survey of a 2-hectare site by the Birds Australia Atlas method, by expert volunteers and ornithologists. The deposit gives the count per species and session.",
  samplingProtocolCode = "area_count", surveyEvidence = "row_presence",
  responseType = "count", unitKind = "site", closure = "closed",
  closureNote = "Sessions are three visits within one year; their dates are not deposited, so the time between them is unknown.",
  occasionKind = "time", periodKind = "year_or_season", taxonInclusion = "recorded",
  temporalCoverage = "2001/2016", geographicCoverage = "Mount Lofty Ranges, South Australia (about 2,500 km2; no coordinates deposited)",
  notShipped = list(other_species = "the deposit holds 66 species columns; whether other species were recorded in the surveys is not stated"),
  notes = "The paper could not be opened (abstract only); the field method is from the monitoring program's 2014 brochure. The abstract speaks of 65 species analysed, the file holds one more. Scientific names were assigned from the deposited English names. Survey dates, observers and site coordinates are not in the deposit. Nine surveys recorded none of the listed species.")
ds <- write_table(long, TABLE, dataset, taxa = taxa, periods = periods, script = "data/prowse_2021_mtlofty_birds_count.R")
stage_dict_row(TABLE,
  description = "Counts of 66 woodland bird species at 151 sites in the Mount Lofty Ranges, South Australia, in three sessions a year, 2001-2016.",
  url = "https://doi.org/10.5061/dryad.c2fqz617c",
  reference = "Prowse, T. A. A., O'Connor, P. J., Collard, S. J., Peters, K. J., & Possingham, H. P. (2021). Optimising monitoring for trend detection after 16 years of woodland-bird surveys. Journal of Applied Ecology, 58, 1090-1100.",
  doi_paper = "10.1111/1365-2664.13860", doi_data = "10.5061/dryad.c2fqz617c", original_license = "CC0 1.0",
  notes = "Dryad version zip. Paper not readable (abstract only); protocol from the program brochure.", source_via = "Dryad")
stage_tag_row(TABLE, ds, taxon_group = "Birds", model_family = "N-mixture (community, multi-season)", sampling_protocol = "area_count",
  design = "Multi-season (16 years x 3 sessions)", realm = "Terrestrial", country = "AUS", coordinates = "None in source",
  notes = "Zero-filled matrix; no dates or covariates in the deposit.")
