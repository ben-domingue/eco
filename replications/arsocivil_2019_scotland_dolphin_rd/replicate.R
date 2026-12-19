#!/usr/bin/env Rscript
# Replication: Arso Civil, Cheney, Quick, Islas-Villanueva, Graves, Janik, Thompson & Hammond (2019),
# Ecology and Evolution 9(1):533-544, juvenile/adult survival of east-coast Scotland bottlenose dolphins
# from robust-design photo-ID histories (205 dolphins, 27 field seasons x 3-5 monthly occasions), refit
# from the eco table.
# Targets (published.csv): Supporting Information Table S1 (number of parameters, QAICc, delta QAICc,
# QAICc weight and Q-deviance of the 15 robust-design models), Results 3.1 (gamma'', gamma', survival
# trend end points, constant survival of model 2, delta QAICc 9.6), Table 1 (robust-design survival),
# Methods 2.2 (c-hat = 1.629 from U-CARE) and the raw counts in Results (205 dolphins; 43 / 66 / 96 by sex).
# Models (Table S1 notation): S = apparent survival, gamma'' = P(outside | inside before), gamma' =
# P(outside | outside before), p(txs) = capture probability for every secondary occasion (131), c = p,
# pi = Pledger two-class mixture.
# Engine: Program MARK is not available here, so RMark cannot run. The robust-design likelihood is written
# out in rdfull.cpp (TMB, analytic gradients) and maximised with nlminb + BFGS: MARK's "Robust Design" with
# the full closed-captures likelihood (f0 per season, log link), logit links elsewhere. The mixture is coded
# as MARK's heterogeneity robust design: a class proportion pi per season and class 2 = class 1 shifted by
# one common logit constant. That structure was chosen by fitting the candidates (see gaps.json).
# Run from the repo root: Rscript replications/arsocivil_2019_scotland_dolphin_rd/replicate.R
suppressPackageStartupMessages({library(eco); library(jsonlite); library(R2ucare)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "arsocivil_2019_scotland_dolphin_rd"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)
source(file.path(here, "rd_lib.R")); rd_compile(file.path(here, "rdfull.cpp"))
CORES <- 6L

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 205 * 131, length(unique(d$unit)) == 205, length(unique(d$period)) == 27, all(d$y %in% 0:1))
d <- d[order(d$unit, d$period, d$occasion), ]
n_occ <- as.integer(table(d$period[d$unit == d$unit[1]]))
stopifnot(identical(n_occ, c(3L, 4L, 5L, 5L, 5L, 4L, rep(5L, 21))))
Y <- matrix(d$y, 205, 131, byrow = TRUE, dimnames = list(unique(d$unit), NULL))
prim <- rep(0:26, n_occ)
D <- rd_data(Y, prim)
sexes <- d[!duplicated(d$unit), c("unit", "unit_sex", "unit_sexed_period")]

# ---- Data check: the eco table against the authors' deposited RMark input (Dryad doi:10.5061/dryad.8qm8r4m,
# version 13298), read as text. Nothing from it enters a fit or a scored row. ----
dep <- "replications/papers/arsocivil_2019/dryad"
if (file.exists(file.path(dep, "rd.txt"))) {
  rd_ch <- function(f) { l <- trimws(gsub("\r", "", readLines(f, warn = FALSE))); l <- l[nzchar(l)]; sapply(strsplit(l, " +"), `[`, 1) }
  ch <- rd_ch(file.path(dep, "rd.txt")); ms <- rd_ch(file.path(dep, "ms.txt"))
  stopifnot(identical(unname(apply(Y, 1, paste, collapse = "")), ch))
  ti <- readLines(file.path(dep, "time_intervals.txt"), warn = FALSE)
  iv <- as.integer(strsplit(sub(".*c\\((.*)\\).*", "\\1", grep("^time.intervals=c", ti, value = TRUE)), ",")[[1]])
  stopifnot(identical(cumsum(c(0L, iv)), prim))
  last_lab <- sapply(strsplit(ms, ""), function(s) tail(s[s != "0"], 1))
  stopifnot(identical(unname(last_lab), sexes$unit_sex))
  message("eco table = the deposited robust-design file (205 histories x 131 occasions, same row order), the time intervals and the final sex label of the multistate file")
} else message("deposited files not cached: data check skipped")

