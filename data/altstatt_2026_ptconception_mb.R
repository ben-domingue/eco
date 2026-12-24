#!/usr/bin/env Rscript
# Tables: altstatt_2026_ptconception_mb (eDNA metabarcoding detections of the sequencing laboratory's
#         sequence-match taxa per PCR library of 661 seawater filters at 24 rocky intertidal sites,
#         three markers; coordinates coarsened, E7) and altstatt_2026_ptconception_exact_mb (its E7.3
#         sibling without the IUCN CR/EN/VU taxa of the region, sites and coordinates as deposited).
# Source: Dryad doi:10.5061/dryad.1rn8pk1bx, Dryad version 6 (API version 480331, published
#         2026-12-15), licence CC0 1.0 (as shown on Dryad and in the API record). Altstatt, J. M.,
#         Lafferty, K. D., Fredston, A. L. & Gaines, S. D. "Environmental DNA metabarcoding of rocky
#         intertidal waters across the Point Conception biogeographic boundary, California and Baja
#         California, 2023-2026". Raw reads: NCBI BioProject PRJNA1541439 (not used).
# Paper:  methods paper Schulte, N. O., Craine, J. M., Devitt, J., Miller, G. W., Gaines, S. D.,
#         Lafferty, K. D. & Altstatt, J. M. (2026). Cost-efficient filtration and replication strategies
#         match or exceed detection sensitivity for marine eDNA diversity at an intertidal site under a
#         standardized laboratory workflow. PLOS ONE 21(9): e0350111. doi:10.1371/journal.pone.0350111.
# Data:   Seawater collected from shore at rocky intertidal sites and filtered (25 mm nylon disc
#         filters, or Sterivex capsules in October 2023 and January 2024), 12 sampling events from
#         12 October 2023 to 5 June 2026: seven seasonal visits to the Dangermond Preserve (Government
#         Point, Cojo, Jalama Beach), a July-August 2024 coastwide survey of 15 sites from Duxbury Reef
#         to San Juanico (Baja California Sur), and six Channel Islands sites sampled once. Jonah
#         Ventures (JV) amplified three markers (12S MiFish-U, 18S V9, COI), denoised reads to exact
#         sequence variants (ESVs) and assigned its consensus best-hits taxonomy, in 11 runs.
#         Files as deposited (README.md, data_dictionary.csv):
#         sites.csv (24), visits.csv (41 site x event), samples.csv (661 filters: site, sub-site,
#           date, position, bag, filter type, volume, water temperature, salinity, tube_excluded),
#         libraries.csv (3,108 sequencing libraries, "the effort table": marker, sample, run,
#           library_type, n_pcr, pool_of, merged columns, reads_all_esvs; libraries with no included
#           ESV are listed), libraries_dropped.csv (444 removed before analysis), controls.csv (176
#           blank x marker),
#         <marker>_ESV.csv and <marker>_reads.csv (the ESVs the authors' model placed in their three
#           target groups, with the authors' call; reads > 0 per ESV x library),
#         ESV_site_calls.csv, taxa.csv, screening_log.csv, review_flags.csv, expert_*.csv,
#           out_of_scope_taxa.csv, species_habitat.csv (the authors' TaxaID calls and their review),
#         Littler_combined.csv, GovPt_intertidal_species_list.csv (third-party historical records),
#         gbif_downloads.csv, MANIFEST.csv, README_raw_inputs.md,
#         raw_inputs.zip: per event folder, JV's deliveries <batch>-<marker>-read-data.csv (one row
#           per ESV: ESVId, sequence, Kingdom..Species, % match, # species, then one read-count column
#           per library) and <batch>-<marker>-esv-data.csv (ESV x reference hit), field sheets, and the
#           ingest's corrections and decisions. 16S (Event 1 only) was delivered and not analysed.
#
# RULING for this build (2026-12-23): the taxon is the laboratory's site-invariant sequence-match
#   assignment in the -read-data.csv files of raw_inputs.zip (as lafferty_2024_estuaryfish_mb, same
#   laboratory). The authors' own calls (TaxaID `consensus_taxon` / `likelihood_consensus_taxon`) are
#   made per ESV x site from a hypothesis set of species GBIF records near that site, then screened by
#   an expert: model outputs conditioned on occurrence, not shipped as the taxon. The deposit's
#   top-level scope (which ESVs are in <marker>_ESV.csv / _reads.csv) rests on those calls too, so it
#   is replaced by a sequence-only scope: every ESV with a laboratory assignment. THE TABLE DOES NOT
#   REPRODUCE THE AUTHORS' PUBLISHED SPECIES LISTS.
#   18S: the taxonomy deposited is JV's reassignment against NCBI GenBank of 2026-09-24 (TestId
#   18Sv9_91, asserted), not the SILVA assignment first delivered.
#
# Gate (asserted below): JV's ESV ids are the deposit's (<marker>_<ESVId>), one id = one sequence
#   in every run and both sources; every library of libraries.csv is a JV read column (R's
#   make.names() of the column name; 53 libraries are sums of 2-3 columns, merged_library_ids);
#   every reads row of <marker>_reads.csv equals JV's count; reads_all_esvs equals the JV column
#   total. The 12S positive control (a synthetic sequence that matches ostrich references) is the
#   35 ESVs with a Struthio reference hit: none has a laboratory assignment, so the sequence-only
#   scope excludes them without a further rule.
#
# Mapping (E9 experimental list: multi-scale eDNA, several markers; community detection, unitKind
#   site; metabarcoding ruling of 2026-11-13):
#   cluster_id = site, unit = field sample (filter, JV barcode), period = sampling event 1-12
#   (periodKind session; __periods has the run, sequencer, extraction kit and PCR mix, which changed
#   during the study), occasion = a sequencing library of the filter, coded 100 x marker + library
#   index (101.. = 12S, 201.. = 18S, 301.. = COI; obs_marker, obs_replicate), taxon = the laboratory's
#   assignment at the rank it gave (E6: higher-rank records are their own taxa; a Species value that
#   is not a Latin binomial, "X sp.", "X cf. y", "X sp. ABC-2020", is kept at its genus), y = 1 if
#   any ESV of the taxon has reads in the library, y_raw = those reads summed. No % match or rank
#   floor is applied: neither the standard nor the precedent states one; __taxa carries the rank and
#   the range of the laboratory's % match per taxon. Read depth is obs_reads_total.
#   Libraries: libraries.csv as deposited, less the 60 May 2024 12S pools, which re-sequence PCR
#   product already in that sample's single-PCR libraries (README: "use either the pools or the
#   singles, not both"); the single PCRs are kept. obs_n_pcr is the deposit's count of new PCRs.
#   Survey evidence = effort_table (libraries.csv); taxa surveyed for = per marker, the taxa the
#   laboratory assigned from that marker in any shipped library (__survey_taxa on occasion).
#   Controls (blanks) are not units. The filter the study lead excluded (RSTJ54ZI) ships as
#   recorded with unit_tube_excluded = 1. Filter type (disc / capsule) is unit_filter_type.
#   E7: site and sample coordinates are to 4+ decimals. IUCN CR/EN/VU species native to the region
#   are among the taxa (FLAGGED below), so the main table ships coordinates coarsened to 0.1 degree
#   in __units, sites as sequential ids S01..S24, and no place names; the _exact sibling drops those
#   taxa and keeps site names and coordinates as deposited.
for (p in c("lib/eco_common.R", "../lib/eco_common.R")) if (file.exists(p)) { source(p); break }
SCRIPT <- "data/altstatt_2026_ptconception_mb.R"
T1 <- "altstatt_2026_ptconception_mb"; T2 <- "altstatt_2026_ptconception_exact_mb"
MK <- c("12S", "18S", "COI")
dir <- download_dryad("10.5061/dryad.1rn8pk1bx", T1)
stopifnot(identical(attr(dir, "license"), "https://spdx.org/licenses/CC0-1.0.html"),
          identical(attr(dir, "version"), "480331"))
