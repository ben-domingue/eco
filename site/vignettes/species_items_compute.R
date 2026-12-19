# Companion compute script for site/vignettes/species_items.qmd.
#
# Fits, to every table the rule in select_tables() picks, the models the
# vignette compares:
#   naive_rasch   lme4::glmer(ever ~ 1 + (1 | site) + (1 | species)): the
#                 site x species "ever detected" matrix as a random-item model,
#                 ignoring imperfect detection (also refit live in the .qmd for
#                 the first table, where the code is shown)
#   naive_2pl     mirt 2PL on the same matrix (one site score, a slope per
#                 species); used to choose the anchor species for lf_occ and to
#                 compare slopes
#   nopool        unmarked::occu(~1 ~1) per species: occupancy and detection
#                 separated, no pooling across species
#   ms_occ        spOccupancy::msPGOcc(~1, ~1): species intercepts on logit psi
#                 and logit p drawn from community normals (Dorazio-Royle)
#   lf_occ        spOccupancy::lfMsPGOcc(~1, ~1, n.factors = 1): ms_occ plus one
#                 site latent variable w_i with a loading per species on logit
#                 psi, the full species-as-items model on the latent state
#   ms_det        msPGOcc(~1, ~ day_z + time_z): ms_occ with detection allowed to
#                 depend on the day of the season and the time of day of each
#                 visit (DET_TABLES only; part 1 of the plan on #14)
#   lf_det        lfMsPGOcc(~1, ~ day_z + time_z, n.factors = 1): lf_occ with the
#                 same detection model, so the loadings can be compared with and
#                 without a detection model (DET_TABLES only)
# and writes species_items_data/species_items.rds (summaries only, well under
# 5 MB), which the vignette reads instead of refitting.
#
# The intercept-only fits are kept: the vignette compares the two, so both must
# come from the same cache and the same MCMC settings.
#
# MCMC: 3 chains x 6000 iterations, 2000 burn-in, thinning 4 (3000 draws kept),
# default spOccupancy priors. Convergence (Rhat, ESS) is saved and printed by
# the vignette.
#
# The anchor (lf_occ): spOccupancy fixes the first species' loading at 1, which
# sets the sign and scale of w. A species present nearly everywhere carries no
# information about w and the chains then disagree about its sign (that happened
# with the most-detected species, Swainson's thrush, on the boreal table). The
# rule: among species detected at 10-90% of sites, the one with the largest
# absolute naive_2pl slope goes first.
#
# That rule does not always produce a fit that converges. On three tables
# lfMsPGOcc had Rhat above 1.1 even with long chains. ANCHOR_OVERRIDE names the
# anchor by hand where doing so demonstrably fixed it.
#
# Run from site/vignettes/:   nice -n 15 Rscript species_items_compute.R
# Takes about 11 minutes: 2 minutes per spOccupancy fit on the boreal table; the
# Monongahela fits fail the Rhat check at the default length and are rerun long.