# Data gate (data_gate.R). Sex counts are subgroups of the 205 analysed animals: materiality is
# measured against the 205 (denom), so 1-2 relabelled animals are a minor difference, not a stop.
source("replications/data_gate.R")
dep_ok <- exists("ch")
gate <- data_gate(here, rbind(
  gate_check("dolphins (histories)", "count", eco = nrow(Y), deposit = if (dep_ok) length(ch) else NA, paper = 205, source = "Results 3.1"),
  gate_check("secondary occasions", "design", eco = ncol(Y), deposit = if (dep_ok) nchar(ch[1]) else NA, source = "deposit"),
  gate_check("primary periods (seasons)", "design", eco = length(unique(prim)), source = "eco (the paper does not print the count)"),
  gate_check("histories differing from the deposit (0 = none)", "design", eco = if (dep_ok) sum(unname(apply(Y, 1, paste, collapse = "")) != ch) else NA, deposit = 0, source = "deposit"),
  gate_check("males", "count", eco = sum(sexes$unit_sex == "M"), deposit = if (dep_ok) sum(last_lab == "M") else NA, paper = 43, denom = 205, source = "Results 3.2"),
  gate_check("females", "count", eco = sum(sexes$unit_sex == "F"), deposit = if (dep_ok) sum(last_lab == "F") else NA, paper = 66, denom = 205, source = "Results 3.2"),
  gate_check("unknown sex", "count", eco = sum(sexes$unit_sex == "U"), deposit = if (dep_ok) sum(last_lab == "U") else NA, paper = 96, denom = 205, source = "Results 3.2")))
if (gate$stop) quit(save = "no")

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- Raw counts and c-hat. c-hat: the paper ran U-CARE on the single-state juvenile/adult data; the U-CARE
# CJS test (Test 2 + Test 3) on the annual histories (a season = seen in any of its months) gives it. ----
add("n_dolphins", "raw", nrow(Y))
add("males", "raw", sum(sexes$unit_sex == "M")); add("females", "raw", sum(sexes$unit_sex == "F")); add("unknown_sex", "raw", sum(sexes$unit_sex == "U"))
annual <- t(apply(Y, 1, function(r) tapply(r, prim, max)))
gof <- overall_CJS(annual, rep(1, nrow(annual)))
c_hat <- gof$chi2 / gof$degree_of_freedom
add("c_hat", "raw", c_hat)
cat(sprintf("U-CARE CJS test on annual histories: chi2 %.3f, df %d, c-hat %.4f\n", gof$chi2, gof$degree_of_freedom, c_hat))

# ---- The 15 models of Table S1. Models 1 and 2 are printed with gamma'(t) but have 191 and 190 parameters,
# against 214 for model 5 with the same label, and the text gives a constant gamma' for model 1: they are
# gamma'(.) (see gaps.json). ----
labs <- c("1: S(trend) g''(.) g'(.) p(txs) pi", "2: S(.) g''(.) g'(.) p(txs) pi", "3: S(.) g''=g'=0 p(txs) pi",
          "4: S(.) g''(.)=g'(.) p(txs) pi", "5: S(.) g''(.) g'(t) p(txs) pi", "6: S(.) g''(t)=g'(t) p(txs) pi",
          "7: S(.) g''(t) g'(.) p(txs) pi", "8: S(.) g''(t) g'(t) p(txs) pi", "9: S(.) g''(t)=g'(t) p(txs)",
          "10: S(.) g''(t) g'(t) p(txs)", "11: S(.) g''(t) g'(.) p(txs)", "12: S(.) g''(.) g'(.) p(txs)",
          "13: S(.) g''(.) g'(t) p(txs)", "14: S(.) g''(.)=g'(.) p(txs)", "15: S(.) g''=g'=0 p(txs)")