man <- fread(file.path(dir, "MANIFEST.csv"))
used <- c("sites.csv", "visits.csv", "samples.csv", "libraries.csv", "libraries_dropped.csv", "controls.csv",
          paste0(MK, "_ESV.csv"), paste0(MK, "_reads.csv"), "raw_inputs.zip")
stopifnot(all(used %in% man$file),
          identical(unname(tools::md5sum(file.path(dir, used))), man[match(used, file), md5]))

## ---- raw_inputs.zip: untrusted archive, extracted into its own directory under the cache -------
zipf <- file.path(dir, "raw_inputs.zip"); zl <- unzip(zipf, list = TRUE)$Name
stopifnot(length(zl) == 187L, all(startsWith(zl, "raw_inputs/")), !any(grepl("(^|/)\\.\\.(/|$)", zl)))
rawdir <- file.path(RAW_DIR, T1, "raw_inputs_unzipped")
if (!file.exists(file.path(rawdir, "raw_inputs", "MANIFEST_raw_inputs.csv"))) {
  dir.create(rawdir, showWarnings = FALSE); unzip(zipf, exdir = rawdir) }
R <- file.path(rawdir, "raw_inputs")
rman <- fread(file.path(R, "MANIFEST_raw_inputs.csv"))

## ---- the sampling events (README "Sampling" and "The laboratory methods changed") -------------
ev <- data.table(
  period = 1:12,
  folder = c("Event1_JVB2844_GovPt_101223", "Event2_JVB3105_GovPt_01312024", "Event3_JVB3506_GovPt_05292024",
             "Event4_JVB3735_SummerField_Exped_08012024", "Event5_JVB5059_GovPt_11142024",
             "Event6_JVB5058_SanMiguelIsland_22Jan25", "Event7_JVB5060_GovPt_2252025", "Event8_JVB5061_GovPt_06032025",
             "Event9_JVB6164__SantaCruzIsland_09212025", "Event10_JVB6097_SantaBarbaraIsland_12172025",
             "Event11_JVB6097_GovPt_01282026", "Event12_JVB6334_AnacapaIsland_06052026"),
  period_sequencer = c("Illumina MiSeq", "Illumina NovaSeq 6000", "Illumina NovaSeq 6000", rep("Oxford Nanopore MinION", 8),
                       "Oxford Nanopore PromethION 2 Solo"),
  period_dna_extraction = c("Qiagen DNeasy Blood & Tissue", rep("Omega Bio-tek Mag-Bind Blood & Tissue", 11)),
  period_pcr_mix = c("Promega Master Mix", rep("see Schulte et al. 2026", 2), rep("Promega Master Mix", 5),
                     rep("Qiagen Multiplex, with a spike-in positive control", 4)))
ev[, period_event := sub("_.*", "", folder)][, period_run := sub("^Event[0-9]+_(JVB[0-9]+)_.*", "\\1", folder)]
stopifnot(identical(ev$period_event, paste0("Event", 1:12)), setequal(list.files(R, "^Event"), ev$folder),
          uniqueN(ev$period_run) == 11L)                    # Events 10 and 11 share run JVB6097

## ---- JV deliveries: one read-data file per event folder x marker -------------------------------
JV_HEAD <- c("TestId", "ESVId", "sequence", "Kingdom", "Phylum", "Class", "Order", "Family", "Genus", "Species", "% match", "# species")
RK <- JV_HEAD[4:10]
MARKER_TAG <- c(`12S` = "MiFishU", `18S` = "18Sv9_89", COI = "UniCOI")
read_jv <- function(f) {       # most headers end in a stray comma; read the header apart from the body
  h <- gsub('"', "", strsplit(sub(",\\s*$", "", readLines(f, n = 1L)), ",", fixed = TRUE)[[1]])
  x <- fread(f, header = FALSE, skip = 1L, colClasses = list(character = 1:12), na.strings = "")
  stopifnot(ncol(x) == length(h), !anyDuplicated(h), identical(h[1:12], JV_HEAD))
  setnames(x, h)
  for (cc in JV_HEAD) set(x, which(!is.na(x[[cc]]) & !nzchar(trimws(x[[cc]]))), cc, NA_character_)   # the 18S files quote their blanks
  x
}
esv_l <- list(); rd_l <- list(); col_l <- list()
for (i in seq_len(nrow(ev))) for (m in MK) {
  f <- list.files(file.path(R, ev$folder[i]), paste0(MARKER_TAG[[m]], "[-_]read[-_]data\\.csv$"), full.names = TRUE)
  stopifnot(length(f) == 1L,
            identical(unname(tools::md5sum(f)), rman[file == file.path(ev$folder[i], basename(f)), md5]))
  x <- read_jv(f)
  # 18S: the NCBI reassignment of 2026-09-24 (JV's tag 18Sv9_91), not the SILVA delivery
  stopifnot(all(x$TestId == c(`12S` = "MiFishU", `18S` = "18Sv9_91", COI = "UniCOI")[[m]]), !anyDuplicated(x$ESVId),
            !anyNA(x$ESVId), !anyNA(x$sequence))
  lc <- setdiff(names(x), JV_HEAD)
  for (cc in lc) set(x, j = cc, value = as.numeric(x[[cc]]))
  stopifnot(!anyNA(x[, ..lc]))
  esv_l[[length(esv_l) + 1L]] <- cbind(marker = m, period = ev$period[i], x[, ..JV_HEAD])
  col_l[[length(col_l) + 1L]] <- data.table(marker = m, period = ev$period[i], run = ev$period_run[i], col = lc, col_total = colSums(x[, ..lc]))
  l <- melt(x[, c("ESVId", lc), with = FALSE], id.vars = "ESVId", variable.name = "col", value.name = "reads", variable.factor = FALSE)[reads > 0]
  rd_l[[length(rd_l) + 1L]] <- cbind(marker = m, l)
}
esv_all <- rbindlist(esv_l); jv <- rbindlist(rd_l); jcol <- rbindlist(col_l); rm(esv_l, rd_l, col_l, x, l)
setnames(esv_all, c("% match", "# species"), c("pct_match", "n_species"))
# gate 1: within JV, one id = one sequence = one taxonomy per marker, in every run
esv <- unique(esv_all[, !"period"])
stopifnot(nrow(esv_all) == 140590L, nrow(esv) == 90632L,
          !anyDuplicated(esv[, .(marker, ESVId)]), !anyDuplicated(esv[, .(marker, sequence)]),
          identical(esv[, .N, keyby = marker]$N, c(16826L, 38665L, 35141L)),
          !anyDuplicated(jcol[, .(marker, col)]), nrow(jcol) == 3937L,
          all(jv$reads == round(jv$reads)), min(jv$reads) == 4)       # the smallest count JV delivers is 4
jcol[, lib := make.names(col)]; stopifnot(!anyDuplicated(jcol[, .(marker, lib)]))
jv[jcol, on = .(marker, col), lib := i.lib]

## ---- the deposit's tables -----------------------------------------------------------------------
rdc <- function(f) { x <- fread(file.path(dir, f), colClasses = "character", na.strings = "", encoding = "UTF-8")
  for (cc in names(x)) set(x, which(!is.na(x[[cc]]) & !nzchar(x[[cc]])), cc, NA_character_); x }   # quoted blanks
