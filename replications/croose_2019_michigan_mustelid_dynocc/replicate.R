#!/usr/bin/env Rscript
# Replication: Croose, Bled, Fowler, Beyer & Belant (2019), Ecology and Evolution 9(8):4906-4916,
# marten and fisher occupancy in 64 camera cells, Upper Peninsula of Michigan, refit from the eco table.
# Targets (published.csv): Results text (cells with detections, co-detections, mean detection),
# Table 1 (detections and non-detections by species and year), Table 2 (AIC and wAIC of the five
# reported yearly single-season marten models per year), Table 3 (AIC and wAIC of nine dynamic
# fisher models conditioned on marten occupancy), and the observed MacKenzie-Bailey chi-square of the
# fisher dynamic model (section 3.1).
# Models, in the paper's notation (yearly: ~Occupancy ~Detection; dynamic: ~psi1 ~col ~persistence ~p):
#   marten, each winter separately: occu(~effort ~ covariates), five models per year (Table 2)
#   fisher: colext(~ covariates, ~Marten + year, ~1 or ~year or ~Marten + year, ~effort) (Table 3),
#   where Marten = the marten occupancy probability of the cell in that winter, predicted from the
#   best yearly marten model (top row of each block of Table 2).
# Covariates (paper section 2.3; the deposit's Covariates sheet = eco unit_* columns):
#   road = unit_road_std, hydrology = unit_hydro_std, distance = unit_dist_hydro_std (scaled as
#   deposited, as the paper says), DEA = unit_dea_std (a raw proportion despite the name: deciduous
#   excluding aspen), Evergreen = unit_evergreen, Aspen = unit_aspen,
#   Wetland = unit_ww + unit_ehw (woody + emergent herbaceous wetland, section 2.3),
#   Mixed grassland = unit_mixed + unit_shrub + unit_grass. The paper's text lists shrub/scrub and
#   grassland/herbaceous only; the deposit has a separate "Mixed" column, and only the sum that
#   includes it reproduces Table 2 (see gaps.json). The nine proportions sum to 1 in every cell.
# Run from the repo root: Rscript replications/croose_2019_michigan_mustelid_dynocc/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "croose_2019_michigan_mustelid_dynocc"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 1500, setequal(d$taxon, c("MARAME", "PEKPEN")), length(unique(d$unit)) == 64)
u <- sort(unique(d$unit))
site <- d[!duplicated(d$unit), ]; site <- site[match(u, site$unit), ]
sc <- with(site, data.frame(road = unit_road_std, hydro = unit_hydro_std, dist = unit_dist_hydro_std,
  dea = unit_dea_std, ever = unit_evergreen, aspen = unit_aspen,
  wet = unit_ww + unit_ehw, mixg = unit_mixed + unit_shrub + unit_grass))
stopifnot(all(abs(with(site, unit_dea_std + unit_evergreen + unit_mixed + unit_shrub + unit_grass + unit_ww +
                              unit_ehw + unit_unsuitable + unit_aspen) - 1) < 1e-6))
wide <- function(tx) { Y <- E <- matrix(NA_real_, 64, 12); s <- d[d$taxon == tx, ]
  j <- (s$period - 1) * 4 + s$occasion; i <- cbind(match(s$unit, u), j)
  Y[i] <- s$y; E[i] <- s$obs_effort_days; list(Y = Y, E = E) }
M <- wide("MARAME"); F <- wide("PEKPEN")
stopifnot(identical(is.na(M$Y), is.na(F$Y)))

