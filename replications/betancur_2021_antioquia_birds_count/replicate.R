#!/usr/bin/env Rscript
# Replication: Betancur, Morales-Rozo & Parra (2021), Ornitologia Colombiana 18: eA03 (e383),
# single-season occupancy of the white-mantled barbet (Capito hypoleucus, CAPHYP) and the sooty
# ant-tanager (Habia gutturalis, HABGUT), refit from the eco table.
# The eco table carries counts (hence _count); the paper analyses detection / non-detection, so
# y > 0 is a detection, as in the authors' scripts (d.ch[d.ch > 0] = 1).
# Targets (published.csv), all from the paper PDF:
#   Table 1 (p. 05)  CAPHYP model set: K, AICc, dAICc, AICw of 11 models
#   Table 2 (p. 06)  HABGUT model set: K, AICc, dAICc, AICw of 13 models
#   Table 3 (p. 07)  logit coefficients and SEs of the two top models
#   Text (pp. 06, 08) naive occupancy, detections, p by year, mean occupancy by impoundment;
#   Abstract (p. 01) mean occupancy over the study area
#   Appendix 3 (pp. 17-20) Tables SM1-SM4: the same analysis on each year's two visits
# Model specification from the paper (Methods, pp. 04-06) and, read as text only (never run),
# the authors' CH_single_season.R and HG_single_season.R in the Dryad deposit:
#   detection covariates: year (factor), Temp, Prec (each standardised over all 280 site-visits),
#   H.max = asin(sqrt(time of day as a proportion of 24 h)), standardised the same way;
#   occupancy covariates, each scale()d over the 70 points: distance to impoundments, distance to
#   streams, elevation, mosaic, forest, and predation = max over the two years of nests depredated.
#   AICc with n = 70 sites (AICcmodavg's default for unmarked fits).
# Run from the repo root: Rscript replications/betancur_2021_antioquia_birds_count/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "betancur_2021_antioquia_birds_count"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 560, length(unique(d$unit)) == 70, setequal(d$taxon, c("CAPHYP", "HABGUT")),
          !anyDuplicated(d[, c("unit", "taxon", "period", "occasion")]))

# ---- A. Everything the fits and scored numbers use comes from the eco table alone. ----
u  <- sort(unique(d$unit)); nU <- length(u)
col <- (d$period - 1L) * 2L + d$occasion                 # 2014-1, 2014-2, 2015-1, 2015-2
idx <- cbind(match(d$unit, u), col)
mat <- function(v, tx) { M <- matrix(NA, nU, 4); s <- d$taxon == tx; M[idx[s, , drop = FALSE]] <- v[s]; M }
Y   <- list(CAPHYP = (mat(d$y, "CAPHYP") > 0) * 1L, HABGUT = (mat(d$y, "HABGUT") > 0) * 1L)
TMP <- mat(d$obs_temp, "CAPHYP"); PRC <- mat(d$obs_precip_prev_day, "CAPHYP")
stopifnot(identical(TMP, mat(d$obs_temp, "HABGUT")), identical(PRC, mat(d$obs_precip_prev_day, "HABGUT")),
          !anyNA(unlist(Y)), !anyNA(TMP), !anyNA(PRC))
# H.max: the paper's "arcsine of the root square of the time as a proportion" of the day.
mins <- function(s) { h <- as.integer(substr(s, 1, 2)); m <- as.integer(substr(s, 4, 5)); 60 * h + m }
HM  <- lapply(c(CAPHYP = "CAPHYP", HABGUT = "HABGUT"), function(tx) asin(sqrt(mat(mins(d$obs_time_local), tx) / 1440)))
z   <- function(M) (M - mean(M)) / sd(M)                  # over all 280 cells, as the authors' scripts
YR  <- matrix(rep(c("2014", "2015"), each = 2 * nU), nU, 4)
site <- d[!duplicated(d$unit), ]; site <- site[match(u, site$unit), ]
pred <- tapply(d$period_nests_depredated, d$unit, max)[u]
raw_sc <- data.frame(imp = site$unit_dist_impoundment, str = site$unit_dist_stream, elev = site$unit_elevation,
                     mosaic = site$unit_mosaic, forest = site$unit_forest, pred = as.numeric(pred))