sites <- rdc("sites.csv"); visits <- rdc("visits.csv"); smp <- rdc("samples.csv"); lib <- rdc("libraries.csv")
ldrop <- rdc("libraries_dropped.csv"); ctl <- rdc("controls.csv")
desv <- rbindlist(lapply(MK, function(m) rdc(paste0(m, "_ESV.csv"))[, .(esv_id, marker, sequence)]))
drd <- rbindlist(lapply(MK, function(m) cbind(marker = m, rdc(paste0(m, "_reads.csv"))[, .(esv_id, library_id, reads = as.numeric(reads))])))
stopifnot(nrow(sites) == 24L, nrow(visits) == 41L, nrow(smp) == 661L, nrow(lib) == 3108L, nrow(ldrop) == 444L, nrow(ctl) == 176L,
          !anyDuplicated(smp$Barcode), !anyDuplicated(lib[, .(marker, library_id)]), setequal(lib$Barcode, smp$Barcode),
          !any(ctl$Barcode %in% smp$Barcode),                                   # controls are not samples
          identical(desv[, .N, keyby = marker]$N, c(13684L, 4569L, 12858L)), nrow(drd) == 196443L,
          all(smp$Site %in% sites$Site), setequal(smp$visit_id, visits$visit_id), all(smp$habitat == "rocky intertidal"),
          all(lib[, uniqueN(batch), by = .(marker, Barcode)]$V1 == 1L))        # a sample x marker is sequenced in one run
# gate 2: the deposit's ESV ids are JV's, with the same sequence
desv[, ESVId := sub("^(12S|18S|COI)_", "", esv_id)]
stopifnot(all(desv$esv_id == paste0(desv$marker, "_", desv$ESVId)))
g2 <- merge(desv, esv[, .(marker, ESVId, jv_sequence = sequence)], by = c("marker", "ESVId"), all.x = TRUE)
stopifnot(!anyNA(g2$jv_sequence), all(g2$sequence == g2$jv_sequence)); rm(g2)
# gate 3: every library is a JV column of its marker and run (53 are sums of 2-3 columns)
mg <- lib[!is.na(merged_library_ids), .(lib = unlist(strsplit(merged_library_ids, ";", fixed = TRUE))), by = .(marker, library_id)]
stopifnot(uniqueN(mg[, .(marker, library_id)]) == 53L, nrow(mg) == 115L, all(lib[!is.na(merged_library_ids), as.integer(n_columns_merged)] > 1L),
          all(lib[is.na(merged_library_ids), n_columns_merged] == "1"))
l2c <- rbind(lib[is.na(merged_library_ids), .(marker, library_id, lib = library_id)], mg)
l2c <- merge(l2c, jcol[, .(marker, lib, run, col_total, col_period = period)], by = c("marker", "lib"), all.x = TRUE)
stopifnot(!anyNA(l2c$run), !anyDuplicated(l2c[, .(marker, lib)]),
          all(l2c$run == lib[l2c, on = .(marker, library_id), batch]))
# gate 5: the deposit's library depth is the JV column total over every ESV
tot <- l2c[, .(jv_total = sum(col_total)), by = .(marker, library_id)]
stopifnot(all(tot$jv_total == lib[tot, on = .(marker, library_id), as.numeric(reads_all_esvs)]))
# JV columns outside libraries.csv: dropped libraries, blanks, and samples the authors did not analyse
jcol[, status := fifelse(paste(marker, lib) %in% paste(l2c$marker, l2c$lib), "library",
                 fifelse(paste(marker, lib) %in% paste(ldrop$marker, ldrop$library_id), "dropped",
                 fifelse(sub("^X", "", sub("\\..*$", "", lib)) %in% ctl$Barcode | sub("\\..*$", "", lib) %in% ctl$Barcode, "control", "not analysed")))]
stopifnot(identical(jcol[, .N, keyby = status]$N, c(222L, 399L, 3170L, 146L)))   # control, dropped, library, not analysed
# gate 4: reads per ESV x library agree wherever the deposit has a row (merged columns summed)
jv <- merge(jv, l2c[, .(marker, lib, library_id)], by = c("marker", "lib"))    # keeps the columns of libraries.csv only
jvl <- jv[, .(reads = sum(reads)), by = .(marker, ESVId, library_id)]
drd[, ESVId := sub("^(12S|18S|COI)_", "", esv_id)]
g4 <- merge(drd, jvl, by = c("marker", "ESVId", "library_id"), all.x = TRUE, suffixes = c("", "_jv"))
stopifnot(nrow(g4) == nrow(drd), !anyNA(g4$reads_jv), all(g4$reads == g4$reads_jv))
cat(sprintf("  gate: %d deposit ESVs = JV ids and sequences; %d libraries = JV columns; %d deposit read rows = JV counts; JV has %d further ESV x library rows in those libraries\n",
            nrow(desv), nrow(lib), nrow(drd), nrow(jvl) - nrow(drd)))
rm(g4, drd)

## ---- scope: every ESV with a laboratory assignment (sequence-only) ------------------------------
for (r in RK) esv[grepl("^unk_", get(r)), (r) := NA_character_]        # JV's placeholders for a missing rank
esv[, `:=`(rank = NA_character_, name = NA_character_)]
for (r in RK) esv[!is.na(get(r)), `:=`(rank = r, name = get(r))]
stopifnot(all(is.na(esv$Kingdom) | esv$Kingdom == "Eukaryota"), all(is.na(esv$rank) == is.na(esv$Kingdom)),
          all(is.na(esv$rank) == is.na(esv$pct_match)),                 # an assignment has a % match, and only an assignment
          esv[is.na(rank), .N] == 5015L, all(!is.na(esv[rank == "Species", Genus])))
# the 12S positive control: ESVs with an ostrich reference hit; JV left all of them unassigned
e12 <- rbindlist(lapply(ev$folder, function(d) {
  f <- list.files(file.path(R, d), "MiFishU-esv-data\\.csv$", full.names = TRUE); stopifnot(length(f) == 1L)
  fread(f, colClasses = "character", na.strings = "")[, .(ESVId, Genus, PercMatch = as.numeric(PercMatch))] }))
pc <- e12[, .(st = max(c(PercMatch[Genus %in% "Struthio"], -Inf)), other = max(c(PercMatch[!Genus %in% "Struthio"], -Inf))), by = ESVId][st > -Inf]
stopifnot(nrow(pc) == 35L, all(pc$st >= pc$other),
          all(is.na(esv[marker == "12S" & ESVId %in% pc$ESVId, rank])),
          !any(grepl("Struthio", esv$name)))
rm(e12)
# a Species value that is not a Latin binomial does not identify a species: kept at its genus (E6)
BINOM <- "^[A-Z][a-z]+(-[a-z]+)? [a-z-]+$"
esv[, informal := rank == "Species" & !grepl(BINOM, name)]
stopifnot(esv[informal == TRUE, uniqueN(name)] == 568L)
esv[informal == TRUE, `:=`(informal_name = name, name = Genus, rank = "Genus")]
inscope <- esv[!is.na(rank)]
stopifnot(all(inscope[, uniqueN(rank), by = name]$V1 == 1L))              # a name has one rank

## ---- surveys: the libraries of libraries.csv, less the May 2024 12S pools ----------------------
POOL <- "pool of the tube's individually sequenced PCRs"
stopifnot(lib[library_type == POOL, .N] == 60L, all(lib[library_type == POOL, marker == "12S" & batch == "JVB3506" & n_pcr == "0" & !is.na(pool_of)]),
          all(is.na(lib[library_type != POOL, pool_of])),
          # every sample with a pool keeps its single-PCR libraries
          all(lib[library_type == POOL, unique(Barcode)] %in% lib[marker == "12S" & library_type == "separately sequenced PCR replicate", Barcode]))
