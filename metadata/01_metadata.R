#!/usr/bin/env Rscript
# Stage 01: metadata.csv, one row per table, from tracked files alone.
#
# Everything here comes from each table's __dataset.json (the `summary` and
# `columns` and `sideTables` that write_table() records from the data at build
# time), the only part of a table tracked in git. No table CSV is read: tables
# live on Redivis, and the metadata must not depend on which of them happen to
# be on this machine (#66, #88). Nothing is typed by hand,
# and a rebuilt table rewrites its own summary, so it cannot disagree with its row. Human-entered attributes live in tags (03); origin and
# licence in biblio (02). This is the eco analogue of irw/src/metadata/01_metadata.R
# without the Redivis round trip: the corpus is small enough to recompute whole.
#
#   Rscript metadata/01_metadata.R          # from the repo root; writes metadata/metadata.csv
#
# Columns: table, n_rows, n_units, n_taxa, n_periods, n_occasions, n_traps,
# n_surveys, density (rows / (n_surveys x n_taxa); 1 means every survey carries
# every taxon), prop_zero, naive_occupancy (share of units with any y > 0),
# mean_detection (share of rows with y > 0), max_y, response_type, unit_kind,
# survey_evidence, sample_floor, has_effort, has_coordinates (an alias: TRUE iff coordinates != "none"), coordinates_coarsened,
# variables (pipe-joined column list), standard_version, build_date, script; from v1.1-draft also
# closure, occasion_kind, taxon_inclusion, and components (the other core tables whose __dataset.json
# names the same sourceURL, i.e. built from the same deposit; E10), pipe-joined; and partition_of and
# partition_by (E4 partitions ruling, #72): the deposit-level name and the unit_ column of a regional
# table of a deposit split for size, empty otherwise; the R package's eco_stack() reads them.
# Design attributes (#234, contract and examples in metadata/design_attributes.md): temporal_structure,
# multinomial_type, has_distance_bins, has_trap, is_edna, multi_species, effort_column, coordinates,
# has_obs_covariates, detection_certainty, period_kind, state_kind (#234 PR B; a stateKind crossing joined by +). Each is a pure function of __dataset.json, named for the
# data and never for a model; tools/check_design_attributes.py recomputes them in CI.
# n_units_multi_period (#234 PR C): summary.n_units_multi_period, the units with a row in two or more
# periods, out of n_units; empty exactly when there is no period column. A count, not a flag.
suppressPackageStartupMessages({ library(data.table); library(jsonlite) })
options(scipen = 999)
root <- normalizePath(if (file.exists("standard.md")) "." else "..")
out_dir <- file.path(root, "output")
`%||%` <- function(a, b) if (is.null(a)) b else a

source(file.path(root, "metadata", "tables.R"))

# Design attributes (#234). metadata/design_attributes.md is the contract; change both together,
# and tools/check_design_attributes.py, which recomputes them. "Not declared" is never written as FALSE.
# A bare x or y needs its level prefix: the core column `y` is the response.
COORD_RX <- paste0("^(unit_|obs_|period_)?((cell_)?(decimal)?(lat|latitude|lon|long|longitude)|",
                   "(utm[0-9]*_|ces_|rt90_)(x|y)|(utm[0-9]*_|ces_|rt90_)?(easting|northing)(_m)?)$|",
                   "^(unit_|obs_|period_)[xy](_m|_km|_unspecified_crs)?$")
