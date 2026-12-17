#!/usr/bin/env Rscript
# Replication: Chandler, King & DeStefano (2009), The Auk 126(1):186-197, Alder Flycatcher (ALFL),
# refit from the eco table.
# Targets (published.csv): Table 3, p. 191, ALFL column (model-averaged coefficients and SE), and
# Table 2, p. 191 (ALFL: one model, lambda(Y+FA1+FA2) p(t*d), 8 parameters, w = 0.99, so the
# model average is in effect that model).
# The paper's model (pp. 188-189): binomial (repeated-count) N-mixture, Poisson abundance, fit by
# nlm() on the authors' own likelihood, 89 plots in 37 beaver meadows, three 10-min counts per plot
# per season, 2005 and 2006; lambda on a log link with year (Y) and the first two factor-analysis
# gradients of 23 microhabitat variables (FA1 = vertical structure, FA2 = emergent -> woody
# composition; Fig. 2, p. 188, and Results p. 189); p on a logit link with time of day, date and
# their interaction.
# What eco holds (data/chandler_2009_alfl_removal.R): the unmarked package's alfl files, 50 plots in
# 2005, survey 1 only, collapsed to individuals first detected in each of three 5-min intervals
# (multinomial_cell, removal), with raw woody cover and structure (no factor scores) and survey-1
# time and date. One survey per plot cannot carry the paper's repeated-count model, so the eco fit
# is the removal model on the same covariate roles:
#   lambda ~ struct + woody  (struct for FA1, woody for FA2: the variables that load on each factor
#                             in Fig. 2), p ~ time * date; all four standardised over the 50 plots.
# Year has no eco counterpart (one year): its row is not scored.
# Data check: the eco table against the deposited files (unmarked csv/alfl.csv, csv/alflCovs.csv,
# read with read.csv, nothing executed). Those files also hold surveys 2 and 3, which eco does not
# ship; a repeated-count fit on them is reported in the notes only, never scored.
# Run from the repo root: Rscript replications/chandler_2009_alfl_removal/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "chandler_2009_alfl_removal"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 150, length(unique(d$unit)) == 50, all(d$taxon == "EMPALN"), sum(d$y) == 50)

# ---- A. The fit: eco table alone. ----
umf <- eco_to_mpois(d, type = "removal")
sc  <- siteCovs(umf)
z   <- function(x) as.numeric(scale(x))
siteCovs(umf) <- data.frame(struct = z(sc$struct), woody = z(sc$woody),
                            t = z(sc$time_survey1), d = z(sc$date_survey1))
fit <- multinomPois(~ t * d ~ struct + woody, umf)

# ---- B. Check against the deposited files. Nothing here enters the fit or a scored row. ----
a  <- read.csv(system.file("csv", "alfl.csv", package = "unmarked"))
cv <- read.csv(system.file("csv", "alflCovs.csv", package = "unmarked"), row.names = 1)
u  <- rownames(getY(umf))
stopifnot(setequal(u, rownames(cv)), nrow(a) == 98, all(table(a$survey) == c(50, 31, 17)))
a1 <- a[a$survey == 1, ]
first <- with(a1, ifelse(interval1 == 1, 1L, ifelse(interval2 == 1, 2L, 3L)))
Ydep <- t(sapply(u, function(s) tabulate(first[a1$id == s], 3)))
stopifnot(all(getY(umf) == Ydep),
          all(abs(sc$woody - cv[u, "woody"]) < 1e-9), all(abs(sc$struct - cv[u, "struct"]) < 1e-9),
          all(abs(sc$time_survey1 - cv[u, "time.1"]) < 1e-9), all(sc$date_survey1 == cv[u, "date.1"]))
message("eco table = the deposited alfl.csv survey 1 (first-detection interval counts, 50 plots) and alflCovs.csv covariates")

# The missing piece, notes only: the paper's repeated-count model on the deposit's three surveys
# (counts of individuals per survey), same covariate roles, standardised the same way.
Y3 <- sapply(1:3, function(s) tabulate(match(a$id[a$survey == s], u), length(u)))
zm <- function(m) (m - mean(m)) / sd(m)
tt <- as.matrix(cv[u, paste0("time.", 1:3)]); dd <- as.matrix(cv[u, paste0("date.", 1:3)])
u3 <- unmarkedFramePCount(y = Y3, siteCovs = data.frame(struct = z(cv[u, "struct"]), woody = z(cv[u, "woody"])),
                          obsCovs = list(t = zm(tt), d = zm(dd)))