sv <- lib[library_type != POOL]
sv[, mi := match(marker, MK)]
setorder(sv, Barcode, mi, extraction, na.last = FALSE)
sv[, repn := as.integer(replicate)]; stopifnot(!anyNA(sv$repn))
setorder(sv, Barcode, mi, extraction, repn, na.last = FALSE)
sv[, obs_replicate := seq_len(.N), by = .(Barcode, mi)]
sv[, occasion := 100L * mi + obs_replicate]
stopifnot(nrow(sv) == 3048L, max(sv$obs_replicate) == 30L, identical(sv[, .N, keyby = marker]$N, c(1353L, 691L, 1004L)),
          sv[, max(obs_replicate), keyby = marker]$V1 == c(30L, 3L, 11L), setequal(sv$Barcode, smp$Barcode),
          all(sv$Date == smp[sv, on = "Barcode", Date]), all(sv$n_pcr %in% c("0", "1", "6", "12", "18")),
          sv[n_pcr == "0", .N] == 15L, all(sv[n_pcr == "0", library_type] == "repeat sequencing of the tube's 6-PCR library"))
sv[, obs_n_pcr_unresolved := as.integer(grepl("^inferred, unresolved", n_pcr_status))]
stopifnot(sum(sv$obs_n_pcr_unresolved) == 170L)

## ---- taxa: recorded in a shipped library ---------------------------------------------------------
jvl <- merge(jvl, inscope[, .(marker, ESVId, name)], by = c("marker", "ESVId"))             # in-scope ESVs
jvl <- merge(jvl, sv[, .(marker, library_id, Barcode, occasion)], by = c("marker", "library_id"))   # shipped libraries
det <- jvl[, .(y_raw = sum(reads)), by = .(marker, Barcode, occasion, name)]
pool <- unique(det[, .(marker, name)])                                    # per marker: the taxa surveyed for
tx <- inscope[paste(marker, ESVId) %in% jvl[, paste(marker, ESVId)],
              .(n_esv = .N, pmin = min(as.numeric(pct_match)), pmax = max(as.numeric(pct_match)),
                markers = paste(sort(unique(marker)), collapse = ";"),
                informal = paste(sort(unique(na.omit(informal_name))), collapse = "; ")), by = .(name, rank)]
lin <- inscope[paste(marker, ESVId) %in% jvl[, paste(marker, ESVId)], .N, by = .(name, Phylum, Class, Order, Family)]
setorder(lin, name, -N, Phylum, Class, Order, Family, na.last = TRUE); lin <- lin[, .SD[1], by = name]       # the lineage of most ESVs
tx <- merge(tx, lin[, .(name, Phylum, Class, Order, Family)], by = "name")
tx[, rank := tolower(rank)][rank == "kingdom", rank := "domain"]          # JV's Kingdom column holds the domain Eukaryota
setorder(tx, name)
stopifnot(!anyDuplicated(tx$name), tx[rank == "domain", name] == "Eukaryota", setequal(tx$name, pool$name))
# codes: genus(4) + epithet(4) for species, the first 8 letters of the name otherwise; a clash takes a number
base <- ifelse(tx$rank == "species",
               toupper(paste0(substr(sub(" .*", "", tx$name), 1, 4), substr(gsub("[^a-z]", "", sub("^\\S+ ", "", tx$name)), 1, 4))),
               toupper(substr(gsub("[^A-Za-z]", "", tx$name), 1, 8)))
base <- gsub("[^A-Z]", "", base)
k <- ave(seq_along(base), base, FUN = seq_along)
tx[, taxon := ifelse(k == 1L, base, paste0(base, k))]
stopifnot(!anyDuplicated(tx$taxon), all(grepl("^[A-Z]+[0-9]*$", tx$taxon)))
n_informal <- esv[informal == TRUE & paste(marker, ESVId) %in% jvl[, paste(marker, ESVId)], uniqueN(informal_name)]
cat(sprintf("  taxa: %d (%s); per marker %s; %d laboratory names not identifying a species kept at genus\n", nrow(tx),
            paste(sprintf("%s %d", names(table(tx$rank)), as.integer(table(tx$rank))), collapse = ", "),
            paste(sprintf("%s %d", MK, pool[, .N, keyby = marker]$N), collapse = ", "), esv[informal == TRUE & paste(marker, ESVId) %in% jvl[, paste(marker, ESVId)], uniqueN(informal_name)]))

## ---- __taxa: GBIF keys for the laboratory's (NCBI) names -----------------------------------------
# A key is accepted only for a match on the name itself (canonicalName = the name). Species: the strict
# match, else a match with the laboratory's lineage as hints. Above species a name can be a homonym
# in another kingdom, so the match must also share a phylum, class, order or family name with the
# laboratory's lineage (phyla, which have no coarser rank to compare, are exempt). Anything else
# keeps no taxonID, with taxonRemarks saying so (E6).
gb_file <- function(key) file.path(GBIF_DIR, paste0(key, ".json"))
gb_strict <- function(name) {
  f <- gb_file(gsub("[^A-Za-z0-9]+", "_", name))
  for (i in 1:5) { gbif_taxon(name); r <- fromJSON(f); if (!identical(r$matchType, "ERROR")) return(r); unlink(f); Sys.sleep(2 * i) }
  stop("GBIF request failed for ", name)
}
gb_hinted <- function(name, hints) {
  hints <- hints[!vapply(hints, function(h) is.null(h) || is.na(h) || !nzchar(h), logical(1))]
  f <- gb_file(substr(gsub("[^A-Za-z0-9]+", "_", paste("hintfz", name, paste(unlist(hints), collapse = "_"))), 1, 180))   # gbif_taxon_hinted()'s cache key
  for (i in 1:5) { gbif_taxon_hinted(name, hints); r <- fromJSON(f); if (!identical(r$matchType, "ERROR")) return(r); unlink(f); Sys.sleep(2 * i) }
  stop("GBIF request failed for ", name)
}
gb_eval <- function(r, name, rank, lineage) {
  if (is.null(r$usageKey) || !identical(r$canonicalName, name)) return(NULL)
  g <- unlist(r[c("phylum", "class", "order", "family")])
  grank <- tolower(r$rank %||% NA_character_)
  if (rank == "species" && !identical(grank, "species")) return(NULL)
  if (!rank %in% c("species", "phylum") && !length(intersect(g, lineage))) return(NULL)
  if (identical(grank, "kingdom")) return(NULL)
  list(taxonID = paste0("https://www.gbif.org/species/", r$usageKey), grank = grank, status = r$status %||% NA_character_,
       accKey = r$acceptedUsageKey %||% NA, accName = if (identical(r$status, "SYNONYM")) sub(" \\(.*$|, [0-9]{4}$", "", r$species %||% r$scientificName) else NA_character_)
}
EUK <- tx[rank == "domain", taxon]
gb <- lapply(seq_len(nrow(tx)), function(i) {
  if (tx$taxon[i] == EUK) return(NULL)
  lineage <- na.omit(unlist(tx[i, .(Phylum, Class, Order, Family)]))
  a <- gb_eval(gb_strict(tx$name[i]), tx$name[i], tx$rank[i], lineage)
  if (is.null(a)) a <- gb_eval(gb_hinted(tx$name[i], list(rank = toupper(tx$rank[i]), phylum = tx$Phylum[i], class = tx$Class[i],
                                                           order = tx$Order[i], family = tx$Family[i])), tx$name[i], tx$rank[i], lineage)
  a })
