#!/usr/bin/env Rscript
# Stage 10: collections, labelled groupings of tables (#15; IRW's 10_collections.R).
#
# Reads collections/registry.csv, runs each row's rule against metadata.csv,
# tags.csv and biblio.csv, unions in any hand-picked members from
# collections/curated/<slug>.csv, and writes
#
#   metadata/collections.csv         one row per collection: the registry plus
#                                    the derived coverage, basis and n_tables
#   metadata/collection_members.csv  one row per (table, collection)
#
# Membership is long, so adding a collection is a data change: one line in
# registry.csv, optionally one file in curated/. Nothing here, in the R package
# or on the site changes. Do not add per-collection branches anywhere.
#
# Nothing is recomputed: a rule names a column the pipeline already publishes
# (the design attributes of metadata/design_attributes.md, a tag, a biblio
# field), so a collection and eco_filter() cannot give two answers. The grammar
# is in collections/README.md. Base R only, offline, so CI can rerun it.
#
#   Rscript metadata/10_collections.R          # from the repo root, after 01 to 03
root <- normalizePath(if (file.exists("standard.md")) "." else "..")
md <- file.path(root, "metadata")
coll_dir <- file.path(root, "collections")
KINDS <- c("design", "protocol", "source", "taxon")
REG_COLS <- c("collection", "label", "kind", "definition", "rule", "maintainer", "added")

fail <- function(...) stop(..., call. = FALSE)
read_chr <- function(f) {
  if (!file.exists(f)) fail("missing ", f, "; run the earlier stages first")
  read.csv(f, stringsAsFactors = FALSE, check.names = FALSE, colClasses = "character", na.strings = character())
}
src <- list(meta = read_chr(file.path(md, "metadata.csv")), tag = read_chr(file.path(md, "tags.csv")),
            biblio = read_chr(file.path(md, "biblio.csv")))
tables <- sort(src$meta$table)
for (s in c("tag", "biblio")) if (!setequal(src[[s]]$table, tables)) fail(s, " and metadata.csv list different tables")
# A table that must not ship (tags status `do_not_publish`) joins no collection:
# a collection lists tables a user can fetch.
held <- src$tag$table[grepl("do_not_publish", src$tag$status)]
for (s in names(src)) src[[s]] <- src[[s]][!src[[s]]$table %in% held, , drop = FALSE]
tables <- setdiff(tables, held)
var_list <- setNames(strsplit(src$meta$variables, "|", fixed = TRUE), src$meta$table)

reg <- read_chr(file.path(coll_dir, "registry.csv"))
if (length(setdiff(REG_COLS, names(reg)))) fail("registry.csv is missing column(s): ", paste(setdiff(REG_COLS, names(reg)), collapse = ", "))
if (length(setdiff(names(reg), REG_COLS))) fail("registry.csv has derived or unknown column(s): ", paste(setdiff(names(reg), REG_COLS), collapse = ", "),
                                                 " (coverage, basis and n_tables are computed here, never authored)")
if (anyDuplicated(reg$collection)) fail("duplicate collection slug: ", paste(unique(reg$collection[duplicated(reg$collection)]), collapse = ", "))
if (any(bad <- !grepl("^[a-z][a-z0-9_]*$", reg$collection))) fail("collection slugs are lower-case snake_case: ", paste(reg$collection[bad], collapse = ", "))
if (any(bad <- !reg$kind %in% KINDS)) fail("unknown kind: ", paste(unique(reg$kind[bad]), collapse = ", "), "; one of ", paste(KINDS, collapse = ", "))
if (any(bad <- !nzchar(reg$label) | !nzchar(reg$definition))) fail("label and definition are required: ", paste(reg$collection[bad], collapse = ", "))

# A tag value is compared with case and separators folded, so `Camera trap` and
# `camera_trap` are one protocol.
fold <- function(x) gsub("[^a-z0-9]+", "_", tolower(trimws(x)))
truthy <- function(x) toupper(x) %in% c("TRUE", "T", "1")