specs <- list(
  spec(S = "trend", move = "markov", mix = TRUE), spec(move = "markov", mix = TRUE), spec(mix = TRUE),
  spec(move = "random", mix = TRUE), spec(move = "markov", gp = "t", mix = TRUE), spec(move = "random", gpp = "t", mix = TRUE),
  spec(move = "markov", gpp = "t", mix = TRUE), spec(move = "markov", gpp = "t", gp = "t", mix = TRUE),
  spec(move = "random", gpp = "t"), spec(move = "markov", gpp = "t", gp = "t"), spec(move = "markov", gpp = "t"),
  spec(move = "markov"), spec(move = "markov", gp = "t"), spec(move = "random"), spec())
fits_f <- file.path(here, "fits.rds")
fits <- if (file.exists(fits_f)) readRDS(fits_f) else list()
for (i in seq_along(specs)) if (is.null(fits[[labs[i]]])) {
  message("fitting ", labs[i]); t0 <- Sys.time()
  f <- rd_fit(specs[[i]], D, nstart = 16, cores = CORES)
  f$secs <- as.numeric(difftime(Sys.time(), t0, units = "secs"))
  f$obj <- NULL; f$par_hat <- f$opt$par
  fits[[labs[i]]] <- f; saveRDS(fits, fits_f)
}
# Nested models: start each mixture model also at the optimum of every mixture model it nests (so its maximum is
# never below theirs), sweep pi again, keep any improvement; repeat until a full pass changes nothing.
nest <- list(c(4, 3), c(2, 3), c(2, 4), c(1, 2), c(5, 2), c(7, 2), c(6, 4), c(8, 5), c(8, 6), c(8, 7))
if (!isTRUE(attr(fits, "polished"))) {
  repeat {
    changed <- FALSE
    for (pr in nest) { b <- pr[1]; s <- pr[2]
      st <- rd_embed(fits[[labs[s]]]$pl, specs[[s]], specs[[b]], D)
      f <- rd_sweep(rd_fit1(specs[[b]], D, st), specs[[b]], D, CORES, verbose = FALSE)
      if (f$nll < fits[[labs[b]]]$nll - 1e-4) {
        message(sprintf("  model %d from model %d: -2lnL %.3f -> %.3f", b, s, 2 * fits[[labs[b]]]$nll, 2 * f$nll))
        f$starts <- fits[[labs[b]]]$starts; f$secs <- fits[[labs[b]]]$secs; f$obj <- NULL; f$par_hat <- f$opt$par
        fits[[labs[b]]] <- f; changed <- TRUE }
    }
    if (!changed) break
  }
  attr(fits, "polished") <- TRUE; saveRDS(fits, fits_f)
}
# rebuild the TMB objects (not cached) and the Hessians
for (i in seq_along(specs)) {
  f <- fits[[labs[i]]]; b <- rd_build(specs[[i]], D)
  f$obj <- TMB::MakeADFun(b$dat, b$par, map = b$map, DLL = "rdfull", silent = TRUE)
  f$opt$par <- f$par_hat; fits[[labs[i]]] <- rd_finish(f, c_hat)
}

# ---- QAICc as MARK writes it: -2lnL / c-hat + 2K + 2K(K+1)/(n - K - 1). K = the number of parameters in our
# design (identifiable by construction; MARK counts by the rank of its Hessian, see gaps.json). n = 3709, the
# number of sightings (secondary-occasion detections); MARK does not print it in the paper. Q-deviance =
# (-2lnL - -2lnL(saturated)) / c-hat, with MARK's saturated model for this data type: the closed parts fitted
# exactly (N_k = M_k, giving sum ln M_k!) and the encounter histories at their observed frequencies
# (sum n_h ln(n_h / 205) over the 194 distinct 131-occasion histories). ----
n_ess <- sum(Y)
hf <- table(apply(Y, 1, paste, collapse = ""))
ll_sat <- sum(lgamma(D$M + 1)) + sum(hf * log(hf / nrow(Y)))
m2ll <- sapply(fits, function(f) 2 * f$nll); Kn <- sapply(fits, `[[`, "npar")
qaicc <- m2ll / c_hat + 2 * Kn + 2 * Kn * (Kn + 1) / (n_ess - Kn - 1)
dq <- qaicc - min(qaicc); w <- exp(-dq / 2) / sum(exp(-dq / 2))
for (i in seq_along(labs)) {
  add("np", labs[i], Kn[i]); add("qaicc", labs[i], qaicc[i]); add("delta_qaicc", labs[i], dq[i])
  add("weight", labs[i], w[i]); add("qdev", labs[i], (m2ll[i] + 2 * ll_sat) / c_hat)
}
add("delta_qaicc_vs_model2", labs[1], qaicc[2] - qaicc[1])

