#!/usr/bin/env Rscript
# Replication: Blount, Green, Chynoweth, Coban, Kusak & Sekercioglu (2025), PLOS ONE 20(5), e0320768,
# wolf and bear camera-trap counts in northeastern Turkiye, from the eco table.
# Scope: every model in the paper (multi-species N-mixture and occupancy) is Bayesian (JAGS via
# jagsUI, MCMC, community hyperpriors; "Model fit and assessment"). The pilot is maximum likelihood
# only, so no model is refit; all model output is listed in excluded.csv. What is scored here is
# every printed raw summary of the data that the eco table supports ("Camera trap assays" and
# "Survey efforts").
# Targets (published.csv): Methods, Camera trap assays (deployment length, inter-site distance,
# years); Results, Survey efforts (sites, deployments, survey days, detections, deployments per site).
# Run from the repo root: Rscript replications/blount_2025_neturkiye_carniv_count/replicate.R
suppressPackageStartupMessages({library(eco); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "blount_2025_neturkiye_carniv_count"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 7080, setequal(d$taxon, c("CANLUP", "URSARC")))
u <- sort(unique(d$unit)); site <- d[!duplicated(d$unit), ]; site <- site[match(u, site$unit), ]
wks <- as.numeric(tapply(d$occasion, d$unit, max)[u])
nwk <- as.numeric(tapply(d$occasion, d$unit, function(x) length(unique(x)))[u])
stopifnot(identical(wks, nwk))                                   # surveyed weeks are 1..k in every deployment

# ---- Data check: the eco table against the deposited unmarked inputs (Zenodo 10.5281/zenodo.14618279),
# read as data only, in the build script's row order. Nothing from them enters a scored row. ----
raw <- Filter(dir.exists, c(".cache/raw/blount_2025_neturkiye_carniv_count",
                            "/home/ben/Dropbox/projects/eco/.cache/raw/blount_2025_neturkiye_carniv_count"))[1]
align_note <- NULL
if (!is.na(raw)) {
  suppressMessages(library(readxl))
  rd <- function(x) suppressWarnings(matrix(as.numeric(as.matrix(read_excel(file.path(raw, x)))), 229))
  W <- rd("Wolf.Count(7-Day).xlsx"); B <- rd("Bear.Count(7-Day).xlsx")
  cv <- as.data.frame(suppressMessages(read_excel(file.path(raw, "Final_covs-Trimmed.xlsx"), "Sheet 1")))
  for (tx in c("CANLUP", "URSARC")) { M <- if (tx == "CANLUP") W else B; s <- d[d$taxon == tx, ]
    i <- match(s$unit, cv$deployment_id); stopifnot(!anyNA(i), all(M[cbind(i, s$occasion)] == s$y)) }
  stopifnot(sum(!is.na(W)) == nrow(d) / 2, setequal(u, cv$deployment_id[rowSums(!is.na(W)) > 0]),
            all(abs(site$unit_dist_urban_m - cv$dist_from_ua[match(u, cv$deployment_id)]) < 1e-6))
  message("eco table = the deposited Wolf/Bear count matrices cell by cell (row i of the matrices = row i of the covariate sheet, as the build assumes)")
  # Alignment probe (reported, not asserted): the covariate sheet's deployment_id carries the deployment's
  # start and end dates, and the sheet is sorted by that span; the matrices are not.
  m <- regmatches(cv$deployment_id, regexec("_([0-9]{1,2}\\.[0-9]{2}\\.[0-9]{4})-([0-9]{1,2}\\.[0-9]{2}\\.[0-9]{4})$", cv$deployment_id))
  span <- sapply(m, function(z) if (length(z)) as.numeric(as.Date(z[3], "%d.%m.%Y") - as.Date(z[2], "%d.%m.%Y")) + 1 else NA)
  wk_raw <- rowSums(!is.na(W)); ok <- !is.na(span) & span > 0 & wk_raw > 0
  align_note <- list(n = sum(ok), spearman_span_weeks = cor(span[ok], wk_raw[ok], method = "spearman"),
                     spearman_row_span = cor(seq_len(229)[!is.na(span)], span[!is.na(span)], method = "spearman"),
                     exact_ceiling = sum(ceiling(span[ok] / 7) == wk_raw[ok]),
                     row_104_weeks_span = span[which(wk_raw == 104)], row_max_span_weeks = wk_raw[which.max(span)],
                     max_span = max(span, na.rm = TRUE), empty_rows_spans = span[wk_raw == 0])
  print(align_note)
} else message("deposit not cached: data check skipped")

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# Sites: the paper merges camera locations within 15 m. From eco coordinates: single-linkage clusters at 15 m.
hav <- function(lo, la) { r <- pi / 180; n <- length(lo); D <- matrix(0, n, n)
  for (i in seq_len(n)) { dl <- (la - la[i]) * r; dg <- (lo - lo[i]) * r
    a <- sin(dl / 2)^2 + cos(la[i] * r) * cos(la * r) * sin(dg / 2)^2; D[i, ] <- 2 * 6371008.8 * asin(pmin(1, sqrt(a))) }
  D }
Du <- hav(site$unit_decimalLongitude, site$unit_decimalLatitude)
grp <- cutree(hclust(as.dist(Du), "single"), h = 15)
nsite <- length(unique(grp)); per <- table(table(grp))
sxy <- aggregate(cbind(lo = site$unit_decimalLongitude, la = site$unit_decimalLatitude), list(g = grp), mean)
Ds <- hav(sxy$lo, sxy$la); diag(Ds) <- NA; nn <- apply(Ds, 1, min, na.rm = TRUE)

add("n_sites", "raw", nsite); add("n_deployments", "raw", length(u))
for (k in 1:4) add(paste0("sites_sampled_", k), "raw", if (as.character(k) %in% names(per)) per[[as.character(k)]] else 0)
add("survey_days", "raw", 7 * sum(wks))
add("detections", "Bear", sum(d$y[d$taxon == "URSARC"])); add("detections", "Wolf", sum(d$y[d$taxon == "CANLUP"]))
add("deployment_days_mean", "raw", 7 * mean(wks)); add("deployment_days_min", "raw", 7 * min(wks)); add("deployment_days_max", "raw", 7 * max(wks))
add("first_year", "raw", min(site$unit_year)); add("last_year", "raw", max(site$unit_year))
add("site_nn_dist_mean_m", "raw", mean(nn)); add("site_nn_dist_min_m", "raw", min(nn)); add("site_nn_dist_max_m", "raw", max(nn))
ours <- do.call(rbind, rows)
print(ours)
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
an <- if (is.null(align_note)) "Alignment probe not run (deposit not cached)." else sprintf(paste0(
  "The deposited count matrices and the covariate sheet share no ids; the build aligns them by row order. The covariate sheet's deployment_id ",
  "carries each deployment's start and end dates, and the sheet is sorted by that span (Spearman %.2f between row and span). The matrices do not follow it: ",
  "over the %d deployments with a parseable span and at least one surveyed week, surveyed weeks equal ceiling(span / 7) in only %d, and Spearman(span, weeks) is %.2f. ",
  "The matrix row with 104 surveyed weeks (the paper's 728-day deployment) sits on a sheet row whose id spans %d days; the sheet row spanning %d days has %d surveyed weeks; ",
  "the 13 all-NA matrix rows sit on sheet rows spanning %s days. So the unit ids and every unit_ covariate in this eco table may be attached to the wrong detection histories. ",
  "No scored row here uses covariates, but any covariate model fit to this table (and to blount_2025_neturkiye_lynx_occ, built the same way) is suspect until the order is confirmed with the authors."),
  align_note$spearman_row_span, align_note$n, align_note$exact_ceiling, align_note$spearman_span_weeks,
  align_note$row_104_weeks_span, align_note$max_span, align_note$row_max_span_weeks,
  paste(ifelse(is.na(align_note$empty_rows_spans), "?", align_note$empty_rows_spans), collapse = ", "))
gaps <- lapply(gaps, function(g) { if (identical(g$note, "ALIGNMENT_NOTE")) g$note <- an; g })
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Blount, J. D., Green, A. M., Chynoweth, M., Coban, E., Kusak, J. & Sekercioglu, C. H. (2025). Combining N-mixture and occupancy analysis offers a more complete picture of carnivore habitat use in Northeastern Turkiye. PLOS ONE 20(5), e0320768.",
  paper_doi = "10.1371/journal.pone.0320768", tier = "hard", family = "N-mixture / occupancy (Bayesian; raw summaries only)", eco_version = ECO_VERSION,
  engine = "none (no model refit: the paper's models are Bayesian, out of scope in the ML pilot); base R summaries",
  models = list("raw data summaries"),
  authors_fit = "Multi-species N-mixture model (Poisson abundance, binomial detection with replicate-specific intercepts and an observation-level overdispersion random effect) and multi-species occupancy model, both with community hyperpriors, fit in JAGS via jagsUI (N-mixture: 3 chains x 200,000 iterations; occupancy: 3 x 400,000). Seven standardised site covariates, weekly occasions, 229 deployments at 151 sites.",
  we_fit = "No model fit (ML only in this pilot). Raw summaries from the eco table alone: deployments, sites (camera locations merged within 15 m by single linkage on eco coordinates), deployments per site, surveyed weeks x 7 as survey days, detections, deployment length, years, and nearest-neighbour distance between sites.",
  data_check = "The eco wolf and bear counts equal the deposited count matrices cell by cell under the build's row-order alignment. The alignment itself is doubtful: see gaps.json."))
saveRDS(align_note, file.path(here, "align_note.rds"))
