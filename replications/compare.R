# Shared comparison for the replication series. Every replicate.R ends with
# write_result(): it joins our estimates to published.csv, gives each row a verdict
# and writes result.json in the schema of schema.json.
#
# Verdict per row (stated once, used for every paper):
#   match  ours, rounded to the digits the paper prints, equals the published value
#   near   not a match, but |ours - published| <= the published SE, or <= 1% of the
#          published value where no SE is printed
#   miss   otherwise
# overall: "match" if every row matches, "partial" if every row is match or near,
#          "miss" if any row misses.
suppressPackageStartupMessages(library(jsonlite))

printed_digits <- function(s) { s <- trimws(as.character(s)); ifelse(grepl("\\.", s), nchar(sub(".*\\.", "", s)), 0L) }

verdict_rows <- function(pub, ours) {
  pub <- read.csv(pub, colClasses = c(published = "character"), stringsAsFactors = FALSE)
  k <- paste(pub$param, pub$model, sep = "|")
  ok <- paste(ours$param, ours$model, sep = "|")
  stopifnot(!anyDuplicated(k), all(k %in% ok))
  ours <- ours[match(k, ok), ]
  dig <- printed_digits(pub$published); pv <- as.numeric(pub$published)
  se  <- suppressWarnings(as.numeric(pub$published_se))
  d   <- ours$ours - pv
  tol <- ifelse(is.na(se), 0.01 * abs(pv), se)
  v   <- ifelse(round(ours$ours, dig) == pv, "match", ifelse(abs(d) <= tol, "near", "miss"))
  data.frame(param = pub$param, model = pub$model, published = pv, published_se = se,
             ours = ours$ours, ours_se = ours$ours_se, diff = d, digits = dig,
             verdict = v, source = pub$source, stringsAsFactors = FALSE)
}

write_result <- function(dir, meta, ours, gap_causes = list()) {
  rows <- verdict_rows(file.path(dir, "published.csv"), ours)
  overall <- if (all(rows$verdict == "match")) "match" else if (all(rows$verdict != "miss")) "partial" else "miss"
  res <- c(meta, list(rows = rows, overall = overall,
                      n_rows = nrow(rows), n_match = sum(rows$verdict == "match"),
                      gap_causes = gap_causes,
                      run_date = format(Sys.Date()), r_version = R.version.string))
  write_json(res, file.path(dir, "result.json"), auto_unbox = TRUE, digits = 8, pretty = TRUE, na = "null")
  print(rows[, c("param", "model", "published", "ours", "verdict")], digits = 6)
  cat("overall:", overall, "\n")
  invisible(res)
}