# ---- Real parameters with MARK's c-hat-inflated SEs and logit-scale 95% intervals ----
real <- function(f, which, x) {               # x: design row on the logit scale of S / gamma
  idx <- which(names(f$opt$par) == which); b <- f$opt$par[idx]; V <- f$V[idx, idx, drop = FALSE]
  eta <- sum(x * b); se <- sqrt(drop(t(x) %*% V %*% x))
  c(est = plogis(eta), lcl = plogis(eta - 1.96 * se), ucl = plogis(eta + 1.96 * se), se_logit = se)
}
f1 <- fits[[labs[1]]]; f2 <- fits[[labs[2]]]
r <- real(f1, "bgpp", 1); add("gamma_dprime", labs[1], r[["est"]]); add("gamma_dprime_lcl", labs[1], r[["lcl"]]); add("gamma_dprime_ucl", labs[1], r[["ucl"]])
r <- real(f1, "bgp", 1);  add("gamma_prime", labs[1], r[["est"]]); add("gamma_prime_lcl", labs[1], r[["lcl"]]); add("gamma_prime_ucl", labs[1], r[["ucl"]])
r <- real(f1, "bS", c(1, 0)); add("S_1990", labs[1], r[["est"]]); add("S_1990_lcl", labs[1], r[["lcl"]]); add("S_1990_ucl", labs[1], r[["ucl"]])
r <- real(f1, "bS", c(1, 25)); add("S_2015", labs[1], r[["est"]]); add("S_2015_lcl", labs[1], r[["lcl"]]); add("S_2015_ucl", labs[1], r[["ucl"]])
r <- real(f2, "bS", 1); add("S", labs[2], r[["est"]]); add("S_lcl", labs[2], r[["lcl"]]); add("S_ucl", labs[2], r[["ucl"]]); add("S_ucl_discussion", labs[2], r[["ucl"]])
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))

# ---- Diagnostics for gaps.json ----
pub <- read.csv(file.path(here, "published.csv"), stringsAsFactors = FALSE)
pK <- pub$published[pub$param == "np"]; pQ <- pub$published[pub$param == "qaicc"]
m2ll_pub <- c_hat * (pQ - 2 * pK - 2 * pK * (pK + 1) / (n_ess - pK - 1))   # MARK's -2lnL implied by the table
qaicc_pubK <- m2ll / c_hat + 2 * pK + 2 * pK * (pK + 1) / (n_ess - pK - 1)  # our -2lnL with MARK's K
diag <- data.frame(model = labs, K_ours = Kn, K_rank = sapply(fits, `[[`, "rank"), K_mark = pK,
                   m2ll_ours = round(m2ll, 2), m2ll_mark = round(m2ll_pub, 2), diff = round(m2ll - m2ll_pub, 2),
                   qaicc_ours_markK = round(qaicc_pubK, 2), qaicc_pub = pQ, secs = round(sapply(fits, `[[`, "secs")))