has <- !vapply(gb, is.null, logical(1))
gbf <- function(field, na) vapply(gb, function(a) if (is.null(a)) na else a[[field]] %||% na, na)
tx[, `:=`(taxonID = gbf("taxonID", NA_character_), grank = gbf("grank", NA_character_), accName = gbf("accName", NA_character_),
          accKey = as.character(vapply(gb, function(a) if (is.null(a) || is.null(a$accKey) || is.na(a$accKey)) NA_character_ else as.character(a$accKey), "")))]
tx[, taxonRemarks := NA_character_]
tx[taxon == EUK, taxonRemarks := "Identified by the laboratory only to the domain Eukaryota (its Kingdom column), which the GBIF backbone does not hold as a taxon"]
tx[is.na(taxonID) & taxon != EUK, taxonRemarks := "No accepted GBIF backbone match for the laboratory's (NCBI) name at this rank: no match on the name itself, or a match whose classification shares nothing with the laboratory's lineage"]
tx[!is.na(taxonID) & grank != rank, taxonRemarks := paste0("The GBIF backbone holds this name at rank ", grank)]
tx[nzchar(informal), taxonRemarks := paste0(ifelse(is.na(taxonRemarks), "", paste0(taxonRemarks, ". ")),
                                           "Includes laboratory names that do not identify a species, kept at the genus: ", informal)]
cat(sprintf("  GBIF: %d of %d taxa keyed (species %d of %d); %d keyed at another GBIF rank\n", sum(!is.na(tx$taxonID)), nrow(tx),
            tx[rank == "species", sum(!is.na(taxonID))], tx[rank == "species", .N], tx[!is.na(taxonID) & grank != rank, .N]))

## ---- E7: IUCN CR/EN/VU species -------------------------------------------------------------------
# asked for the accepted key when the laboratory's name is a GBIF synonym (the same species)
sp <- tx[rank == "species" & !is.na(taxonID)]
iucn_retry <- function(id, nm) { for (i in 1:5) { r <- try(iucn_category(id, nm), silent = TRUE); if (!inherits(r, "try-error")) return(r); Sys.sleep(2 * i) }; stop(r) }
sp[, iucn := vapply(seq_len(.N), function(i) suppressMessages(iucn_retry(if (!is.na(accKey[i])) accKey[i] else taxonID[i], name[i])), "")]
# iucn_category() returns NA where GBIF's Red List record carries another name than the backbone's for the
# key. For these six the cached record is the same species under a synonym or a spelling variant (Aquila
# clanga, Perforatella vicina, Myliobatis californicus, Urile pelagicus, Urile penicillatus, Urolophus
# halleri), so its category is taken (read from .cache/gbif/iucn_<key>.json, 2026-12-23).
IUCN_BY_HAND <- c("Clanga clanga" = "VU", "Monachoides vicinus" = "LC", "Myliobatis californica" = "LC",
                  "Phalacrocorax pelagicus" = "LC", "Phalacrocorax penicillatus" = "LC", "Urobatis halleri" = "LC")
stopifnot(setequal(sp[is.na(iucn), name], names(IUCN_BY_HAND)))
sp[is.na(iucn), iucn := IUCN_BY_HAND[name]]
stopifnot(!anyNA(sp$iucn))                       # every keyed species has a category (NE = not assessed)
tx[sp, on = "taxon", taxon_iucnCategory := i.iucn]
listed <- tx[taxon_iucnCategory %in% c("CR", "EN", "VU"), .(name, taxon_iucnCategory)]
# FLAGGED: CR/EN/VU and native to the eastern Pacific coast surveyed (Marin County, California, to Baja
# California Sur), E7(b). NOT_FLAGGED: listed globally, but the survey is outside the native range
# (livestock, aquaculture and food species, and species of other oceans whose DNA reaches the shore
# in runoff, bait or waste; non-native ruling of 2026-11-02).
FLAGGED <- c("Carcharodon carcharias", "Enhydra lutris", "Eucyclogobius newberryi", "Haliotis cracherodii", "Hyporthodus acanthistius",
             "Lethops connectens", "Mycteroperca jordani", "Notorynchus cepedianus", "Semicossyphus pulcher", "Stereolepis gigas")
NOT_FLAGGED <- c("Amblyraja radiata" = "North Atlantic skate, not an eastern Pacific species (a 73% COI match)",
                 "Anguilla rostrata" = "catadromous eel of the western Atlantic, not native to the Pacific coast",
                 "Calliphona palmensis" = "bush-cricket endemic to La Palma, Canary Islands (a 70% COI match)",
                 "Clanga clanga" = "Eurasian eagle, not native to the Americas",
                 "Siphonaria compressa" = "South African lagoon limpet (a 70% COI match)")
stopifnot(setequal(listed$name, c(FLAGGED, names(NOT_FLAGGED))), !anyDuplicated(c(FLAGGED, names(NOT_FLAGGED))))
flag <- tx[name %in% FLAGGED, taxon]

## ---- units, periods ------------------------------------------------------------------------------
num <- function(v) { o <- suppressWarnings(as.numeric(v)); o }
stopifnot(all(smp$event %in% ev$folder), !anyNA(smp$Latitude), !anyNA(smp$Longitude), !anyNA(smp$volume_ml), !anyNA(smp$bag),
          setequal(na.omit(smp$water_temp[is.na(num(smp$water_temp))]), c("cold", "warm")),
          sum(smp$water_temp %in% c("cold", "warm")) == 30L,
          all(smp$filter_type %in% c("disc", "capsule")), sum(smp$filter_type == "capsule") == 34L,
          smp[tube_excluded == "TRUE", Barcode] == "RSTJ54ZI", all(smp$tube_excluded %in% c("TRUE", "FALSE")),
          all(nchar(sub("^[^.]*\\.?", "", smp$Latitude)) >= 4L))              # positions to 4 or more decimals
sid <- sites[order(Site), .(Site, sid = sprintf("S%02d", seq_len(.N)))]
un <- smp[, .(unit = Barcode, Site, period = ev$period[match(event, ev$folder)], date = Date,
              lat = as.numeric(Latitude), lon = as.numeric(Longitude),
              unit_filter_type = filter_type, unit_filter_membrane = filter_membrane, unit_filter_pore_um = as.numeric(filter_pore_um),
              unit_volume_ml = as.numeric(volume_ml), bag, unit_field_replicate = as.integer(field_replicate),
              unit_time_collected = time_collected, unit_water_temp_c = num(water_temp), unit_salinity_psu = as.numeric(salinity),
              unit_tube_excluded = as.integer(tube_excluded == "TRUE"), unit_subsite = SubSite, unit_study_component = Area)]
un <- merge(un, sid, by = "Site")
un[, unit_water_sample := sprintf("E%02d_%s_%s", period, sid, bag)]         # filters sharing it were filtered from the same water
stopifnot(all(un$lat %between% c(26, 38.5)), all(un$lon %between% c(-123.5, -112)), !anyNA(un$unit_volume_ml),
          uniqueN(un$unit_water_sample) == uniqueN(smp[, .(visit_id, bag)]), uniqueN(un[, .(Site, period)]) == 41L)
