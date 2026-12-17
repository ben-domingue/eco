#!/usr/bin/env Rscript
# Replication: Smith & Goldberg (2020), Ecography 43(3):376-386, doi:10.1111/ecog.04743.
# Columbia spotted frog eDNA in the Great Basin: a multi-scale occupancy model (watershed psi >
# site theta > filter sample p) and a false-positive occupancy model for qPCR replicates.
#
# Targets (published.csv), all from the paper's PDF:
#   Table 2, p. 383: K, AICc and dAICc of the six top multi-scale models.
#   Results, pp. 382-383: false-positive rate per qPCR 0.023 (SE 0.004; 95% CI 0.016-0.033) from
#     654 filter samples with 504 positive qPCRs; 61 watersheds with 2-8 sites, 168 sites; 389
#     positive qPCRs in the multi-scale dataset; p = 0.78 (SE 0.03; 0.71-0.84) at the mean water
#     temperature 18.4 C; 660 samples at 220 sites; naive occupancy 0.37 (eDNA) and 0.20
#     (visual/dipnet; also in the abstract).
#   Table 1, p. 383: site counts and proportions by eDNA x visual/dipnet result.
#   Fig. 3 caption, p. 384: observed ranges of watershed precipitation and temperature.
# The supplement (Appendix 1, Tables A2-A4: covariate definitions, the 75-model set, coefficients)
# could not be retrieved (Wiley returns 403 to curl); its numbers are in excluded.csv.
#
# Models. Multi-scale: Nichols et al. (2008) in Program MARK 8.1 (not installed). Here the same
# likelihood with unmarked::goccu(): eco cluster_id = watershed (goccu "site", psi), unit = site
# within the watershed (goccu "primary period", phi = the paper's theta), occasion = filter sample
# (p). The likelihood is checked against a hand-written one below. Covariates as the paper names
# them: precip = unit_ws_ppt_mean, temp = unit_ws_temp_mean, streams = unit_ws_stream_length;
# veg = unit_emergent_veg_class (numeric, one parameter), water type = the three deposited
# indicators pond, stream, bpond (three parameters: K = 10 for the top model only with this
# coding, as Table 2 prints); water temp = unit_water_temp_c, pH = unit_ph. AICc uses MARK's
# default effective sample size for occupancy data, the number of encounter histories (61
# watersheds). False positive: unmarked::occuFP(), psi(.) fp(.) p(.) as printed on p. 380, on the
# companion eco table smith_2019_greatbasin_csf_qpcr: unit = filter sample, the three qPCR
# replicates as false-positive-possible occasions (type 2), the site-level visual/dipnet result as
# one certain occasion (type 1), p shared, as "p(.)" says.
#
# Data check: the eco tables against the deposited Smith_Goldberg_MARK_input.csv, the MARK input
# Smith_Goldberg_MARK.inp and the false-positive input (Dryad doi:10.5061/dryad.bk3j9kd6q), read as
# text, cell by cell. Nothing from those files enters a scored row; a diagnostic refit on the .inp
# histories is reported in gaps.json only.
# Run from the repo root: nice -n 15 Rscript replications/smith_2019_greatbasin_csf_edna/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "smith_2019_greatbasin_csf_edna"
TABLE_FP <- "smith_2019_greatbasin_csf_qpcr"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

# ---- A. Multi-scale data from the eco table ------------------------------------------------
d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 504, length(unique(d$unit)) == 168, length(unique(d$cluster_id)) == 61)
ws <- sort(unique(d$cluster_id)); M <- length(ws); T <- 8; J <- 3
d$slot <- as.integer(sub(".*_", "", d$unit)); d$w <- match(d$cluster_id, ws)
y <- matrix(NA_integer_, M, T * J); y[cbind(d$w, (d$slot - 1) * J + d$occasion)] <- d$y
s <- d[!duplicated(d$unit), ]
ysc <- data.frame(w = rep(1:M, each = T), slot = rep(1:T, M))
k2 <- match(paste(ysc$w, ysc$slot), paste(s$w, s$slot))
cv <- c(veg = "unit_emergent_veg_class", pond = "unit_pond", stream = "unit_stream", bpond = "unit_bpond",
        wtemp = "unit_water_temp_c", ph = "unit_ph")
