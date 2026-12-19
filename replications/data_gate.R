# data_gate.R: the data check that runs before any model row is scored.
#
# A replication compares three versions of the same data:
#   eco      what eco_fetch() returns (the only data a fit may use)
#   deposit  the authors' deposited files, read to check eco, never to fit
#   paper    what the paper says it analysed (sample sizes, totals, design)
#
# Rules (Ben, 2026-12-19, after Perry de Valpine's comment on #218):
#   1. eco differs from the deposit                 -> STOP. An eco build error: file a `data fix`
#                                                      issue; rerun after the fix ships.
#   2. the deposit differs from the paper, materially -> STOP. The paper's analysis cannot be
#                                                      reproduced from these data: verdict "data differ".
#   3. the deposit differs from the paper, slightly  -> go on, with the difference recorded as a
#                                                      `data_subset` cause on the rows it touches.
#   Material: any difference in a design quantity (kind = "design": numbers of sites, occasions,
#   periods, sessions, traps, the occasions per period) or a difference of more than 1% in a
#   count (kind = "count": units, individuals, surveys, detections, captures). The 1% is of the
#   analysed sample: for a subgroup count (males among 205 animals) give `denom` = the sample size,
#   so a label differing for 1 animal of 205 is 0.5%, not 1 of 43 males (Arso Civil, 2026-12-19).
#
# Run it before fitting. If a data problem only shows up later (Moinet's missing nights showed only
# in the log-likelihoods), add the check and run the gate again: the rule is "stop once you know",
# not only "check first".
#
# Usage, in replicate.R:
#   source("replications/data_gate.R")
#   gate <- data_gate(here, rbind(
#     gate_check("trap nights, A3 Grid1", kind = "design", eco = 360, deposit = 432, paper = 432,
#                source = "Table 1, p. 2197"),
#     gate_check("mice", kind = "count", eco = 230, deposit = 230, paper = 231, source = "Table 1")))
#   if (gate$stop) quit(save = "no")   # gate.json and the message say why
#
# write_result() (compare.R) reads gate.json and carries it into result.json.

gate_check <- function(quantity, kind = c("count", "design"), eco, deposit = NA, paper = NA,
                       source = "", note = "", denom = NA) {
  kind <- match.arg(kind)
  data.frame(quantity = quantity, kind = kind, eco = as.numeric(eco),
             deposit = as.numeric(deposit), paper = as.numeric(paper), denom = as.numeric(denom),
             source = source, note = note, stringsAsFactors = FALSE)
}

data_gate <- function(dir, checks, count_tol = 0.01) {
  stopifnot(is.data.frame(checks), nrow(checks) > 0)
  same <- function(a, b) is.na(a) || is.na(b) || isTRUE(all.equal(a, b))
  out <- vector("character", nrow(checks))
  for (i in seq_len(nrow(checks))) {
    r <- checks[i, ]
    # rule 1: eco against the deposit
    if (!same(r$eco, r$deposit)) { out[i] <- "eco_differs"; next }
    # rules 2-3: the data (deposit, else eco) against the paper
    data_val <- if (is.na(r$deposit)) r$eco else r$deposit
    if (same(data_val, r$paper)) { out[i] <- "pass"; next }
    rel <- abs(data_val - r$paper) / (if (is.na(r$denom)) max(abs(r$paper), 1) else r$denom)
    material <- r$kind == "design" || rel > count_tol
    out[i] <- if (material) "source_differs_material" else "source_differs_minor"
  }
  checks$outcome <- out
  status <- if (any(out == "eco_differs")) "stop_eco"
            else if (any(out == "source_differs_material")) "stop_source"
            else if (any(out == "source_differs_minor")) "proceed_with_notes"
            else "pass"
  gate <- list(status = status, stop = status %in% c("stop_eco", "stop_source"),
               count_tol = count_tol, checks = checks, run_date = as.character(Sys.Date()))
  jsonlite::write_json(gate, file.path(dir, "gate.json"), auto_unbox = TRUE, pretty = TRUE,
                       digits = NA, na = "null", dataframe = "rows")
  msg <- switch(status,
    stop_eco = "STOP: eco differs from the deposit. File a `data fix` issue; rerun after the fix ships.",
    stop_source = "STOP: the deposit differs materially from what the paper analysed. Verdict: data differ.",
    proceed_with_notes = "Go on: small deposit-vs-paper differences; record them as data_subset causes.",
    pass = "Data gate passed.")
  bad <- checks[out != "pass", c("quantity", "eco", "deposit", "paper", "outcome")]
  message(msg)
  if (nrow(bad)) print(bad, row.names = FALSE)
  invisible(gate)
}
