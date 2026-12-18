#!/usr/bin/env Rscript
# Replication: Moinet, Abrahao, Gasparotto, Wilkinson, Vallee, Benschop & Russell (2024),
# Journal of Applied Ecology 61(9):2194-2206: spatially explicit capture-recapture (secr) of house
# mice on two 36-trap Longworth grids on a New Zealand dairy farm, four sessions 2016-2018,
# refit from the eco table.
#
# Targets (published.csv): Table 1 (trap nights, captures, mice, adults, juveniles, phase I/II/both,
# not sampled, numbers tested by MAT and by culture/PCR, per session x grid and in total); Table 2
# (session prevalence by culture, PCR, MAT-Ballum and MAT-overall: positives, tested, per cent and
# exact binomial interval); Table 3 (npar, logLik, AIC, AICc and dAICc of the 13 printed SECR models
# in panels a-d); Table 4 (g0 and its 95% interval by session, grid, age and shedding status from the
# top shedding hybrid mixture model); Table 5 (sigma and the derived activity area A with its interval);
# and the Results text (sampling-bias chi-square and t tests, silent shedders, the range of densities).
#
# Models, in the paper's notation (secr conditional likelihood, half-normal detection):
#   (a) session covariates:  g0~year s~session | g0~session s~session | g0~season+year s~session
#   (b) individual covariates (age = newage, >11 g = adult):
#       g0~session+age s~session | g0~session+age s~session+age | g0~year+age s~session
#   (c) hybrid mixture, hcov = seropositivity (MAT Ballum), pmix~trapping session:
#       g0~session+age s~session+h2 | g0~session+age+h2 s~session+h2 | g0~year+age s~session+h2
#   (d) hybrid mixture, hcov = shedding (culture and/or PCR), pmix~trapping session:
#       g0~session+age+h2 s~session+h2 | g0~year+age+h2 s~session+h2 | g0~year+age s~session+h2 |
#       g0~session+age s~session+h2
#   "session" is the grid x trapping-session (8 levels), "ts" the trapping session (4 levels).
#   Tables 4, 5 and the densities come from d1, the top-ranked shedding hybrid mixture model.
#
# The mask: eco ships no habitat mask and the authors' deposited script supplies none either, so the
# mask is secr's own default built from the eco trap coordinates (buffer 100 m, nx = 64); see gaps.json.
# Run from the repo root: Rscript replications/moinet_2024_nz_mouse_scr/replicate.R
suppressPackageStartupMessages({library(eco); library(data.table); library(secr); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "moinet_2024_nz_mouse_scr"
ECO_VERSION <- 27L
NCORES <- 6L
here <- file.path("replications", TABLE)
fitdir <- file.path(here, "fits"); dir.create(fitdir, showWarnings = FALSE)
eco_set_version(ECO_VERSION)

d  <- as.data.table(eco_fetch(TABLE))
tr <- as.data.table(eco_fetch(paste0(TABLE, "__traps")))
pe <- as.data.table(eco_fetch(paste0(TABLE, "__periods")))[order(period)]
stopifnot(nrow(d) == 180288L, uniqueN(d$unit) == 230L, sum(d$y) == 344L,
          uniqueN(tr$trap) == 288L, nrow(pe) == 4L)

# mouse-level facts (each unit_* column is constant per mouse; one capture session per mouse)
u <- unique(d[y == 1, .(unit, cap_period = period, grid = cluster_id)])[
       unique(d[, .(unit, unit_sex, unit_newage, unit_mat_positive, unit_ballum_positive,
                    unit_culture_positive, unit_pcr_positive, unit_tested, unit_exposed, unit_phase)]),
       on = "unit"]
stopifnot(nrow(u) == 230L, !anyNA(u$cap_period))
u[, `:=`(sero = ifelse(is.na(unit_ballum_positive), NA, ifelse(unit_ballum_positive == 1L, "pos", "neg")),
         shed = {x <- pmax(unit_culture_positive, unit_pcr_positive, na.rm = TRUE)
                 ifelse(is.na(unit_culture_positive) & is.na(unit_pcr_positive), NA,
                        ifelse(x == 1L, "pos", "neg"))})]
cap <- d[y == 1][u[, .(unit, sero, shed)], on = "unit", nomatch = NULL]
cap[, first := min(occasion), by = unit]                       # night of first capture in its session
first <- unique(cap[, .(unit, first)])[u, on = "unit"]

# ---- Data check: the eco table against the authors' deposit (Dryad doi:10.5061/dryad.x69p8czsq,
# version 297564), read as data only. Nothing from it enters a fit or a scored row. ----
dep <- "replications/papers/moinet_2024_dryad/files"
if (file.exists(file.path(dep, "CA1.txt"))) {
  ca <- fread(file.path(dep, "CA1.txt"), colClasses = list(character = "MAT_Positives"))
  ca[, `:=`(period = match(substr(secrSession, 1, 2), c("1L", "3L", "4L", "5L")),
            grid = substr(secrSession, 3, 4), night = abs(Occasion), removed = as.integer(Occasion < 0))]
  ca[, period := c(1L, 2L, 3L, 4L)[match(substr(secrSession, 1, 2), c("1L", "3L", "4L", "5L"))]]
  setkey(ca, FKAnimalID, period, FKTrapID, night)
  k1 <- ca[, .(unit = FKAnimalID, period, trap = FKTrapID, occasion = night, removed)][order(unit, period, trap, occasion)]
  k2 <- cap[, .(unit, period, trap, occasion, removed = obs_removed)][order(unit, period, trap, occasion)]
  depcov <- unique(ca[, .(unit = FKAnimalID, sex = Sex, newage, ballum, cultpcr = CultPCR,
                          tested = Tested, exposed = Exposed, phase)])[order(unit)]
  oc <- u[order(unit)]
  dtrap <- rbindlist(lapply(1:4, function(p) rbindlist(lapply(1:2, function(g) {
    f <- file.path(dep, sprintf("LA%dS%d.txt", g, c(1, 3, 4, 5)[p]))
    t <- fread(f, header = FALSE, col.names = c("trap", "y", "x")); t[, `:=`(period = p, grid = paste0("s", g))] }))))
  m <- merge(tr[, .(trap, x, y, period)], dtrap[, .(trap, x, y, period)], by = c("trap", "period"))
  stopifnot(nrow(k1) == nrow(k2),
            isTRUE(all.equal(as.data.frame(k1), as.data.frame(k2), check.attributes = FALSE)),
            identical(depcov$unit, oc$unit), identical(depcov$sex, oc$unit_sex),
            identical(depcov$newage, oc$unit_newage), identical(depcov$tested, oc$unit_tested),
            identical(as.character(depcov$exposed), as.character(oc$unit_exposed)),
            identical(depcov$phase, oc$unit_phase),
            identical(as.character(depcov$ballum), as.character(oc$sero)),
            identical(as.character(depcov$cultpcr), as.character(oc$shed)),
            nrow(m) == 288L, all(abs(m$x.x - m$x.y) < 1e-9), all(abs(m$y.x - m$y.y) < 1e-9))
  DATA_CHECK <- paste0("Every capture in the eco table (344 mouse x trap x night rows, removals flagged) ",
    "equals CA1.txt, every trap coordinate equals the LA*.txt files, and the per-mouse covariates ",
    "(sex, newage, phase, tested, exposed) equal the deposit; the seropositive and shedding classes ",
    "rebuilt from the eco test columns equal the deposit's own 'ballum' and 'CultPCR' columns. ",
    "The deposit holds 344 captures of 230 mice; the paper's Table 1 prints 345 and 231 (see gaps.json).")
  message("data check passed")
} else { DATA_CHECK <- "deposit not cached: data check skipped"; message(DATA_CHECK) }

# ---- the secr capture histories, built from eco only ----
sess <- data.table(period = rep(pe$period, each = 2), grid = rep(c("s1", "s2"), 4))
sess <- merge(sess, pe, by = "period")[order(period, grid)]
sess[, sname := paste0(deposit_session, "L", grid)]
sdir <- file.path(tempdir(), "secrin"); dir.create(sdir, showWarnings = FALSE)
cs <- cap[sess[, .(period, grid, sname)], on = .(period, cluster_id = grid)][order(period, cluster_id, unit, occasion)]
cs[, occ := ifelse(obs_removed == 1L, -occasion, occasion)]
write.table(cs[, .(sname, unit, occ, trap, newage = unit_newage, sex = unit_sex, ballum = sero, cultpcr = shed)],
            file.path(sdir, "capt.txt"), row.names = FALSE, col.names = FALSE, quote = TRUE, na = "NA")
tf <- character(nrow(sess))
for (i in seq_len(nrow(sess))) { f <- file.path(sdir, paste0("traps_", sess$sname[i], ".txt")); tf[i] <- f
  t <- tr[period == sess$period[i] & grid == sess$grid[i], .(trap, x, y)][order(trap)]
  stopifnot(nrow(t) == 36L); write.table(t, f, row.names = FALSE, col.names = FALSE, quote = FALSE) }
cha <- read.capthist(file.path(sdir, "capt.txt"), tf, noccasions = sess$nights,
                     covnames = c("newage", "sex", "ballum", "cultpcr"))
cha <- shareFactorLevels(cha)
sesscov <- data.frame(season = sess$season, year = factor(sess$year), grid = sess$grid,
                      session2 = paste0("A", sess$period))
stopifnot(sum(sapply(cha, function(x) sum(abs(x)))) == 344L)

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- Table 1 ----
lab <- sess[, setNames(paste0("A", period, " Grid", substr(grid, 2, 2)), paste(period, grid))]
t1 <- function(p, g) {
  cc <- cap[period == p & cluster_id == g]; uu <- u[cap_period == p & grid == g]
  c(trap_nights = 36L * pe$nights[pe$period == p], detections = nrow(cc), animals = uniqueN(cc$unit),
    adults = sum(uu$unit_newage == "Ad"), juveniles = sum(uu$unit_newage == "J"),
    phase_I_only = sum(uu$unit_phase == "Ionly"), phase_II_only = sum(uu$unit_phase == "IIonly"),
    both_phases = sum(uu$unit_phase == "both"), not_sampled = sum(uu$unit_tested == "no"),
    mat_tested = sum(!is.na(uu$unit_mat_positive)),
    cultpcr_tested = sum(!is.na(uu$unit_culture_positive) | !is.na(uu$unit_pcr_positive)))
}
T1 <- sapply(seq_len(nrow(sess)), function(i) t1(sess$period[i], sess$grid[i]))
colnames(T1) <- lab[paste(sess$period, sess$grid)]
for (j in seq_len(ncol(T1))) for (nm in rownames(T1)) add(nm, colnames(T1)[j], T1[nm, j])
for (nm in rownames(T1)) add(nm, "total", sum(T1[nm, ]))

# ---- Table 2 ----
pos_col <- list(culture = "unit_culture_positive", pcr = "unit_pcr_positive",
                ballum = "unit_ballum_positive", mat_overall = "unit_mat_positive")
for (p in 1:4) {
  uu <- u[cap_period == p]; sl <- paste0("A", p)
  add("n_sampled", sl, sum(uu$unit_tested == "yes"))
  for (meth in names(pos_col)) { v <- uu[[pos_col[[meth]]]]; nt <- sum(!is.na(v)); np <- sum(v == 1L, na.rm = TRUE)
    ci <- binom.test(np, nt)$conf.int * 100
    add(paste0(meth, "_positive"), sl, np); add(paste0(meth, "_tested"), sl, nt)
    add(paste0(meth, "_pct"), sl, 100 * np / nt)
    add(paste0(meth, "_ci_low"), sl, ci[1]); add(paste0(meth, "_ci_high"), sl, ci[2]) }
}

# ---- Results text: sampling bias, silent shedders ----
io <- u[unit_phase == "Ionly"]
add("phase_I_only_sampled", "raw", sum(io$unit_tested == "yes"))
hasm <- !is.na(io$unit_mat_positive); hasc <- !is.na(io$unit_culture_positive); hasp <- !is.na(io$unit_pcr_positive)
add("sampled_all_three_tests", "phase I only", sum(hasm & hasc & hasp))
add("sampled_serology_only", "phase I only", sum(hasm & !hasc & !hasp))
add("sampled_culture_and_pcr_only", "phase I only", sum(!hasm & hasc & hasp))
add("sampled_culture_only", "phase I only", sum(!hasm & hasc & !hasp))
add("tested_total", "raw", sum(u$unit_tested == "yes"))
add("positive_any", "raw", sum(u$unit_exposed == "yes", na.rm = TRUE))
chi <- function(x, y, nm) { tb <- table(x, y); ct <- suppressWarnings(chisq.test(tb))
  add("chisq", nm, unname(ct$statistic)); add("df", nm, unname(ct$parameter)); add("p", nm, unname(ct$p.value)) }
chi(u$unit_sex, u$unit_phase, "sex x phase")
chi(u$unit_newage, u$unit_phase, "age x phase")
m_sero <- u[!is.na(sero)]; m_shed <- u[!is.na(shed)]
add("seropositive_adults", "raw", m_sero[unit_newage == "Ad", sum(sero == "pos")])
add("adults_tested_mat", "raw", m_sero[, sum(unit_newage == "Ad")])
add("seropositive_juveniles", "raw", m_sero[unit_newage == "J", sum(sero == "pos")])
add("juveniles_tested_mat", "raw", m_sero[, sum(unit_newage == "J")])
chi(m_sero$sero, m_sero$unit_newage, "seropositivity x age")
add("shedding_adults", "raw", m_shed[unit_newage == "Ad", sum(shed == "pos")])
add("adults_tested_cultpcr", "raw", m_shed[, sum(unit_newage == "Ad")])
add("shedding_juveniles", "raw", m_shed[unit_newage == "J", sum(shed == "pos")])
add("juveniles_tested_cultpcr", "raw", m_shed[, sum(unit_newage == "J")])
chi(m_shed$shed, m_shed$unit_newage, "shedding x age")
add("seropositive_females", "raw", m_sero[unit_sex == "F", sum(sero == "pos")])
add("females_tested_mat", "raw", m_sero[, sum(unit_sex == "F")])
add("seropositive_males", "raw", m_sero[unit_sex == "M", sum(sero == "pos")])
add("males_tested_mat", "raw", m_sero[, sum(unit_sex == "M")])
ct <- suppressWarnings(chisq.test(table(m_sero$sero, m_sero$unit_sex)))
add("df", "seropositivity x sex", unname(ct$parameter)); add("p", "seropositivity x sex", unname(ct$p.value))
add("shedding_females", "raw", m_shed[unit_sex == "F", sum(shed == "pos")])
add("females_tested_cultpcr", "raw", m_shed[, sum(unit_sex == "F")])
add("shedding_males", "raw", m_shed[unit_sex == "M", sum(shed == "pos")])
add("males_tested_cultpcr", "raw", m_shed[, sum(unit_sex == "M")])
chi(m_shed$shed, m_shed$unit_sex, "shedding x sex")
bp <- m_sero[unit_phase == "both"]; p2 <- m_sero[unit_phase == "IIonly"]
add("seropositive_both_phases", "raw", sum(bp$sero == "pos")); add("tested_both_phases", "raw", nrow(bp))
add("seroprevalence_pct", "both phases", 100 * mean(bp$sero == "pos"))
add("seropositive_phase_II_only", "raw", sum(p2$sero == "pos")); add("tested_phase_II_only", "raw", nrow(p2))
add("seroprevalence_pct", "phase II only", 100 * mean(p2$sero == "pos"))
pp <- m_sero[unit_phase %in% c("both", "IIonly")]
chi(pp$sero, pp$unit_phase, "seropositivity x phase (both vs II only)")
# the group order is the one the paper states for each comparison (adult vs juvenile, female vs
# male, shedders vs non-shedders, phase I only vs both, seropositive vs seronegative), so that the
# sign of t is comparable
tt <- function(x, g, nm, lev) { r <- t.test(x ~ factor(g, levels = lev))
  add("t", nm, unname(r$statistic)); add("df", nm, unname(r$parameter)); add("p", nm, unname(r$p.value)); invisible(r) }
tt(first$first, first$unit_newage, "first capture: age", c("Ad", "J"))
tt(first$first, first$unit_sex, "first capture: sex", c("F", "M"))
fs <- first[!is.na(shed)]; tt(fs$first, fs$shed, "first capture: shedding", c("pos", "neg"))
fp <- first[unit_phase %in% c("Ionly", "both")]
tt(fp$first, fp$unit_phase, "first capture: phase I only vs both", c("Ionly", "both"))
fo <- first[!is.na(sero)]
add("mean_first_capture", "seropositive", fo[sero == "pos", mean(first)])
add("sd_first_capture", "seropositive", fo[sero == "pos", sd(first)])
add("mean_first_capture", "seronegative", fo[sero == "neg", mean(first)])
add("sd_first_capture", "seronegative", fo[sero == "neg", sd(first)])
tt(fo$first, fo$sero, "first capture: seropositivity", c("pos", "neg"))
kn <- u[!is.na(sero) & !is.na(shed) & shed == "pos"]
add("silent_shedders", "raw", sum(kn$sero == "neg")); add("shedding_with_both_statuses", "raw", nrow(kn))
add("silent_shedder_pct", "raw", 100 * mean(kn$sero == "neg"))
jv <- kn[unit_newage == "J"]
add("silent_shedders_juv", "autumn 2017", jv[cap_period == 2, sum(sero == "neg")])
add("shedding_juv", "autumn 2017", jv[cap_period == 2, .N])
add("silent_shedders_juv", "autumn 2018", jv[cap_period == 4, sum(sero == "neg")])
add("shedding_juv", "autumn 2018", jv[cap_period == 4, .N])
add("silent_shedder_pct", "juveniles autumn", jv[cap_period %in% c(2, 4), 100 * mean(sero == "neg")])

# ---- Table 3: the 13 printed models (fits cached one file each) ----
M <- list(
  a1 = list(k = "a1: g0~year sigma~session",  hcov = NULL, model = list(g0~year, sigma~session)),
  a2 = list(k = "a2: g0~session sigma~session", hcov = NULL, model = list(g0~session, sigma~session)),
  a3 = list(k = "a3: g0~season+year sigma~session", hcov = NULL, model = list(g0~season+year, sigma~session)),
  b1 = list(k = "b1: g0~session+age sigma~session", hcov = NULL, model = list(g0~session+newage, sigma~session)),
  b2 = list(k = "b2: g0~session+age sigma~session+age", hcov = NULL, model = list(g0~session+newage, sigma~session+newage)),
  b3 = list(k = "b3: g0~year+age sigma~session", hcov = NULL, model = list(g0~year+newage, sigma~session)),
  c1 = list(k = "c1: ballum: g0~session+age sigma~session+h2 pmix~ts", hcov = "ballum",
            model = list(g0~session+newage, sigma~session+h2, pmix~session2)),
  c2 = list(k = "c2: ballum: g0~session+age+h2 sigma~session+h2 pmix~ts", hcov = "ballum",
            model = list(g0~session+newage+h2, sigma~session+h2, pmix~session2)),
  c3 = list(k = "c3: ballum: g0~year+age sigma~session+h2 pmix~ts", hcov = "ballum",
            model = list(g0~year+newage, sigma~session+h2, pmix~session2)),
  d1 = list(k = "d1: shedder: g0~session+age+h2 sigma~session+h2 pmix~ts", hcov = "cultpcr",
            model = list(g0~session+newage+h2, sigma~session+h2, pmix~session2)),
  d2 = list(k = "d2: shedder: g0~year+age+h2 sigma~session+h2 pmix~ts", hcov = "cultpcr",
            model = list(g0~year+newage+h2, sigma~session+h2, pmix~session2)),
  d3 = list(k = "d3: shedder: g0~year+age sigma~session+h2 pmix~ts", hcov = "cultpcr",
            model = list(g0~year+newage, sigma~session+h2, pmix~session2)),
  d4 = list(k = "d4: shedder: g0~session+age sigma~session+h2 pmix~ts", hcov = "cultpcr",
            model = list(g0~session+newage, sigma~session+h2, pmix~session2)))
fits <- list()
for (nm in names(M)) {
  f <- file.path(fitdir, paste0(nm, ".rds"))
  if (!file.exists(f)) { message("fitting ", nm, " ", format(Sys.time()))
    fit <- secr.fit(cha, model = M[[nm]]$model, hcov = M[[nm]]$hcov, CL = TRUE, sessioncov = sesscov,
                    trace = FALSE, ncores = NCORES)
    saveRDS(fit, f) }
  fits[[nm]] <- readRDS(f)
}
ic <- do.call(rbind, lapply(names(M), function(nm) { fit <- fits[[nm]]; a <- AIC(fit, criterion = "AIC")
  data.frame(nm = nm, npar = a$npar[1], loglik = a$logLik[1], aic = a$AIC[1], aicc = a$AICc[1]) }))
ic$panel <- substr(ic$nm, 1, 1)
ic$daicc <- ave(ic$aicc, ic$panel, FUN = function(x) x - min(x))
for (i in seq_len(nrow(ic))) { k <- M[[ic$nm[i]]]$k
  add("npar", k, ic$npar[i]); add("loglik", k, ic$loglik[i]); add("aic", k, ic$aic[i])
  add("aicc", k, ic$aicc[i]); add("daicc", k, ic$daicc[i]) }

# ---- Tables 4 and 5: estimates from d1 ----
best <- fits$d1
nd <- CJ(session = factor(sess$sname, levels = sess$sname), newage = c("Ad", "J"), h2 = c("neg", "pos"), sorted = FALSE)
nd <- as.data.frame(nd)
nd$session2 <- factor(paste0("A", sess$period[match(nd$session, sess$sname)]))
nd$year <- factor(sess$year[match(nd$session, sess$sname)])
nd$season <- sess$season[match(nd$session, sess$sname)]
nd$grid <- sess$grid[match(nd$session, sess$sname)]
nd$newage <- factor(nd$newage, levels = levels(covariates(cha[[1]])$newage))
nd$h2 <- factor(nd$h2, levels = c("neg", "pos"))
pr <- predict(best, newdata = nd)
labq <- function(i) sprintf("d1 | A%d Grid%s %s %s", sess$period[match(nd$session[i], sess$sname)],
                            substr(nd$grid[i], 2, 2), ifelse(nd$newage[i] == "Ad", "Adult", "Juvenile"),
                            ifelse(nd$h2[i] == "pos", "Shedder", "Non-shedder"))
for (i in seq_len(nrow(nd))) { p <- pr[[i]]; m <- labq(i)
  add("g0", m, p["g0", "estimate"], p["g0", "SE.estimate"])
  add("g0_lcl", m, p["g0", "lcl"]); add("g0_ucl", m, p["g0", "ucl"]) }
seen5 <- character()
for (i in seq_len(nrow(nd))) {
  m <- sprintf("d1 | A%d Grid%s %s", sess$period[match(nd$session[i], sess$sname)], substr(nd$grid[i], 2, 2),
               ifelse(nd$h2[i] == "pos", "Shedder", "Non-shedder"))
  if (m %in% seen5) next
  seen5 <- c(seen5, m); p <- pr[[i]]
  A <- function(s) pi * (2.45 * s)^2 / 10000
  add("sigma", m, p["sigma", "estimate"], p["sigma", "SE.estimate"])
  add("area_ha", m, A(p["sigma", "estimate"]))
  add("area_lcl", m, A(p["sigma", "lcl"])); add("area_ucl", m, A(p["sigma", "ucl"]))
}

# ---- densities from d1 (Results text / Figure 3) ----
df_ <- file.path(fitdir, "derived_d1.rds")
if (!file.exists(df_)) saveRDS(list(all = derived(best, ncores = NCORES),
                                    grp = derived(best, groups = "cultpcr", ncores = NCORES)), df_)
dd <- readRDS(df_)
Dall <- sapply(dd$all, function(x) x["D", "estimate"])
Dshed <- sapply(dd$grp, function(x) x$pos["D", "estimate"])
cat("density per session (all mice): ", paste(sprintf("%s %.2f", names(Dall), Dall), collapse = "; "), "\n")
cat("density per session (shedders): ", paste(sprintf("%s %.2f", names(Dshed), Dshed), collapse = "; "), "\n")
add("density_min", "d1 all mice", min(Dall)); add("density_max", "d1 all mice", max(Dall))
add("density_min", "d1 shedders", min(Dshed)); add("density_max", "d1 shedders", max(Dshed))

ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))

gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
res <- write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = paste("Moinet, M., Abrahao, C. R., Gasparotto, V. P. O., Wilkinson, D. A., Vallee, E., Benschop, J.",
                "& Russell, J. C. (2024). Density matters: How population dynamics of house mice (Mus musculus)",
                "inform the epidemiology of Leptospira. Journal of Applied Ecology 61(9), 2194-2206."),
  paper_doi = "10.1111/1365-2664.14714", tier = "hard", family = "Spatial capture-recapture",
  eco_version = ECO_VERSION,
  engine = paste0("secr ", packageVersion("secr"), " secr.fit(CL = TRUE), half-normal detection, multi-catch detectors, hybrid mixtures (hcov)"),
  models = c("(a) 3 session-covariate models", "(b) 3 individual-covariate models",
             "(c) 3 hybrid mixture models, class = MAT Ballum seropositivity",
             "(d) 4 hybrid mixture models, class = shedding (culture and/or PCR)"),
  authors_fit = paste("secr 3.2.0 under R 3.4.2: conditional-likelihood SECR, half-normal detection, each grid x",
                      "trapping session a separate session (8 sessions, 10-12 nights), mice sampled in the removal",
                      "phase given known zero histories after removal; 88 candidate models compared by AICc in three",
                      "stages (session covariates, individual covariates, hybrid mixture models with pmix by trapping",
                      "session); no mask or buffer specified, so secr's default."),
  we_fit = paste("The same 13 printed models on the eco table alone: captures, removals, trap coordinates, grids,",
                 "nights per session, age class, sex and the Leptospira test results all come from eco_fetch();",
                 "the seropositive and shedding classes are rebuilt from the eco MAT-Ballum, culture and PCR columns.",
                 "Mask: secr's default (buffer 100 m, nx = 64) over the eco trap coordinates, as in the authors' script."),
  data_check = DATA_CHECK))
