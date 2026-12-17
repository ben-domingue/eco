#!/usr/bin/env Rscript
# Replication: Kery, Royle & Schmid (2005), Ecological Applications 15:1450-1461, the Mallard
# (Swiss MHB 2002), refit from the eco table.
# Targets (published.csv): every number the paper prints about the Mallard. Table 1 (AIC, SSE,
# N_total, N_quadrat, N_mapping, ratio, P*), and all ten Mallard models of Appendix B, Table B1
# (Ecological Archives A015-040-A2: coefficients, Np, AIC, dAIC, N_quadrat), parsed from the archived
# HTML into appendixB_models.json. Bootstrap p-values and CIs: unscored.csv. Other species: excluded.csv.
# Models: Appendix B's five best Poisson (Poisson B1-B5) and five best NB (NB B1-B5) mixtures, and the
# two null models of Table 1. Table 1's covariate models are B1 of each mixture.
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
TERMS <- c(lam_length = "length", lam_elev = "elev", lam_elev2 = "I(elev^2)", lam_forest = "forest",
           p_effort = "ivel", p_date = "date", p_date2 = "I(date^2)", p_date_elev = "date:elev", p_date2_elev = "I(date^2):elev")
B <- jsonlite::fromJSON(file.path(here, "appendixB_models.json"), simplifyVector = FALSE)
form <- function(m) {
  lt <- unlist(TERMS[intersect(names(TERMS), grep("^lam_", names(m$coef), value = TRUE))])
  pt <- unlist(TERMS[intersect(names(TERMS), grep("^p_", names(m$coef), value = TRUE))])
  as.formula(paste("~", if (length(pt)) paste(pt, collapse = " + ") else "1", "~", if (length(lt)) paste(lt, collapse = " + ") else "1")) }
fits <- list()
for (m in B) fits[[m$label]] <- pc(form(m), if (m$mixture == "NB") "NB" else "P", if (m$mixture == "NB") 200 else 100)
fits[["Poisson null"]] <- pc(~1 ~ 1, "P", 100)
fits[["NB null"]]      <- pc(~1 ~ 1, "NB", 200)
fP <- fits[["Poisson B1"]]; fN <- fits[["NB B1"]]
for (m in B) stopifnot(length(coef(fits[[m$label]])) == as.integer(m$Np))   # Np as printed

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
COEF <- c(lam_const = "lam(Int)", log_alpha = "alpha(alpha)", lam_length = "lam(length)", lam_elev = "lam(elev)",
          lam_elev2 = "lam(I(elev^2))", lam_forest = "lam(forest)", p_const = "p(Int)", p_effort = "p(ivel)",
          p_date = "p(date)", p_date2 = "p(I(date^2))", p_date_elev = "p(date:elev)", p_date2_elev = "p(I(date^2):elev)")
# SSE: the observed sum of squared errors of the counts about their fitted expectation lambda_i p_ij,
# the paper's bootstrap fit statistic (Table 1; p. 1453).
sse <- function(f) { lam <- predict(f, type = "state")$Predicted
  p <- matrix(predict(f, type = "det")$Predicted, ncol = 3, byrow = TRUE)
  sum((Y - lam * p)^2, na.rm = TRUE) }
for (k in names(fits)) {
  f <- fits[[k]]
  add("aic", k, f@AIC); add("np", k, length(coef(f)))
  add("N_total", k, Ntot(f)); add("N_quadrat", k, mean(lam_eco(f))); add("sse", k, sse(f))
  for (nm in names(COEF)) { b <- coef(f); if (COEF[[nm]] %in% names(b)) {
    add(nm, k, b[[COEF[[nm]]]], sqrt(diag(vcov(f)))[[COEF[[nm]]]]) } }
}
for (mix in c("Poisson", "NB")) { a5 <- sapply(paste(mix, paste0("B", 1:5)), function(k) fits[[k]]@AIC)
  for (k in names(a5)) add("dAIC", k, a5[[k]] - min(a5)) }
# P*: cumulative detection over three surveys at mean covariates (all p covariates 0), 1 - (1 - p)^3,
# with a delta-method SE; the mean-covariate form reproduces the published value.
b0 <- coef(fN)[["p(Int)"]]; se0 <- sqrt(vcov(fN)["p(Int)", "p(Int)"]); pm <- plogis(b0)
add("P_star", "NB B1", 1 - (1 - pm)^3); add("P_star_se", "NB B1", 3 * (1 - pm)^2 * pm * (1 - pm) * se0)
# N_mapping (not scored): the conventional territory-mapping density, "the mean number of territories detected per
# surveyed quadrat" (p. 1452). The deposit has per-survey counts, not the mapping result; the largest
# count per quadrat is the closest quantity the eco table holds.
# (N_mapping is excluded: see excluded.csv.)
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
notes <- list(N_total_239_with_authors_covariates = sapply(fits, Ntot239),
              N_quadrat_239 = sapply(fits, function(f) mean(lam_eco(f, asc))))