print(diag, row.names = FALSE)
saveRDS(diag, file.path(tempdir(), "diag.rds"))
fmt <- function(i) sprintf("%s %.2f (MARK %.2f)", sub(":.*", "", labs[i]), m2ll[i], m2ll_pub[i])
nopi <- 9:15; pim <- 1:8
st1 <- fits[[labs[1]]]$starts; st2 <- fits[[labs[2]]]$starts
gaps <- list(
  list(rows = "np | all 15 models; qaicc | all 15 models (and through them delta_qaicc and weight)", cause = "software_default",
       note = sprintf(paste0(
         "MARK counts parameters from the rank of its Hessian; we count the parameters of our design (every one identifiable by construction: ",
         "gamma'(t) has its first interval tied to the second because every animal is released inside, so nothing informs it). Our K equals MARK's for models %s and ",
         "is %s below it for the others. With MARK's K, our -2lnL reproduces the published QAICc of the no-mixture models to within %.2f (%s). ",
         "Otherwise the QAICc formula is MARK's, with c-hat = %.4f from our U-CARE Test 2 + Test 3 on the annual histories (1.629 printed) and n = %d, the number of sightings: ",
         "MARK's effective sample size is not printed, and n is our choice. The published QAICc and Q-deviance of the 15 models imply an n between 3546 and 3793 ",
         "from the table alone, and 3711-3712 from our no-mixture likelihoods; the difference from 3709 moves QAICc by about 0.01."),
         paste(which(pK == Kn), collapse = ", "), paste(sort(unique(pK[pK != Kn] - Kn[pK != Kn])), collapse = " or "), max(abs(qaicc_pubK[nopi] - pQ[nopi])),
         paste(sprintf("%s: %.2f vs %.2f", sub(":.*", "", labs[nopi]), qaicc_pubK[nopi], pQ[nopi]), collapse = "; "), c_hat, n_ess)),
  list(rows = "qaicc, delta_qaicc, weight, qdev | models 1-8 (with pi); delta_qaicc | models 9-15 (measured from a different top model); delta_qaicc_vs_model2; gamma rows and S_1990_lcl of model 1", cause = "software_default",
       note = sprintf(paste0(
         "The Pledger models with a class proportion per season have many local optima (each season's pi can sit near 0, near 1 or inside), and MARK reports one of them. ",
         "Evidence: MARK's model 4 (random emigration, -2lnL %.2f implied by its QAICc) is worse than its model 3 (no emigration, %.2f), which model 4 nests, so MARK's model 4 is ",
         "not at its maximum. Our search (16 random starts, then season by season restarts of pi until nothing improves, then starts at the optimum of every nested mixture model) finds higher likelihoods for every mixture model: %s. ",
         "The 16 random starts alone (before the sweeps and the nested starts) end at -2lnL from %.2f to %.2f for model 2 (MARK %.2f) and %.2f to %.2f for model 1 (MARK %.2f). ",
         "Across those optima survival barely moves (model 2: %.3f-%.3f; model 1: %.3f-%.3f in 1990, %.3f-%.3f in 2015), but gamma'' (%.3f-%.3f) and gamma' ",
         "(%.3f-%.3f) in model 1 move with the optimum, and so do their intervals. ",
         "The consequence for the paper's main model choice: at our optima the survival trend (model 1) gains only %.2f in -2lnL over constant survival (model 2), ",
         "so model 2 has the lowest QAICc and model 1 sits %.2f above it, where the paper (from MARK's optima, model 2 being %.2f worse than ours) has the trend model ahead by 9.6. ",
         "A separate check outside this script (48 further random starts per model, seed 99, each of the best four swept) found no higher maximum for model 1 or model 2. ",
         "The survival estimates themselves (0.948 constant; 0.931 in 1990 to 0.960 in 2015) and their intervals reproduce at our optima."),
         m2ll_pub[4], m2ll_pub[3], paste(sapply(pim, fmt), collapse = "; "),
         min(st2$m2ll), max(st2$m2ll), m2ll_pub[2], min(st1$m2ll), max(st1$m2ll), m2ll_pub[1],
         min(st2$S_first), max(st2$S_first), min(st1$S_first), max(st1$S_first), min(st1$S_last), max(st1$S_last),
         min(st1$gpp), max(st1$gpp), min(st1$gp), max(st1$gp), m2ll[2] - m2ll[1], qaicc[1] - qaicc[2], m2ll_pub[2] - m2ll[2])),
  list(rows = "context (no-mixture models 9-15 likelihoods)", cause = "software_default",
       note = sprintf(paste0("Without the mixture there is one optimum and our -2lnL equals MARK's (implied by QAICc, n = %d, c-hat %.4f) to within 0.3: %s. ",
         "Where ours is lower (models 9, 10, 11, time-varying gamma'') MARK stopped short at gamma'' estimates on the 0 boundary. ",
         "The Q-deviance of model 15 (ours %.2f, published 5668) differs by rounding of the same 0.02 in -2lnL and of n."),
         n_ess, c_hat, paste(sapply(nopi, fmt), collapse = "; "), (m2ll[15] + 2 * ll_sat) / c_hat)),
  list(rows = "males | raw; females | raw; unknown_sex | raw", cause = "other",
       note = paste0("The paper reports 43 males, 66 females and 96 of unknown sex; the deposited multistate file (final label of each of the 205 histories) gives 42, 65 and 98, ",
         "and eco's unit_sex equals it (asserted in the build script and in the data check above). The deposit, not the eco build, differs from the paper's count.")),
  list(rows = "S_ucl_discussion | model 2", cause = "paper_error",
       note = "The same interval of the constant survival estimate is printed as 0.933-0.959 in Results 3.1 and Table 1 and as 0.933-0.960 in Discussion 4.1; ours (0.9593) matches the first."),
  list(rows = "context: labels of models 1 and 2 in Table S1", cause = "paper_error",
       note = paste0("Table S1 prints models 1, 2 and 5 all with gamma''(.) gamma'(t), but models 1 and 2 have 191 and 190 parameters against 214 for model 5, ",
         "and the Results give a constant gamma' (0.712) for model 1. Models 1 and 2 are fitted as gamma''(.) gamma'(.), model 5 as gamma''(.) gamma'(t)."))
)
stopifnot(c_hat > 1.6289 && c_hat < 1.6300)