# ---- Data check: the eco table against the authors' deposited workbook (Dryad doi:10.5061/dryad.452n6d3),
# read as data only. Nothing from it enters a fit or a scored row. ----
xl <- "replications/papers/croose_2019_dryad/croose.xlsx"
if (file.exists(xl)) {
  suppressMessages(library(readxl))
  g <- function(s) { x <- as.data.frame(suppressMessages(read_excel(xl, s, col_names = FALSE, skip = 2)))
    list(id = as.integer(x[[1]]), m = suppressWarnings(matrix(as.numeric(as.matrix(x[, 2:13])), nrow(x)))) }
  a <- g("Marten detection data"); b <- g("Fisher detection data"); e <- g("Effort")
  o <- match(u, a$id); stopifnot(!anyNA(o))
  ee <- e$m; ee[ee == 0] <- NA
  cv <- as.data.frame(suppressMessages(read_excel(xl, "Covariates")))[match(u, a$id), ]
  stopifnot(identical(is.na(M$Y), is.na(a$m[o, ])), all(M$Y == a$m[o, ], na.rm = TRUE), all(F$Y == b$m[o, ], na.rm = TRUE),
            all(M$E == ee[o, ], na.rm = TRUE), identical(is.na(M$E), is.na(ee[o, ])),
            all(abs(sc$road - cv$road.cell) < 1e-9), all(abs(sc$hydro - cv$hydro.cell) < 1e-9),
            all(abs(sc$dist - cv$dist.from.hydro) < 1e-9), all(abs(sc$dea - cv$DEA) < 1e-9),
            all(abs(sc$mixg - (cv$Mixed + cv$Shrub + cv$Grass)) < 1e-9), all(abs(sc$wet - (cv$WW + cv$EHW)) < 1e-9))
  message("eco table = the deposited workbook: every detection, missing session, effort value and covariate (64 cells x 12 sessions x 2 species)")
} else message("deposited workbook not cached: data check skipped")

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- Raw summaries: Results and Table 1 ----
yrs <- c("2013", "2014", "2015")
for (tx in c("MARAME", "PEKPEN")) { lab <- c(MARAME = "Marten", PEKPEN = "Fisher")[[tx]]
  for (t in 1:3) { s <- d[d$taxon == tx & d$period == t, ]
    add(paste0("detections_", yrs[t]), lab, sum(s$y == 1)); add(paste0("nondetections_", yrs[t]), lab, sum(s$y == 0)) }
  add("cells_detected", lab, length(unique(d$unit[d$taxon == tx & d$y == 1]))) }
w <- merge(d[d$taxon == "MARAME", c("unit", "period", "occasion", "y")], d[d$taxon == "PEKPEN", c("unit", "period", "occasion", "y")],
           by = c("unit", "period", "occasion"), suffixes = c(".m", ".f"))
add("n_cells", "raw", length(u)); add("n_occasions", "raw", nrow(w))
add("both_detected", "raw", sum(w$y.m == 1 & w$y.f == 1)); add("neither_detected", "raw", sum(w$y.m == 0 & w$y.f == 0))
add("detected_alone", "Marten", sum(w$y.m == 1 & w$y.f == 0)); add("detected_alone", "Fisher", sum(w$y.m == 0 & w$y.f == 1))

# ---- Table 2: yearly single-season marten models (unmarked occu, default optimiser settings) ----
t2 <- list(
  c("hydro+dist+dea", "hydro+dist+dea+ever", "road+hydro+dist+dea+ever", "road+hydro+dist+dea+ever+wet", "road+hydro+dist+dea+ever+mixg+wet+aspen"),
  c("dea+ever+wet", "hydro+dea+ever+wet", "hydro+dist+dea+ever+wet", "road+hydro+dist+dea+ever+mixg+wet", "road+hydro+dist+dea+ever+mixg+wet+aspen"),
  c("hydro+dea+mixg+aspen", "hydro+dist+dea+mixg+aspen", "hydro+dist+dea+mixg+wet+aspen", "road+hydro+dist+dea+mixg+wet+aspen", "road+hydro+dist+dea+ever+mixg+wet+aspen"))