print(notes)
saveRDS(list(fits = fits, notes = notes), file.path(here, "fits.rds"))

# N_total of the NB covariate model, recomputed from the paper's own Appendix B coefficients.
Ntot_pubcoef <- sum(exp(-1.47 - 0.92 * asc$elev - 0.81 * asc$forest))   # over 239, as the paper
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
gaps <- Filter(function(g) g$note != "NOTE_NB", gaps)
t239 <- sapply(fits, Ntot239); t235 <- sapply(fits, Ntot)
t239 <- c(fP = t239[["Poisson B1"]], fN = t239[["NB B1"]], fP0 = t239[["Poisson null"]], fN0 = t239[["NB null"]])
t235 <- c(fP = t235[["Poisson B1"]], fN = t235[["NB B1"]], fP0 = t235[["Poisson null"]], fN0 = t235[["NB null"]])
# SSE candidates, for the note: every statistic of observed vs expected counts tried.
E_of <- function(m) { lam <- predict(m, type = "state")$Predicted; p <- matrix(predict(m, type = "det")$Predicted, ncol = 3, byrow = TRUE); lam * p }
sse_c <- sapply(c("Poisson B1", "NB B1", "Poisson null", "NB null"), function(k) { E <- E_of(fits[[k]])
  c(sse = sum((Y - E)^2, na.rm = TRUE), ft = sum((sqrt(Y) - sqrt(E))^2, na.rm = TRUE), chi = sum((Y - E)^2 / E, na.rm = TRUE)) })
q239 <- sapply(names(fits), function(k) mean(lam_eco(fits[[k]], asc)))
pubq <- c("Poisson B1" = .38, "Poisson B2" = .39, "Poisson B3" = .41, "Poisson B4" = .42, "Poisson B5" = .37,
          "NB B1" = .43, "NB B2" = .43, "NB B3" = .42, "NB B4" = .42, "NB B5" = .46)
gaps <- c(list(
  list(rows = "sse, Table 1 models", cause = "unstated_choice", note = sprintf(paste0(
    "The paper calls its fit statistic the sum of squared errors but does not define it. No statistic of the observed counts against their fitted expectation lambda_i p_ij can reproduce it: ",
    "the Poisson and negative binomial null models fit the same expected count, so any such statistic is equal for the two (ours: SSE %.2f and %.2f; Freeman-Tukey %.2f and %.2f; ",
    "chi-square %.1f and %.1f), while the paper prints 86.89 and 67.57. The paper's statistic must use something beyond the expected counts, such as estimated site abundances. ",
    "For the covariate models our SSE is %.1f (Poisson) and %.1f (NB) against 61.53 and 60.15."),
    sse_c["sse", "Poisson null"], sse_c["sse", "NB null"], sse_c["ft", "Poisson null"], sse_c["ft", "NB null"], sse_c["chi", "Poisson null"], sse_c["chi", "NB null"],
    sse_c["sse", "Poisson B1"], sse_c["sse", "NB B1"])),
  list(rows = "N_quadrat, Appendix B models", cause = "eco_build", note = paste0(
    "Same cause as N_total: the paper averages over all 239 quadrats. Over the 239, with the 4 unsurveyed quadrats' covariates from the authors' file: ",
    paste(sprintf("%s %.3f (published %.2f)", names(pubq), q239[names(pubq)], pubq), collapse = "; "), "."))),
  list(list(rows = "N_total and N_quadrat, all models", cause = "eco_build", note = sprintf(paste0(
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
  models = names(fits),
  authors_fit = "Binomial mixture (N-mixture) models fit by maximum likelihood with nlm() on the authors' own likelihood code (Ecological Archives A015-040-S1), Poisson and negative binomial abundance, up to three territory-mapping surveys per 1-km2 quadrat in 2002. Models compared by AIC; Table 1 gives the best model with and without covariates for each mixture, Appendix B the five best of each with their coefficients.",
  we_fit = "unmarked::pcount() on the eco table alone, widened to its 235 surveyed quadrats (counts, survey date and effort, site covariates), with the covariate set of each of the ten Mallard models in Appendix B and the two null models of Table 1, and the same summation bounds; abundance totals from predict() summed over the 235 quadrats. The authors' data file is used only to check the eco table and, in the notes, to show what the 4 unsurveyed quadrats would add.",
  data_check = "The eco table equals the authors' own data file (mallard.data in their Nmixture.R) in every count, missing cell, survey date, survey effort and site covariate."))
