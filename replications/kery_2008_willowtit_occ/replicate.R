#!/usr/bin/env Rscript
# Replication: Royle & Dorazio (2008), Hierarchical Modeling and Inference in Ecology, chapter 3
# (Academic Press, ISBN 978-0-12-374097-7): the Swiss MHB willow tit, 237 quadrats x 3 surveys,
# refit from the eco table.
# Targets (published.csv): Table 3.2 (six logistic regressions of first-survey presence on elevation,
# elevation^2 and forest, p. 95), the nlm output of the full model (p. 92) and the optimum
# elevation in SD units (p. 93); Table 3.8 (ten occupancy models fit by maximum likelihood to the
# zero-inflated multinomial likelihood of Panel 3.8, p. 116). Everything else the chapter prints
# about these data is in excluded.csv (Bayesian tables, raw-scale and all-Switzerland quantities).
# Models: section 3.1.1 fits the logistic regression with nlm() on the likelihood of Panel 3.1/3.2
# (first survey only, missing values contribute 0, starting values 0); we write that likelihood
# ourselves from the printed panel and call nlm() the same way. Table 3.8 is the ordinary
# site-occupancy likelihood (Panel 3.8), which is what unmarked::occu() maximises.
# Covariates: the book says elevation and forest (p. 87) and the survey covariates (p. 114: "we have
# standardized these covariates to have mean 0 and variance 1") are standardised. The eco table
# carries unmarked's widewt.csv values: elev and forest standardised over some set close to the 237
# quadrats (mean 0.008 and 0.0001, SD 1), survey intensity standardised over the 665 surveyed
# cells, survey date not (SD 1.6), route length not standardised (mean 1.6, SD 0.28). We
# standardise each one over the 237 eco quadrats (site covariates) or the 665 eco surveys
# (observation covariates), as the book says it did; nothing is inferred from the coefficients.
# Data check: the 21 quadrats of Table 3.1 (raw counts, elevation in m) are found in the eco
# table: same detection pattern, elevation within 5 m once eco's standardised elevation is put back
# on the book's scale (mean 1182.57 m, SD 646.33 m, p. 93).
# Run from the repo root: Rscript replications/kery_2008_willowtit_occ/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(data.table); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "kery_2008_willowtit_occ"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- as.data.table(eco_fetch(TABLE))
stopifnot(nrow(d) == 665, uniqueN(d$unit) == 237, all(d$y %in% 0:1), identical(sort(unique(d$occasion)), 1:3),
          !anyNA(d$obs_ivel_std), !anyNA(d$obs_date_doy_std))

# ---- A. Everything the fits and the scored numbers use comes from the eco table alone. ----
u <- sort(unique(d$unit)); M <- length(u)
Y <- IV <- DT <- matrix(NA_real_, M, 3); i <- cbind(match(d$unit, u), d$occasion)
Y[i] <- d$y; IV[i] <- d$obs_ivel_std; DT[i] <- d$obs_date_doy_std
s <- d[!duplicated(unit)][match(u, unit)]
std <- function(x) (x - mean(x, na.rm = TRUE)) / sd(x, na.rm = TRUE)
elev <- std(s$unit_elev); forest <- std(s$unit_forest); len <- std(s$unit_length)
intensity <- matrix(std(as.vector(IV)), M); date <- matrix(std(as.vector(DT)), M)
z <- Y[, 1]
stopifnot(sum(!is.na(z)) == 237, sum(z) == 67)

# ---- B. Check against the book's Table 3.1 (p. 88). Nothing here enters a fit or a scored row. ----
t31 <- data.frame(r1 = c(0,0,0,0,0,0,1,0,0,0,0,0,1,0,1,1,0,2,2,14,6), r2 = c(0,0,0,0,0,1,0,0,0,1,0,1,0,0,0,2,0,4,3,13,6),
                  r3 = c(0,0,0,0,0,NA,1,0,0,2,0,1,0,NA,NA,2,0,3,1,9,8),
                  elev = c(910,540,450,470,470,1880,1400,470,830,1950,1660,1210,380,1840,1910,1630,1540,1340,1410,2030,1880))
elev_m <- elev * 646.33 + 1182.57
hits <- sapply(seq_len(nrow(t31)), function(k) {
  pat <- as.numeric(t31[k, 1:3] > 0)
  sum(apply(Y, 1, function(r) identical(is.na(r), is.na(pat)) && all(r == pat, na.rm = TRUE)) & abs(elev_m - t31$elev[k]) <= 5)
})
print(hits)
stopifnot(all(hits >= 1))
message("Table 3.1: all 21 quadrats found in the eco table (detection pattern and elevation within 5 m on the book's scale)")

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- C. Table 3.2: logistic regression on the first survey, nlm() on the Panel 3.2 likelihood. ----
lik <- function(parms, vars) {
  tmp <- c(const = 0, elev1 = 0, elev2 = 0, forest = 0); tmp[vars] <- parms
  probs <- plogis(tmp[1] + tmp[2] * elev + tmp[3] * elev^2 + tmp[4] * forest)
  l <- rep(0, length(z)); t <- log(dbinom(z, 1, probs)); l[!is.na(z)] <- t[!is.na(z)]
  -sum(l)
}
lr_vars <- list(LR1 = c("const", "elev1", "elev2", "forest"), LR2 = c("const", "elev1", "elev2"),
                LR3 = c("const", "elev1", "forest"), LR4 = c("const", "elev1"), LR5 = c("const", "forest"), LR6 = "const")
