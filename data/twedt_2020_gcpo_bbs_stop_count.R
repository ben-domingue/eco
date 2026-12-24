#!/usr/bin/env Rscript
# Tables: twedt_2020_gcpo_bbs_stop_count        (every taxon; stop coordinates coarsened to 0.1 degree)
#         twedt_2020_gcpo_bbs_stop_exact_count  (E7 sibling: without the IUCN-threatened species, coordinates as published)
# Source: USGS data release, doi:10.5066/P9AFKXXK (ScienceBase item 5dd309dce4b06957976283ac), licence CC0 1.0 (FGDC useconst,
#   asserted; DataCite).
#   Twedt, D. J. (2020). Time and Distance of Detection and Stop Locations along North American Breeding Bird Survey routes
#   within the Gulf Coastal Plains & Ozarks Landscape Conservation Cooperative.
# Paper:  Twedt 2015, J. Field Ornithol. 86(4), doi:10.1111/jofo.12118 (named by the metadata; not read). Design from the FGDC record.
# Data:   BBS_TxD_data_2009_2016.csv: 197,915 rows, one per bird: route, date, observer, run start and end weather, stop (1-50),
#         cars passing, species (four-letter alpha code), minute of first detection (0-1, 1-2, 2-3) and distance (<50 m, >50 m).
#         BBS_stops.zip: shapefile of 22,100 stop locations with coordinates, their quality (100 GPS, 200 placed on imagery,
#         300 spaced along the route from stop 1), BCR and a written description.
# Overlap: these are BBS runs (or route equivalents). Route totals of the official runs are in ziolkowski_2026_bbs_bcr*; the
#   minute and distance of detection, and the stop counts outside BCR 15, are not in eco elsewhere.
# Survey set (row_presence): a stop at which no bird was recorded has its own row, Species "----" (4 stops). 29 of 328 runs have
#   stops with no row at all (long tails of unfinished runs, and single stops); those are not surveys here.
# Mapping: unit = stop (route_stop); cluster_id = route; period = year (2009 = 1 .. 2016 = 8); occasion = the stop's visits in the
#   year, in date order (1, rarely 2 or 3). Rows are birds, several per taxon, minute and distance, so (E8 ruling "repeated rows
#   within a visit") y = birds of the taxon at the stop in 3 minutes, and each minute x distance cell ships as
#   obs_n_int<1-3>_<lt50|gt50>; one bird with a minute but no distance is in y and obs_n_cell_unknown.
#   Every taxon recorded in the deposit x every stop visit (taxonInclusion recorded).
#   Codes: Institute for Bird Populations alpha code list for AOS names (read 2026-12-23), as the FGDC record says; judgement
#   where the list has moved on or the code is not in it: AMGO, BADO, BANO, CAEG, GREG, MAWR, WAVI, WILL by their earlier meaning;
#   Revi = REVI; YWAR = YEWA; COGD = CGDO (Common Ground Dove); COMO = COGA (gallinules here were called moorhens until 2011);
#   CROW, IBIS, SWAL = crow, ibis and swallow not identified to species (the list's CROW is Crested Owl, a Neotropical bird).
#   Cars: 6 stop visits have two values; the more frequent is used.
#   Coordinates: Chimney Swift is IUCN VU, so the main table has the 0.1-degree cell centre.
# Not shipped: stop 51 of one run (the FGDC record: stops above 50 are outside the route); codes ycbc, CAEW and UNKN (one bird
#   each, not resolvable); end-of-run weather; written stop descriptions (they locate the stop).
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
TABLE <- "twedt_2020_gcpo_bbs_stop_count"; EXACT <- "twedt_2020_gcpo_bbs_stop_exact_count"
SB <- "https://www.sciencebase.gov/catalog/file/get/5dd309dce4b06957976283ac?f=__disk__"
f <- download_cached(paste0(SB, "6a%2F26%2Ff0%2F6a26f0a187cd94f256080872fac42257e9f8eb00"), TABLE, filename = "BBS_TxD_data_2009_2016.csv")
fz <- download_cached(paste0(SB, "40%2F0a%2F51%2F400a51a193aeb85064f1afa865aff7c5173be0be"), TABLE, filename = "BBS_stops.zip")
fx <- download_cached(paste0(SB, "ae%2F18%2F87%2Fae1887353f3fe0702cabd2298ede0d28bff4e779"), TABLE, filename = "meta.xml")
stopifnot(grepl("Creative Commons Zero v1.0 Universal", paste(readLines(fx, warn = FALSE), collapse = " "), fixed = TRUE))
exd <- file.path(tempdir(), "bbsstops"); utils::unzip(fz, files = "NABBS_stop_location_points.dbf", exdir = exd)
st <- as.data.table(foreign::read.dbf(file.path(exd, "NABBS_stop_location_points.dbf"), as.is = TRUE))
stopifnot(nrow(st) == 22100L, !anyDuplicated(st$Stop_ID), all(st$QUALITY %in% c(100L, 200L, 300L)))
d <- fread(f, colClasses = "character")
stopifnot(nrow(d) == 197915L, all(d$Time_Interval %in% c("0-1 min", "1-2 min", "2-3 min", "----")), all(d$Distance %in% c("<50", ">50", "---", "----")))
d[, `:=`(day = as.IDate(Date, "%m/%d/%Y"), stop = as.integer(Stop_Num))]
stopifnot(!anyNA(d$day), all(year(d$day) %in% 2009:2016), d[stop > 50L, uniqueN(paste(Rte_ID, day))] == 1L)
d <- d[stop <= 50L]
d[, unit := sprintf("%s_%02d", Rte_ID, stop)]
mode1 <- function(x) { u <- unique(x); u[which.max(tabulate(match(x, u)))] }
stopifnot(d[, .(uniqueN(Cars)), by = .(unit, day)][V1 > 1L, .N] == 6L,
          d[, .(uniqueN(paste(ObsNum, Start_Time, Start_Temp, Start_Wind, Start_Sky))), by = .(Rte_ID, day)][, all(V1 == 1L)])
