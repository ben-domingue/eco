#!/usr/bin/env Rscript
# Replication: Justa & Lyngdoh (2023), Ecology and Evolution 13:e10040, doi:10.1002/ece3.10040.
# Multi-species occupancy (Rota et al. 2016; unmarked::occuMulti) of red fox, free-ranging dog,
# snow leopard and Himalayan wolf at 97 camera stations, six weekly occasions, Spiti Valley.
#
# Targets (published.csv), from the paper (Europe PMC full text, PMC10173057) and its Supporting
# Information (ece310040-sup-0001, Word file):
#   Results 3.1.1: naive occupancy, null-model detection probabilities (+ SE); Methods 2.2: camera
#     numbers and camera-days per study site.
#   Table S2: the intercept-only interaction model, the six second-order natural parameters.
#   Table S3: for each species pair, 15 models with 1-2 covariates on that pair's natural parameter:
#     nPars, AICc and every coefficient (estimate, SE, z, P). Table 2 repeats the top rows.
# Model specification: from the paper (pp. Methods 2.4: four first-order and six second-order
# natural parameters, maxOrder 2, top single-species covariates on the first-order parameters,
# constant detection, at most two covariates, 15 models per pair, AICc) and, for which single-species
# covariates, the authors' deposited script conditional_occupancy.txt (read as text, never run):
# species order redfox, dog, SL, wolf; f1 ~ Dist_roadm, f2 (dog) ~ Large_prey, f3 ~ Dist_roadm,
# f4 ~ DEMmean; det ~ 1; the pair's formula carries the tested covariates; every other f ~ 1.
# The paper's Results agree (dog best explained by prey; red fox and snow leopard by distance to
# road; wolf by elevation). AICc with n = 97 stations.
#
# eco does not ship the prey covariates (Small_prey, Large_prey: photo-capture rates from the same
# cameras; build script notShipped). So from eco alone: the dog's first-order parameter has no
# covariate (one parameter fewer in every model), and the 30 models whose pair covariate is a prey
# rate cannot be fit at all (excluded.csv). The effect of the missing covariate is shown in gaps.json
# by refitting the same models with the authors' Large_prey added back (diagnostic, not scored).
#
# Data check: the eco table against the deposited DH_*.csv, det_covs.csv and Scaled_covs.csv
# (Dryad doi:10.5061/dryad.547d7wmd9), cell by cell.
# Run from the repo root: nice -n 15 Rscript replications/lyngdoh_2023_spiti_carniv_occ/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "lyngdoh_2023_spiti_carniv_occ"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
u <- as.character(sort(as.integer(unique(d$unit))))
stopifnot(length(u) == 97, identical(u, as.character(1:97)))
SP <- c(redfox = "VULVUL", dog = "CANFAM", SL = "PANUNC", wolf = "CANLUP")
yl <- lapply(SP, function(s) { m <- matrix(NA_integer_, 97, 6); x <- d[d$taxon == s, ]
  m[cbind(match(x$unit, u), x$occasion)] <- x$y; m })
s <- d[!duplicated(d$unit), ]; s <- s[match(u, s$unit), ]
sc <- data.frame(Dist_roadm = s$unit_dist_mainroad_std, Dist_settl = s$unit_dist_settlement_std,
                 DEMmean = s$unit_elevation_std, NDVImean = s$unit_ndvi_std)

# ---- Data check against the deposit (text/CSV reads only; nothing here is scored) ----
P <- "replications/papers/lyngdoh_2023_dryad"
for (k in names(SP)) {
  a <- unname(as.matrix(read.csv(file.path(P, paste0("DH_", c(redfox = "redfox", dog = "dog", SL = "SL", wolf = "wolf")[[k]], ".csv")))))
  stopifnot(identical(is.na(a), is.na(yl[[k]])), all(a == yl[[k]], na.rm = TRUE)) }
dc <- unname(as.matrix(read.csv(file.path(P, "det_covs.csv"))))
stopifnot(identical(is.na(yl$dog), dc < 7))
ac <- read.csv(file.path(P, "Scaled_covs.csv")); names(ac) <- trimws(names(ac))
stopifnot(all(abs(as.matrix(sc) - as.matrix(ac[, names(sc)])) < 1e-9), all(s$unit_trap_nights == ac$Trap_nights),
          all(s$unit_trap_nights == rowSums(dc)))
message("eco table = the deposited detection histories, the full-week rule of det_covs, and the scaled covariates")