pn <- c(const = "intercept", elev1 = "elev", elev2 = "elev2", forest = "forest")
lr_nll <- c()
for (m in names(lr_vars)) {
  v <- lr_vars[[m]]
  o <- nlm(function(p) lik(p, v), rep(0, length(v)), hessian = TRUE)
  se <- sqrt(diag(solve(o$hessian)))
  for (k in seq_along(v)) add(pn[[v[k]]], m, o$estimate[k], se[k])
  add("np", m, length(v)); add("aic", m, 2 * o$minimum + 2 * length(v))
  lr_nll[m] <- o$minimum
  if (m == "LR1") {
    add("loglik_neg", "LR1 (nlm)", o$minimum)
    for (k in seq_along(v)) add(pn[[v[k]]], "LR1 (nlm)", o$estimate[k], se[k])
    # p. 93 computes the optimum from the coefficients rounded to 3 decimals: -(1.847)/(2 * -1.061).
    add("elev_opt_std", "LR1", -round(o$estimate[2], 3) / (2 * round(o$estimate[3], 3)))
  }
}

# ---- D. Table 3.8: occupancy models by maximum likelihood (unmarked::occu). ----
umf <- unmarkedFrameOccu(y = Y, siteCovs = data.frame(elev = elev, forest = forest, length = len),
                         obsCovs = list(intensity = intensity, date = date))
om <- list(
  OM1 = "~1 ~ elev + I(elev^2) + forest",
  OM2 = "~1 ~ elev + I(elev^2) + forest + length",
  OM3 = "~ intensity ~ elev + I(elev^2) + forest + length",
  OM4 = "~ intensity + date ~ elev + I(elev^2) + forest + length",
  OM5 = "~ intensity + date + I(date^2) ~ elev + I(elev^2) + forest + length",
  OM6 = "~1 ~ elev + forest",
  OM7 = "~ intensity ~ 1",
  OM8 = "~ intensity + date ~ 1",
  OM9 = "~ intensity + date + I(date^2) ~ 1",
  OM10 = "~ intensity + date + I(date^2) ~ length")
cn <- c("p(Int)" = "p_int", "p(intensity)" = "p_intensity", "p(date)" = "p_date", "p(I(date^2))" = "p_date2",
        "psi(Int)" = "psi_int", "psi(elev)" = "psi_elev", "psi(I(elev^2))" = "psi_elev2", "psi(forest)" = "psi_forest",
        "psi(length)" = "psi_length")
om_fits <- list()
for (m in names(om)) {
  f <- occu(as.formula(om[[m]]), umf)
  b <- coef(f); se <- sqrt(diag(vcov(f)))
  for (k in names(b)) add(cn[[k]], m, b[[k]], se[[k]])
  add("aic", m, f@AIC)
  om_fits[[m]] <- f
}
add("n_quadrats", "data", M)
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))

# Notes (not scored): the covariates exactly as eco ships them (no re-standardising), and the
# book's AIC convention for Table 3.2 (negative log-likelihood + 2 np).
umf0 <- unmarkedFrameOccu(y = Y, siteCovs = data.frame(elev = s$unit_elev, forest = s$unit_forest, length = s$unit_length),
                          obsCovs = list(intensity = IV, date = DT))
asis <- lapply(om, function(fm) { f <- occu(as.formula(fm), umf0); c(coef(f), aic = f@AIC) })
# Route length on the km scale: Table 3.7 prints length in km; eco's unit_length (mean 1.6, SD 0.28,
# range log 1.2 to log 9.4) looks like log km. exp() of it, standardised, refit: a note, not scored.
umfk <- umf; sck <- siteCovs(umfk); sck$length <- std(exp(s$unit_length)); siteCovs(umfk) <- sck
km <- lapply(om[c("OM2", "OM3", "OM4", "OM5", "OM10")], function(fm) { f <- occu(as.formula(fm), umfk); c(coef(f), aic = f@AIC) })
notes <- list(lr_nll = lr_nll, om_length_km = km, lr_aic_book_convention = lr_nll + 2 * lengths(lr_vars),
              om_as_shipped = asis, om_aic = sapply(om_fits, function(f) f@AIC),
              length_scale = c(mean = mean(s$unit_length), sd = sd(s$unit_length)))
print(notes)
saveRDS(list(om_fits = om_fits, notes = notes), file.path(here, "fits.rds"))

gaps <- if (file.exists(file.path(here, "gaps.json"))) fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE) else list()
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Royle, J. A. & Dorazio, R. M. (2008). Hierarchical Modeling and Inference in Ecology: The Analysis of Data from Populations, Metapopulations and Communities. Academic Press, London. Chapter 3, Modeling species occurrence. ISBN 978-0-12-374097-7.",
  paper_doi = "", tier = "easy", family = "occupancy", eco_version = ECO_VERSION,
  engine = paste0("stats::nlm() on the book's Panel 3.2 likelihood (logistic regression); unmarked ", packageVersion("unmarked"), " occu()"),
  models = c(names(lr_vars), names(om)),
  authors_fit = "Maximum likelihood with nlm() on likelihoods written in R (Panels 3.1, 3.2, 3.8): six logistic regressions of first-survey presence on standardised elevation, elevation^2 and forest (Table 3.2), and ten site-occupancy models (zero-inflated multinomial) with survey intensity, date and date^2 on detection and elevation, elevation^2, forest and route length on occurrence (Table 3.8). 237 quadrats, up to 3 surveys each.",
  we_fit = "From the eco table alone: the Panel 3.2 likelihood written from the printed panel and maximised with nlm() from zeros for Table 3.2; unmarked::occu() for Table 3.8. Every covariate standardised over the eco quadrats (site covariates) or surveys (observation covariates), as the book states it standardised them.",
  data_check = "The 21 quadrats of Table 3.1 are all found in the eco table: same detection pattern over the three surveys (counts > 0 as 1, missing surveys missing) and elevation within 5 m once eco's standardised elevation is rescaled with the book's mean and SD (p. 93)."))