pc <- pcount(~ t * d ~ struct + woody, u3, K = 50)
stopifnot(abs(pc@AIC - pcount(~ t * d ~ struct + woody, u3, K = 100)@AIC) < 1e-6)

# ---- C. Scored rows. ----
cf <- function(f, nm) { b <- coef(f); s <- sqrt(diag(vcov(f))); c(b[[nm]], s[[nm]]) }
map <- c(lam_int = "lambda(Int)", lam_FA1 = "lambda(struct)", lam_FA2 = "lambda(woody)",
         p_int = "p(Int)", p_date = "p(d)", p_time = "p(t)", p_time_date = "p(t:d)")
M <- "lambda(Y+FA1+FA2) p(t*d)"
rows <- lapply(names(map), function(k) { x <- cf(fit, map[[k]]); data.frame(param = k, model = M, ours = x[1], ours_se = x[2]) })
rows <- c(rows, lapply(names(map), function(k) data.frame(param = paste0(k, "_se"), model = M, ours = cf(fit, map[[k]])[2], ours_se = NA)))
rows <- c(rows, list(data.frame(param = "Np", model = M, ours = length(coef(fit)), ours_se = NA)))
# Nagelkerke (1991) R2 against the intercept-only model (lambda ~ 1, p ~ 1), n = number of plots.
# The paper names the index (Table 2, note b) but not its null model or n: this is our reading.
fit0 <- multinomPois(~ 1 ~ 1, umf)
ll <- -fit@negLogLike; ll0 <- -fit0@negLogLike; n <- nrow(getY(umf))
r2 <- (1 - exp(2 / n * (ll0 - ll))) / (1 - exp(2 / n * ll0))
rows <- c(rows, list(data.frame(param = "R2_Nagelkerke", model = M, ours = r2, ours_se = NA)))
# Table 1 summary statistics for the two microhabitat variables eco carries (over eco's 50 plots;
# the paper's are over 89). woody is a proportion in eco, percent in the paper: x 100.
T1 <- "Table 1 (plot summaries)"
sm <- function(v, nm) lapply(c(mean = "mean", sd = "sd", min = "min", max = "max"), function(f)
  data.frame(param = paste0(nm, "_", f), model = T1, ours = get(f)(v), ours_se = NA))
rows <- c(rows, sm(sc$struct, "str"), sm(100 * sc$woody, "woodyU"))
ours <- do.call(rbind, rows); rownames(ours) <- NULL
stopifnot(!anyNA(ours$ours))

pcm <- c(lam_int = "lam(Int)", lam_FA1 = "lam(struct)", lam_FA2 = "lam(woody)",
         p_int = "p(Int)", p_date = "p(d)", p_time = "p(t)", p_time_date = "p(t:d)")
pcv <- t(sapply(pcm, function(nm) cf(pc, nm)))
fmt <- function(m) paste(sprintf("%s %.2f (%.2f)", rownames(m), m[, 1], m[, 2]), collapse = ", ")
p_int15 <- 1 - (1 - plogis(coef(fit)[["p(Int)"]]))^3
print(round(pcv, 3))