suppressPackageStartupMessages({
  library(eco); library(data.table); library(lme4); library(mirt)
  library(unmarked); library(spOccupancy)
})
ECO_VERSION <- 26
eco_set_version(ECO_VERSION)
set.seed(2026)
MCMC <- list(n.samples = 6000, n.burn = 2000, n.thin = 4, n.chains = 3)
# If any species or community parameter has Rhat > 1.1, the fit is rerun once
# with chains five times as long (30000 iterations, 10000 burn-in, thinning 20,
# still 3000 draws kept), and the vignette reports which fits needed it.
MCMC_LONG <- list(n.samples = 30000, n.burn = 10000, n.thin = 20, n.chains = 3)
# Detection covariates (part 1, #14). The names are the obs_ columns with the
# prefix stripped, which is how eco_to_array() returns them: obs_day_z and
# obs_time_z, the standardised day of the season and time of day of each visit.
# Fit only for the tables listed here; the Monongahela cameras have one occasion
# per camera-day and no comparable per-visit covariates.
DET_COVS <- c("day_z", "time_z")
DET_TABLES <- "lebeuftaylor_2026_boreal_edges_aru_comm"
# Sensitivity check on the detection fit. obs_time_z is a linear clock time, and on
# the boreal table a handful of off-schedule recordings sit far out in its upper
# tail and carry most of its leverage (the three largest of 1,627 visits are about
# 29% of its sum of squares). The sensitivity fit sets y and both detection
# covariates to NA for every visit with |time_z| > SENS_MAX_Z and refits ms_det, to
# see whether the per-species detection effects survive without them. spOccupancy
# rejects a site whose whole history is then missing, so such sites are dropped
# from the sensitivity fit and counted; the comparison is on the species
# parameters, which are community-level, not per site.
SENS_MAX_Z <- 3
# Species traits (part 2, #14). eco_traits() joins AVONET body mass onto a table's
# __taxa by scientific name; it returns mass and nothing else, so mass is the only
# trait here. Diet would be AVONET's Trophic.Niche, which eco_traits() does not
# select, and on this table it barely varies (most of the species are invertivores),
# so it is left out rather than worked around. The regressions are the two-step
# kind: fit the occupancy model, then ask what mass explains about the per-species
# estimates it produced. Traits are not in the model itself, which would need the
# community mean to be a function of mass (spOccupancy cannot do it).
TRAIT_TABLES <- "lebeuftaylor_2026_boreal_edges_aru_comm"
# Anchor overrides (#14). What was observed, table by table, with the default
# rule and with named anchors:
#
#   ukwood birds: default anchor PHYCOL, Rhat 13.18. Named anchor TURPHI
#     (Turdus philomelos, detected at 54% of sites), Rhat 1.05. Kept. In that
#     converged fit PHYCOL has the second largest loading of the 54 species,
#     2.03 against TURPHI's pinned 1 and against 2.05 for the largest, so the
#     default rule picked a near-strongest loader and the fit that converged
#     pins a middling one. Whether that is the reason is not established: it
#     is one table.
#   WV private lands: default anchor PROLOT, Rhat 13.09. Tried MELGAL
#     (Rhat 16.12) and SCICAR (Rhat 15.63); both worse. Reverted to the
#     default anchor and left not converging. Note msPGOcc on this table has
#     Rhat 1.0996, the highest of the eleven and only just inside the
#     threshold, so the latent factor sits on an already marginal fit.
#   Monongahela cameras: default anchor ODOVIR, Rhat 1.16. Not tried: no
#     species there is both detected at 25-75% of cameras and has an `ever`
#     row recovering 85% of its estimated occupancy, and ODOVIR is already the
#     best-detected species on the table.
#
# So one of the three is an anchor problem that a named anchor fixes, and the
# vignette reads the other two as tables too thin to place a site on a gradient.
ANCHOR_OVERRIDE <- c(
  bradferlawrence_2025_ukwood_bird_comm = "TURPHI")   # Turdus philomelos, 54% of sites
# Every anchor tried on those two tables and the lfMsPGOcc Rhat it gave, saved so
# the vignette can cite the comparison as a number rather than as prose. The two
# kept fits are checked against this table on load; the three discarded ones are
# recorded here because their fits were not kept.
ANCHOR_TRIED <- data.table(
  table = c(rep("bradferlawrence_2025_ukwood_bird_comm", 2), rep("clipp_2024_wvprivate_comm", 3)),
  taxon   = c("PHYCOL", "TURPHI", "PROLOT", "MELGAL", "SCICAR"),
  rule    = c("default", "override", "default", "override", "override"),
  lf_rhat = c(13.180721, 1.047702, 13.085839, 16.120066, 15.626524),
  kept    = c(FALSE, TRUE, TRUE, FALSE, FALSE))
max_rhat <- function(m) max(unlist(m$rhat[c("beta.comm", "tau.sq.beta", "alpha.comm", "tau.sq.alpha",
                                          "beta", "alpha", "lambda.lower.tri")]), na.rm = TRUE)