sc  <- as.data.frame(scale(raw_sc))
region <- ifelse(site$unit_municipality == "San Carlos", "Punchina", "San Lorenzo")
stopifnot(sum(region == "Punchina") == 35)

# ---- B. Checks against the authors' Dryad deposit (read as CSV data; their scripts are not run).
# Nothing here enters a fit or a scored row. Skipped with a message if the deposit is not on disk.
dep <- "replications/papers/betancur_2021_dryad"
data_check <- "not run (deposit not on disk)"
if (file.exists(file.path(dep, "Detection_histories.csv"))) {
  h  <- read.csv(file.path(dep, "Detection_histories.csv"), check.names = FALSE)
  oc <- read.csv(file.path(dep, "Occupancy_covariates.csv"), check.names = FALSE)
  dc <- read.csv(file.path(dep, "Detection_covariates.csv"), check.names = FALSE, colClasses = "character")
  pts <- trimws(oc[[1]]); o <- match(pts, u); stopifnot(!anyNA(o))
  dcm <- function(name) { m <- as.matrix(dc[dc$covariate == name, 3:6]); stopifnot(identical(trimws(dc[dc$covariate == name, 2]), pts)); m }
  for (tx in names(Y)) {
    rows <- if (tx == "CAPHYP") 1:70 else 71:140
    stopifnot(all(as.matrix(h[rows, -1]) == mat(d$y, tx)[o, ]))
    nm <- if (tx == "CAPHYP") "Capito hypoleucus" else "Habia gutturalis"
    stopifnot(max(abs(as.numeric(dcm(paste0("Aseno(sqrt(time of the survey ", nm, ")"))) - HM[[tx]][o, ])) < 5.01e-5)
  }
  stopifnot(max(abs(as.numeric(dcm("daily average temperatureduring the survey")) - TMP[o, ])) < 1e-9,
            max(abs(as.numeric(dcm("precipitation of the previous day ")) - PRC[o, ])) < 1e-9)
  a_sc <- scale(data.frame(oc[[6]], oc[[5]], oc[[2]], oc[[4]], oc[[3]], pmax(oc[[7]], oc[[8]])))
  stopifnot(max(abs(as.matrix(sc[o, ]) - a_sc)) < 1e-9)
  data_check <- "The eco table equals the authors' Dryad deposit, bound by point as in their scripts: every count at all four visits for both species, survey temperature and previous-day precipitation, and every standardised occupancy covariate (with predation as the maximum of the two years' nest counts). H.max rebuilt from eco's survey time as asin(sqrt(minutes / 1440)) equals the deposited transform to its 4 printed decimals for both species."
  message(data_check)
}

# ---- C. Fits. ----
umf_of <- function(tx, cols = 1:4) {
  oc <- list(year = YR[, cols, drop = FALSE], temp = z(TMP[, cols]), prec = z(PRC[, cols]), hmax = z(HM[[tx]][, cols]))
  # z() over the cells used; a linear rescaling, so it changes coefficients of these covariates only, never a likelihood
  unmarkedFrameOccu(y = Y[[tx]][, cols], siteCovs = sc, obsCovs = oc)
}
fit <- function(f, umf) occu(f, umf, control = list(maxit = 1000))
aicc <- function(m, n = 70) { k <- length(coef(m)); m@AIC + 2 * k * (k + 1) / (n - k - 1) }
modset <- function(umf, forms) lapply(forms, fit, umf = umf)