write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Arso Civil, M., Cheney, B., Quick, N. J., Islas-Villanueva, V., Graves, J. A., Janik, V. M., Thompson, P. M. & Hammond, P. S. (2019). Variations in age- and sex-specific survival rates help explain population trend in a discrete marine mammal population. Ecology and Evolution 9(1), 533-544.",
  paper_doi = "10.1002/ece3.4772", tier = "hard", family = "Robust design (Pollock / Kendall, temporary emigration, Pledger mixture)", eco_version = ECO_VERSION,
  engine = paste0("own robust-design likelihood (MARK's full closed-captures robust design with Markovian / random temporary emigration and a per-season Pledger mixture) in TMB ",
                  packageVersion("TMB"), ", maximised with nlminb and optim BFGS; R2ucare ", packageVersion("R2ucare"), " for c-hat. Program MARK was not available, so RMark could not run."),
  models = labs,
  authors_fit = "RMark + Program MARK: robust design with full closed-captures likelihood, 27 field seasons (primary) x 3-5 months (secondary), p = c varying by season and month, temporary emigration none / random / Markovian, constant or time-varying, with and without Pledger two-class heterogeneity; c-hat = 1.629 from U-CARE; model selection by QAICc. Survival trend fitted on the best capture and emigration structure.",
  we_fit = "The same 15 models on the eco table alone (205 dolphins x 131 secondary occasions), written as MARK's likelihood in TMB: S constant or a logit-linear trend over the 26 intervals; gamma'' / gamma' constant or per interval (gamma'(t) with its uninformative first interval tied to the second); p per secondary occasion; pi per season with class 2 = class 1 + one logit shift; f0 per season. c-hat from U-CARE (R2ucare) on the annual histories; QAICc with n = number of sightings; SEs inflated by sqrt(c-hat) and logit-scale 95% intervals, as MARK does.",
  data_check = "The eco table equals the deposited RMark robust-design file history for history in the same order (205 x 131), with the deposited time intervals, and its unit_sex equals the final label of the deposited multistate file."))