for (v in names(cv)) ysc[[v]] <- s[[cv[[v]]]][k2]
stopifnot(identical(!is.na(ysc$veg), as.vector(t(!is.na(y[, seq(1, T * J, by = J)])))))   # a slot has covariates iff it has samples
ys <- ysc[, names(cv)]; ys[is.na(ys)] <- 0      # covariates of empty slots never enter the likelihood
wsd <- s[!duplicated(s$w), ]; wsd <- wsd[order(wsd$w), ]
sc <- data.frame(precip = wsd$unit_ws_ppt_mean, temp = wsd$unit_ws_temp_mean,
                 streams = wsd$unit_ws_stream_length, slope = wsd$unit_ws_slope)
umf <- unmarkedFrameGOccu(y = y, siteCovs = sc, yearlySiteCovs = ys, numPrimary = T)
th <- ~ veg + pond + stream + bpond
specs <- list(
  "psi(precip+temp) theta(veg+water type) p(water temp)"         = list(~precip + temp, ~wtemp),
  "psi(precip+temp+streams) theta(veg+water type) p(water temp)" = list(~precip + temp + streams, ~wtemp),
  "psi(precip+temp) theta(veg+water type) p(.)"                  = list(~precip + temp, ~1),
  "psi(precip+temp+streams) theta(veg+water type) p(.)"          = list(~precip + temp + streams, ~1),
  "psi(.) theta(veg+water type) p(water temp)"                   = list(~1, ~wtemp),
  "psi(precip+temp) theta(veg+water type) p(pH)"                 = list(~precip + temp, ~ph))
fits <- lapply(specs, function(f) goccu(f[[1]], th, f[[2]], umf, control = list(maxit = 2000)))
NESS <- 61
K <- sapply(fits, function(f) length(coef(f)))
aic <- sapply(fits, function(f) f@AIC)
aicc <- aic + 2 * K * (K + 1) / (NESS - K - 1)

# Hand-written likelihood of the top model: the goccu optimum is the MLE of the model as read.
Yr <- array(NA, c(M, T, J)); for (t in 1:T) for (k in 1:J) Yr[, t, k] <- y[, (t - 1) * J + k]
Mt <- function(v) matrix(ys[[v]], M, T, byrow = TRUE)
nll <- function(b) {
  psi <- plogis(cbind(1, sc$precip, sc$temp) %*% b[1:3])
  th_ <- plogis(b[4] + b[5] * Mt("veg") + b[6] * Mt("pond") + b[7] * Mt("stream") + b[8] * Mt("bpond"))
  p <- plogis(b[9] + b[10] * Mt("wtemp")); ll <- 0
  for (i in 1:M) { pr <- 1; anyd <- FALSE
    for (t in 1:T) { yy <- Yr[i, t, ]; if (all(is.na(yy))) next
      dd <- any(yy == 1); anyd <- anyd || dd
      pr <- pr * (th_[i, t] * prod(p[i, t]^yy * (1 - p[i, t])^(1 - yy)) + (1 - th_[i, t]) * (!dd)) }
    ll <- ll + log(psi[i] * pr + (1 - psi[i]) * (!anyd)) }
  -ll }
o <- optim(coef(fits[[1]]), nll, method = "BFGS", control = list(maxit = 2000, reltol = 1e-12))
stopifnot(abs(o$value - fits[[1]]@negLogLike) < 1e-4)
# Same optimum with standardised covariates (MARK users usually standardise; the MLE must not move).
z <- function(x, keep = rep(TRUE, length(x))) ifelse(keep, (x - mean(x[keep])) / sd(x[keep]), 0)
ysz <- ys; obs <- !is.na(ysc$veg); for (v in c("veg", "wtemp", "ph")) ysz[[v]] <- z(ys[[v]], obs)
umfz <- unmarkedFrameGOccu(y = y, siteCovs = as.data.frame(lapply(sc, z)), yearlySiteCovs = ysz, numPrimary = T)
aicz <- sapply(specs, function(f) goccu(f[[1]], th, f[[2]], umfz, control = list(maxit = 2000))@AIC)
stopifnot(max(abs(aicz - aic)) < 0.01)

