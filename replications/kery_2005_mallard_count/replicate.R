#!/usr/bin/env Rscript
# Replication: Kery, Royle & Schmid (2005), Ecological Applications 15:1450-1461, the Mallard
# (Swiss MHB 2002), refit from the eco table.
# Targets (published.csv): Table 1 (AIC and N_total of four models; P* of the best model) and
# Appendix B, Table B1 (Ecological Archives A015-040-A2; coefficients, Np, AIC and N_quadrat of the
# best Poisson and the best negative binomial model with covariates).
# Models (Appendix B, top row of each mixture):
#   Poisson cov  lambda ~ length + elev + forest;  p ~ ivel + date + date^2 + date:elev + date^2:elev
#   NB cov       lambda ~ elev + forest;           p ~ date + date^2 + date:elev + date^2:elev
#   Poisson null, NB null: lambda ~ 1, p ~ 1
# The authors fit by nlm() on their own likelihood (Ecological Archives A015-040-S1, Nmixture.R),
# with the upper summation bound K = 100 (Poisson) and 200 (NB); NB is dnbinom(size = alpha, mu = lambda),
# the parameterisation unmarked uses. We use unmarked::pcount() with the same K.
# Data check: the eco table against the authors' own data file (mallard.data in Nmixture.R, read as
# text into replications/papers/kery_2005_mallard_data.json, never executed), cell by cell.
# Run from the repo root: Rscript replications/kery_2005_mallard_count/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "kery_2005_mallard_count"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 659, length(unique(d$unit)) == 235)

# ---- A. Everything the fit and the scored numbers use comes from the eco table alone. ----
# eco has rows only for the 235 surveyed quadrats (E4: no survey, no row), so the 4 never-surveyed
# quadrats of the source and their covariates are not in it (notShipped in __dataset.json).
u  <- sort(unique(d$unit))
nU <- length(u); stopifnot(nU == 235)
Y <- IV <- DT <- matrix(NA_real_, nU, 3)
idx <- cbind(match(d$unit, u), d$occasion)
Y[idx] <- d$y; IV[idx] <- d$obs_ivel_std; DT[idx] <- d$obs_date_doy_std
site <- d[!duplicated(d$unit), ]; site <- site[match(u, site$unit), ]
sc <- data.frame(elev = site$unit_elev, length = site$unit_length, forest = site$unit_forest)

umf <- unmarkedFramePCount(y = Y, siteCovs = sc, obsCovs = list(ivel = IV, date = DT))
pc <- function(f, mix, K) pcount(f, umf, mixture = mix, K = K, control = list(maxit = 1000))
fP0 <- pc(~1 ~ 1, "P", 100)
fN0 <- pc(~1 ~ 1, "NB", 200)
fP  <- pc(~ ivel + date + I(date^2) + date:elev + I(date^2):elev ~ length + elev + forest, "P", 100)
fN  <- pc(~ date + I(date^2) + date:elev + I(date^2):elev ~ elev + forest, "NB", 200)

# N_total = sum of lambda-hat over quadrats, N_quadrat its mean: over the 235 eco quadrats.
lam_eco <- function(f, nd = sc) predict(f, type = "state", newdata = nd)$Predicted
Ntot <- function(f) sum(lam_eco(f))

# ---- B. Checks against the authors' own data file. Nothing here enters a fit or a scored row. ----
# mallard.data from the authors' Nmixture.R (Ecological Archives A015-040-S1), read as text into
# JSON, never executed. Rows are the source's 239 quadrats; eco unit = row number.
a <- jsonlite::fromJSON("replications/papers/kery_2005_mallard_data.json")
num <- function(v) unlist(lapply(v, function(x) if (is.null(x)) NA else x))
A <- function(p) sapply(1:3, function(j) num(a[[paste0(p, j)]]))
aY <- A("count"); aIV <- A("ivel"); aDT <- A("date")
asc <- data.frame(elev = num(a$elev), length = num(a$length), forest = num(a$forest))
stopifnot(nrow(aY) == 239, sum(rowSums(!is.na(aY)) == 0) == 4, identical(u, which(rowSums(!is.na(aY)) > 0)),
          identical(is.na(Y), is.na(aY[u, ])), all(Y == aY[u, ], na.rm = TRUE),
          all(abs(IV - aIV[u, ]) < 1e-9, na.rm = TRUE), all(abs(DT - aDT[u, ]) < 1e-9, na.rm = TRUE),
          all(abs(as.matrix(sc) - as.matrix(asc[u, ])) < 1e-9))