cc <- coarsen_coords(un$lat, un$lon)
pd <- un[, .(period_start = min(date), period_end = max(date), period_n_sites = uniqueN(Site), period_n_samples = .N), keyby = period]
periods <- merge(ev[, .(period, period_event, period_run, period_sequencer, period_dna_extraction, period_pcr_mix)], pd, by = "period")
setcolorder(periods, c("period", "period_event", "period_start", "period_end"))
stopifnot(identical(periods$period_start, c("2023-10-12", "2024-01-31", "2024-05-29", "2024-07-23", "2024-11-13", "2025-01-22", "2025-02-25",
                                             "2025-06-03", "2025-09-21", "2025-12-17", "2026-01-28", "2026-06-05")),
          identical(periods$period_end, c("2023-10-12", "2024-01-31", "2024-05-29", "2024-08-21", "2024-11-14", "2025-01-22", "2025-02-25",
                                           "2025-06-03", "2025-09-23", "2025-12-17", "2026-01-28", "2026-06-05")),
          identical(periods$period_n_samples, c(53L, 38L, 30L, 301L, 30L, 20L, 30L, 28L, 60L, 21L, 30L, 20L)),
          identical(periods$period_n_sites, c(2L, 3L, 3L, 15L, 3L, 1L, 3L, 3L, 3L, 1L, 3L, 1L)),
          # each sample x marker was sequenced in its event's run
          all(sv$batch == ev$period_run[un[sv, on = .(unit = Barcode), period]]))

## ---- core: every shipped library x every taxon of its marker's pool -----------------------------
sv[, `:=`(obs_marker = marker, obs_library_id = library_id, obs_n_pcr = as.integer(n_pcr), obs_reads_total = as.integer(reads_all_esvs))]
pool[tx, on = "name", taxon := i.taxon]
core <- rbindlist(lapply(MK, function(m) {
  s <- sv[marker == m, .(unit = Barcode, occasion)]; tn <- pool[marker == m, sort(taxon)]
  g <- s[rep(seq_len(.N), each = length(tn))][, taxon := rep(tn, times = nrow(s))]
  d <- det[marker == m]; d[tx, on = "name", taxon := i.taxon]
  g[d, on = .(unit = Barcode, occasion, taxon), y_raw := i.y_raw]
  g }))
core[is.na(y_raw), y_raw := 0][, y := as.integer(y_raw > 0)]
core <- merge(core, sv[, .(unit = Barcode, occasion, obs_marker, obs_replicate, obs_library_id, obs_n_pcr, obs_n_pcr_unresolved, obs_reads_total)],
              by = c("unit", "occasion"))
core <- merge(core, un[, .(unit, period, date, sid, Site, unit_filter_type, unit_tube_excluded)], by = "unit")
stopifnot(nrow(core) == 3755478L, max(core$y_raw) < .Machine$integer.max, sum(smp$markers_sequenced != "12S;18S;COI") == 34L, sum(smp$markers_sequenced == "18S;COI") == 31L,
          sum(core$y) == nrow(det), sum(core$y_raw) == sum(jvl$reads), !anyNA(core),
          !anyDuplicated(core[, .(unit, taxon, occasion)]), uniqueN(core$unit) == 661L, uniqueN(core[, .(unit, occasion)]) == 3048L,
          all(core[, max(y), by = taxon]$V1 == 1L),                        # every taxon recorded
          all(core[, sum(y_raw), by = .(unit, occasion, obs_reads_total)][, V1 <= obs_reads_total]))   # assigned reads within the library's depth
survey_taxa <- merge(unique(sv[, .(marker, occasion)]), pool[, .(marker, taxon)], by = "marker", allow.cartesian = TRUE)[, .(taxon, occasion)]
setorder(survey_taxa, occasion, taxon)
n_det_flag <- core[taxon %in% flag, sum(y)]
cat(sprintf("  core: %d rows, %d detections, %s reads assigned of %s in the libraries; %d flagged taxa with %d detections\n", nrow(core), sum(core$y),
            format(sum(core$y_raw), big.mark = ",", scientific = FALSE), format(sum(sv$obs_reads_total), big.mark = ",", scientific = FALSE), length(flag), n_det_flag))

taxa_all <- suppressMessages(make_taxa(tx$taxon, tx$name, taxonRank = tx$rank, exact = FALSE, no_key = tx[is.na(taxonID), taxon],
                                       taxonRemarks = tx$taxonRemarks, taxon_iucnCategory = tx$taxon_iucnCategory,
                                       taxon_phylum = tx$Phylum, taxon_class = tx$Class, taxon_order = tx$Order, taxon_family = tx$Family,
                                       taxon_markers = tx$markers, taxon_n_esv = tx$n_esv, taxon_pct_match_min = tx$pmin, taxon_pct_match_max = tx$pmax))
# the keys are the ones accepted above (make_taxa()'s own strict match is replaced)
stopifnot(identical(taxa_all$taxon, tx$taxon))
taxa_all[, `:=`(taxonID = tx$taxonID, gbifAcceptedName = tx$accName, gbifMatchType = ifelse(is.na(tx$taxonID), "NONE", "EXACT"))]
for (r in c("Phylum", "Class", "Order", "Family")) {                       # a taxon's own name is not repeated as its lineage
  cn <- paste0("taxon_", tolower(r)); taxa_all[tolower(r) == taxonRank, (cn) := NA_character_] }

## ---- write: the coarsened table and its _exact sibling (E7.3) -----------------------------------
n_tax <- nrow(tx); n_sp <- tx[rank == "species", .N]
RULING <- paste0("Taxa are the sequencing laboratory's (Jonah Ventures) site-invariant consensus best-hits assignments of each exact sequence variant (ESV), ",
  "from the laboratory's read tables in the deposit's raw_inputs.zip (18S as reassigned against NCBI GenBank on 2026-09-24, not the SILVA assignment first delivered). ",
  "They are NOT the authors' calls: the deposit's own taxon calls (TaxaID) are made per ESV and site with priors from GBIF occurrence records near the site and then screened by an expert, ",
  "so they are model outputs conditioned on occurrence and are not shipped, and the deposit's choice of which ESVs to include rests on them too. ",
  "This table therefore does not reproduce the authors' published species lists: it includes every ESV with a laboratory assignment (plankton, protists, fungi, terrestrial and domestic species, human DNA and likely contaminants among them), applies no plausibility, habitat, range or contamination screen, and names sequences as the reference database does.")
