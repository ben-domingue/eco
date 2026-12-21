# Collections (#15): labelled groupings of tables, built by the repository's
# metadata/10_collections.R from collections/registry.csv and shipped in
# eco_meta as `collections` (one row per collection) and `collection_members`
# (one row per table and collection). Membership is long, so a new collection
# is new rows there and nothing changes here.

.eco_collections_table <- function(name) {
  tryCatch(
    if (name == "collection_members") .eco_meta_table(name) else {
      key <- paste0("meta:", name)
      if (is.null(.eco_env[[key]]))
        .eco_env[[key]] <- .eco_read_csv(.eco_table_file(.eco_meta, name, .eco_resolved_tag(.eco_meta)))
      .eco_env[[key]]
    },
    error = function(e) stop("this eco_meta version has no `", name, "` table; collections arrive with the ",
                             "eco_meta release after #15 (", conditionMessage(e), ")", call. = FALSE))
}

#' Collections: labelled groupings of tables
#'
#' A collection answers "give me all the tables of this kind": camera-trap
#' tables, repeat detection surveys of sites, capture histories with trap
#' locations, the datasets that ship with R packages. A table belongs to as many
#' collections as apply.
#'
#' `eco_collections()` lists them. `eco_collection()` returns the table names in
#' one, ready for [eco_fetch()]. `eco_collection_members()` is the long table
#' behind both.
#'
#' Each collection has a `rule`, run against [eco_metadata()], [eco_tags()] and
#' [eco_biblio()] when the corpus is built, so a collection never disagrees with
#' [eco_filter()] on the same columns. `coverage` is `all-tables` when the rule
#' read columns every table has, and `curated-only` when a person chose the
#' members.
#'
#' @param kind Keep collections of these kinds: `"design"` (the structure of
#'   the data), `"protocol"` (the field method), `"source"` (where the data
#'   came from).
#' @return `eco_collections()`: a data.frame, one row per collection:
#'   `collection`, `label`, `kind`, `definition`, `rule`, `coverage`, `basis`,
#'   `n_tables` (counted over the eco version being read), `maintainer`, `added`.
#' @examples
#' \donttest{
#' eco_collections()
#' eco_collection("camera_trap")
#' intersect(eco_collection("camera_trap"), eco_collection("multi_species"))
#' eco_filter(collection = "spatial_capture", taxon_group = "Mammals")
#' }
#' @export
eco_collections <- function(kind = NULL) {
  reg <- .eco_collections_table("collections")
  n <- table(eco_collection_members()$collection)
  reg$n_tables <- as.integer(n[match(reg$collection, names(n))])
  reg$n_tables[is.na(reg$n_tables)] <- 0L
  if (!is.null(kind)) {
    if (length(bad <- setdiff(kind, reg$kind))) stop("no collection of kind ", paste(dQuote(bad, FALSE), collapse = ", "),
                                                     "; kinds: ", paste(unique(reg$kind), collapse = ", "), call. = FALSE)
    reg <- reg[reg$kind %in% kind, , drop = FALSE]
  }
  rownames(reg) <- NULL
  reg
}

#' @rdname eco_collections
#' @param name One collection name, e.g. `"camera_trap"`.
#' @param quiet Do not print the collection's definition.
#' @return `eco_collection()`: a sorted character vector of table names.
#' @export
eco_collection <- function(name, quiet = FALSE) {
  if (missing(name) || !is.character(name) || length(name) != 1L || is.na(name))
    stop("`name` is one collection name; see eco_collections()", call. = FALSE)
  reg <- .eco_collections_table("collections")
  if (!name %in% reg$collection) {
    near <- reg$collection[agrepl(name, reg$collection, max.distance = 0.34, ignore.case = TRUE)]
    stop("no collection named ", dQuote(name, FALSE), ". ",
         if (length(near)) paste0("Did you mean ", paste(dQuote(near, FALSE), collapse = ", "), "?")
         else "See eco_collections().", call. = FALSE)
  }
  m <- eco_collection_members()
  out <- sort(unique(m$table[m$collection == name]))
  if (!quiet) message(name, ": ", reg$definition[reg$collection == name], " (", length(out), " tables)")
  out
}

#' @rdname eco_collections
#' @param tables,collection Keep the memberships of these tables, or of these
#'   collections.
#' @return `eco_collection_members()`: a data.frame `table`, `collection`,
#'   `basis` (`rule:` and the rule that placed the table, or how a hand-picked
#'   member was chosen), for the tables in the eco version being read.
#' @export
eco_collection_members <- function(tables = NULL, collection = NULL) {
  m <- .eco_collections_table("collection_members")
  if (!is.null(tables)) m <- m[m$table %in% tables, , drop = FALSE]
  if (!is.null(collection)) m <- m[m$collection %in% collection, , drop = FALSE]
  m <- m[order(m$collection, m$table), , drop = FALSE]
  rownames(m) <- NULL
  m
}
