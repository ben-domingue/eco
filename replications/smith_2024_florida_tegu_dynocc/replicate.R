#!/usr/bin/env Rscript
# Replication: Smith et al. (2024), Southeastern Naturalist 23(4):425-447, invasive Argentine black
# and white tegus at 87 camera traps in Miami-Dade County, 2016-2019, refit from the eco table.
# Targets (published.csv): Table 2 (K, delta AICc and cumulative AICc weight of the 22 models of the
# three-step selection, p. 435), Table 3 (back-transformed p, psi, gamma, epsilon and 95% CIs of
# models 7, 16 and 17, p. 436), the Results text (pp. 434-437: naive detection by year, trap nights,
# the model-16 betas with 95% CIs, the smoothed occupancy by year).
# Models: unmarked::colext(), as in the paper (unmarked 1.2.5, method = "BFGS"). The specification
# is read from the authors' TeguDynamicOccupancyModeling.R (Zenodo doi:10.5281/zenodo.14147426, saved
# as text in replications/papers/, never executed):
#   * every covariate standardised as (x - mean) / sd over the full 87-camera x 19-window grid of each
#     year (detection covariates), the 87 cameras (site), the 268 surveyed camera-years (yearly);
#   * camera effort: a window with no survey counts as 0 days before standardising;
#   * ordinal day = window midpoint from Juliandate<yr>_brum.csv, which is 53 + 14 (k - 1) for window
#     k in every year; julianday2 is the square of the standardised value;
#   * yearly covariates (distance to and CPUE of the nearest live trap) set to 0 in unsurveyed years;
#   * bait status 0/1, not standardised; habitat a factor (baseline Disturbed).
#   AICc from AICcmodavg (n = 87 sites).
# Data check: the eco table against the deposited files (Dryad doi:10.5061/dryad.jsxksn0kp), read
# as data only; nothing from them enters a fit or a scored row.
# Engine: the paper used unmarked 1.2.5, and its numbers depend on it. unmarked 1.5.1 rewrote the
# colext likelihood ("Rewrite colext likelihood in TMB to improve speed and fix missing values bugs",
# unmarked NEWS), and this design has many missing windows; with 1.5.2 the same eco frame gives
# different estimates (gaps.json). So this script runs on unmarked 1.2.5, installed in a separate
# library from the CRAN archive with one patch for current R (posteriorSamples.R: the "[" method
# needs "..., drop = TRUE" in its argument list):
#   curl -LO https://cran.r-project.org/src/contrib/Archive/unmarked/unmarked_1.2.5.tar.gz
#   tar xzf unmarked_1.2.5.tar.gz; sed -i 's/function(x, i, j, k)$/function(x, i, j, k, ..., drop = TRUE)/' unmarked/R/posteriorSamples.R
#   R CMD INSTALL -l <oldlib> unmarked
# (on this machine <oldlib> = ~/R/lib-unmarked-1.2.5)
# Run from the repo root: R_LIBS=<oldlib> Rscript replications/smith_2024_florida_tegu_dynocc/replicate.R
# (TEGU_ANY_UNMARKED=1 runs on another version, for the comparison in gaps.json.)
suppressPackageStartupMessages({library(eco); library(unmarked); library(AICcmodavg); library(data.table); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "smith_2024_florida_tegu_dynocc"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)
if (packageVersion("unmarked") != "1.2.5" && Sys.getenv("TEGU_ANY_UNMARKED") != "1")
  stop("unmarked ", packageVersion("unmarked"), " loaded; the paper's numbers need 1.2.5 (see the header)")
B_BOOT <- as.integer(Sys.getenv("TEGU_BOOT", "1000"))   # bootstrap replicates for the smoothed-occupancy CIs, as the authors

d <- as.data.table(eco_fetch(TABLE))
stopifnot(nrow(d) == 4527, uniqueN(d$unit) == 87, identical(sort(unique(d$period)), 1:4),
          identical(sort(unique(d$occasion)), 1:19), all(d$y %in% 0:1), !anyDuplicated(d[, .(unit, period, occasion)]))

# ---- A. Everything the fit and the scored numbers use comes from the eco table alone. ----
u <- sort(unique(d$unit)); M <- length(u); TT <- 4L; J <- 19L
col <- function(p, k) (p - 1L) * J + k
idx <- cbind(match(d$unit, u), col(d$period, d$occasion))
grid <- function(v) { m <- matrix(NA_real_, M, TT * J); m[idx] <- v; m }
Y <- grid(d$y)
std <- function(x) (x - mean(x)) / sd(x)
std_by_year <- function(m) { for (p in 1:TT) { cc <- col(p, 1:J); m[, cc] <- std(m[, cc]) }; m }
# Effort: an absent row is a window with no survey, 0 camera-days (the authors' NA -> 0).
EFF <- grid(d$obs_camera_days); EFF[is.na(EFF)] <- 0
# Temperature and rainfall come from one weather station: one value per window, the same for every
# camera (asserted), so the authors' full 87 x 19 grid is the window value repeated over cameras.
wx <- d[, .(temp = unique(obs_temp_mean_f), precip = unique(obs_precip_mean_in)), by = .(period, occasion)]
stopifnot(nrow(wx) == TT * J)
TEMP <- PREC <- matrix(NA_real_, M, TT * J)
TEMP[, col(wx$period, wx$occasion)] <- rep(wx$temp, each = M)
PREC[, col(wx$period, wx$occasion)] <- rep(wx$precip, each = M)
# Ordinal day: the window midpoint the authors used is 53 + 14 (k - 1), linear in the eco occasion k.
JD <- matrix(rep(53 + 14 * (rep(1:J, TT) - 1), each = M), M)
BAIT <- grid(d$obs_baited); BAIT[is.na(BAIT)] <- 0      # unsurveyed cells never enter the likelihood
jz <- std_by_year(JD)
obs <- list(tempsd = std_by_year(TEMP), precipsd = std_by_year(PREC), julianday = jz, julianday2 = jz^2,
            baited = BAIT, cameraeffort = std_by_year(EFF))
site <- d[!duplicated(unit)][match(u, unit)]
sc <- data.frame(habitats = factor(site$unit_habitat), sddistcore = std(site$unit_dist_core_m),
                 sddistrrp = std(site$unit_dist_release_point_m), sddisturb = std(site$unit_dist_urban_m),
                 sddistag = std(site$unit_dist_agriculture_m))
cy <- d[!duplicated(d[, .(unit, period)])]
stopifnot(nrow(cy) == 268)
cy[, `:=`(dz = std(period_live_trap_dist_m), cz = std(period_live_trap_cpue))]
ymat <- function(v) { m <- matrix(0, M, TT); m[cbind(match(cy$unit, u), cy$period)] <- v; m }
ysc <- list(distnlt = ymat(cy$dz), CPUEnt = ymat(cy$cz))
mkumf <- function(o = obs) unmarkedMultFrame(y = Y, siteCovs = sc, yearlySiteCovs = ysc, obsCovs = o, numPrimary = TT)
umf <- mkumf()

# ---- B. Checks against the deposited files. Nothing here enters a fit or a scored row. ----
src <- Sys.glob(file.path("/home/ben/*/.cache/raw", TABLE, "dryad_*/unz/SENA final submission"))[1]
if (!is.na(src) && dir.exists(src)) {
  rd <- function(f) read.csv(file.path(src, f), fileEncoding = "UTF-8-BOM", check.names = FALSE)
  sd0 <- rd("SiteData.csv"); stopifnot(nrow(sd0) == 87)
  ii <- match(sd0$TrapID, u); stopifnot(!anyNA(ii))
  for (k in 1:TT) {
    yr <- 2015 + k; cc <- col(k, 1:J)
    dt <- rd(sprintf("%d_detectionhistory(scaled).csv", yr)); a <- as.matrix(dt[, -1]); r <- match(dt[[1]], u)
    stopifnot(!anyNA(r), identical(unname(is.na(a)), is.na(Y[r, cc])), all(a == Y[r, cc], na.rm = TRUE),
              all(is.na(Y[-r, cc])))
    ef <- rd(sprintf("Camera trap effort_%d.csv", yr)); ef[[1]][ef[[1]] == "C113-2" & yr == 2019] <- "C113-2B"
    e <- as.matrix(ef[, -1]); e[is.na(e)] <- 0; stopifnot(all(abs(e - EFF[match(ef[[1]], u), cc]) < 1e-9))
    tp <- as.matrix(rd(sprintf("%dTemp.csv", yr))[, -1]); pp <- as.matrix(rd(sprintf("%dPrecip.csv", yr))[, -1])
    stopifnot(all(abs(tp - TEMP[ii, cc]) < 1e-9), all(abs(pp - PREC[ii, cc]) < 1e-9))
    jd <- as.matrix(rd(sprintf("Juliandate%d_brum.csv", yr))); stopifnot(all(jd == JD[ii, cc]))
  }
  bt <- as.matrix(rd("Baited4yr.csv")); stopifnot(all(bt[!is.na(Y[ii, ])] == BAIT[ii, ][!is.na(Y[ii, ])]))
  stopifnot(all(abs(sd0$disttocore - site$unit_dist_core_m[ii]) < 1e-6), identical(sd0$Habitat, as.character(sc$habitats[ii])))
  cp <- rd("CPUEnt4yr.csv"); j <- match(paste(cp$CamTrap, cp$Year - 2015), paste(cy$unit, cy$period))
  stopifnot(!anyNA(j), all(abs(cp$Dist - cy$period_live_trap_dist_m[j]) < 1e-9), all(abs(cp$CPUE - cy$period_live_trap_cpue[j]) < 1e-9))
  # The authors' code aligns the yearly covariates by joining the CPUE file per year (full_join in
  # year order) and the detections the same way: both give the same camera order (checked here).
  ord_det <- unique(unlist(lapply(2016:2019, function(y) rd(sprintf("%d_detectionhistory(scaled).csv", y))[[1]])))
  ord_cp <- unique(unlist(lapply(2016:2019, function(y) cp$CamTrap[cp$Year == y])))
  stopifnot(identical(ord_det, ord_cp), identical(ord_det, sd0$TrapID))
  DATA_CHECKED <- TRUE
  message("eco table = the deposited files: every detection and missing window, effort, temperature, rainfall, ordinal-day midpoint, bait status (surveyed windows), site and yearly covariate")
} else stop("deposit not cached; run data/", TABLE, ".R once (or download_dryad) to check the eco table")

# ---- C. Fits: the 22 models of Table 2, numbered as in the paper. ----
# do.call() puts the formulas themselves into the stored call, so nonparboot()'s update() can refit.
cx <- function(psi = ~1, gam = ~1, eps = ~1, p = ~1, data = umf)
  do.call(colext, list(psiformula = psi, gammaformula = gam, epsilonformula = eps, pformula = p, data = data, method = "BFGS"))
jd2 <- ~ julianday + julianday2; core <- ~ sddistcore
steps <- list(
  step1 = list(`1` = cx(p = jd2), `2` = cx(p = ~CPUEnt), `3` = cx(p = ~julianday), `4` = cx(p = ~cameraeffort),
               `5` = cx(p = ~distnlt), `6` = cx(p = ~tempsd), `7` = cx(), `8` = cx(p = ~baited), `9` = cx(p = ~precipsd)),
  step2 = list(`10` = cx(psi = core, p = jd2), `11` = cx(psi = ~sddisturb, p = jd2), `12` = cx(psi = ~habitats, p = jd2),
               `13` = cx(psi = ~sddistrrp, p = jd2), `14` = cx(p = jd2), `15` = cx(psi = ~sddistag, p = jd2)),
  step3 = list(`16` = cx(core, ~distnlt, ~distnlt, jd2), `17` = cx(core, ~distnlt, ~1, jd2), `18` = cx(core, ~distnlt, ~CPUEnt, jd2),
               `19` = cx(core, ~1, ~1, jd2), `20` = cx(core, ~CPUEnt, ~distnlt, jd2), `21` = cx(core, ~CPUEnt, ~1, jd2),
               `22` = cx(core, ~CPUEnt, ~CPUEnt, jd2)))

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
mlab <- function(k) paste0("#", k)
for (s in names(steps)) {
  fl <- steps[[s]]
  tab <- aictab(fl, modnames = names(fl), sort = TRUE)
  for (k in names(fl)) {
    r <- tab[tab$Modnames == k, ]
    add("K", mlab(k), r$K); add("delta_AICc", mlab(k), r$Delta_AICc); add("cum_w", mlab(k), r$Cum.Wt)
  }
}
f7 <- steps$step1$`7`; f16 <- steps$step3$`16`; f17 <- steps$step3$`17`
# Table 3: back-transformed at every covariate = 0 (its standardised mean), Wald 95% CI on the logit scale.
bt <- function(f, type) {
  n <- length(coef(f, type = type)); lc <- linearComb(f, c(1, rep(0, n - 1)), type = type)
  b <- backTransform(lc); ci <- confint(b); c(est = coef(b), se = SE(b), lo = ci[1], hi = ci[2])
}
for (m in list(list("#7", f7), list("#16", f16), list("#17", f17)))
  for (ty in c(p = "det", psi = "psi", gamma = "col", eps = "ext")) {
    x <- bt(m[[2]], ty); nm <- names(which(c(p = "det", psi = "psi", gamma = "col", eps = "ext") == ty))
    add(nm, m[[1]], x[["est"]], x[["se"]]); add(paste0(nm, "_lcl"), m[[1]], x[[3]]); add(paste0(nm, "_ucl"), m[[1]], x[[4]])
  }
# The Results text prints its own CIs for model 16's colonization and extinction (scored separately).
for (nm in c("gamma", "eps")) for (b in c("_lcl", "_ucl")) {
  r <- rows[[which(sapply(rows, function(x) x$param == paste0(nm, b) && x$model == "#16"))]]; r$model <- "#16 (text)"
  rows[[length(rows) + 1]] <- r }
# Model-16 betas with Wald 95% CIs (text, pp. 435-437).
beta <- function(f, type, nm, lab) {
  b <- coef(f, type = type)[[nm]]; s <- SE(f, type = type)[[nm]]; ci <- confint(f, type = type)[nm, ]
  add(lab, "#16", b, s); add(paste0(lab, "_lcl"), "#16", ci[[1]]); add(paste0(lab, "_ucl"), "#16", ci[[2]])
}
beta(f16, "psi", "psi(sddistcore)", "beta_psi_distcore")
beta(f16, "det", "p(julianday)", "beta_p_day"); beta(f16, "det", "p(julianday2)", "beta_p_day2")
beta(f16, "col", "col(distnlt)", "beta_gamma_distnlt"); beta(f16, "ext", "ext(distnlt)", "beta_eps_distnlt")
# Smoothed (finite-sample) occupancy by year, model 16, with the authors' nonparametric bootstrap
# (nonparboot, B = 1000; CI = estimate +- 1.96 bootstrap SE).
sm <- smoothed(f16)[2, ]
set.seed(20241118)
f16bs <- nonparboot(f16, B = B_BOOT)
bsse <- f16bs@smoothed.mean.bsse[2, ]
for (t in 1:TT) add(paste0("psi_smoothed_", 2015 + t), "#16", sm[t], bsse[t])
# The bootstrap CIs are simulation-based: shown beside ours in unscored.csv, no verdict.
pub_ci <- rbind(c("0.35", "0.64"), c("0.35", "0.58"), c("0.32", "0.54"), c("0.35", "0.57"))
uns <- do.call(rbind, lapply(1:TT, function(t) data.frame(
  param = paste0("psi_smoothed_", 2015 + t, c("_lcl", "_ucl")), model = "#16", published = pub_ci[t, ],
  ours = sprintf("%.4f", sm[t] + c(-1, 1) * 1.96 * bsse[t]), source = "Results text, p. 437",
  note = sprintf("estimate +- 1.96 x nonparametric bootstrap SE (nonparboot, B = %d, seed %d), as the authors' code; random, so not scored", B_BOOT, 20241118L))))
write.csv(uns, file.path(here, "unscored.csv"), row.names = FALSE)
# Descriptives (Results, pp. 434-435), from the eco table.
add("trap_nights", "data", sum(d$obs_camera_days))
add("sites_detected", "data", d[, max(y), by = unit][, sum(V1)])
add("sites_detected_pct", "data", 100 * d[, max(y), by = unit][, mean(V1)])
nv <- d[, max(y), by = .(unit, period)][, .(pct = 100 * mean(V1)), keyby = period]
for (t in 1:TT) add(paste0("naive_pct_", 2015 + t), "data", nv$pct[t])
add("n_cameras", "data", M); add("n_occasions", "data", uniqueN(d[, .(period, occasion)]))
# Table 1 min-max of each covariate, raw scale, from the eco table. Camera effort on the authors'
# grid (a window with no survey is 0 days); ordinal day is the window midpoint the models use.
rng <- function(nm, x) { add(paste0(nm, "_min"), "Table 1", min(x)); add(paste0(nm, "_max"), "Table 1", max(x)) }
rng("ordinal_day", JD); rng("cpue_p", cy$period_live_trap_cpue); rng("camera_effort", EFF)
rng("temperature", wx$temp); rng("precipitation", wx$precip); rng("dist_live_trap_p", cy$period_live_trap_dist_m)
rng("dist_core", site$unit_dist_core_m); rng("dist_urban", site$unit_dist_urban_m)
rng("dist_agriculture", site$unit_dist_agriculture_m); rng("dist_source", site$unit_dist_release_point_m)
rng("cpue_gamma_eps", cy$period_live_trap_cpue); rng("dist_live_trap_gamma_eps", cy$period_live_trap_dist_m)
add("habitat_levels", "Table 1", nlevels(sc$habitats))
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))

