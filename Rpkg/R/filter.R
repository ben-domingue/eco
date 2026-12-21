#' Choose tables by what they are
#'
#' Joins [eco_metadata()] and [eco_tags()] and keeps the tables matching every
#' argument given. Character arguments match if the tag contains the value,
#' ignoring case (`model_family = "occupancy"` matches every occupancy family),
#' or any of several values. The result goes straight into [eco_fetch()].
#'
#' @param model_family,response_type,taxon_group,protocol,unit_kind,realm,country
#'   Character, one or more values; `protocol` is the tags column
#'   `sampling_protocol`. `response_type` is one of `detection`, `count`,
#'   `state`, `ordinal`, `multinomial_cell`, `detection_event`, `binomial_count`.
#' @param min_units,min_occasions,min_periods,min_taxa Numeric lower bounds on
#'   the computed counts.
#' @param multi_species `TRUE` keeps tables with more than one taxon, `FALSE`
#'   single-taxon tables, `NULL` (default) both.
#' @param sample_floor `TRUE` keeps only tables meeting the standard's sample
#'   floor (30 units and 2 occasions or periods); `NULL` keeps all.
#' @param temporal_structure,occasion_kind,multinomial_type,coordinates,taxon_inclusion,period_kind,state_kind
#'   Design attributes (#234; see `metadata/design_attributes.md` in the
#'   repository), one or more values, matched exactly, not by substring.
#'   `temporal_structure` is `none`, `occasions`, `periods` or
#'   `periods_and_occasions`. `occasion_kind` is one of `time`, `observer`,
#'   `method`, `spatial`, `cell`, `none`, and also matches tables whose
#'   occasions cross it with another kind (`"spatial"` matches
#'   `method+spatial`). `multinomial_type` is `removal`, `double_observer` or
#'   `dep_double_observer`. `coordinates` is `none`, `as_published`,
#'   `coarsened` or `not_declared`. `taxon_inclusion` is `recorded`, `target`
#'   or `single`. `period_kind` (what one step of `period` is) is
#'   `year_or_season`, `session`, `visit` or `other`. `state_kind` (what a
#'   `state` table's codes distinguish) is `biological_state`, `location`,
#'   `mark_status`, `encounter_type`, `identity_code` or `detection_class`, and
#'   also matches tables whose codes cross it with another kind.
#' @param has_trap,has_distance_bins,is_edna,has_obs_covariates,detection_certainty,effort_declared
#'   `TRUE` or `FALSE` to keep tables with or without the attribute, `NULL`
#'   (default) for both. `effort_declared = TRUE` keeps tables that name an
#'   effort column (`effort_column`); `FALSE` means none is declared, not that
#'   effort was unrecorded.
#' @param collection Keep tables in any of these collections (see
#'   [eco_collections()]). For tables in all of several, intersect
#'   [eco_collection()] calls.
#' @param licence The licence a table is redistributed under (the `spdx`
#'   column of [eco_biblio()]; each table keeps its source's licence). One or
#'   more SPDX ids (`"CC0-1.0"`, `"CC-BY-4.0"`, ...), or a shortcut:
#'   `"permissive"` keeps tables whose licence allows commercial use and asks
#'   at most for attribution (no NonCommercial, ShareAlike, NoDerivatives,
#'   ODbL or GPL clause); `"public-domain"` keeps CC0 and public-domain
#'   dedications only. A table with no recorded licence is never kept by a
#'   licence filter. Attribution is still owed under CC BY, and citing the
#'   deposit is asked of every use (see [eco_cite()]).
#' @return A data.frame of the matching tables with their metadata and tags
#'   columns and `licence` (SPDX id), sorted by `table`. Zero rows when nothing matches.
#' @examples
#' \donttest{
#' eco_filter(model_family = "Single-season occupancy")
#' eco_filter(response_type = "count", min_units = 100)
#' eco_filter(taxon_group = "Amphibians", multi_species = TRUE)
#' eco_filter(model_family = "occupancy", licence = "permissive")   # e.g. commercial use
#' eco_filter(unit_kind = "individual", temporal_structure = "periods_and_occasions", has_trap = TRUE)
#' eco_filter(occasion_kind = "spatial", is_edna = TRUE)
#' }
#' @export
eco_filter <- function(model_family = NULL, response_type = NULL, taxon_group = NULL, protocol = NULL,
                       unit_kind = NULL, realm = NULL, country = NULL,
                       min_units = NULL, min_occasions = NULL, min_periods = NULL, min_taxa = NULL,
                       multi_species = NULL, sample_floor = NULL, licence = NULL,
                       temporal_structure = NULL, occasion_kind = NULL, multinomial_type = NULL,
                       coordinates = NULL, taxon_inclusion = NULL, has_trap = NULL,
                       has_distance_bins = NULL, is_edna = NULL, has_obs_covariates = NULL,
                       detection_certainty = NULL, effort_declared = NULL,
                       period_kind = NULL, state_kind = NULL, collection = NULL) {
  m <- eco_metadata(); t <- eco_tags()
  t <- t[, setdiff(names(t), intersect(names(t), setdiff(names(m), "table"))), drop = FALSE]
  d <- merge(m, t, by = "table", all.x = TRUE, sort = TRUE)
  b <- eco_biblio()
  lic <- if ("spdx" %in% names(b)) as.character(b$spdx) else rep(NA_character_, nrow(b))
  d$licence <- lic[match(d$table, b$table)]
  keep <- rep(TRUE, nrow(d))
  like <- function(col, vals) {
    if (is.null(vals)) return(TRUE)
    x <- tolower(d[[col]] %||% rep(NA_character_, nrow(d)))
    Reduce(`|`, lapply(tolower(vals), function(v) !is.na(x) & grepl(v, x, fixed = TRUE)))
  }
  keep <- keep & like("model_family", model_family) & like("response_type", response_type) &
    like("taxon_group", taxon_group) & like("sampling_protocol", protocol) &
    like("unit_kind", unit_kind) & like("realm", realm) & like("country", country)
  if (!is.null(min_units)) keep <- keep & d$n_units >= min_units
  if (!is.null(min_occasions)) keep <- keep & d$n_occasions >= min_occasions
  if (!is.null(min_periods)) keep <- keep & d$n_periods >= min_periods
  if (!is.null(min_taxa)) keep <- keep & d$n_taxa >= min_taxa
  if (!is.null(multi_species)) keep <- keep & if (isTRUE(multi_species)) d$n_taxa > 1 else d$n_taxa == 1
  if (isTRUE(sample_floor)) keep <- keep & d$sample_floor == "meets"
  if (!is.null(licence)) keep <- keep & .eco_licence_ok(d$licence, licence)
  # Design attributes (#234): exact matches, read from eco_metadata(), never recomputed here.
  need <- function(col) {
    if (!col %in% names(d)) stop("eco_filter(): this eco_meta has no `", col, "` column; the design ",
                                 "attributes arrive with the eco_meta release after #234", call. = FALSE)
    as.character(d[[col]])
  }
  exact <- function(col, vals) {
    if (is.null(vals)) return(TRUE)
    x <- need(col); !is.na(x) & x %in% vals
  }
  flag <- function(col, val) {
    if (is.null(val)) return(TRUE)
    x <- toupper(need(col)) %in% c("TRUE", "T", "1")
    if (isTRUE(val)) x else !x
  }
  keep <- keep & exact("temporal_structure", temporal_structure) & exact("multinomial_type", multinomial_type) &
    exact("coordinates", coordinates) & exact("taxon_inclusion", taxon_inclusion) &
    exact("period_kind", period_kind) &
    flag("has_trap", has_trap) & flag("has_distance_bins", has_distance_bins) & flag("is_edna", is_edna) &
    flag("has_obs_covariates", has_obs_covariates) & flag("detection_certainty", detection_certainty)
  if (!is.null(occasion_kind)) {
    parts <- strsplit(need("occasion_kind"), "+", fixed = TRUE)   # a crossing matches each of its kinds
    keep <- keep & vapply(parts, function(p) any(p %in% occasion_kind), TRUE)
  }
  if (!is.null(state_kind)) {
    parts <- strsplit(need("state_kind"), "+", fixed = TRUE)   # a crossing matches each of its kinds
    keep <- keep & vapply(parts, function(p) any(p %in% state_kind), TRUE)
  }
  if (!is.null(effort_declared)) {
    e <- need("effort_column"); e <- !is.na(e) & nzchar(e)
    keep <- keep & if (isTRUE(effort_declared)) e else !e
  }
  if (!is.null(collection)) keep <- keep & d$table %in% unlist(lapply(collection, eco_collection, quiet = TRUE))
  out <- d[keep %in% TRUE, , drop = FALSE]
  rownames(out) <- NULL
  out
}

# Which SPDX ids pass a licence filter: the shortcuts "permissive" and
# "public-domain", else exact SPDX ids (case-insensitive). NA never passes.
# "permissive": public domain, CC BY (any version, no NC/SA/ND), ODC-By, the
# UK Open Government Licence.
.eco_licence_ok <- function(spdx, licence) {
  x <- toupper(trimws(as.character(spdx))); x[is.na(x)] <- ""
  pd <- x %in% c("CC0-1.0", "PDDL-1.0", "CC-PDDC")
  # an allow-list, so a licence eco has not classified is excluded, not let through
  attribution <- grepl("^CC-BY-[0-9.]+(-[A-Z]+)?$", x) & !grepl("-(NC|SA|ND)", x) |
    grepl("^ODC-BY-|^OGL-", x)
  ok <- rep(FALSE, length(x))
  for (v in licence) {
    ok <- ok | switch(tolower(v),
      "public-domain" = pd,
      "permissive" = pd | attribution,
      x == toupper(v))
  }
  ok
}