# Model sets, labels as printed (Tables 1, 2, SM1, SM3)
f_ch <- list("psi(Dist.str)p(year)" = ~year ~ str, "psi(.)p(year)" = ~year ~ 1, "psi(Elev)p(year)" = ~year ~ elev,
             "psi(Forest)p(year)" = ~year ~ forest, "psi(Mosaic)p(year)" = ~year ~ mosaic, "psi(Dist.imp)p(year)" = ~year ~ imp,
             "psi(Predation)p(year)" = ~year ~ pred, "psi(.)p(H.max)" = ~hmax ~ 1, "psi(.)p(Temp)" = ~temp ~ 1,
             "psi(.)p(.)" = ~1 ~ 1, "psi(.)p(Prec)" = ~prec ~ 1)
f_hg <- list("psi(Elevation)p(year+Prec)" = ~year + prec ~ elev, "psi(Dist.imp)p(year+Prec)" = ~year + prec ~ imp,
             "psi(.)p(year+Prec)" = ~year + prec ~ 1, "psi(.)p(year+Prec+H.max)" = ~year + prec + hmax ~ 1,
             "psi(Forest)p(year+Prec)" = ~year + prec ~ forest, "psi(.)p(year)" = ~year ~ 1,
             "psi(Predation)p(year+Prec)" = ~year + prec ~ pred, "psi(Dist.str)p(year+Prec)" = ~year + prec ~ str,
             "psi(Mosaic)p(year+Prec)" = ~year + prec ~ mosaic, "psi(.)p(Prec)" = ~prec ~ 1, "psi(.)p(H.max)" = ~hmax ~ 1,
             "psi(.)p(.)" = ~1 ~ 1, "psi(.)p(Temp)" = ~temp ~ 1)
f_y1 <- function(det) list("psi(Elev)p(.)" = ~1 ~ elev, "psi(Mosaic)p(.)" = ~1 ~ mosaic, "psi(Dist.str)p(.)" = ~1 ~ str,
                           "psi(.)p(.)" = ~1 ~ 1, "psi(.)p(Prec)" = ~prec ~ 1, "psi(Forest)p(.)" = ~1 ~ forest,
                           "psi(Dist.imp)p(.)" = ~1 ~ imp, "psi(.)p(Temp)" = ~temp ~ 1, "psi(.)p(H.max)" = ~hmax ~ 1)
f_ch15 <- list("psi(Dist.imp)p(Prec)" = ~prec ~ imp, "psi(Dist.str)p(Prec)" = ~prec ~ str, "psi(.)p(Prec)" = ~prec ~ 1,
               "psi(Elev)p(Prec)" = ~prec ~ elev, "psi(.)p(H.max)" = ~hmax ~ 1, "psi(.)p(.)" = ~1 ~ 1,
               "psi(Forest)p(Prec)" = ~prec ~ forest, "psi(Mosaic)p(Prec)" = ~prec ~ mosaic, "psi(.)p(Temp)" = ~temp ~ 1)