# Notes (not scored): ordinal day from the eco window dates (start + 7) instead of the authors'
# equally spaced midpoints, and the 2019 effort label as deposited (C113-2B's effort on C113-2).
JDd <- matrix(NA_real_, M, TT * J); dd <- d[, .(m = as.numeric(format(date[1], "%j")) + 7), by = .(period, occasion)]
JDd[, col(dd$period, dd$occasion)] <- rep(dd$m, each = M); jzd <- std_by_year(JDd)
umf_d <- mkumf(modifyList(obs, list(julianday = jzd, julianday2 = jzd^2)))
f16_date <- cx(core, ~distnlt, ~distnlt, jd2, data = umf_d)
EFFm <- EFF; i2b <- match("C113-2B", u); i2 <- match("C113-2", u); cc <- col(4, 1:J)
EFFm[i2, cc] <- EFF[i2b, cc]; EFFm[i2b, cc] <- 0
umf_e <- mkumf(modifyList(obs, list(cameraeffort = std_by_year(EFFm))))
f4_lab <- cx(p = ~cameraeffort, data = umf_e)
notes <- list(
  aicc = lapply(steps, function(fl) sapply(fl, AICc)),
  f16_date_midpoint = list(coef = coef(f16_date), aicc = AICc(f16_date), smoothed = smoothed(f16_date)[2, ]),
  f4_effort_as_deposited = list(coef = coef(f4_lab), aicc = AICc(f4_lab),
                                delta_vs_step1_best = AICc(f4_lab) - min(sapply(steps$step1, AICc))),
  boot = list(B = B_BOOT, seed = 20241118))