gaps <- list(
  list(rows = "lam_int, lam_FA1, lam_FA2, p_int, p_date, p_time, p_time_date and their _se rows, R2_Nagelkerke | lambda(Y+FA1+FA2) p(t*d)", cause = "eco_build",
       note = sprintf(paste0(
    "The paper fits a repeated-count N-mixture model: p is the probability of detecting a bird on one survey, estimated from three surveys per plot. ",
    "eco ships survey 1 only (notShipped: surveys_2_and_3), as within-survey removal counts, so from eco alone the model is a removal model and p is ",
    "detection in one 5-min interval of one count, a different quantity (intercept %.2f on the logit scale, %.2f for the whole count); the scored rows are that fit. ",
    "The deposited files hold surveys 2 and 3. The paper's model on all three surveys of the deposit (counts of individuals per survey, same covariates, pcount, K = 50) gives %s. ",
    "Its detection slopes all fall within the published SE of the paper's t, d and t*d (-0.46, -0.74, -0.27), and woody lands within the SE of FA2: the deposit carries the paper's detection signal, and eco's survey-1 cut loses it. ",
    "Fix on the eco side: ship all three surveys (a gmultmix table with period = survey, or survey totals as counts)."),
    coef(fit)[["p(Int)"]], qlogis(p_int15), fmt(pcv))),
  list(rows = "lam_int, lam_FA1, lam_FA2, p_int, Np | lambda(Y+FA1+FA2) p(t*d)", cause = "data_subset",
       note = sprintf(paste0(
    "The deposit (the unmarked package's alfl files) is not the paper's data set: 50 plots in 2005, against 89 plots in 37 meadows in 2005 and 2006 (p. 189), ",
    "and it carries two raw microhabitat variables (woody cover, structure) instead of scores from the paper's factor analysis of 23 variables (p. 189), which cannot be rebuilt from it. ",
    "We use structure for FA1 and woody cover for FA2, the variables that load on each factor in Fig. 2; the paper's coefficients are per unit of factor score, ours per SD of the raw variable. ",
    "With one year there is no year effect: the paper's Y (-0.33, SE 0.17) is not scored, and our model has %d parameters against the paper's 8. ",
    "The package's own documentation describes 15-min counts in three 5-min intervals; the paper reports 10-min counts (p. 188). ",
    "The paper's lambda intercept is for the reference year and plots at factor score 0; ours is for 2005 at the mean of the 50 plots."),
    length(coef(fit)))),
  list(rows = "str_*, woodyU_* | Table 1 (plot summaries)", cause = "data_subset",
       note = sprintf(paste0(
    "Table 1 summarises 89 plots; eco (the deposit) has 50 of them. Over those 50, structure is mean %.2f, SD %.2f, range %.2f-%.2f (paper 8.3, 3.2, 2.1-20.1) and woody cover, ",
    "a proportion in eco taken x 100 for the paper's percent, mean %.1f, SD %.1f, range %.0f-%.0f (paper 33.1, 21.9, 0.0-85.0). The deposit's woody is read as the paper's woodyU (woody < 3 m); the package does not say which of the paper's woody variables it is. ",
    "The two extremes that match (structure maximum 20.1, woody minimum 0) are consistent with the 50 plots being a subset of the 89."),
    mean(sc$struct), sd(sc$struct), min(sc$struct), max(sc$struct), 100 * mean(sc$woody), 100 * sd(sc$woody), 100 * min(sc$woody), 100 * max(sc$woody))),
  list(rows = "R2_Nagelkerke, lam_FA2_se | lambda(Y+FA1+FA2) p(t*d)", cause = "unstated_choice",
       note = sprintf(paste0("The paper names Nagelkerke's (1991) index but not its null model or sample size; ours is against lambda ~ 1, p ~ 1 with n = 50 plots: %.3f. ",
    "lam_FA2_se matches only because the paper prints it to one decimal (0.1); ours is %.3f."), r2, cf(fit, "lambda(woody)")[2])),
  list(rows = "p_time, p_date, p_time_date | lambda(Y+FA1+FA2) p(t*d)", cause = "unstated_choice",
       note = "The paper does not say how time of day and date were scaled; we standardise both (mean 0, SD 1 over the 50 plots, or over the 150 surveys in the three-survey fit in the notes)."))
write_json(gaps, file.path(here, "gaps.json"), auto_unbox = TRUE, pretty = TRUE)

write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Chandler, R. B., King, D. I. & DeStefano, S. (2009). Scrub-shrub bird habitat associations at multiple spatial scales in beaver meadows in Massachusetts. The Auk 126(1), 186-197.",
  paper_doi = "10.1525/auk.2009.08083", tier = "easy", family = "N-mixture (removal)", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " multinomPois(), removal"),
  models = I(M),
  authors_fit = "Binomial (repeated-count) N-mixture models, Poisson abundance, fit by maximum likelihood with nlm() in R 2.5.1, three 10-min point counts per plot per season at 89 plots in 37 beaver meadows, 2005 and 2006; lambda modelled on year, factor-analysis gradients of microhabitat (FA1 structure, FA2 composition) and patch and landscape variables, p on time of day, date, observer and time x date; models ranked by AICc and model-averaged. For ALFL one model holds w = 0.99: lambda(Y+FA1+FA2) p(t*d).",
  we_fit = "unmarked::multinomPois() removal model on the eco table alone (50 plots, survey 1 of 2005, individuals first detected in each of three 5-min intervals), lambda ~ structure + woody cover (for FA1 and FA2), p ~ time * date, covariates standardised. No year term (one year). The paper's own repeated-count model on the deposit's three surveys, which eco does not ship, is in the notes only.",
  data_check = "The eco table equals the deposited unmarked files: survey-1 first-detection counts by interval for all 50 plots (50 birds), and every woody, structure, time and date value. The paper's own data (89 plots, two years) are not deposited, so the eco table cannot be checked against the paper's counts (Appendix: 251 ALFL individuals in 98 surveys)."))