# In __traps a bare x or y is the trap position (secr convention): there is no response column to confuse.
TRAP_COORD_RX <- "^[xy](_m|_km)?$"
EDNA_CODES <- c("eDNA")
design_attributes <- function(ds, vars, unit_cols, trap_cols, s) {
  has_p <- "period" %in% vars; has_o <- "occasion" %in% vars
  coord_cols <- c(grep(COORD_RX, c(vars, unit_cols, trap_cols), ignore.case = TRUE, value = TRUE),
                  grep(TRAP_COORD_RX, trap_cols, ignore.case = TRUE, value = TRUE))
  cc <- ds$coordinatesCoarsened
  coordinates <- if (!length(coord_cols)) "none" else if (is.null(cc$value)) "not_declared" else
    if (isTRUE(cc$value)) "coarsened" else "as_published"
  exempt <- c(ds$effortColumn, "obs_trials", ds$subsampleColumn, "obs_date_doy")   # obs_date_doy stands in for `date` (E8)
  list(
    temporal_structure = if (has_p && has_o) "periods_and_occasions" else if (has_p) "periods" else
      if (has_o) "occasions" else "none",
    multinomial_type = ds$multinomialType %||% "",
    has_distance_bins = !is.null(ds$distanceBreaks),
    has_trap = "trap" %in% vars,
    is_edna = isTRUE(ds$samplingProtocolCode %in% EDNA_CODES),
    multi_species = s$n_taxa > 1,
    effort_column = ds$effortColumn %||% "",
    coordinates = coordinates,
    has_obs_covariates = any(startsWith(setdiff(vars, exempt), "obs_")),
    detection_certainty = !is.null(ds$detectionCertainty),
    period_kind = ds$periodKind %||% "",                         # empty exactly when there is no period column (E8)
    state_kind = paste(unlist(ds$stateKind), collapse = "+"))     # empty exactly when responseType is not state (E2)
}
tables <- eco_tables(out_dir)   # by __dataset.json, so a gitignored core does not drop its table (#66)
rows <- lapply(tables, function(t) {
  ds <- fromJSON(file.path(out_dir, paste0(t, "__dataset.json")), simplifyVector = FALSE)
  s <- ds$summary
  need <- c("n_rows", "n_units", "n_taxa", "n_periods", "n_occasions", "n_traps", "n_surveys",
            "n_zero", "n_positive", "n_units_detected", "max_y")
  miss <- setdiff(need, names(s))
  if (length(miss)) stop(t, ": __dataset.json summary lacks ", paste(miss, collapse = ", "),
                         "; rebuild the table (Rscript data/<table>.R) so write_table() records them", call. = FALSE)
  vars <- unlist(ds$columns)
  # units with a row in two or more periods (#234 PR C): recorded exactly when there is a period column
  if (("period" %in% vars) != !is.null(s$n_units_multi_period))
    stop(t, ": summary.n_units_multi_period must be present exactly when the table has a period column",
         "; rebuild the table (Rscript data/<table>.R)", call. = FALSE)
  if (is.null(ds$sideTables)) stop(t, ": __dataset.json has no sideTables; rebuild the table (Rscript data/<table>.R)", call. = FALSE)
  cols <- c(vars, unlist(ds$sideTables$units$columns))   # the __units header, as write_table() recorded it (#88)
  da <- design_attributes(ds, vars, unlist(ds$sideTables$units$columns), unlist(ds$sideTables$traps$columns), s)
  data.table(
    table = t, n_rows = s$n_rows, n_units = s$n_units, n_taxa = s$n_taxa,
    n_periods = s$n_periods, n_units_multi_period = s$n_units_multi_period %||% NA_integer_, n_occasions = s$n_occasions, n_traps = s$n_traps,
    n_surveys = s$n_surveys,
    density = round(s$n_rows / (s$n_surveys * s$n_taxa), 4),
    prop_zero = round(s$n_zero / s$n_rows, 4),
    naive_occupancy = round(s$n_units_detected / s$n_units, 4),
    mean_detection = round(s$n_positive / s$n_rows, 4),
    max_y = s$max_y,
    response_type = ds$responseType %||% "", unit_kind = ds$unitKind %||% "",
    survey_evidence = ds$surveyEvidence %||% "", sample_floor = ds$sampleFloor %||% "",
    has_effort = !is.null(ds$effortColumn) || any(grepl("^obs_(effort|.*nights|.*days|duration|.*_min)$", vars)),
    has_coordinates = da$coordinates != "none",   # kept as an alias of `coordinates` for eco_meta readers (#234)
    coordinates_coarsened = isTRUE(ds$coordinatesCoarsened$value),   # {value, method} object, or null
    variables = paste(vars, collapse = "|"),
    closure = ds$closure %||% "", occasion_kind = paste(unlist(ds$occasionKind), collapse = "+"),
    taxon_inclusion = ds$taxonInclusion %||% "",
    temporal_structure = da$temporal_structure, multinomial_type = da$multinomial_type,
    has_distance_bins = da$has_distance_bins, has_trap = da$has_trap, is_edna = da$is_edna,
    multi_species = da$multi_species, effort_column = da$effort_column, coordinates = da$coordinates,
    has_obs_covariates = da$has_obs_covariates, detection_certainty = da$detection_certainty,
    period_kind = da$period_kind, state_kind = da$state_kind,
    source_url = ds$sourceURL %||% "",
    partition_of = ds$partitionOf %||% "", partition_by = ds$partitionBy %||% "",
    standard_version = ds$standardVersion %||% "", build_date = ds$buildDate %||% "", script = ds$script %||% "")
})
meta <- rbindlist(rows)
# components (E10): siblings from the same deposit, by sourceURL
meta[, components := vapply(seq_len(.N), function(i)
  paste(setdiff(table[source_url == source_url[i] & source_url[i] != ""], table[i]), collapse = "|"), "")]
meta[, source_url := NULL]
setcolorder(meta, c(setdiff(names(meta), c("partition_of", "partition_by")), "partition_of", "partition_by"))
fwrite(meta, file.path(root, "metadata", "metadata.csv"))
cat(sprintf("01_metadata.R: %d tables -> metadata/metadata.csv\n", nrow(meta)))