print(notes)
cat(sprintf("model 4 delta AICc with the 2019 effort label as deposited: %.2f (eco, corrected label: %.2f)\n",
            notes$f4_effort_as_deposited$delta_vs_step1_best, AICc(steps$step1$`4`) - min(sapply(steps$step1, AICc))))
saveRDS(list(notes = notes, f16 = f16, bsse = bsse), file.path(here, "fits.rds"))

gaps <- if (file.exists(file.path(here, "gaps.json"))) fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE) else list()
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Smith, S. N., Miller, M. A., Waddle, H., Cooke, S., Yackel Adams, A. A., Currylow, A., Donmoyer, K. & Mazzotti, F. (2024). Using camera traps to estimate site occupancy of invasive Argentine Black and White Tegus (Salvator merianae) in South Florida. Southeastern Naturalist 23(4), 425-447.",
  paper_doi = "10.1656/058.023.0402", tier = "easy", family = "dynamic occupancy", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " colext(method = \"BFGS\"); AICcmodavg ", packageVersion("AICcmodavg"), " aictab()"),
  models = paste0("#", 1:22),
  authors_fit = "Dynamic (multi-season) occupancy models fit by maximum likelihood in unmarked 1.2.5 colext() (BFGS), 87 cameras, 4 years x 19 fourteen-day windows. Three-step AICc selection with AICcmodavg: detection covariates (9 models), then initial-occupancy site covariates (6), then colonization and extinction on the yearly live-trap covariates (7). Covariates standardised. Smoothed (finite-sample) occupancy by year with nonparametric bootstrap SEs (B = 1000) from the top model, #16.",
  we_fit = "unmarked 1.2.5 (the paper's version) colext(method = \"BFGS\") on the eco table alone: detections, camera-days, bait, temperature, rainfall, window, site distances and habitat, and the yearly live-trap distance and CPUE, standardised as the authors' code does (per-year 87 x 19 grids for detection covariates, unsurveyed windows as 0 camera-days); the 22 models of Table 2, AICc with AICcmodavg (n = 87); Table 3 estimates back-transformed at covariates = 0 with Wald CIs; nonparboot() with B = 1000 for the smoothed occupancy SEs.",
  data_check = "The eco table equals the deposited files in every detection and unsurveyed window, camera-days, temperature, rainfall, ordinal-day midpoint (53 + 14(k - 1)), bait status of surveyed windows, the four distances and habitat of all 87 cameras, and the live-trap distance and CPUE of all 268 camera-years (2019 effort label C113-2 read as C113-2B, as in the build)."))