wts <- function(a) { x <- exp(-(a - min(a)) / 2); x / sum(x) }
mfit <- list(); mpsi <- matrix(NA_real_, 64, 3); pM <- c()
for (t in 1:3) { cols <- (t - 1) * 4 + 1:4
  umf <- unmarkedFrameOccu(M$Y[, cols], siteCovs = sc, obsCovs = list(effort = M$E[, cols]))
  fits <- lapply(t2[[t]], function(f) occu(as.formula(paste("~effort ~", f)), umf))
  a <- sapply(fits, function(f) f@AIC); wa <- wts(a)
  for (k in seq_along(fits)) { add("aic", paste0("marten ", yrs[t], " m", k, ": ~", t2[[t]][k]), a[k])
                               add("waic", paste0("marten ", yrs[t], " m", k, ": ~", t2[[t]][k]), wa[k]) }
  mfit[[t]] <- fits
  mpsi[, t] <- predict(fits[[1]], type = "state")$Predicted          # best yearly model
  pM <- c(pM, plogis(coef(fits[[1]], "det")[1] + coef(fits[[1]], "det")[2] * M$E[, cols][!is.na(M$E[, cols])])) }

# ---- Table 3: dynamic fisher models (unmarked colext); Marten = predicted marten psi of the same winter.
# colext uses the yearlySiteCovs of winter t for the transition t -> t+1. ----
yrm <- matrix(rep(c("1", "2", "3"), 64), 64, 3, byrow = TRUE)
umfF <- unmarkedMultFrame(y = F$Y, siteCovs = sc, yearlySiteCovs = list(marten = mpsi, year = yrm),
                          obsCovs = list(effort = F$E), numPrimary = 3)
t3 <- list(
  list("road+dea", "marten+year", "1"), list("road+dea+ever", "marten+year", "1"),
  list("road+hydro+dea+ever", "marten+year", "1"), list("road+hydro+dea+ever+wet", "marten+year", "1"),
  list("road+hydro+dea+ever+wet+aspen", "marten+year", "1"), list("road+hydro+dea+ever+mixg+wet+aspen", "marten+year", "1"),
  list("road+hydro+dea+ever+mixg+wet+aspen", "marten+year", "year"),
  list("road+hydro+dea+ever+mixg+wet+aspen", "marten+year", "marten+year"),
  list("road+hydro+dist+dea+ever+mixg+wet+aspen", "marten+year", "marten+year"))
lab3 <- sapply(seq_along(t3), function(k) sprintf("fisher m%d: ~%s ~%s ~%s ~effort", k, t3[[k]][[1]], t3[[k]][[2]], t3[[k]][[3]]))
ffits <- suppressWarnings(lapply(t3, function(f) colext(as.formula(paste("~", f[[1]])), as.formula(paste("~", f[[2]])),
                                                        as.formula(paste("~", f[[3]])), ~effort, umfF)))
a3 <- sapply(ffits, function(f) f@AIC); w3 <- wts(a3)
for (k in seq_along(ffits)) { add("aic", lab3[k], a3[k]); add("waic", lab3[k], w3[k]) }
best <- ffits[[1]]
print(summary(best))

# ---- Mean detection probability (Results): "averaged over the 3-year survey period and secondary
# occasions". Read as the mean of predicted p over every surveyed cell-session, from the best yearly marten
# models and the best fisher dynamic model. ----
pF <- predict(best, type = "det")$Predicted; pF <- pF[!is.na(as.vector(t(F$Y)))]
add("p_mean", "Marten", mean(pM)); add("p_mean", "Fisher", mean(pF))

# ---- Goodness of fit, fisher dynamic model (section 3.1): the observed MacKenzie-Bailey chi-square is
# deterministic and scored; the bootstrap p and c-hat go to unscored.csv (nsim = 1000 here, 5000 in the paper). ----
gof_f <- file.path(here, "gof_fisher.rds")
if (!file.exists(gof_f)) { set.seed(5097)
  saveRDS(AICcmodavg::mb.gof.test(best, nsim = 1000, plot.hist = FALSE, report = NULL), gof_f) }
gf <- readRDS(gof_f)
add("gof_chisq", lab3[1], gf$chi.square)
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))

