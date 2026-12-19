.eco_table_names <- function(x) {
  if (is.data.frame(x)) {
    if (!"table" %in% names(x)) stop("a data.frame passed to eco_fetch() needs a `table` column (eco_filter() gives one)", call. = FALSE)
    x <- x$table
  }
  x <- as.character(x)
  if (!length(x)) stop("no tables to fetch", call. = FALSE)
  unique(x)
}

# The shard holding `table`, or an error that says where to look.
.eco_locate <- function(table) {
  shard <- .eco_shard_of(table)
  if (is.null(shard)) stop("no table `", table, "` in this eco version; eco_list_tables() shows what it holds", call. = FALSE)
  shard
}

.eco_fetch_one <- function(table) {
  shard <- .eco_locate(table)
  tag <- .eco_resolved_tag(shard)
  d <- .eco_read_csv(.eco_table_file(shard, table, tag))
  attr(d, "eco_table") <- table
  attr(d, "eco_redivis_version") <- tag
  attr(d, "eco_redivis_dataset") <- shard$name
  d
}

#' Download tables
#'
#' Reads a core table from the eco version in force (see [eco_version()]) over
#' Redivis' public CSV endpoint. Nothing to log in to. Downloads are cached on
#' disk (see [eco_cache_dir()]).
#'
#' @section Large tables:
#' Redivis serves at most 100 MB to a request without a login, and a few eco
#' tables are bigger (`needs_login` in [eco_list_tables()]). Those are read with
#' the \pkg{redivis} client instead, which needs \pkg{redivis} and \pkg{arrow}
#' installed and a free Redivis account: run `redivis::redivis$authenticate()`
#' once, or set `REDIVIS_API_TOKEN`. The download counts against the account's
#' export quota and is cached like any other. Without a login `eco_fetch()`
#' stops and says what to do; it never opens a browser itself.
#'
#' @param x A table name, a character vector of names, or the data.frame
#'   returned by [eco_filter()] or [eco_list_tables()].
#' @return For one table, a data.frame in the eco format (`unit`, `taxon`,
#'   `y`, ...; see the package help) with attributes `eco_table`,
#'   `eco_redivis_dataset` (the core shard it came from) and
#'   `eco_redivis_version`. For several, a named list of them.
#' @examples
#' \donttest{
#' d <- eco_fetch("schank_2015_tapir_occ")
#' head(d)
#' both <- eco_fetch(eco_filter(taxon_group = "Mammals"))
#' }
#' @section Citing:
#' The first fetch in a session prints a one-line reminder to cite the original
#' deposits with [eco_cite()]; `options(eco.cite_reminder = FALSE)` silences it.
#'
#' @seealso [eco_taxa()] for the side tables, [eco_to_unmarked()] to reshape,
#'   [eco_cite()] to cite the sources.
#' @export
eco_fetch <- function(x) {
  tables <- .eco_table_names(x)
  out <- if (length(tables) == 1) .eco_fetch_one(tables) else stats::setNames(lapply(tables, .eco_fetch_one), tables)
  .eco_cite_reminder()
  out
}

.eco_side <- function(table, suffix) {
  table <- .eco_table_names(table)
  if (length(table) != 1) stop("one table at a time", call. = FALSE)
  table <- sub("__(taxa|periods|units|traps|survey_taxa)$", "", table)
  name <- paste0(table, suffix)
  shard <- .eco_shard_of(name)
  if (is.null(shard)) {
    .eco_locate(table)          # errors when the core table is not there either
    return(NULL)
  }
  .eco_sort_side(.eco_read_csv(.eco_table_file(shard, name, .eco_resolved_tag(shard))), suffix)
}

# Redivis returns rows in no fixed order: sort each side table by its key
# (.eco_side_keys, config.R), stably (#229).
.eco_sort_side <- function(d, suffix) {
  key <- unname(.eco_side_keys[suffix])
  if (is.na(key) || !key %in% names(d) || nrow(d) < 2) return(d)
  d <- d[order(d[[key]], method = "radix"), , drop = FALSE]
  rownames(d) <- NULL
  d
}

#' Side tables
#'
#' Every core table has a `__taxa` table (taxon code to scientific name, GBIF
#' key, rank, and any `taxon_` traits). Tables with primary periods have
#' `__periods` (period index to calendar); tables whose sampling frame has
#' units that were never surveyed have `__units`; spatial capture-recapture
#' tables have `__traps`.
#'
#' @param table A table name (or the core table's data.frame from [eco_fetch()],
#'   whose `eco_table` attribute names it).
#' @return A data.frame sorted by its key (`taxon`, `period`, `unit` or
#'   `trap`), or `NULL` when the table has no such side table.
#' @examples
#' \donttest{
#' eco_taxa("schank_2015_tapir_occ")
#' eco_periods("frimpong_2017_newriver_dynocc")
#' }
#' @export
eco_taxa <- function(table) .eco_side(.eco_name_of(table), "__taxa")
#' @rdname eco_taxa
#' @export
eco_periods <- function(table) .eco_side(.eco_name_of(table), "__periods")
#' @rdname eco_taxa
#' @export
eco_units <- function(table) .eco_side(.eco_name_of(table), "__units")
#' @rdname eco_taxa
#' @export
eco_traps <- function(table) .eco_side(.eco_name_of(table), "__traps")