# p at the paper's mean water temperature, 18.4 C, top model; delta-method SE on the logit scale.
bp <- coef(fits[[1]], "det"); Vp <- vcov(fits[[1]], "det"); xp <- c(1, 18.4)
eta <- sum(bp * xp); se_eta <- sqrt(drop(t(xp) %*% Vp %*% xp)); p184 <- plogis(eta)

# ---- B. False-positive data from the companion eco table ----------------------------------
q <- eco_fetch(TABLE_FP)
stopifnot(nrow(q) == 1512, length(unique(q$unit)) == 504, length(unique(q$cluster_id)) == 168)
u <- sort(unique(q$unit)); Yq <- matrix(NA_integer_, length(u), 3)
Yq[cbind(match(q$unit, u), q$occasion)] <- q$y
vis <- q$unit_visual_dipnet_detected[match(u, q$unit)]
umfFP <- unmarkedFrameOccuFP(y = cbind(vis, Yq), type = c(1, 3, 0))
fFP <- occuFP(detformula = ~1, FPformula = ~1, stateformula = ~1, data = umfFP)
bf <- coef(fFP, "fp"); sf <- SE(fFP)[["fp(Int)"]]; fp <- plogis(bf)
# method-specific p, for the notes only
meth <- matrix(rep(c("visual", "qpcr", "qpcr", "qpcr"), each = length(u)), length(u))
fFP2 <- occuFP(detformula = ~m, FPformula = ~1, stateformula = ~1,
               data = unmarkedFrameOccuFP(y = cbind(vis, Yq), obsCovs = list(m = meth), type = c(1, 3, 0)))
qs <- data.frame(site = q$cluster_id, y = q$y, vis = q$unit_visual_dipnet_detected)
site_e <- tapply(qs$y, qs$site, max); site_v <- tapply(qs$vis, qs$site, max)
nS <- length(site_e)
# the two tables describe the same 168 sites (not joinable): same number of eDNA-positive sites and qPCRs
stopifnot(sum(site_e) == sum(tapply(d$y, d$unit, max)), sum(Yq) == 389)

# ---- C. Checks against the authors' deposited files (text only; nothing here is scored) -----
# C1. The deposited CSV, the source of the eco table: equal cell by cell.
rdh <- function(h) t(sapply(h, function(x) { v <- strsplit(x, "")[[1]]; as.integer(ifelse(v == ".", NA, v)) }, USE.NAMES = FALSE))
csvf <- read.csv("replications/papers/smith_2019_dryad_MARK_input.csv", colClasses = "character", na.strings = ".")
stopifnot(nrow(csvf) == 61)
hc <- sapply(1:24, function(j) as.integer(csvf[[paste0("rep", j)]]))
stopifnot(identical(is.na(hc), is.na(y)), all(hc == y, na.rm = TRUE))
# C2. The deposited MARK input (Smith_Goldberg_MARK.inp), the file Program MARK read. Same
# watersheds in the same order, same covariates, but it is NOT a copy of the CSV: the detections
# differ in exactly four cells, in two watersheds (eco W22 site 3, samples 1 and 3; eco W53 site 2,
# samples 1 and 2), all 1 in the CSV and 0 in the .inp.
inp <- readLines("replications/papers/smith_2019_dryad_MARK.inp", warn = FALSE)
inp <- sub(";.*$", "", gsub("\r", "", inp)); inp <- inp[nzchar(trimws(inp))]
stopifnot(length(inp) == 61)
tok <- strsplit(trimws(inp), "[[:space:]]+")
hist <- rdh(sapply(tok, `[`, 1))
cov <- t(sapply(tok, function(x) suppressWarnings(as.numeric(x[-(1:2)]))))      # 4 + 10 x 8
stopifnot(ncol(cov) == 84, identical(is.na(hist), is.na(y)))
dif <- which(hist != y, arr.ind = TRUE); dif <- dif[order(dif[, 1], dif[, 2]), , drop = FALSE]
stopifnot(nrow(dif) == 4, all(dif[, 1] == c(22, 22, 53, 53)), all(dif[, 2] == c(7, 9, 4, 5)), all(y[dif] == 1), all(hist[dif] == 0))
stopifnot(all(abs(as.matrix(sc) - cov[, 1:4]) < 1e-9))
slotcov <- function(j) cov[, 4 + (j - 1) * 8 + 1:8]          # wt, pH, em_veg, live, ppt, temp, elev, pond, stream, bpond
for (pr in list(c(1, "wtemp"), c(2, "ph"), c(3, "veg"), c(8, "pond"), c(9, "stream"), c(10, "bpond"))) {
  a <- slotcov(as.integer(pr[1])); e <- matrix(ysc[[pr[2]]], M, T, byrow = TRUE)
  stopifnot(!anyNA(a[!is.na(e)]), all(abs(a - e) < 1e-9, na.rm = TRUE)) }   # .inp has one stray stream value in an empty slot (ignored by MARK)