message("eco table = the authors' mallard.data for the 235 surveyed quadrats: every count, NA pattern, date, effort and site covariate")
# The paper sums lambda over all 239 quadrats, including the 4 never surveyed. Their covariates exist
# only in the authors' file; these totals are reported in the notes, not scored.
Ntot239 <- function(f) sum(lam_eco(f, asc))

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
lab <- c(fP = "Poisson cov", fN = "NB cov", fP0 = "Poisson null", fN0 = "NB null")
fits <- list(fP = fP, fN = fN, fP0 = fP0, fN0 = fN0)
for (k in names(fits)) { add("aic", lab[[k]], fits[[k]]@AIC); add("N_total", lab[[k]], Ntot(fits[[k]])) }
add("N_quadrat", "Poisson cov", mean(lam_eco(fP))); add("N_quadrat", "NB cov", mean(lam_eco(fN)))
add("Np", "Poisson cov", length(coef(fP))); add("Np", "NB cov", length(coef(fN)))
# P*: cumulative detection over three surveys at mean covariates (all p covariates 0), 1 - (1 - p)^3,
# with a delta-method SE. Our first attempt (average over the realised survey design) gave 0.69;
# the mean-covariate form gives the published 0.88.
b0 <- coef(fN)[["p(Int)"]]; se0 <- sqrt(vcov(fN)["p(Int)", "p(Int)"]); pm <- plogis(b0)
add("P_star", "NB cov", 1 - (1 - pm)^3, 3 * (1 - pm)^2 * pm * (1 - pm) * se0)
add("P_star_se", "NB cov", 3 * (1 - pm)^2 * pm * (1 - pm) * se0)
cf <- function(f, nm) { b <- coef(f); s <- sqrt(diag(vcov(f))); i <- match(nm, names(b)); c(b[i], s[i]) }
mapP <- c(lam_const = "lam(Int)", lam_length = "lam(length)", lam_elev = "lam(elev)", lam_forest = "lam(forest)",
          p_const = "p(Int)", p_effort = "p(ivel)", p_date = "p(date)", p_date2 = "p(I(date^2))",
          p_date_elev = "p(date:elev)", p_date2_elev = "p(I(date^2):elev)")
mapN <- c(lam_const = "lam(Int)", log_alpha = "alpha(alpha)", lam_elev = "lam(elev)", lam_forest = "lam(forest)",
          p_const = "p(Int)", p_date = "p(date)", p_date2 = "p(I(date^2))",
          p_date_elev = "p(date:elev)", p_date2_elev = "p(I(date^2):elev)")
for (nm in names(mapP)) { x <- cf(fP, mapP[[nm]]); add(nm, "Poisson cov", x[1], x[2]) }
for (nm in names(mapN)) { x <- cf(fN, mapN[[nm]]); add(nm, "NB cov", x[1], x[2]) }
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
notes <- list(N_total_239_with_authors_covariates = sapply(fits, Ntot239),
              coef_names = list(poisson = names(coef(fP)), nb = names(coef(fN))))
print(notes)
saveRDS(list(fits = fits, notes = notes), file.path(here, "fits.rds"))

# N_total of the NB covariate model, recomputed from the paper's own Appendix B coefficients.
Ntot_pubcoef <- sum(exp(-1.47 - 0.92 * asc$elev - 0.81 * asc$forest))   # over 239, as the paper
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
gaps <- Filter(function(g) g$note != "NOTE_NB", gaps)
t239 <- sapply(fits, Ntot239); t235 <- sapply(fits, Ntot)
gaps <- c(list(list(rows = "N_total | all four models; N_quadrat | NB cov", cause = "eco_build", note = sprintf(paste0(
  "The paper's N_total sums lambda-hat over all 239 quadrats of the source, including 4 that were never surveyed. ",
  "eco has no rows for an unsurveyed quadrat (E4), so their covariates are not in the table (the build script lists them in notShipped), ",
  "and from eco alone the sum runs over 235 quadrats: %s. Adding the 4 quadrats' covariates from the authors' data file, and nothing else, gives %s ",
  "against the published 91.0, 103.7, 82.7, 112.5: three match to 0.1. The fourth (NB with covariates) is a gap in the paper itself: its own ",
  "Appendix B coefficients put into its formula give %.1f, not 103.7, and the summation bound K does not move it (100, 200, 400 give the same). ",
  "Fix on the eco side: ship unsurveyed units' covariates in a __units side table."),
  paste(sprintf("%.1f", t235[c("fP","fN","fP0","fN0")]), collapse = ", "),
  paste(sprintf("%.1f", t239[c("fP","fN","fP0","fN0")]), collapse = ", "), Ntot_pubcoef))), gaps)
write_result(here, ours = ours, gap_causes = gaps,
  meta = list(
  table = TABLE,
  paper = "Kéry, M., Royle, J. A. & Schmid, H. (2005). Modeling avian abundance from replicated counts using binomial mixture models. Ecological Applications 15(4), 1450-1461.",
  paper_doi = "10.1890/04-1120", tier = "easy", family = "N-mixture", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " pcount(), K = 100 (Poisson) / 200 (NB)"),
  models = unname(lab),
  authors_fit = "Binomial mixture (N-mixture) models fit by maximum likelihood with nlm() on the authors' own likelihood code (Ecological Archives A015-040-S1), Poisson and negative binomial abundance, up to three territory-mapping surveys per 1-km2 quadrat in 2002. Models compared by AIC; Table 1 gives the best model with and without covariates for each mixture, Appendix B the five best of each with their coefficients.",
  we_fit = "unmarked::pcount() on the eco table alone, widened to its 235 surveyed quadrats (counts, survey date and effort, site covariates), with the covariate sets of the top Poisson and the top negative binomial model in Appendix B and the same summation bounds; abundance totals from predict() summed over the 235 quadrats. The authors' data file is used only to check the eco table and, in the notes, to show what the 4 unsurveyed quadrats would add.",
  data_check = "The eco table equals the authors' own data file (mallard.data in their Nmixture.R) in every count, missing cell, survey date, survey effort and site covariate."))