common <- list(
  creator = "Altstatt, Jessica M.; Lafferty, Kevin D.; Fredston, Alexa L.; Gaines, Steven D.", pubDate = "2026",
  doi = "10.5061/dryad.1rn8pk1bx", sourceURL = "https://doi.org/10.5061/dryad.1rn8pk1bx",
  citation = "Altstatt, J. M., Lafferty, K. D., Fredston, A. L., & Gaines, S. D. (2026). Environmental DNA metabarcoding of rocky intertidal waters across the Point Conception biogeographic boundary, California and Baja California, 2023-2026 [Dataset]. Dryad. https://doi.org/10.5061/dryad.1rn8pk1bx",
  paperDOI = "10.1371/journal.pone.0350111",
  relatedWorks = c("10.1371/journal.pone.0350111", "https://www.ncbi.nlm.nih.gov/bioproject/PRJNA1541439", "10.5066/P16BWWPS", "10.5281/zenodo.23646329"),
  intellectualRights = list(spdx = "CC0-1.0", url = "https://creativecommons.org/publicdomain/zero/1.0/"),
  samplingProtocol = paste0("Seawater collected from shore at rocky intertidal sites and filtered on site or the same day (Schulte et al. 2026): 25 mm nylon disc filters, 1.0 um, water passed until the filter clogged (125-1,450 mL), ",
    "or Millipore Sterivex capsule filters (0.45 um PVDF, 1,000 mL; October 2023 and January 2024 only); several filters per water bag, preserved in Longmire's buffer. Jonah Ventures extracted DNA and amplified three markers ",
    "(12S MiFish-U; 18S V9 1389F/1510R; COI UniCO1), as a rule six PCRs per sample pooled into one library per marker (single PCRs sequenced separately in the January and May 2024 experiments), sequenced on Illumina MiSeq/NovaSeq (to May 2024) ",
    "or Oxford Nanopore (from August 2024), denoised reads to ESVs with unoise3 (unique sequences seen fewer than 8 times, Illumina, or 4 times, Nanopore, discarded) and assigned a consensus best-hits taxonomy ",
    "(all 100% matches, or all hits within 1% of the top match; a rank is accepted with more than 90% agreement)."),
  samplingProtocolCode = "eDNA",
  temporalCoverage = "2023-10-12/2026-06-05",
  surveyEvidence = "effort_table",
  responseType = "detection", unitKind = "site",
  closure = "closed", occasionKind = c("method", "spatial"), taxonInclusion = "recorded", periodKind = "session",
  closureNote = "occasion = one sequencing library of the filter: marker (method) x PCR library within the marker; the DNA on a filter does not change between its libraries. Site occupancy across the filters and events of a site is the user's model (cluster_id, period).",
  occasionCodes = list(`101-130` = "12S (MiFish-U) library 1-30 of the filter", `201-203` = "18S (V9) library 1-3 of the filter", `301-311` = "COI library 1-11 of the filter"),
  designNote = paste0("Experimental list of E9 (multi-scale eDNA, multi-method): cluster_id = site (occupancy), period = sampling event, unit = field sample, one filter (availability), occasion = sequencing library ",
    "(detection; obs_marker, obs_replicate). Most filters have one library per marker (six pooled PCRs); the January and May 2024 Government Point experiments have up to 30 single-PCR 12S libraries and up to 11 COI libraries per filter (obs_n_pcr = 1)."))
note_fn <- function(exact) paste0(RULING,
  " Scope and y: every ESV with a laboratory assignment at any rank counts (", format(nrow(inscope), big.mark = ","), " of ", format(nrow(esv), big.mark = ","), " delivered ESVs over the three markers; the ",
  format(esv[is.na(rank), .N], big.mark = ","), " with none, which include the 35 12S positive-control ESVs matching ostrich references, are out); y = 1 where any ESV of the taxon has reads in the library, y_raw = those reads summed ",
  "(the laboratory delivers no count below 4; no further read threshold). No % match or rank floor is applied (the standard states none): a taxon is the lowest rank the laboratory assigned, so taxa are nested ",
  "(a 0 for a species does not exclude reads assigned only to its genus, family or above, each its own taxon, up to one taxon for ESVs assigned only to Eukaryota), and __taxa gives each taxon's rank, lineage, markers, number of ESVs and the range of the laboratory's % match (taxon_pct_match_min/max) for users who want a floor. ",
  "Laboratory Species values that are not Latin binomials (\"X sp.\", \"X cf. y\", strain-coded names; ", n_informal, " names) are kept at their genus (E6). ",
  "Occasions: 3,048 libraries of libraries.csv; the 60 May 2024 12S pools of single PCRs already sequenced are left out (the single PCRs are kept), and 53 libraries are sums of 2-3 delivered columns, as the deposit merged them. ",
  "obs_n_pcr is the deposit's count of new first-round PCRs in the library (0 for 15 COI libraries that re-sequence the filter's 6-PCR library; obs_n_pcr_unresolved = 1 where the deposit coded 6 for a count it could not resolve between 1 and 6). obs_reads_total is the library's depth over all ESVs, assigned or not. ",
  "Laboratory methods changed between events (sequencer, extraction kit, PCR mix: __periods) and capsule filters detected fewer vertebrates than disc filters (unit_filter_type; Schulte et al. 2026): do not pool without accounting for either. ",
  "unit_tube_excluded = 1 marks the one filter the study lead excluded after review (RSTJ54ZI, freshwater and northern fishes implausible at its site); it ships as recorded. ",
  "Water temperature was recorded as 'cold' or 'warm' for 30 filters (NA here). Index hopping was assessed by the authors and judged rare; no reads were removed for it. ",
  "34 filters lack a library for one marker (12S for 31 of them); a marker without a library for a filter has no rows.",
  if (exact) paste0(" This sibling omits the ", length(flag), " IUCN CR/EN/VU species native to the region so that sites and coordinates ship as deposited (E7.3); they are in ", T1, ".")
  else paste0(" Coordinates are coarsened to 0.1 degree and sites are sequential ids because ", length(flag), " IUCN CR/EN/VU species native to the region are among the taxa (E7); ", T2, " has the other taxa with site names and coordinates as deposited."))
not_shipped <- list(
  `authors' taxon calls` = "ESV_site_calls.csv, taxa.csv and the taxon/rank columns of <marker>_ESV.csv and <marker>_reads.csv (TaxaID consensus_taxon and likelihood_consensus_taxon, posteriors, priors): per ESV x site, conditioned on GBIF occurrence near the site, then expert-screened; model outputs, and the reason this table does not reproduce the authors' species lists",
  `authors' review and screening` = "screening_log.csv, review_flags.csv (LLM plausibility flags), expert_exclusions.csv, expert_keeps.csv, expert_renames.csv, expert_screen_moveups.csv, out_of_scope_taxa.csv, species_habitat.csv (LLM-judged habitat weights), contaminant and habitat columns of <marker>_ESV.csv, hop_flag",
  `unassigned ESVs` = sprintf("%s delivered ESVs with no laboratory taxonomy (incl. the 35 12S positive-control ESVs); their reads count toward obs_reads_total only", format(esv[is.na(rank), .N], big.mark = ",")),
  `12S pools` = "60 May 2024 libraries that re-sequence pooled product of the same filter's single PCRs (README: use the pools or the singles, not both)",
  `dropped libraries` = "444 libraries the authors removed before analysis (libraries_dropped.csv: failed and re-run libraries, failed blanks, failed PCRs, a superseded block of May 2024 12S PCRs, 12S libraries under 1,000 reads)",
  controls = "176 blank x marker records (controls.csv) and their read columns: field, tap/RO water and laboratory blanks are not units",
  `samples not analysed by the authors` = "read columns of samples outside samples.csv (146 columns, incl. the seven Perkos Beach samples)",
  `16S` = "delivered for Event 1 only and not analysed by the authors",
  `ESV-level detail` = "ESV sequences, per-ESV reads and the laboratory's ESV x reference-hit tables (-esv-data.csv); y_raw sums a taxon's ESVs",
  `third-party and context files` = "Littler_combined.csv and GovPt_intertidal_species_list.csv (historical survey records compiled by J. Altstatt), gbif_downloads.csv and the GBIF query records, field sheets and the ingest's correction files (their corrected values are in samples.csv, used here)",
  `qualitative water temperature` = "'cold' / 'warm' on 30 filters")
units_cols <- c("unit_filter_type", "unit_filter_membrane", "unit_filter_pore_um", "unit_volume_ml", "unit_water_sample", "unit_field_replicate",
                "unit_time_collected", "unit_water_temp_c", "unit_salinity_psu", "unit_tube_excluded")