# Diagnostic, reported in gaps.json only, never scored: the same six models on the .inp histories,
# eco covariates unchanged. This shows what the four cells do to Table 2.
umfI <- unmarkedFrameGOccu(y = hist, siteCovs = sc, yearlySiteCovs = ys, numPrimary = T)
fitsI <- lapply(specs, function(f) goccu(f[[1]], th, f[[2]], umfI, control = list(maxit = 2000)))
aiccI <- sapply(fitsI, function(f) f@AIC) + 2 * K * (K + 1) / (NESS - K - 1)
bI <- coef(fitsI[[1]], "det"); VI <- vcov(fitsI[[1]], "det"); etaI <- sum(bI * xp); seI <- sqrt(drop(t(xp) %*% VI %*% xp))
pI <- c(p = plogis(etaI), se = plogis(etaI) * (1 - plogis(etaI)) * seI, lcl = plogis(etaI - 1.96 * seI), ucl = plogis(etaI + 1.96 * seI))
fpf <- read.csv("replications/papers/smith_2019_dryad_fp_occu_input.csv", colClasses = "character")[, 1:5]
fpf <- fpf[nzchar(fpf[, 1]), ]; stopifnot(nrow(fpf) == 504)
site_ids <- unique(sub("_.*", "", fpf[, 1]))
fu <- sprintf("S%03d_%s", match(sub("_.*", "", fpf[, 1]), site_ids), sub(".*_", "", fpf[, 1]))
o2 <- match(u, fu); stopifnot(!anyNA(o2))
stopifnot(all(Yq == sapply(3:5, function(j) as.integer(fpf[o2, j]))), all(vis == (fpf[o2, 2] == "2")))
message("eco tables = the deposited CSV and false-positive input cell by cell; the MARK .inp differs from both in 4 detection cells")