# Draw-by-species-by-site arrays are large (about 0.6 GB each on 518 sites x 46
# species) and the page needs none of them except site richness, so each fit is
# slimmed as soon as it returns: z.samples becomes rich.samples (draws x site,
# species present), and psi.samples and like.samples are dropped.
slim <- function(m) {
  if (!is.null(m$z.samples)) m$rich.samples <- apply(m$z.samples, c(1, 3), sum)
  m[c("z.samples", "psi.samples", "like.samples")] <- NULL
  gc()
  m
}
run_mcmc <- function(fun, args) {
  m <- slim(do.call(fun, c(args, MCMC))); long <- FALSE
  if (max_rhat(m) > 1.1) { rm(m); gc(); m <- slim(do.call(fun, c(args, MCMC_LONG))); long <- TRUE }
  attr(m, "long") <- long
  m
}

# The rule. Site-unit community detection tables (unit_kind site, response
# detection, more than one taxon), closed within a single season (closure
# "closed", one period), replicate occasions in time (occasion_kind "time": not
# spatial subsamples, observers or methods), at least 30 sites, at least 10 taxa,
# fetchable anonymously, and a survey set that is not "inferred". `_exact`
# siblings repeat a coarsened table and are dropped.
select_tables <- function() {
  f <- as.data.table(eco_filter(unit_kind = "site", response_type = "detection",
                                multi_species = TRUE, min_units = 30, min_occasions = 2))
  sz <- as.data.table(eco_list_tables())[, .(table, needs_login, survey_taxa)]
  f <- merge(f, sz, by = "table", all.x = TRUE)
  f[, why := fifelse(closure != "closed", paste("closure", closure),
             fifelse(n_periods != 1, sprintf("%d periods", n_periods),
             fifelse(occasion_kind != "time", paste("occasions index", occasion_kind),
             fifelse(n_taxa < 10, sprintf("%d taxa", n_taxa),
             fifelse(needs_login %in% TRUE, "needs a Redivis login",
             fifelse(survey_evidence == "inferred", "survey set inferred",
             fifelse(grepl("_exact", table), "_exact sibling", "")))))))]
  f[, .(table, n_units, n_taxa, n_periods, n_occasions, closure, occasion_kind,
        survey_evidence, needs_login, survey_taxa, picked = why == "", why)]
}

summ <- function(x) c(med = median(x), lo = unname(quantile(x, 0.025)), hi = unname(quantile(x, 0.975)))