.eco_name_of <- function(x) {
  if (is.data.frame(x) && !is.null(attr(x, "eco_table"))) return(attr(x, "eco_table"))
  x
}

# One line for eco_info() when a table is over the anonymous cap, else "".
.eco_login_note <- function(table) {
  l <- tryCatch(.eco_core_listing(), error = function(e) NULL)
  b <- if (is.null(l)) NA else l$bytes[l$name == table][1]
  if (isTRUE(b > .eco_anon_cap)) paste0("\n  size:     ", .eco_mb(b), " on Redivis; needs a Redivis login (see ?eco_fetch)") else ""
}

#' Describe a table, or the corpus
#'
#' With a table name, prints its title, dimensions, model family, response
#' type, licence and citation. Without one, prints the corpus totals: tables,
#' the deposits they come from (see [eco_list_deposits()]), rows and units.
#'
#' @param table A table name, or `NULL`.
#' @return Invisibly, the merged metadata row (or the totals as a list).
#' @examples
#' \donttest{
#' eco_info()
#' eco_info("schank_2015_tapir_occ")
#' }
#' @export
eco_info <- function(table = NULL) {
  m <- eco_metadata()
  if (is.null(table)) {
    v <- suppressMessages(eco_version())
    cores <- .eco_core_tags(); cores <- cores[!is.na(cores)]
    n_dep <- length(unique(.eco_deposit_id(eco_biblio())))
    out <- c(list(n_tables = nrow(m), n_deposits = n_dep, n_rows = sum(m$n_rows), n_units = sum(m$n_units),
                  families = length(unique(eco_tags()$model_family))),
             as.list(cores), list(eco_meta = v$eco_meta))
    message(sprintf("eco: %d tables from %d deposits, %s rows, %s units, %d model families\n",
                    out$n_tables, out$n_deposits, format(out$n_rows, big.mark = ","), format(out$n_units, big.mark = ","), out$families),
            sprintf("Redivis %s, eco_meta %s%s\n", paste(names(cores), cores, collapse = ", "), out$eco_meta,
                    if (is.na(v$eco_version)) "" else sprintf(" (eco version %d)", v$eco_version)),
            "standard: ", .eco_site, "standard.html\ndata: ",
            paste0("https://redivis.com/datasets/", vapply(.eco_cores_in_force(), `[[`, "", "ref"), collapse = ", "))
    return(invisible(out))
  }
  table <- .eco_name_of(table)
  row <- m[m$table == table, , drop = FALSE]
  if (nrow(row) == 0) stop("no table `", table, "` in this eco version; see eco_list_tables()", call. = FALSE)
  b <- eco_biblio(); b <- b[b$table == table, , drop = FALSE]
  t <- eco_tags(); t <- t[t$table == table, , drop = FALSE]
  g <- function(d, col) if (nrow(d) && col %in% names(d) && !is.na(d[[col]][1]) && nzchar(d[[col]][1])) d[[col]][1] else "-"
  message(table, "\n  ", g(b, "title"),
          sprintf("\n  %s units x %s taxa x %s periods x %s occasions; %s rows; y in 0..%s",
                  row$n_units, row$n_taxa, row$n_periods, row$n_occasions, format(row$n_rows, big.mark = ","), row$max_y),
          "\n  family:   ", g(t, "model_family"), "\n  response: ", row$response_type, " (unit = ", row$unit_kind, ")",
          "\n  protocol: ", g(t, "sampling_protocol"), "; taxa: ", g(t, "taxon_group"), "; ", g(t, "country"),
          "\n  floor:    ", row$sample_floor, "; surveys rest on: ", row$survey_evidence,
          if (isTRUE(as.logical(row$coordinates_coarsened))) "\n  coordinates coarsened (sensitive taxon)" else "",
          .eco_login_note(table),
          "\n  licence:  ", g(b, "spdx"), " (source shows: ", g(b, "original_license"), ")",
          "\n  cite:     ", g(b, "citation"),
          "\n  columns:  ", gsub("|", ", ", row$variables, fixed = TRUE),
          "\n  script:   https://github.com/ben-domingue/eco/blob/main/", row$script)
  invisible(merge(merge(row, b, by = "table", all.x = TRUE), t, by = "table", all.x = TRUE))
}