sets <- list(
  list(tag = "CAPHYP all", fits = modset(umf_of("CAPHYP"), f_ch)),
  list(tag = "HABGUT all", fits = modset(umf_of("HABGUT"), f_hg)),
  list(tag = "HABGUT 2014", fits = modset(umf_of("HABGUT", 1:2), f_y1())),
  list(tag = "HABGUT 2015", fits = modset(umf_of("HABGUT", 3:4), f_y1())),
  list(tag = "CAPHYP 2014", fits = modset(umf_of("CAPHYP", 1:2), f_y1())),
  list(tag = "CAPHYP 2015", fits = modset(umf_of("CAPHYP", 3:4), f_ch15)))

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = unname(est), ours_se = unname(se))
# Tables 1 and 2 rank by AICc. The per-year tables (SM1, SM3) head the column "AICc", but the SM3
# caption says the models are ordered "based on AIC values"; we score them as AIC (see gaps.json:
# for CAPHYP 2014 every printed value sits exactly one AICc correction, 2K(K+1)/(70-K-1), below our AICc).
for (s in sets) {
  per_year <- grepl("201[45]$", s$tag)
  ic <- if (per_year) "aic" else "aicc"
  a <- sapply(s$fits, if (per_year) function(m) m@AIC else aicc); w <- exp(-(a - min(a)) / 2); w <- w / sum(w)
  for (nm in names(s$fits)) {
    lab <- paste(s$tag, nm, sep = ": ")
    add("K", lab, length(coef(s$fits[[nm]]))); add(ic, lab, a[[nm]])
    add(paste0("d", ic), lab, a[[nm]] - min(a)); add("aicw", lab, w[[nm]])
  }
}
cf <- function(m, nm) { b <- coef(m); se <- sqrt(diag(vcov(m))); stopifnot(nm %in% names(b)); c(b[[nm]], se[[nm]]) }
addcoef <- function(m, lab, map) for (p in names(map)) { x <- cf(m, map[[p]]); add(p, lab, x[1], x[2]) }
mCH <- sets[[1]]$fits[["psi(Dist.str)p(year)"]]; mHG <- sets[[2]]$fits[["psi(Elevation)p(year+Prec)"]]
addcoef(mCH, "CAPHYP all: psi(Dist.str)p(year)", c(Year = "p(year2015)", Dist.str = "psi(str)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(mHG, "HABGUT all: psi(Elevation)p(year+Prec)", c(Elevation = "psi(elev)", Year = "p(year2015)", Prec = "p(prec)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(sets[[3]]$fits[["psi(Elev)p(.)"]], "HABGUT 2014: psi(Elev)p(.)", c(Elevation = "psi(elev)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(sets[[4]]$fits[["psi(Elev)p(.)"]], "HABGUT 2015: psi(Elev)p(.)", c(Elevation = "psi(elev)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(sets[[5]]$fits[["psi(Dist.str)p(.)"]], "CAPHYP 2014: psi(Dist.str)p(.)", c(Dist.str = "psi(str)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(sets[[6]]$fits[["psi(Dist.imp)p(Prec)"]], "CAPHYP 2015: psi(Dist.imp)p(Prec)", c(Dist.imp = "psi(imp)", Prec = "p(prec)", psi_int = "psi(Int)", p_int = "p(Int)"))
addcoef(sets[[6]]$fits[["psi(Dist.str)p(Prec)"]], "CAPHYP 2015: psi(Dist.str)p(Prec)", c(Dist.str = "psi(str)", Prec = "p(prec)", psi_int = "psi(Int)", p_int = "p(Int)"))

# Detection by year (text p. 08): the top models at year 2014 / 2015, Prec at its mean (0), as the
# authors' scripts (newData with pluviocidad = 0).
for (tx in c("CAPHYP", "HABGUT")) {
  m <- if (tx == "CAPHYP") mCH else mHG
  nd <- data.frame(year = c("2014", "2015"), prec = 0)
  pr <- predict(m, type = "det", newdata = nd)
  add("p_2014", paste(tx, "top model"), pr$Predicted[1], pr$SE[1]); add("p_2015", paste(tx, "top model"), pr$Predicted[2], pr$SE[2])
  add("p_2014_se", paste(tx, "top model"), pr$SE[1]); add("p_2015_se", paste(tx, "top model"), pr$SE[2])
  # Mean (SD) of predicted occupancy over the sampled points (Methods p. 06; Abstract; Results p. 08)
  psi <- predict(m, type = "state")$Predicted
  add("psi_mean", paste(tx, "all points"), mean(psi)); add("psi_sd", paste(tx, "all points"), sd(psi))
  for (r in c("Punchina", "San Lorenzo")) {
    add("psi_mean", paste(tx, r), mean(psi[region == r])); add("psi_sd", paste(tx, r), sd(psi[region == r]))
  }
  # Naive numbers (Results p. 06)
  add("sites_detected", paste(tx, "data"), sum(rowSums(Y[[tx]]) > 0))
  add("detections", paste(tx, "data"), sum(Y[[tx]]))
  add("naive_occupancy", paste(tx, "data"), mean(rowSums(Y[[tx]]) > 0))
}
# Appendix 4 (p. 21, Tables SM5-SM8): logistic regression (glm, binomial) of detection at any of
# the four visits on each occupancy covariate, unstandardised (the printed slopes, e.g. elevation
# -0.004, are per metre); AICc with n = 70, df = number of coefficients.
raw_sc$pred <- as.numeric(pred)
for (tx in c("CAPHYP", "HABGUT")) {
  det <- as.integer(rowSums(Y[[tx]]) > 0)
  gl <- list("Detection ~ 1" = det ~ 1, "Detection ~ Dist.str" = det ~ str, "Detection ~ Forest" = det ~ forest,
             "Detection ~ Elevation" = det ~ elev, "Detection ~ Mosaic" = det ~ mosaic, "Detection ~ Dist.imp" = det ~ imp,
             "Detection ~ Depredation" = det ~ pred)
  for (nm in names(gl)) {
    g <- glm(gl[[nm]], family = binomial, data = cbind(raw_sc, det = det)); k <- length(coef(g))
    lab <- paste0(tx, " logistic: ", nm)
    add("df", lab, k); add("aicc", lab, AIC(g) + 2 * k * (k + 1) / (70 - k - 1))
    if ((tx == "CAPHYP" && nm == "Detection ~ Dist.str") || (tx == "HABGUT" && nm == "Detection ~ Elevation")) {
      s <- summary(g)$coefficients
      add("intercept", lab, s[1, 1], s[1, 2]); add("slope", lab, s[2, 1], s[2, 2]); add("slope_se", lab, s[2, 2])
    }
  }
}
# Appendix 7 (p. 24): the observed MacKenzie-Bailey chi-square of each top model (deterministic;
# the bootstrap p-value and c-hat are simulation-based and sit in unscored.csv).
add("chisq_obs", "CAPHYP all: psi(Dist.str)p(year)", AICcmodavg::mb.chisq(mCH, print.table = FALSE)$chi.square)
add("chisq_obs", "HABGUT all: psi(Elevation)p(year+Prec)", AICcmodavg::mb.chisq(mHG, print.table = FALSE)$chi.square)
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
# Convergence of the 2015 CAPHYP fits the appendix says did not converge
conv <- sapply(sets[[6]]$fits[c("psi(Dist.imp)p(Prec)", "psi(Dist.str)p(Prec)")], function(m) m@opt$convergence)
print(conv)
saveRDS(list(sets = sets), file.path(here, "fits.rds"))

gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Betancur, J. S., Morales-Rozo, A. & Parra, J. L. (2021). Occupancy of the Sooty Ant-Tanager (Habia gutturalis) and White-Mantled Barbet (Capito hypoleucus) in fragmented forests of the Central Andes in Colombia. Ornitología Colombiana 18: eA03.",
  paper_doi = "10.59517/oc.e383", tier = "easy", family = "occupancy", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " occu(); AICc with n = 70 sites"),
  models = c("CAPHYP: 11 single-season models (Table 1)", "HABGUT: 13 single-season models (Table 2)",
             "per-year model sets (Appendix 3, Tables SM1-SM4)"),
  authors_fit = "Single-season occupancy models (MacKenzie et al. 2002) in unmarked 0.10-2, detection/non-detection at 70 point counts over four visits (two consecutive days in June-July 2014 and in 2015) treated as one season. Detection models with constant occupancy chosen first (year, survey time as asin(sqrt(proportion of day)), temperature, previous-day precipitation), then six occupancy covariates added to the best detection model; models ranked by AICc. Appendix 3 repeats the analysis with each year's two visits alone.",
  we_fit = "unmarked::occu() on the eco table alone: counts turned into detections (y > 0), the same covariates rebuilt from eco columns (H.max from eco's survey time; predation as the maximum of the two years' nest counts; every covariate standardised as in the authors' scripts), the same model sets as Tables 1, 2, SM1 and SM3, AICc with n = 70 sites. Predicted occupancy averaged over the 70 points and over the 35 points of each impoundment (San Carlos = Punchiná).",
  data_check = data_check))