fit_table <- function(tb, has_survey_taxa, with_det = FALSE, with_traits = FALSE) {
  timing <- list()
  d <- as.data.table(eco_fetch(tb))
  d[, unit := as.character(unit)]   # some tables key sites by integer; the site summaries join on character
  tx <- as.data.table(eco_taxa(tb))
  a <- eco_to_array(d)                                  # site x visit x species, NA = not surveyed
  y <- aperm(a$y, c(3, 1, 2))                           # species x site x visit, as spOccupancy wants
  # A community table without __survey_taxa has every taxon at every survey, so
  # the NA pattern is the same for every species. With __survey_taxa a species
  # can be NA where others were surveyed; spOccupancy would need those cells
  # handled per species, which this script does not do.
  na1 <- is.na(y[1, , ])
  stopifnot(!has_survey_taxa, all(apply(y, 1, function(m) identical(is.na(m), na1))))
  J <- rowSums(!na1)                                    # visits per site
  stopifnot(all(J >= 1))
  ever <- apply(y, c(1, 2), function(v) as.integer(max(v, na.rm = TRUE)))  # species x site
  sp <- dimnames(y)[[1]]; sites <- dimnames(y)[[2]]

  # naive random-item model
  long <- data.table(species = rep(sp, length(sites)), site = rep(sites, each = length(sp)),
                     ever = as.vector(ever))
  t0 <- Sys.time()
  g <- glmer(ever ~ 1 + (1 | site) + (1 | species), family = binomial, data = long)
  timing$naive_rasch <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  re_sp <- lme4::ranef(g)$species; re_si <- lme4::ranef(g)$site
  vc <- as.data.frame(VarCorr(g))

  # naive 2PL
  t0 <- Sys.time()
  m2 <- mirt(as.data.frame(t(ever)), 1, itemtype = "2PL", verbose = FALSE)
  timing$naive_2pl <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  cf <- coef(m2, simplify = TRUE, IRTpars = FALSE)$items
  th2 <- fscores(m2)[, 1]

  # no pooling
  t0 <- Sys.time()
  np <- rbindlist(lapply(sp, function(k) {
    umf <- suppressMessages(eco_to_unmarked(d[taxon == k], family = "occu"))
    m <- tryCatch(suppressWarnings(occu(~1 ~1, umf)), error = function(e) NULL)
    if (is.null(m)) return(data.table(taxon = k, np_beta = NA_real_, np_beta_se = NA_real_,
                                      np_alpha = NA_real_, np_alpha_se = NA_real_))
    # a species seen once has a singular Hessian: estimate at the boundary, no SE
    s <- tryCatch(suppressWarnings(sqrt(diag(vcov(m)))), error = function(e) c(NA_real_, NA_real_))
    data.table(taxon = k, np_beta = coef(m)[1], np_beta_se = s[1], np_alpha = coef(m)[2], np_alpha_se = s[2])
  }))
  timing$nopool <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

  # community occupancy, species random effects
  t0 <- Sys.time()
  ms <- run_mcmc(msPGOcc, list(occ.formula = ~1, det.formula = ~1, data = list(y = y), verbose = FALSE))
  timing$ms_occ <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  B <- ms$beta.samples; A <- ms$alpha.samples            # draws x species
  # implied probability of ever detecting species k at a site, averaged over the
  # sites' own visit counts: psi_k (1 - (1 - p_k)^J_i)
  pev <- sapply(seq_along(sp), function(k) {
    ps <- plogis(B[, k]); pp <- plogis(A[, k])
    rowMeans(outer(ps, rep(1, length(J))) * (1 - outer(1 - pp, J, `^`)))
  })
  rich <- ms$rich.samples                                # draws x site: species present
  species <- data.table(taxon = sp, n_sites_detected = rowSums(ever), n_detections = apply(y, 1, sum, na.rm = TRUE),
                        naive_share = rowMeans(ever),
                        rasch_b = lme4::fixef(g)[[1]] + re_sp[sp, 1],
                        twopl_a = cf[sp, "a1"], twopl_d = cf[sp, "d"])
  species <- merge(species, np, by = "taxon", sort = FALSE)
  for (nm in c("beta", "alpha")) {
    S <- if (nm == "beta") B else A
    s <- t(apply(S, 2, summ)); species[, paste0("ms_", nm, c("", "_lo", "_hi")) := as.data.table(s)]
  }
  s <- t(apply(pev, 2, summ)); species[, c("ms_pever", "ms_pever_lo", "ms_pever_hi") := as.data.table(s)]
  species[, `:=`(ms_beta_rhat = ms$rhat$beta, ms_alpha_rhat = ms$rhat$alpha,
                 ms_beta_ess = ms$ESS$beta, ms_alpha_ess = ms$ESS$alpha)]
  comm_ms <- data.table(param = c("mu_psi", "tau2_psi", "mu_p", "tau2_p"),
                        rbind(summ(ms$beta.comm.samples[, 1]), summ(ms$tau.sq.beta.samples[, 1]),
                              summ(ms$alpha.comm.samples[, 1]), summ(ms$tau.sq.alpha.samples[, 1])),
                        rhat = c(ms$rhat$beta.comm, ms$rhat$tau.sq.beta, ms$rhat$alpha.comm, ms$rhat$tau.sq.alpha))

  # community occupancy with one site factor; anchor species first
  ok <- species$naive_share > 0.1 & species$naive_share < 0.9
  overridden <- tb %in% names(ANCHOR_OVERRIDE)
  anchor <- if (overridden) ANCHOR_OVERRIDE[[tb]] else species[ok][which.max(abs(twopl_a)), taxon]
  stopifnot(length(anchor) == 1, !is.na(anchor), anchor %in% sp)
  o <- c(anchor, setdiff(sp, anchor))
  t0 <- Sys.time()
  lf <- run_mcmc(lfMsPGOcc, list(occ.formula = ~1, det.formula = ~1, n.factors = 1, verbose = FALSE,
                                 data = list(y = y[o, , ], coords = matrix(0, length(sites), 2))))
  timing$lf_occ <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  L <- lf$lambda.samples; colnames(L) <- o
  s <- t(apply(L, 2, summ))
  lfs <- data.table(taxon = o, lf_lambda = s[, 1], lf_lambda_lo = s[, 2], lf_lambda_hi = s[, 3],
                    lf_lambda_rhat = c(NA, lf$rhat$lambda.lower.tri), lf_lambda_ess = lf$ESS$lambda,
                    lf_beta = apply(lf$beta.samples, 2, median), lf_alpha = apply(lf$alpha.samples, 2, median),
                    lf_beta_rhat = lf$rhat$beta)
  species <- merge(species, lfs, by = "taxon", sort = FALSE)
  species <- merge(species, tx[, .(taxon, scientificName, vernacularName)], by = "taxon", all.x = TRUE, sort = FALSE)

  W <- lf$w.samples[, 1, ]                               # draws x site
  sitecov <- unique(d[, c("unit", intersect("cluster_id", names(d)), grep("^unit_", names(d), value = TRUE)), with = FALSE])
  site <- data.table(unit = sites, visits = J, n_species_detected = colSums(ever),
                     rasch_theta = re_si[sites, 1], twopl_theta = th2,
                     ms_rich = colMeans(rich), ms_rich_lo = apply(rich, 2, quantile, 0.025),
                     ms_rich_hi = apply(rich, 2, quantile, 0.975),
                     lf_w = colMeans(W), lf_w_sd = apply(W, 2, sd))
  site <- merge(site, sitecov, by = "unit", sort = FALSE)

  # ---- detection covariates on p (part 1, #14) --------------------------------
  # The same two models again, with det.formula = ~ day_z + time_z instead of ~1.
  # det.covs are the site x visit matrices eco_to_array() already returns, NA in
  # exactly the cells where no visit happened, which is what spOccupancy wants.
  # The latent-factor fit keeps the anchor ordering `o` of lf_occ, so the two
  # sets of loadings are on the same scale and can be compared species by species.
  comm_det <- NULL; ms_d <- NULL; lf_d <- NULL; ms_s <- NULL; sens <- NULL
  if (with_det) {
    dc <- a$obs_covs[DET_COVS]
    stopifnot(!any(vapply(dc, is.null, logical(1))), length(dc) == length(DET_COVS),
              all(vapply(dc, function(m) all(dim(m) == dim(na1)), logical(1))),
              all(vapply(dc, function(m) all(is.na(m) == na1), logical(1))),   # NA iff not surveyed
              all(vapply(dc, function(m) all(is.finite(m[!na1])), logical(1))))
    dfm <- stats::as.formula(paste("~", paste(DET_COVS, collapse = " + ")))
    t0 <- Sys.time()
    ms_d <- run_mcmc(msPGOcc, list(occ.formula = ~1, det.formula = dfm, verbose = FALSE,
                                   data = list(y = y, det.covs = dc)))
    timing$ms_det <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    t0 <- Sys.time()
    lf_d <- run_mcmc(lfMsPGOcc, list(occ.formula = ~1, det.formula = dfm, n.factors = 1, verbose = FALSE,
                                     data = list(y = y[o, , ], det.covs = dc,
                                                 coords = matrix(0, length(sites), 2))))
    timing$lf_det <- as.numeric(difftime(Sys.time(), t0, units = "secs"))

    # Columns of beta/alpha.samples are named "<coefficient>-<SPECIES>", so every
    # summary below is selected by name and does not depend on the species order.
    byname <- function(S, coef, codes) t(apply(S[, paste0(coef, "-", codes), drop = FALSE], 2, summ))
    s <- byname(ms_d$beta.samples, "(Intercept)", species$taxon)
    species[, c("msd_beta", "msd_beta_lo", "msd_beta_hi") := as.data.table(s)]
    s <- byname(ms_d$alpha.samples, "(Intercept)", species$taxon)
    species[, c("msd_alpha", "msd_alpha_lo", "msd_alpha_hi") := as.data.table(s)]
    for (cv in DET_COVS) {
      s <- byname(ms_d$alpha.samples, cv, species$taxon)
      species[, paste0("msd_", cv, c("", "_lo", "_hi")) := as.data.table(s)]
    }
    species[, `:=`(msd_beta_rhat = ms_d$rhat$beta[match(species$taxon, sp)],
                   msd_beta_ess  = ms_d$ESS$beta[match(species$taxon, sp)])]
    Ld <- lf_d$lambda.samples; colnames(Ld) <- o
    s <- t(apply(Ld[, species$taxon, drop = FALSE], 2, summ))
    species[, c("lfd_lambda", "lfd_lambda_lo", "lfd_lambda_hi") := as.data.table(s)]
    s <- byname(lf_d$beta.samples, "(Intercept)", species$taxon)
    species[, c("lfd_beta", "lfd_beta_lo", "lfd_beta_hi") := as.data.table(s)]

    Wd <- lf_d$w.samples[, 1, ]
    site[, `:=`(lf_det_w = colMeans(Wd)[match(unit, sites)],
                lf_det_w_sd = apply(Wd, 2, sd)[match(unit, sites)])]

    # community parameters: occupancy mean and spread, then the detection
    # intercept, its spread, and one community slope per detection covariate
    ac <- ms_d$alpha.comm.samples
    pr <- rbind(summ(ms_d$beta.comm.samples[, 1]), summ(ms_d$tau.sq.beta.samples[, 1]),
                summ(ac[, 1]), summ(ms_d$tau.sq.alpha.samples[, 1]))
    rh <- c(ms_d$rhat$beta.comm[1], ms_d$rhat$tau.sq.beta[1],
            ms_d$rhat$alpha.comm[1], ms_d$rhat$tau.sq.alpha[1])
    labs <- c("mu_psi", "tau2_psi", "mu_p", "tau2_p")
    for (i in seq_along(DET_COVS)) {
      pr <- rbind(pr, summ(ac[, i + 1])); rh <- c(rh, ms_d$rhat$alpha.comm[i + 1])
      labs <- c(labs, paste0("mu_", DET_COVS[i]))
    }
    comm_det <- data.table(param = labs, pr, rhat = rh)

    # sensitivity: the same fit without the off-schedule visits
    bad <- !is.na(dc[["time_z"]]) & abs(dc[["time_z"]]) > SENS_MAX_Z
    ys <- y
    for (k in seq_len(dim(ys)[1])) { mk <- ys[k, , ]; mk[bad] <- NA; ys[k, , ] <- mk }
    dcs <- lapply(dc, function(m) { m[bad] <- NA; m })
    keep <- rowSums(!is.na(ys[1, , ])) > 0           # spOccupancy rejects an all-NA site
    ys <- ys[, keep, , drop = FALSE]; dcs <- lapply(dcs, function(m) m[keep, , drop = FALSE])
    stopifnot(sum(bad) > 0, all(apply(ys, 1, function(m) identical(is.na(m), is.na(ys[1, , ])))))
    t0 <- Sys.time()
    ms_s <- run_mcmc(msPGOcc, list(occ.formula = ~1, det.formula = dfm, verbose = FALSE,
                                   data = list(y = ys, det.covs = dcs)))
    timing$ms_sens <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
    s <- byname(ms_s$beta.samples, "(Intercept)", species$taxon)
    species[, c("mss_beta", "mss_beta_lo", "mss_beta_hi") := as.data.table(s)]
    for (cv in DET_COVS) {
      s <- byname(ms_s$alpha.samples, cv, species$taxon)
      species[, paste0("mss_", cv, c("", "_lo", "_hi")) := as.data.table(s)]
    }
    sens <- list(max_z = SENS_MAX_Z, n_visits_dropped = sum(bad), n_visits_total = sum(!na1),
                 n_sites_dropped = sum(!keep), sites_dropped = dimnames(y)[[2]][!keep],
                 n_sites_kept = sum(keep), max_rhat = max_rhat(ms_s),
                 long_chains = attr(ms_s, "long"), minutes = timing$ms_sens / 60)
  }

  # ---- species traits on the fitted estimates (part 2, #14) --------------------
  traits <- NULL; trait_reg <- NULL
  if (with_traits) {
    stopifnot(!is.null(ms_d), !is.null(lf_d))                 # regress the det-covariate fits
    tr <- as.data.table(eco_traits(tx, group = "birds"))
    stopifnot(nrow(tr) == nrow(tx), !anyDuplicated(tr$taxon), "body_mass_g" %in% names(tr))
    species <- merge(species, tr[, .(taxon, body_mass_g, trait_name, trait_match)],
                     by = "taxon", sort = FALSE)
    allt <- eco_traits(group = "birds")                       # for the version and citation only
    traits <- list(source = "AVONET", version = unique(allt$source_version)[1],
                   citation = unname(attr(allt, "citations")[["AVONET"]]),
                   n_taxa = nrow(species), n_matched = sum(!is.na(species$body_mass_g)),
                   match_counts = c(table(species$trait_match)),
                   unmatched = species$taxon[is.na(species$body_mass_g)],
                   renamed = species[trait_match != "exact", .(taxon, scientificName, trait_name, trait_match)],
                   mass_min = min(species$body_mass_g, na.rm = TRUE),
                   mass_max = max(species$body_mass_g, na.rm = TRUE))

    # Method of composition. Regressing the posterior medians would ignore how
    # uncertain each species' estimate is; regressing every draw and taking the
    # spread of the OLS slopes would ignore that there are only as many points as
    # species, and would give a zero-width interval if the estimates were exact.
    # So for each draw: fit the OLS, then draw the slope from that fit's own
    # posterior, b_hat + SE * t_(n-2), which is the posterior under the usual flat
    # prior. Both are kept so the section can show what the sampling term adds.
    lx <- log10(species$body_mass_g)
    stopifnot(!anyNA(lx), length(lx) == nrow(species))
    X <- cbind(1, lx); n <- nrow(X); dfree <- n - 2
    XtXi <- solve(crossprod(X)); vslope <- XtXi[2, 2]
    comp <- function(M) {                                     # M: draws x species, already aligned
      stopifnot(ncol(M) == n)
      B <- M %*% X %*% XtXi                                   # draws x 2, OLS coefficients
      R <- M - B %*% t(X)
      se <- sqrt(rowSums(R^2) / dfree * vslope)
      list(est_only = B[, 2], full = B[, 2] + se * rt(nrow(B), dfree),
           r2 = summary(stats::lm(apply(M, 2, median) ~ lx))$r.squared)
    }
    # plain matrices: the samples are coda mcmc objects, whose [ dispatches oddly
    Bm <- as.matrix(ms_d$beta.samples); Am <- as.matrix(ms_d$alpha.samples)
    La <- as.matrix(lf_d$lambda.samples); colnames(La) <- o
    ic <- paste0("(Intercept)-", species$taxon)
    stopifnot(all(ic %in% colnames(Bm)), all(ic %in% colnames(Am)),
              all(species$taxon %in% colnames(La)))
    qs <- list(occupancy = Bm[, ic, drop = FALSE],
               detection = Am[, ic, drop = FALSE],
               loading   = La[, species$taxon, drop = FALSE])
    trait_reg <- rbindlist(lapply(names(qs), function(q) {
      r <- comp(qs[[q]])
      data.table(quantity = q, n_species = n,
                 slope = median(r$full), lo = quantile(r$full, 0.025), hi = quantile(r$full, 0.975),
                 lo_est_only = quantile(r$est_only, 0.025), hi_est_only = quantile(r$est_only, 0.975),
                 r2_medians = r$r2)
    }))
    trait_reg[, `:=`(credible = lo > 0 | hi < 0,
                     width_ratio = (hi - lo) / (hi_est_only - lo_est_only))]
  }

  conv <- data.table(model = c("msPGOcc", "lfMsPGOcc"), long_chains = c(attr(ms, "long"), attr(lf, "long")),
                     max_rhat = c(max_rhat(ms), max_rhat(lf)),
                     min_ess = c(min(unlist(ms$ESS[c("beta", "alpha")])),
                                 min(c(lf$ESS$beta, lf$ESS$alpha, lf$ESS$lambda[-1]))),   # anchor loading is fixed
                     minutes = c(timing$ms_occ, timing$lf_occ) / 60)
  if (!is.null(ms_d))
    conv <- rbind(conv, data.table(
      model = c("msPGOcc_det", "lfMsPGOcc_det"),
      long_chains = c(attr(ms_d, "long"), attr(lf_d, "long")),
      max_rhat = c(max_rhat(ms_d), max_rhat(lf_d)),
      min_ess = c(min(unlist(ms_d$ESS[c("beta", "alpha")])),
                  min(c(lf_d$ESS$beta, lf_d$ESS$alpha, lf_d$ESS$lambda[-1]))),
      minutes = c(timing$ms_det, timing$lf_det) / 60))
  if (!is.null(ms_s))
    conv <- rbind(conv, data.table(
      model = "msPGOcc_sens", long_chains = attr(ms_s, "long"), max_rhat = max_rhat(ms_s),
      min_ess = min(unlist(ms_s$ESS[c("beta", "alpha")])), minutes = timing$ms_sens / 60))
  cat(sprintf("%-42s %d sites x %d species: rasch %.0fs, 2pl %.0fs, nopool %.0fs; anchor %s (%s)\n",
              tb, length(sites), length(sp), timing$naive_rasch, timing$naive_2pl, timing$nopool,
              anchor, if (overridden) "override" else "default"))
  print(conv)
  list(table = tb, species = species, site = site, comm_ms = comm_ms, comm_det = comm_det,
       det_covs = if (with_det) DET_COVS else NULL, sens = sens,
       traits = traits, trait_reg = trait_reg, conv = conv,
       rasch_var = setNames(vc$vcov, vc$grp), anchor = anchor,
       anchor_rule = if (overridden) "override" else "default", timing = timing,
       n_sites = length(sites), n_species = length(sp), max_visits = dim(y)[3])
}