# One clause -> the tables it keeps. `where` is the rule, for the error message.
eval_clause <- function(cl, where) {
  bad <- function(...) fail(where, ": ", ..., " in clause `", cl, "`")
  m <- regmatches(cl, regexec("^(meta|tag|biblio|var|var_prefix):([A-Za-z0-9_]+)(>=|=|~)?(.*)$", cl))[[1]]
  if (!length(m)) bad("cannot parse")
  type <- m[2]; col <- m[3]; op <- m[4]; arg <- m[5]
  if (type %in% c("var", "var_prefix")) {
    if (nzchar(op)) bad("var: and var_prefix: take a name only")
    hit <- vapply(var_list, function(v) if (type == "var") col %in% v else any(startsWith(v, col)), TRUE)
    return(names(var_list)[hit])
  }
  d <- src[[type]]
  if (!col %in% names(d)) bad("no column `", col, "` in ", type)
  x <- d[[col]]
  if (type == "biblio" && op != "~") bad("biblio: takes a regular expression (~)")
  if (type == "tag" && op != "=") bad("tag: takes = and a value")
  if (op != "" && !nzchar(arg)) bad("nothing after ", op)
  keep <- switch(paste0(type, op),
    "meta" = {
      if (!all(toupper(x) %in% c("TRUE", "FALSE"))) bad("`", col, "` is not a TRUE/FALSE column; give a value")
      truthy(x)
    },
    "meta=" = if (arg == "*") nzchar(x) else {
      want <- strsplit(arg, "|", fixed = TRUE)[[1]]
      # a crossing (`method+spatial`) matches each of its kinds, as in eco_filter()
      vapply(strsplit(x, "+", fixed = TRUE), function(p) any(p %in% want), TRUE)
    },
    "meta>=" = {
      n <- suppressWarnings(as.numeric(arg)); v <- suppressWarnings(as.numeric(x))
      if (is.na(n)) bad("`", arg, "` is not a number")
      if (any(is.na(v) & nzchar(x))) bad("`", col, "` is not numeric")
      !is.na(v) & v >= n
    },
    "tag=" = fold(x) %in% fold(strsplit(arg, "|", fixed = TRUE)[[1]]),
    "biblio~" = grepl(arg, x, perl = TRUE),
    bad("`", op, "` is not allowed after ", type, ":"))
  d$table[keep]
}
eval_rule <- function(rule, slug) {
  if (rule == "curated") return(character())
  clauses <- trimws(strsplit(rule, "&", fixed = TRUE)[[1]])
  Reduce(intersect, lapply(clauses, eval_clause, where = slug))
}
read_curated <- function(slug) {
  f <- file.path(coll_dir, "curated", paste0(slug, ".csv"))
  if (!file.exists(f)) return(NULL)
  cur <- read_chr(f)
  if (!"table" %in% names(cur)) fail(f, ": needs a `table` column")
  if (!"basis" %in% names(cur)) cur$basis <- "curated"
  cur$basis[!nzchar(cur$basis)] <- "curated"
  if (anyDuplicated(cur$table)) fail(f, ": lists a table twice: ", paste(unique(cur$table[duplicated(cur$table)]), collapse = ", "))
  # A withdrawn table has to leave every curated file in the same PR.
  if (length(gone <- setdiff(cur$table, tables))) fail(f, ": no such table in metadata.csv: ", paste(gone, collapse = ", "))
  cur[, c("table", "basis")]   # `note` is for the reviewer and is not published
}

members <- vector("list", nrow(reg))
reg$coverage <- reg$basis <- ""; reg$n_tables <- 0L
for (i in seq_len(nrow(reg))) {
  slug <- reg$collection[i]; rule <- reg$rule[i]
  derived <- sort(eval_rule(rule, slug))
  cur <- read_curated(slug)
  if (rule == "curated" && is.null(cur)) fail(slug, ": rule is `curated` but collections/curated/", slug, ".csv does not exist")
  cur <- cur[!cur$table %in% derived, , drop = FALSE]   # the rule wins; no double rows
  n_cur <- if (is.null(cur)) 0L else nrow(cur)
  if (!length(derived) && !n_cur) fail(slug, ": no members. An empty collection is not published.")
  members[[i]] <- data.frame(table = c(derived, cur$table), collection = slug,
                             basis = c(rep(paste0("rule:", rule), length(derived)), cur$basis), stringsAsFactors = FALSE)
  # all-tables: the rule read columns every table has (tools/check_coverage.py
  # guarantees the metadata, tags and biblio rows), so it saw the whole corpus.
  reg$coverage[i] <- if (rule == "curated") "curated-only" else "all-tables"
  reg$basis[i] <- if (length(derived) && n_cur) "rule+curated" else if (n_cur) "curated" else "rule"
  reg$n_tables[i] <- length(derived) + n_cur
}
mem <- do.call(rbind, members)
mem <- mem[order(mem$collection, mem$table), ]; rownames(mem) <- NULL   # deterministic: a rerun diffs empty
reg <- reg[, c("collection", "label", "kind", "definition", "rule", "coverage", "basis", "n_tables", "maintainer", "added")]

write.csv(reg, file.path(md, "collections.csv"), row.names = FALSE)
write.csv(mem, file.path(md, "collection_members.csv"), row.names = FALSE)
per <- table(mem$table)
cat(sprintf("10_collections.R: %d collections, %d memberships; %d of %d tables in at least one, %d in none\n",
            nrow(reg), nrow(mem), length(per), length(tables), length(tables) - length(per)))
cat(sprintf("  %-26s %-9s %4d\n", reg$collection, reg$kind, reg$n_tables), sep = "")