# ---- D. Rows ------------------------------------------------------------------------------
rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
for (m in names(fits)) { add("K", m, K[[m]]); add("AICc", m, aicc[[m]]); add("dAICc", m, aicc[[m]] - min(aicc)) }
top <- names(fits)[1]
add("p_at_18.4C", top, p184, p184 * (1 - p184) * se_eta)
add("p_at_18.4C_se", top, p184 * (1 - p184) * se_eta)
add("p_at_18.4C_lcl", top, plogis(eta - 1.96 * se_eta)); add("p_at_18.4C_ucl", top, plogis(eta + 1.96 * se_eta))
add("mean_water_temp_c", "data", mean(s$unit_water_temp_c))
add("n_watersheds", "data", M); add("n_sites_multiscale", "data", nrow(s))
nper <- table(d$cluster_id) / 3; add("min_sites_per_watershed", "data", min(nper)); add("max_sites_per_watershed", "data", max(nper))
add("positive_qpcr_multiscale", "data", sum(Yq))
add("precip_min_mm", "data", 100 * min(sc$precip)); add("precip_max_mm", "data", 100 * max(sc$precip))
add("temp_min_c", "data", min(sc$temp)); add("temp_max_c", "data", max(sc$temp))
FPM <- "psi(.) fp(.) p(.) [occuFP]"
add("fp", FPM, fp, fp * (1 - fp) * sf); add("fp_se", FPM, fp * (1 - fp) * sf)
add("fp_lcl", FPM, plogis(bf - 1.96 * sf)); add("fp_ucl", FPM, plogis(bf + 1.96 * sf))
add("n_filter_samples_fp", "data", length(u)); add("positive_qpcr_fp", "data", sum(Yq))
add("n_sites_total", "data", nS); add("n_samples_total", "data", length(u))
add("naive_occ_edna", "data", mean(site_e)); add("naive_occ_visual", "data", mean(site_v))
tab <- c(`eDNA- visual+` = sum(site_e == 0 & site_v == 1), `eDNA+ visual-` = sum(site_e == 1 & site_v == 0),
         `eDNA+ visual+` = sum(site_e == 1 & site_v == 1), `eDNA- visual-` = sum(site_e == 0 & site_v == 0))
for (k in names(tab)) { add("table1_count", k, tab[[k]]); add("table1_prop", k, tab[[k]] / nS) }
ours <- do.call(rbind, rows); stopifnot(!anyNA(ours$ours))

notes <- list(aicc_on_inp_histories = aiccI, p_at_18.4C_on_inp = pI, aic = aic, aicc_n61 = aicc, aicc_n168 = aic + 2 * K * (K + 1) / (168 - K - 1),
              aicc_n504 = aic + 2 * K * (K + 1) / (504 - K - 1), neg2ll = 2 * sapply(fits, function(f) f@negLogLike),
              top_model_coef = coef(fits[[1]]), top_model_se = sqrt(diag(vcov(fits[[1]]))),
              fp_method_specific_p = c(fp = plogis(coef(fFP2, "fp")), p_qpcr = plogis(coef(fFP2, "det")[[1]]),
                                       p_visual = plogis(sum(coef(fFP2, "det")))))
print(notes)
saveRDS(list(fits = fits, fFP = fFP, fFP2 = fFP2, notes = notes), file.path(here, "fits.rds"))

gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
write_result(here, ours = ours, gap_causes = gaps,
  meta = list(
  table = TABLE,
  paper = "Smith, M. M. & Goldberg, C. S. (2020). Occupancy in dynamic systems: accounting for multiple scales and false positives using environmental DNA to inform monitoring. Ecography 43(3), 376-386.",
  paper_doi = "10.1111/ecog.04743", tier = "hard", family = "multi-scale occupancy; false-positive occupancy", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " goccu() (multi-scale, checked against a hand-written likelihood) and occuFP()"),
  models = c(names(fits), FPM),
  authors_fit = "Multi-scale occupancy (Nichols et al. 2008; watershed psi, site theta, filter-sample p) in Program MARK 8.1, 75 models ranked by AICc; false-positive rate per qPCR replicate from the Miller et al. (2011) model psi(.) fp(.) p(.) in unmarked on 654 filter samples with visual/dipnet surveys as unambiguous detections.",
  we_fit = "The six Table 2 models by goccu() on the eco multi-scale table (61 watersheds, 168 sites, 3 filter samples), with veg as one numeric covariate and water type as the three deposited indicators (pond, stream, bpond), AICc with n = 61 watersheds; the false-positive model by occuFP() on the companion eco qPCR table (504 filter samples of the same 168 sites), visual/dipnet as one certain occasion. Table 2 model weights need the 75-model set of Appendix 1, which could not be retrieved.",
  data_check = "The multi-scale eco table equals the deposited Smith_Goldberg_MARK_input.csv in every sample-level detection, empty site slot and covariate, and the qPCR eco table equals the deposited false-positive input in every replicate and visual/dipnet code. The authors' MARK input file in the same deposit (.inp) has the same covariates but differs from the CSV in four detection cells in two watersheds; refitting on those histories reproduces Table 2 (see gaps)."))