cand <- select_tables()
print(cand[, .(table, n_units, n_taxa, picked, why)])
picked <- cand[picked == TRUE]
# Each table's fit is saved as soon as it finishes, in species_items_data/partial/
# (not committed), and reused on a rerun, so a failure on one table does not lose
# the others. Each table gets its own seed, so a reused fit and a fresh one agree.
# Delete partial/ to refit everything.
dir.create("species_items_data/partial", recursive = TRUE, showWarnings = FALSE)
fits <- lapply(seq_len(nrow(picked)), function(i) {
  tb <- picked$table[i]
  pf <- file.path("species_items_data/partial", paste0(tb, ".rds"))
  if (file.exists(pf)) return(readRDS(pf))
  set.seed(2026)
  f <- fit_table(tb, isTRUE(picked$survey_taxa[i]), with_det = tb %in% DET_TABLES,
                 with_traits = tb %in% TRAIT_TABLES)
  saveRDS(f, pf)
  f
})
names(fits) <- picked$table

dir.create("species_items_data", showWarnings = FALSE)
# the kept fits must agree with what ANCHOR_TRIED records for them
for (i in which(ANCHOR_TRIED$kept)) {
  f <- fits[[ANCHOR_TRIED$table[i]]]
  stopifnot(f$anchor == ANCHOR_TRIED$taxon[i],
            isTRUE(all.equal(f$conv[model == "lfMsPGOcc", max_rhat], ANCHOR_TRIED$lf_rhat[i],
                             tolerance = 1e-5)))
}
saveRDS(list(fits = fits, candidates = cand, mcmc = MCMC, date_run = Sys.Date(),
             anchor_tried = ANCHOR_TRIED,
             eco_version = suppressMessages(eco_version()),
             versions = c(spOccupancy = as.character(packageVersion("spOccupancy")),
                          lme4 = as.character(packageVersion("lme4")),
                          mirt = as.character(packageVersion("mirt")),
                          unmarked = as.character(packageVersion("unmarked")))),
        "species_items_data/species_items.rds")
cat("wrote species_items_data/species_items.rds:", length(fits), "tables\n")