vis <- d[, .(cars = as.integer(mode1(Cars)), ObsNum = ObsNum[1], temp = as.integer(Start_Temp[1]), wind = as.integer(Start_Wind[1]),
             sky = as.integer(Start_Sky[1]), start = Start_Time[1], Rte_ID = Rte_ID[1]), by = .(unit, day)]
vis[, period := year(day) - 2008L]; setorder(vis, unit, day); vis[, occasion := seq_len(.N), by = .(unit, period)]; vis[, v := .I]
stopifnot(max(vis$occasion) <= 3L, sum(d$Species == "----") == 4L, d[Species == "----", all(Time_Interval == "----")],
          nrow(d[unique(d[Species == "----", .(unit, day)]), on = .(unit, day)]) == 4L)
drop <- c("ycbc", "CAEW", "UNKN")
stopifnot(sum(d$Species %in% drop) == 3L)
r <- d[!Species %in% c("----", drop)]
alias <- c(Revi = "REVI", YWAR = "YEWA", COGD = "CGDO", COMO = "COGA")
r[Species %in% names(alias), Species := alias[Species]]
r <- merge(r, vis[, .(unit, day, v)], by = c("unit", "day"))
r[, cell := fifelse(Distance %in% c("<50", ">50") & Time_Interval != "----",
                    sprintf("obs_n_int%s_%s", c("0-1 min" = 1, "1-2 min" = 2, "2-3 min" = 3)[Time_Interval], c("<50" = "lt50", ">50" = "gt50")[Distance]), "obs_n_cell_unknown")]