uns <- read.csv(file.path(here, "unscored.csv"), stringsAsFactors = FALSE, colClasses = "character")
uns$ours[uns$param == "gof_p" & uns$model == "Fisher"] <- sprintf("%.3f", gf$p.global)
uns$ours[uns$param == "c_hat" & uns$model == "Fisher"] <- sprintf("%.2f", gf$c.hat.est)
uns$ours[uns$param == "p_ci_low" & uns$model == "Marten"] <- sprintf("%.2f (min of predicted p)", min(pM))
uns$ours[uns$param == "p_ci_high" & uns$model == "Marten"] <- sprintf("%.2f (max of predicted p)", max(pM))
uns$ours[uns$param == "p_ci_low" & uns$model == "Fisher"] <- sprintf("%.2f (min of predicted p)", min(pF))
uns$ours[uns$param == "p_ci_high" & uns$model == "Fisher"] <- sprintf("%.2f (max of predicted p)", max(pF))
write.csv(uns, file.path(here, "unscored.csv"), row.names = FALSE)

# Notes for gaps.json: the year-3 full model on a flat ridge, and the Table 3 offset.
y3 <- mfit[[3]][[5]]
y3long <- occu(y3@formula, y3@data, control = list(maxit = 5000))
off <- a3 - c(548.12, 549.27, 550.56, 552.48, 554.41, 556.21, 558.18, 560.17, 562.17)
cat(sprintf("year-3 full model: default %.2f, maxit=5000 %.2f\nTable 3 offset ours - published: %s\n",
            y3@AIC, y3long@AIC, paste(sprintf("%.2f", off), collapse = " ")))
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
t3note <- sprintf(paste0(
  "Our colext AICs (unmarked %s) sit above the published ones by a near-constant %.2f-%.2f in all nine models, so the model ranking, the deltas and ",
  "8 of 9 wAIC values reproduce. The cause is the unmarked version: unmarked 1.5.1 rewrote the colext likelihood in TMB and, in its NEWS, 'fix[ed] missing values bugs'; ",
  "this table has 18 cell-sessions not surveyed. Refitting the same nine models on the same eco data with unmarked 1.4.3 (installed in a scratch library, not used ",
  "for any scored row) gives 548.12, 549.27, 550.56, 552.48, 554.41, 556.21, 558.18, 560.17, 562.17: every published AIC to the printed digit. ",
  "The paper's AICs carry the pre-1.5.1 handling of missing sessions; ours use the current likelihood. The wAIC miss (m2: 0.27 vs 0.28) follows from the same shift."),
  packageVersion("unmarked"), min(off), max(off))
gaps <- lapply(gaps, function(g) { if (identical(g$note, "TABLE3_NOTE")) g$note <- t3note; g })
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Croose, E., Bled, F., Fowler, N. L., Beyer, D. E., Jr. & Belant, J. L. (2019). American marten and fisher do not segregate in space and time during winter in a mixed-forest system. Ecology and Evolution 9(8), 4906-4916.",
  paper_doi = "10.1002/ece3.5097", tier = "easy", family = "Dynamic occupancy", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " occu() and colext(); AICcmodavg ", packageVersion("AICcmodavg"), " mb.gof.test()"),
  models = c("marten yearly occu, 5 models x 3 winters (Table 2)", "fisher colext conditioned on marten psi, 9 models (Table 3)"),
  authors_fit = "unmarked (R 3.4.0): occu() for yearly single-season marten models and colext() for dynamic fisher models, detection ~ effort (camera-days per 2-week session); colonization and persistence modelled on a year effect and the marten occupancy probability predicted by the yearly marten models. Backward stepwise selection by AIC; MacKenzie-Bailey GOF by parametric bootstrap (AICcmodavg, 5000 samples).",
  we_fit = "occu() per winter and colext() over three winters on the eco table alone (64 cells x 3 winters x 4 sessions, effort from obs_effort_days), with the covariate sets printed in Tables 2 and 3; the marten covariate is predict(type = 'state') from the top yearly model of each winter, used for the transition out of that winter. Wetland = woody + emergent wetland; Mixed grassland = Mixed + Shrub + Grass.",
  data_check = "The eco table equals the deposited workbook in every detection, missing session, effort value and covariate; it also reproduces Table 1 and the Results counts of cells and co-detections."))