# ---- Fits ----
umf <- unmarkedFrameOccuMulti(y = yl, siteCovs = sc)
umfA <- unmarkedFrameOccuMulti(y = yl, siteCovs = cbind(sc, Large_prey = ac$Large_prey))   # diagnostic only
# BFGS from zeros, as unmarked does by default. Where BFGS stops on a non-finite gradient (it does
# for some boundary fits), Nelder-Mead first, then BFGS from its solution; such models are listed.
fallback <- character(0)
fitm <- function(sf, data, label = "") suppressWarnings(tryCatch(
  occuMulti(rep("~1", 4), sf, maxOrder = 2, data = data, control = list(maxit = 5000)),
  error = function(e) {
    fallback <<- c(fallback, label)
    nm <- occuMulti(rep("~1", 4), sf, maxOrder = 2, data = data, method = "Nelder-Mead", control = list(maxit = 20000))
    tryCatch(occuMulti(rep("~1", 4), sf, maxOrder = 2, data = data, starts = coef(nm), control = list(maxit = 5000)),
             error = function(e2) nm) }))
sm <- function(f) { capture.output(x <- summary(f)); x }
nK <- function(f) length(coef(f)); aicc <- function(f) f@AIC + 2 * nK(f) * (nK(f) + 1) / (97 - nK(f) - 1)

m0 <- suppressWarnings(occuMulti(rep("~1", 4), rep("~1", 4), maxOrder = 1, data = umf))
M0 <- fitm(rep("~1", 10), umf)

pairs <- c("Red fox:Dog" = "redfox:dog", "Red fox:Snow leopard" = "redfox:SL", "Red fox:Wolf" = "redfox:wolf",
           "Dog:Snow leopard" = "dog:SL", "Dog:Wolf" = "dog:wolf", "Snow leopard:Wolf" = "SL:wolf")
pub <- read.csv(file.path(here, "published.csv"), colClasses = "character")
s3 <- unique(pub$model[grepl(" \\| ", pub$model) & !grepl("^T2 ", pub$model)])
base_eco <- c("~Dist_roadm", "~1", "~Dist_roadm", "~DEMmean")
base_aut <- c("~Dist_roadm", "~Large_prey", "~Dist_roadm", "~DEMmean")
sf_for <- function(pair, covs, base) { sf <- c(base, rep("~1", 6)); sf[4 + match(pair, names(pairs))] <- paste0("~", covs); sf }

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
coef_rows <- function(f, pair, covs, model, addf) {
  st <- sm(f)$state
  for (cv in strsplit(covs, "\\+")[[1]]) {
    r <- st[paste0("[", pairs[[pair]], "] ", cv), ]
    addf(paste0("est:", cv), model, r$Estimate, r$SE); addf(paste0("se:", cv), model, r$SE)
    addf(paste0("z:", cv), model, r$z); addf(paste0("p:", cv), model, r$`P(>|z|)`) } }