cells <- c(sprintf("obs_n_int%d_%s", rep(1:3, each = 2), c("lt50", "gt50")), "obs_n_cell_unknown")
stopifnot(sum(r$cell == "obs_n_cell_unknown") == 1L)
cnt <- dcast(r, v + Species ~ factor(cell, levels = cells), fun.aggregate = length, value.var = "cell", drop = c(TRUE, FALSE))
cnt[, y := rowSums(.SD), .SDcols = cells]
SPP <- strsplit(trimws("
ACFL|Acadian Flycatcher|Empidonax virescens
AMBI|American Bittern|Botaurus lentiginosus
AMCO|American Coot|Fulica americana
AMCR|American Crow|Corvus brachyrhynchos
AMGO|American Goldfinch|Spinus tristis
AMKE|American Kestrel|Falco sparverius
AMPI|American Pipit|Anthus rubescens
AMRE|American Redstart|Setophaga ruticilla
AMRO|American Robin|Turdus migratorius
ANHI|Anhinga|Anhinga anhinga
AWPE|American White Pelican|Pelecanus erythrorhynchos
BACS|Bachman's Sparrow|Peucaea aestivalis
BADO|Barred Owl|Strix varia
BAEA|Bald Eagle|Haliaeetus leucocephalus
BANO|Barn Owl|Tyto alba
BANS|Bank Swallow|Riparia riparia
BAOR|Baltimore Oriole|Icterus galbula
BARS|Barn Swallow|Hirundo rustica
BAWW|Black-and-white Warbler|Mniotilta varia
BBWD|Black-bellied Whistling-Duck|Dendrocygna autumnalis
BCNH|Black-crowned Night Heron|Nycticorax nycticorax
BEKI|Belted Kingfisher|Megaceryle alcyon
BEVI|Bell's Vireo|Vireo bellii
BEWR|Bewick's Wren|Thryomanes bewickii
BGGN|Blue-gray Gnatcatcher|Polioptila caerulea
BHCO|Brown-headed Cowbird|Molothrus ater
BHNU|Brown-headed Nuthatch|Sitta pusilla
BHVI|Blue-headed Vireo|Vireo solitarius
BLGR|Blue Grosbeak|Passerina caerulea
BLJA|Blue Jay|Cyanocitta cristata
BLTE|Black Tern|Chlidonias niger
BLVU|Black Vulture|Coragyps atratus
BNST|Black-necked Stilt|Himantopus mexicanus
BOBO|Bobolink|Dolichonyx oryzivorus
BRTH|Brown Thrasher|Toxostoma rufum
BTGR|Boat-tailed Grackle|Quiscalus major
BWHA|Broad-winged Hawk|Buteo platypterus
BWTE|Blue-winged Teal|Spatula discors
CACH|Carolina Chickadee|Poecile carolinensis
CAEG|Cattle Egret|Bubulcus ibis
CANG|Canada Goose|Branta canadensis
CARW|Carolina Wren|Thryothorus ludovicianus
CASW|Cave Swallow|Petrochelidon fulva
CEDW|Cedar Waxwing|Bombycilla cedrorum
CERW|Cerulean Warbler|Setophaga cerulea
CGDO|Common Ground Dove|Columbina passerina
CHSP|Chipping Sparrow|Spizella passerina
CHSW|Chimney Swift|Chaetura pelagica
CLRA|Clapper Rail|Rallus crepitans
CLSW|Cliff Swallow|Petrochelidon pyrrhonota
COGA|Common Gallinule|Gallinula galeata
COGR|Common Grackle|Quiscalus quiscula
COHA|Cooper's Hawk|Astur cooperii
CONI|Common Nighthawk|Chordeiles minor
COYE|Common Yellowthroat|Geothlypis trichas
CROW|Crow sp.|Corvus sp.
CWWI|Chuck-will's-widow|Antrostomus carolinensis
DCCO|Double-crested Cormorant|Nannopterum auritum
DICK|Dickcissel|Spiza americana
DOWO|Downy Woodpecker|Dryobates pubescens
EABL|Eastern Bluebird|Sialia sialis
EAKI|Eastern Kingbird|Tyrannus tyrannus
EAME|Eastern Meadowlark|Sturnella magna
EAPH|Eastern Phoebe|Sayornis phoebe
EASO|Eastern Screech-Owl|Megascops asio
EATO|Eastern Towhee|Pipilo erythrophthalmus
EAWP|Eastern Wood-Pewee|Contopus virens
EUCD|Eurasian Collared-Dove|Streptopelia decaocto
EUST|European Starling|Sturnus vulgaris
EWPW|Eastern Whip-poor-will|Antrostomus vociferus
FICR|Fish Crow|Corvus ossifragus
FISP|Field Sparrow|Spizella pusilla
FOTE|Forster's Tern|Sterna forsteri
FUWD|Fulvous Whistling-Duck|Dendrocygna bicolor
GBHE|Great Blue Heron|Ardea herodias
GCFL|Great Crested Flycatcher|Myiarchus crinitus
GHOW|Great Horned Owl|Bubo virginianus
GRCA|Gray Catbird|Dumetella carolinensis
GREG|Great Egret|Ardea alba
GRHE|Green Heron|Butorides virescens
GRRO|Greater Roadrunner|Geococcyx californianus
GRSP|Grasshopper Sparrow|Ammodramus savannarum
GTGR|Great-tailed Grackle|Quiscalus mexicanus
HAWO|Hairy Woodpecker|Dryobates villosus
HOFI|House Finch|Haemorhous mexicanus
HOLA|Horned Lark|Eremophila alpestris
HOME|Hooded Merganser|Lophodytes cucullatus
HOSP|House Sparrow|Passer domesticus
HOWA|Hooded Warbler|Setophaga citrina
IBIS|Ibis sp.|Threskiornithidae sp.
INBU|Indigo Bunting|Passerina cyanea
INDO|Inca Dove|Columbina inca
KEWA|Kentucky Warbler|Geothlypis formosa
KILL|Killdeer|Charadrius vociferus
KIRA|King Rail|Rallus elegans
LAGU|Laughing Gull|Leucophaeus atricilla
LASP|Lark Sparrow|Chondestes grammacus
LBHE|Little Blue Heron|Egretta caerulea
LEBI|Least Bittern|Botaurus exilis
LESC|Lesser Scaup|Aythya affinis
LETE|Least Tern|Sternula antillarum
LISP|Lincoln's Sparrow|Melospiza lincolnii
LOSH|Loggerhead Shrike|Lanius ludovicianus
LOWA|Louisiana Waterthrush|Parkesia motacilla
MALL|Mallard|Anas platyrhynchos
MAWA|Magnolia Warbler|Setophaga magnolia
MAWR|Marsh Wren|Cistothorus palustris
MIKI|Mississippi Kite|Ictinia mississippiensis
MODO|Mourning Dove|Zenaida macroura
MODU|Mottled Duck|Anas fulvigula
NECO|Neotropic Cormorant|Nannopterum brasilianum
NOBO|Northern Bobwhite|Colinus virginianus
NOCA|Northern Cardinal|Cardinalis cardinalis
NOFL|Northern Flicker|Colaptes auratus
NOMO|Northern Mockingbird|Mimus polyglottos
NOPA|Northern Parula|Setophaga americana
NRWS|Northern Rough-winged Swallow|Stelgidopteryx serripennis
NSHO|Northern Shoveler|Spatula clypeata
OROR|Orchard Oriole|Icterus spurius
OSPR|Osprey|Pandion haliaetus
OVEN|Ovenbird|Seiurus aurocapilla
PABU|Painted Bunting|Passerina ciris
PBGR|Pied-billed Grebe|Podilymbus podiceps
PIWA|Pine Warbler|Setophaga pinus
PIWO|Pileated Woodpecker|Dryocopus pileatus
PRAW|Prairie Warbler|Setophaga discolor
PROW|Prothonotary Warbler|Protonotaria citrea
PUGA|Purple Gallinule|Porphyrio martinicus
PUMA|Purple Martin|Progne subis
RBGR|Rose-breasted Grosbeak|Pheucticus ludovicianus
RBWO|Red-bellied Woodpecker|Melanerpes carolinus
RECR|Red Crossbill|Loxia curvirostra
REVI|Red-eyed Vireo|Vireo olivaceus
RHWO|Red-headed Woodpecker|Melanerpes erythrocephalus
ROPI|Rock Pigeon|Columba livia
ROSP|Roseate Spoonbill|Platalea ajaja
RSHA|Red-shouldered Hawk|Buteo lineatus
RTHA|Red-tailed Hawk|Buteo jamaicensis
RTHU|Ruby-throated Hummingbird|Archilochus colubris
RWBL|Red-winged Blackbird|Agelaius phoeniceus
SCTA|Scarlet Tanager|Piranga olivacea
SESP|Seaside Sparrow|Ammospiza maritima
SNEG|Snowy Egret|Egretta thula
SNGO|Snow Goose|Anser caerulescens
SOSP|Song Sparrow|Melospiza melodia
SPSA|Spotted Sandpiper|Actitis macularius
SSHA|Sharp-shinned Hawk|Accipiter striatus
STFL|Scissor-tailed Flycatcher|Tyrannus forficatus
STKI|Swallow-tailed Kite|Elanoides forficatus
SUTA|Summer Tanager|Piranga rubra
SWAL|Swallow sp.|Hirundinidae sp.
SWSP|Swamp Sparrow|Melospiza georgiana
SWWA|Swainson's Warbler|Limnothlypis swainsonii
TEWA|Tennessee Warbler|Leiothlypis peregrina
TRES|Tree Swallow|Tachycineta bicolor
TRHE|Tricolored Heron|Egretta tricolor
TUTI|Tufted Titmouse|Baeolophus bicolor
TUVU|Turkey Vulture|Cathartes aura
WAVI|Warbling Vireo|Vireo gilvus
WBNU|White-breasted Nuthatch|Sitta carolinensis
WEKI|Western Kingbird|Tyrannus verticalis
WETA|Western Tanager|Piranga ludoviciana
WEVI|White-eyed Vireo|Vireo griseus
WEWA|Worm-eating Warbler|Helmitheros vermivorum
WFIB|White-faced Ibis|Plegadis chihi
WHIB|White Ibis|Eudocimus albus
WILL|Willet|Tringa semipalmata
WITU|Wild Turkey|Meleagris gallopavo
WODU|Wood Duck|Aix sponsa
WOST|Wood Stork|Mycteria americana
WOTH|Wood Thrush|Hylocichla mustelina
WWDO|White-winged Dove|Zenaida asiatica
YBCH|Yellow-breasted Chat|Icteria virens
YBCU|Yellow-billed Cuckoo|Coccyzus americanus
YBSA|Yellow-bellied Sapsucker|Sphyrapicus varius
YCNH|Yellow-crowned Night Heron|Nyctanassa violacea
YEWA|Yellow Warbler|Setophaga aestiva
YTVI|Yellow-throated Vireo|Vireo flavifrons
YTWA|Yellow-throated Warbler|Setophaga dominica
"), "\n")[[1]]
sp <- as.data.table(tstrsplit(SPP, "|", fixed = TRUE)); setnames(sp, c("taxon", "vern", "sci"))
stopifnot(setequal(sp$taxon, unique(r$Species)), !anyDuplicated(sp$taxon))
setorder(sp, taxon)
hi <- c(CROW = "genus", IBIS = "family", SWAL = "family")
rem <- c(CROW = "source code CROW: crow, species not identified", IBIS = "source code IBIS: ibis, species not identified",
         SWAL = "source code SWAL: swallow, species not identified", CGDO = "includes source code COGD", YEWA = "includes source code YWAR",
         COGA = "includes source code COMO (Common Moorhen, the name used before 2011)")
look <- c(CROW = "Corvus", IBIS = "Threskiornithidae", SWAL = "Hirundinidae",
          COHA = "Accipiter cooperii", LEBI = "Ixobrychus exilis", PUGA = "Porphyrio martinica")   # names GBIF holds
taxa <- make_taxa(sp$taxon, sp$sci, vernacularName = sp$vern, taxonRank = fifelse(sp$taxon %in% names(hi), hi[sp$taxon], "species"),
                  lookupName = fifelse(sp$taxon %in% names(look), look[sp$taxon], sp$sci), taxonRemarks = unname(rem[sp$taxon]), exact = FALSE)
print(taxa[gbifMatchType != "EXACT"])
crow <- gbif_taxon_hinted("Corvus", list(kingdom = "Animalia", class = "Aves"))
stopifnot(all(taxa[taxon != "CROW"]$gbifMatchType == "EXACT"), identical(crow$canonicalName, "Corvus"), identical(crow$taxonID, taxa[taxon == "CROW", taxonID]))
taxa[, taxon_iucnCategory := iucn_category(taxonID, scientificName)]
print(taxa[taxon_iucnCategory %in% c("CR", "EN", "VU", "NT"), .(taxon, scientificName, taxon_iucnCategory)])
fl <- taxa[taxon_iucnCategory %in% c("CR", "EN", "VU"), taxon]
stopifnot(setequal(fl, "CHSW"))
long <- CJ(v = vis$v, taxon = sp$taxon)
long <- merge(long, cnt, by.x = c("v", "taxon"), by.y = c("v", "Species"), all.x = TRUE)
for (k in c("y", cells)) { set(long, which(is.na(long[[k]])), k, 0L); set(long, NULL, k, as.integer(long[[k]])) }
hm <- as.integer(sub(":.*", "", vis$start)) * 60L + as.integer(sub(".*:", "", vis$start))
long <- cbind(long[, .(unit = vis$unit[v], taxon, y, period = vis$period[v], occasion = vis$occasion[v], date = format(vis$day)[v], cluster_id = vis$Rte_ID[v],
                       observer = vis$ObsNum[v])], long[, ..cells],
              long[, .(obs_cars = vis$cars[v], obs_run_start_min = hm[v], obs_start_temp_f = vis$temp[v], obs_start_wind = vis$wind[v], obs_start_sky = vis$sky[v])])
long <- order_eco(long)
stopifnot(nrow(long) == nrow(vis) * nrow(sp), sum(long$y) == nrow(r), all(long$y == rowSums(long[, ..cells])))
s <- st[match(unique(long$unit), sprintf("%d_%02d", RTE_ID, STOP))]
units <- data.table(unit = unique(long$unit), unit_bcr = s$BCR, unit_decimalLatitude = s$Y, unit_decimalLongitude = s$X, unit_coordinate_quality = s$QUALITY)
nocoord <- units[is.na(unit_decimalLatitude), .N]
cc <- coarsen_coords(units$unit_decimalLatitude, units$unit_decimalLongitude, 0.1)
units_c <- copy(units)[, `:=`(unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon, unit_coordinateUncertaintyInMeters = cc$uncertainty_m)]
units[, `:=`(unit_decimalLatitude = round(unit_decimalLatitude, 6), unit_decimalLongitude = round(unit_decimalLongitude, 6))]
nru <- uniqueN(vis[, .(Rte_ID, day)]); nrt <- uniqueN(vis$Rte_ID)
periods <- vis[, .(year = 2008L + period[1], n_stop_visits = .N, n_routes = uniqueN(Rte_ID)), keyby = period]
cat(sprintf("  %d rows, %d stops, %d routes, %d runs, %d visits, %d taxa, %d birds; %d stops without coordinates\n", nrow(long), nrow(units), nrt, nru, nrow(vis), nrow(sp), nrow(r), nocoord))
emit <- function(T, exact) {
  lt <- if (exact) long[!taxon %in% fl] else long
  tt <- if (exact) taxa[!taxon %in% fl] else taxa
  title <- sprintf("Three-minute counts of %d bird taxa at %s Breeding Bird Survey stops in the south-central USA, by minute and distance of detection, 2009-2016%s",
                   nrow(tt), format(nrow(units), big.mark = ","), if (exact) " (without Chimney Swift; coordinates as published)" else "")
  dataset <- list(title = title, creator = "Twedt, Daniel J.", pubDate = "2020", doi = "10.5066/P9AFKXXK", sourceURL = "https://doi.org/10.5066/P9AFKXXK",
    citation = "Twedt, D. J. (2020). Time and Distance of Detection and Stop Locations along North American Breeding Bird Survey routes within the Gulf Coastal Plains & Ozarks Landscape Conservation Cooperative [Data release]. U.S. Geological Survey. https://doi.org/10.5066/P9AFKXXK",
    paperDOI = "10.1111/jofo.12118", intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
    abstract = "Volunteer observers on North American Breeding Bird Survey routes, and equivalent routes, in and near the Gulf Coastal Plains and Ozarks region recorded for each bird the minute of the 3-minute stop count in which it was first detected and whether it was within 50 m, so that detection probability and effective distance could be estimated. One row per stop visit and taxon, with the count in each minute and distance class.",
    samplingProtocol = "Breeding Bird Survey routes of 50 stops about 0.5 mile (800 m) apart, one 3-minute point count per stop; each bird assigned to the minute of first detection and to within or beyond 50 m.",
    samplingProtocolCode = "point_count", surveyEvidence = "row_presence", responseType = "count", unitKind = "site",
    periodKind = "year_or_season", closure = "closed", closureNote = "most stops are counted once a year; the replication within a visit is the minute of first detection (obs_n_int columns). A few routes were run two or three times in a year (occasion).",
    occasionKind = "time", taxonInclusion = "recorded",
    coordinatesCoarsened = if (exact) list(value = FALSE, method = "stop coordinates as published (approximate: see unit_coordinate_quality). Chimney Swift (Chaetura pelagica, IUCN VU) is not in this table (E7 scope, 3).")
      else list(value = TRUE, method = "coarsen_coords(): stop coordinates snapped to the 0.1-degree cell centre, uncertainty the cell half-diagonal, because Chimney Swift (Chaetura pelagica, IUCN VU) is in the table within its native range (E7). Coordinates as published are in twedt_2020_gcpo_bbs_stop_exact_count, without that species."),
    geographicCoverage = "Alabama, Arkansas, Louisiana, Mississippi, Missouri, Oklahoma, Tennessee and Texas, USA (Gulf Coastal Plains and Ozarks)", temporalCoverage = "2009-05/2016-07",
    covariateNote = "cluster_id: route (state code and route number). observer: BBS observer number. obs_n_int1_lt50 to obs_n_int3_gt50: birds first detected in minute 1, 2 or 3, within (lt50) or beyond (gt50) 50 m; obs_n_cell_unknown: birds with no distance recorded. obs_cars: vehicles passing during the count. obs_run_start_min: start of the route run, minutes after midnight; obs_start_temp_f, obs_start_wind, obs_start_sky: temperature (F), wind and sky codes (BBS) at the start of the run. __units: unit_bcr (Bird Conservation Region), coordinates, unit_coordinate_quality (100 GPS, 200 placed on imagery, 300 spaced from stop 1).",
    notes = sprintf("y is the sum of the six minute x distance cells (plus obs_n_cell_unknown). Cells: minutes 0-1, 1-2, 2-3; distance 0-50 m and beyond 50 m. A bird is counted once, when first detected. %d runs of %d routes; 29 runs lack some stops, which have no rows here; most are the unrun end or start of a route, but a single missing stop may be one where no bird was heard, since the source writes only 4 stops as empty. The same runs' route totals may also be in the ziolkowski_2026_bbs tables. %d stops have no location in the deposit.", nru, nrt, nocoord),
    notShipped = c(if (exact) list(threatened = "Chimney Swift: in twedt_2020_gcpo_bbs_stop_count only (E7 scope, 3)"),
      list(stop_51 = "stop 51 of one run (outside the route)", codes = "one bird each under codes ycbc, CAEW and UNKN, not resolvable to a taxon",
           end_weather = "end time and end-of-run weather", descriptions = "written stop descriptions; locations of stops without counts")))
  ds <- write_table(lt, T, dataset, taxa = tt, periods = periods, units = if (exact) units else units_c, script = "data/twedt_2020_gcpo_bbs_stop_count.R")
  stage_dict_row(T, description = paste0(title, "."), url = "https://doi.org/10.5066/P9AFKXXK",
    reference = "Twedt, D. J. (2015). Estimating regional landbird populations from enhanced North American Breeding Bird Surveys. Journal of Field Ornithology, 86(4). https://doi.org/10.1111/jofo.12118",
    doi_paper = "10.1111/jofo.12118", doi_data = "10.5066/P9AFKXXK", original_license = "CC0 1.0", derived_license = "CC0 1.0",
    notes = paste0("Counts by minute and distance class in obs_ columns.", if (exact) " E7 sibling without Chimney Swift." else " Stop coordinates coarsened to 0.1 degree."), source_via = "USGS ScienceBase")
  stage_tag_row(T, ds, taxon_group = "Birds", model_family = "Community abundance (time removal and distance cells)", sampling_protocol = "point_count",
    design = "Multi-season (8 years, usually one 3-minute visit a year, 3 minute x 2 distance cells)", realm = "Terrestrial", country = "USA",
    coordinates = if (exact) "As published" else "Coarsened (0.1 deg)", notes = "Stops nested in routes (cluster_id). Overlaps the BBS route totals.")
}
emit(TABLE, FALSE); emit(EXACT, TRUE)