for (exact in c(FALSE, TRUE)) {
  TT <- if (exact) T2 else T1
  keep <- if (exact) !core$taxon %in% flag else rep(TRUE, nrow(core))
  long <- core[keep, .(unit, taxon, y, y_raw = as.integer(y_raw), period, occasion, date, cluster_id = if (exact) Site else sid,
                       obs_marker, obs_replicate, obs_library_id, obs_n_pcr, obs_n_pcr_unresolved, obs_reads_total, unit_filter_type, unit_tube_excluded)]
  units <- if (exact) un[, c(list(unit = unit, cluster_id = Site, unit_decimalLatitude = lat, unit_decimalLongitude = lon, unit_subsite = unit_subsite,
                                  unit_study_component = unit_study_component), .SD), .SDcols = units_cols]
           else un[, c(list(unit = unit, cluster_id = sid, unit_decimalLatitude = cc$lat, unit_decimalLongitude = cc$lon,
                            unit_coordinateUncertaintyInMeters = cc$uncertainty_m), .SD), .SDcols = units_cols]
  setorder(units, unit)
  taxa <- taxa_all[taxon %in% long$taxon]; st <- survey_taxa[taxon %in% long$taxon]
  stopifnot(nrow(long) == nrow(core) - if (exact) core[taxon %in% flag, .N] else 0L, uniqueN(long$unit) == 661L)
  ns <- taxa[taxonRank == "species", .N]
  ds <- write_table(order_eco(long), TT, c(common, list(
    title = paste0("Rocky intertidal eDNA metabarcoding (12S, 18S, COI) across the Point Conception biogeographic boundary, California and Baja California, 2023-2026: the laboratory's sequence-match taxa per sequencing library of 661 seawater filters",
                   if (exact) " (without threatened species; sites and coordinates as deposited)" else ""),
    abstract = paste0("Detections of ", nrow(taxa), " taxa (", ns, " at species rank, the rest genera to phyla) in the sequencing libraries of 661 seawater filters taken from shore at 24 rocky intertidal sites in 12 sampling events, October 2023 to June 2026: ",
      "seven seasonal visits to Government Point, Cojo and Jalama Beach at Point Conception, a July-August 2024 survey of 15 sites from Duxbury Reef (California) to San Juanico (Baja California Sur), and six Channel Islands sites. ",
      "Each filter was sequenced for 12S (MiFish-U), 18S (V9) and COI; one row per filter x library x taxon of that marker's pool, y = detected, y_raw = reads. ",
      "The taxa are the sequencing laboratory's sequence-match assignments, not the authors' occurrence-informed and expert-screened calls, so the table does not reproduce the authors' published species lists.",
      if (exact) paste0(" This table omits the ", length(flag), " IUCN CR/EN/VU species native to the region so that site names and coordinates ship as deposited.") else " Coordinates are coarsened to 0.1 degree."),
    surveyEvidenceNote = paste0("libraries.csv is the deposit's effort table: every sequencing library of every analysed filter, including libraries in which none of the authors' included ESVs was detected; each of its rows is a survey ",
      "(asserted to be a read column of the laboratory's tables with the same depth), less the 60 12S pools. The taxa surveyed for are, per marker, the taxa the laboratory assigned from that marker in any shipped library ",
      "(__survey_taxa on occasion: 12S 101-130, 18S 201-203, COI 301-311): a pool derived from the detections, not a list the source deposited. A 0 is a library with no reads of any ESV the laboratory assigned to the taxon."),
    geographicCoverage = if (exact) "Rocky intertidal shores from Duxbury Reef (Marin County, California, USA) to San Juanico (Baja California Sur, Mexico), including Point Conception (Government Point, Cojo, Jalama Beach) and San Miguel, Santa Cruz, Santa Barbara and Anacapa Islands; sampling positions as deposited"
                         else "Rocky intertidal shores of California (USA) from Marin County south, the northern Channel Islands and Santa Barbara Island, and the Pacific coast of Baja California and Baja California Sur (Mexico); positions coarsened to 0.1 degree",
    coordinatesCoarsened = if (exact) list(value = FALSE, method = paste0("Sampling positions as deposited (samples.csv, 4 or more decimals): the IUCN CR/EN/VU species native to the region are not in this table (E7.3); ", T1, " has them with coarsened coordinates. ",
                                                                           length(NOT_FLAGGED), " species listed CR/EN/VU globally stay, the survey being outside their native range: ",
                                                                           paste(sprintf("%s (%s)", names(NOT_FLAGGED), NOT_FLAGGED), collapse = "; ")))
                           else list(value = TRUE, rule = "taxon", method = paste0("Sampling positions (4 or more decimals in samples.csv) coarsened to the 0.1 degree cell centre with coarsen_coords(), in __units: ", length(flag),
                                     " taxa are IUCN CR, EN or VU species native to the coast surveyed (", paste(sort(FLAGGED), collapse = ", "), "). Site names are replaced by sequential ids S01..S24 and sub-site and study-component names are not shipped (E7.4). ",
                                     length(NOT_FLAGGED), " further species are listed CR/EN/VU globally but the survey is outside their native range (", paste(sort(names(NOT_FLAGGED)), collapse = ", "), "), so they do not trigger coarsening and stay in the _exact sibling")),
    notes = note_fn(exact),
    components = list(if (exact) T1 else T2),
    notShipped = c(not_shipped,
      if (exact) list(`threatened species` = paste0(length(flag), " IUCN CR/EN/VU species native to the region (", paste(sort(FLAGGED), collapse = ", "), "): in ", T1, " only, whose coordinates are coarsened"))
      else list(`site, sub-site and study-component names` = paste0("place names (E7.4): cluster_id is a sequential site id S01..S24; names and positions as deposited are in ", T2))))),
    taxa = taxa, periods = periods, units = units, survey_taxa = st, script = SCRIPT)
  stage_dict_row(TT,
    description = paste0("eDNA metabarcoding (12S, 18S, COI) of 661 seawater filters from 24 rocky intertidal sites, central California to Baja California Sur and the Channel Islands, 12 sampling events 2023-2026: detections of ", nrow(taxa),
                         " taxa per sequencing library (reads as y_raw), filters within sites, PCR libraries and markers as occasions. Taxa are the sequencing laboratory's sequence-match assignments, not the authors' occurrence-informed calls.",
                         if (exact) " Without the threatened species; site names and coordinates as deposited." else " Coordinates coarsened to 0.1 degree."),
    url = "https://doi.org/10.5061/dryad.1rn8pk1bx",
    reference = "Schulte, N. O., Craine, J. M., Devitt, J., Miller, G. W., Gaines, S. D., Lafferty, K. D., & Altstatt, J. M. (2026). Cost-efficient filtration and replication strategies match or exceed detection sensitivity for marine eDNA diversity at an intertidal site under a standardized laboratory workflow. PLOS ONE, 21(9), e0350111.",
    doi_paper = "10.1371/journal.pone.0350111", doi_data = "10.5061/dryad.1rn8pk1bx", original_license = "CC0 1.0", derived_license = "CC0 1.0",
    notes = paste0("Does not reproduce the authors' published species lists: taxa are the laboratory's site-invariant assignments from raw_inputs.zip, every assigned ESV included, no plausibility or contamination screen. ",
                   if (exact) paste0("E7.3 sibling of ", T1, ".") else paste0("Coordinates coarsened (threatened species among taxa); ", T2, " has the rest at the deposited precision.")),
    source_via = "Dryad")
  stage_tag_row(TT, ds, taxon_group = "Multiple", model_family = "Community occupancy (multi-scale eDNA metabarcoding: filters within sites, PCR libraries and markers as replicates)",
    sampling_protocol = "eDNA", design = "Multi-session (sampling events; filters within sites, libraries within filters)", realm = "Marine",
    country = "USA, MEX", coordinates = if (exact) "As published" else "Coarsened (0.1 deg)",
    notes = if (exact) "Laboratory sequence-match taxa (not the authors' calls) without the threatened species; coordinates as deposited."
            else "Laboratory sequence-match taxa (not the authors' calls), all ranks, unscreened; threatened species among taxa, coordinates coarsened.")
}