diag_rows <- list()
addd <- function(param, model, est, se = NA) diag_rows[[length(diag_rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
fits <- list(); fitsA <- list()
for (m in s3) {
  pair <- sub(" \\| .*", "", m); covs <- sub(".* \\| ", "", m)
  f <- fitm(sf_for(pair, covs, base_eco), umf, paste("eco:", m)); fA <- fitm(sf_for(pair, covs, base_aut), umfA, paste("with prey:", m))
  fits[[m]] <- f; fitsA[[m]] <- fA
  add("nPars", m, nK(f)); add("AICc", m, aicc(f)); coef_rows(f, pair, covs, m, add)
  addd("nPars", m, nK(fA)); addd("AICc", m, aicc(fA)); coef_rows(fA, pair, covs, m, addd)
}
# Table 2 repeats four of the eco-fittable top rows.
t2 <- unique(pub$model[grepl("^T2 ", pub$model)])
for (m in t2) { m3 <- sub("^T2 ", "", m); pair <- sub(" \\| .*", "", m3); covs <- sub(".* \\| ", "", m3)
  coef_rows(fits[[m3]], pair, covs, m, add); coef_rows(fitsA[[m3]], pair, covs, m, addd) }

# Table S2: intercept-only interaction model M0 (no covariate: fully from eco).
st0 <- sm(M0)$state
for (p in names(pairs)) { r <- st0[paste0("[", pairs[[p]], "] (Intercept)"), ]
  add("est", paste("S2", p), r$Estimate, r$SE); add("se", paste("S2", p), r$SE)
  add("z", paste("S2", p), r$z); add("p", paste("S2", p), r$`P(>|z|)`) }
# Results 3.1.1: detection probabilities of the null model m0 (independent species, maxOrder 1).
det0 <- sm(m0)$det
for (k in names(SP)) { r <- det0[paste0("[", k, "] (Intercept)"), ]; pp <- plogis(r$Estimate)
  add("p_det", k, pp, pp * (1 - pp) * r$SE); add("p_det_se", k, pp * (1 - pp) * r$SE) }
# naive occupancy, cameras and camera-days
for (k in names(SP)) add("naive_occ", k, mean(apply(yl[[k]], 1, max, na.rm = TRUE)))
add("n_cameras", "all", 97)
site <- s$unit_site
for (g in c("Chandratal", "Kibber", "Pin")) { add("n_cameras", g, sum(site == g)); add("camera_days", g, sum(s$unit_trap_nights[site == g]))
  add("mean_camera_days", g, mean(s$unit_trap_nights[site == g])) }
add("camera_days", "all", sum(s$unit_trap_nights))
ours <- do.call(rbind, rows); stopifnot(!anyNA(ours$ours))

# Diagnostic: the same scored rows with the authors' Large_prey on the dog's first-order parameter.
diag <- do.call(rbind, diag_rows)
dv <- verdict_rows(file.path(here, "published.csv"), rbind(diag, ours[!ours$model %in% diag$model, ]))
dv <- dv[dv$model %in% diag$model, ]
diag_summary <- table(factor(ifelse(is.na(dv$verdict), "no SE (NaN) in our fit", dv$verdict), c("match", "near", "miss", "no SE (NaN) in our fit")))
diag_aicc <- dv[dv$param == "AICc", ]

ev <- verdict_rows(file.path(here, "published.csv"), ours); ev <- ev[ev$model %in% diag$model, ]
eco_summary <- c(rows = nrow(ev), match = sum(ev$verdict == "match"), near = sum(ev$verdict == "near"), miss = sum(ev$verdict == "miss"))
dAICc_eco <- ev$ours[ev$param == "AICc"] - ev$published[ev$param == "AICc"]
dAICc_aut <- diag_aicc$ours - diag_aicc$published
notes <- list(optimizer_fallback = fallback, eco_summary_s3_t2 = eco_summary, with_authors_prey_summary = diag_summary,
              aicc_diff_eco = summary(dAICc_eco), aicc_diff_with_prey = summary(dAICc_aut),
              with_prey_not_match = dv[is.na(dv$verdict) | dv$verdict != "match", c("param", "model", "published", "ours", "verdict")],
              eco_by_param = table(sub(":.*", "", ev$param), ev$verdict))
print(notes)
saveRDS(list(fits = fits, fitsA = fitsA, M0 = M0, m0 = m0, notes = notes), file.path(here, "fits.rds"))

gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
write_result(here, ours = ours, gap_causes = gaps,
  meta = list(
  table = TABLE,
  paper = "Justa, P. & Lyngdoh, S. (2023). Understanding carnivore interactions in a cold arid trans-Himalayan landscape: What drives co-existence patterns within predator guild along varying resource gradients? Ecology and Evolution 13, e10040.",
  paper_doi = "10.1002/ece3.10040", tier = "hard", family = "multi-species occupancy (occuMulti)", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " occuMulti(), maxOrder 2, AICc with n = 97"),
  models = c("m0: independent species, p(.)", "M0: intercept-only pairwise interactions (Table S2)",
             "60 pair models of Table S3 with habitat covariates (f1 ~ Dist_roadm, f2 ~ 1 [authors: Large_prey], f3 ~ Dist_roadm, f4 ~ DEMmean)"),
  authors_fit = "unmarked::occuMulti with four first-order and six second-order natural parameters, constant detection. Two-step: the top single-species covariates go on the first-order parameters (red fox and snow leopard: distance to road; dog: large-prey encounter rate; wolf: elevation), then for each of the six pairs 15 models with one or two of five covariates on that pair's natural parameter, ranked by AICc (MuMIn/AICcmodavg).",
  we_fit = "occuMulti on the eco table alone: the null models, and the 60 of the 90 pair models whose pair covariates eco ships (distance to road and settlement, elevation, NDVI), with the dog's first-order parameter intercept-only because eco does not ship the prey covariate. The 30 prey-covariate models are excluded. The same 60 models refit with the authors' Large_prey restored are reported in gaps.json as a diagnostic.",
  data_check = "The eco table equals the deposited detection histories of all four species cell by cell, its missing weeks are exactly the deposit's weeks with fewer than 7 camera-days, and its scaled covariates and trap nights equal the deposited Scaled_covs.csv."))
