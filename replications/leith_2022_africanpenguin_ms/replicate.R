#!/usr/bin/env Rscript
# Replication: Leith, Grigg, Barham, Barham, Ludynia, McGeorge, Mdluli, Parsons, Waller & Sherley (2022).
# Intercolony variation in reproductive skipping in the African penguin. Ecology and Evolution 12: e9255.
# Targets (published.csv): Appendix S2 Tables S1-S4 (marking and encounter counts, R2ucare GOF tests,
# the 101 multistate models with k, QAICc, delta QAICc and QDeviance), Results text (GOF, constant
# survival, survival range), Figure 5 (constant transition model, printed estimates +- SE) and
# Appendix S1 (correlation of breeder survival between colonies from model B32).
# Model, as in the paper and the authors' RMark code (read as text, never run): multistate CJS with
# states B (breeder), N (nonbreeder), P (prebreeder), groups = colony, 8 seasons 2013-2020, the
# authors' fixed parameters, and c-hat = 1.78 for QAICc. Fitted with marked::crm(model = "hmmMSCJS").
# Run from the repo root: Rscript replications/leith_2022_africanpenguin_ms/replicate.R
suppressPackageStartupMessages({library(eco); library(marked); library(R2ucare); library(parallel); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "leith_2022_africanpenguin_ms"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)
CHAT <- 1.78          # the paper's variance inflation factor (Results; adjust.chat(1.78) in the authors' code)
CORES <- 8L

# ---- data from eco ----
d <- eco_fetch(TABLE)
per <- eco_periods(TABLE); per <- per[order(per$period), ]
stopifnot(nrow(d) == 899L * 8L, all(per$year == 2013:2020))
d <- d[order(d$unit, d$period), ]
st <- ifelse(d$y_raw == "0", "0", d$y_raw)            # the paper's three states: y_raw keeps P apart from N
stopifnot(all(st %in% c("0", "B", "N", "P")), all((d$y == 0) == (st == "0")), all((d$y == 2) == (st %in% c("N", "P"))))
ch <- tapply(st, d$unit, paste, collapse = "")
col <- tapply(d$unit_colony, d$unit, `[`, 1)
df <- data.frame(ch = as.character(ch), colony = factor(ifelse(col == "Robben Island", "Robben", "Stony")), stringsAsFactors = FALSE)
stopifnot(nrow(df) == 899L, sum(df$colony == "Robben") == 387L)

# Histories the authors' fixed parameters make impossible (probability 0): a nonbreeder encounter in
# 2014, where the authors fix p(N, 2014) = 0, and a P encounter followed directly by N, where they fix
# psi(P -> N) = 0. They carry no information under those fixes; see gaps.json for how MARK scored them.
imp <- substr(df$ch, 2, 2) == "N" | grepl("PN", df$ch)
stopifnot(sum(substr(df$ch, 2, 2) == "N") == 38L, sum(grepl("PN", df$ch)) == 4L, sum(imp) == 42L)

# ---- design data, covariates and the authors' fixes ----
pr <- process.data(df[!imp, ], model = "hmmMSCJS", strata.labels = c("B", "N", "P"), groups = "colony", begin.time = 2013)
dd <- make.design.data(pr)
yr <- function(t) as.integer(as.character(t))
for (k in c("S", "Psi")) {           # spawner biomass in November of year t, for survival / transition t -> t+1 (millions)
  dd[[k]]$Fish    <- per$fish_spawner_biomass[match(yr(dd[[k]]$time), per$year)] / 1e6
  dd[[k]]$Sardine <- per$sardine_spawner_biomass[match(yr(dd[[k]]$time), per$year)] / 1e6
  dd[[k]]$Anchovy <- per$anchovy_spawner_biomass[match(yr(dd[[k]]$time), per$year)] / 1e6
  stopifnot(!anyNA(dd[[k]]$Fish))
}
# tsm: seasons after each colony's ground readers were all installed (Robben 1 reader from 2015; Stony
# Point 1 in 2016 and 2 from 2017), from eco's obs_ground_readers: 1 once a colony reaches its final count.
gr <- unique(d[, c("unit_colony", "period", "obs_ground_readers")])
gr$colony <- ifelse(gr$unit_colony == "Robben Island", "Robben", "Stony"); gr$year <- per$year[gr$period]
gr$tsm <- as.integer(gr$obs_ground_readers == ave(gr$obs_ground_readers, gr$colony, FUN = max))
dd$p$tsm <- gr$tsm[match(paste(dd$p$colony, yr(dd$p$time)), paste(gr$colony, gr$year))]
stopifnot(!anyNA(dd$p$tsm))
dd$S$fix <- NA
dd$S$fix[dd$S$stratum %in% c("N", "P") & dd$S$time == "2013"] <- 0
dd$S$fix[dd$S$stratum == "P" & dd$S$colony == "Robben" & dd$S$time == "2014"] <- 0
dd$p$fix <- NA
dd$p$fix[dd$p$stratum %in% c("N", "P") & dd$p$time == "2014"] <- 0
dd$p$fix[dd$p$stratum == "P" & dd$p$colony == "Robben" & dd$p$time == "2015"] <- 0
P <- dd$Psi
z <- (P$stratum == "N" & P$tostratum == "B" & P$time == "2013") | (P$stratum == "N" & P$tostratum == "P") |
     (P$stratum == "B" & P$tostratum == "P") | (P$stratum == "P" & P$tostratum == "N") |
     (P$stratum == "P" & P$tostratum == "B" & P$time == "2013") |
     (P$stratum == "P" & P$tostratum == "B" & P$colony == "Robben" & P$time == "2014")
dd$Psi$fix[z] <- 0

# ---- the 101 models of Table S4 ----
pub <- read.csv(file.path(here, "published.csv"), stringsAsFactors = FALSE, colClasses = c(published = "character"))
labs <- unique(pub$model[grepl("^[ABC][0-9]+ ", pub$model)])
stopifnot(length(labs) == 101L)
term <- c(Time = "time", Tsm = "tsm", C = "colony", Colony = "colony", St = "stratum", st = "stratum",
          Fish = "Fish", Sardine = "Sardine", Anchovy = "Anchovy")
to_formula <- function(s) { tk <- strsplit(s, "(?=[*+])|(?<=[*+])", perl = TRUE)[[1]]
  tk <- ifelse(tk %in% c("*", "+"), tk, term[tk]); stopifnot(!anyNA(tk)); as.formula(paste("~", paste(tk, collapse = ""))) }
parse_lab <- function(l) { m <- regmatches(l, regexec("^([ABC][0-9]+) p\\((.*)\\) S\\((.*)\\) Psi\\((.*)\\)$", l))[[1]]
  list(no = m[2], p = to_formula(m[3]), S = to_formula(m[4]), Psi = to_formula(m[5])) }
specs <- lapply(labs, parse_lab); names(specs) <- labs
key <- sapply(specs, function(s) paste(deparse(s$S), deparse(s$p), deparse(s$Psi)))
need_se <- c("B10", "C30")

fit_one <- function(s, hess) {
  mp <- list(S = list(formula = s$S), p = list(formula = s$p), Psi = list(formula = s$Psi))
  a <- try(crm(pr, dd, model.parameters = mp, hessian = hess, method = "BFGS", control = list(maxit = 20000, reltol = 1e-12)), silent = TRUE)
  b <- try(crm(pr, dd, model.parameters = mp, hessian = hess, method = "nlminb",
               control = list(eval.max = 50000, iter.max = 50000, rel.tol = 1e-12)), silent = TRUE)
  ok <- Filter(function(m) !inherits(m, "try-error"), list(a, b))
  best <- ok[[which.min(sapply(ok, function(m) m$results$neg2lnl))]]
  list(neg2lnl = best$results$neg2lnl, k = length(unlist(best$results$beta)),
       other = sapply(ok, function(m) m$results$neg2lnl), pred = predict(best))
}
fits_f <- file.path(here, "fits.rds")
if (!file.exists(fits_f)) {
  uk <- unique(key)
  first <- labs[match(uk, key)]
  res <- mclapply(first, function(l) fit_one(specs[[l]], specs[[l]]$no %in% need_se), mc.cores = CORES, mc.preschedule = FALSE)
  names(res) <- uk
  saveRDS(res, fits_f)
}
fits <- readRDS(fits_f)
stopifnot(all(key %in% names(fits)))
# models fitted under two labels (B35 = A10, C36 = B22) share one fit; B10 and C30 need the Hessian
for (l in labs[sapply(specs, `[[`, "no") %in% need_se]) stopifnot(!all(is.na(fits[[key[l]]]$pred$S$se)))

# ---- QAICc, delta QAICc and QDeviance ----
# Effective sample size: releases (encounters at occasions 1-7) of all 899 birds, as MARK counts them.
H <- do.call(rbind, strsplit(df$ch, ""))
n_eff <- sum(H[, 1:7] != "0")
# Saturated -2lnL (for the deviance): each distinct history within its release cohort (colony x first
# occasion x first state), over the histories that enter the likelihood.
fo <- regexpr("[BNP]", df$ch); coh <- paste(df$colony, fo, substr(df$ch, fo, fo))
keep <- !imp & fo < 8
tab <- table(paste(coh, df$ch)[keep]); cohn <- table(coh[keep])
sat <- -2 * sum(tab * log(as.numeric(tab) / as.numeric(cohn[sub(" [^ ]*$", "", names(tab))])))

rows <- list()
add <- function(param, model, est, se = NA) {
  rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
  if (!is.na(se)) rows[[length(rows) + 1]] <<- data.frame(param = paste0(param, "_se"), model = model, ours = se, ours_se = NA) }
tabS4 <- data.frame(lab = labs, part = substr(labs, 1, 1), k = sapply(key, function(x) fits[[x]]$k),
                    m2 = sapply(key, function(x) fits[[x]]$neg2lnl), stringsAsFactors = FALSE)
tabS4$qaicc <- tabS4$m2 / CHAT + 2 * tabS4$k + 2 * tabS4$k * (tabS4$k + 1) / (n_eff - tabS4$k - 1)
tabS4$dq <- tabS4$qaicc - ave(tabS4$qaicc, tabS4$part, FUN = min)
tabS4$qdev <- (tabS4$m2 - sat) / CHAT
for (i in seq_len(nrow(tabS4))) { l <- tabS4$lab[i]
  add("k", l, tabS4$k[i]); add("qaicc", l, tabS4$qaicc[i]); add("dqaicc", l, tabS4$dq[i]); add("qdev", l, tabS4$qdev[i]) }

# ---- estimates ----
pred <- function(no) fits[[key[labs[sapply(specs, `[[`, "no") == no]]]]$pred
cn <- c(Robben = "RobbenIsland", Stony = "StonyPoint")
r <- pred("B10")$S
for (cc in names(cn)) { x <- r[r$colony == cc & r$estimate > 0, ][1, ]; add(paste0("phi_", cn[[cc]]), "B10 p(Time*C+St) S(C) Psi(Time*C*St)", x$estimate, x$se) }
b32 <- "B32 p(Time*C+St) S(Time*C) Psi(Time*C*St)"
r <- pred("B32")$S
phi <- sapply(names(cn), function(cc) { x <- r[r$colony == cc, ]; x <- x[!duplicated(x$occ) & x$estimate > 0, ]; setNames(x$estimate, x$occ)[as.character(1:7)] })
stopifnot(!anyNA(phi))
for (cc in names(cn)) { add(paste0("phi_min_", cn[[cc]]), b32, min(phi[, cc])); add(paste0("phi_max_", cn[[cc]]), b32, max(phi[, cc])) }
add("n_years_phi_gt_0.8_RobbenIsland", b32, sum(phi[, "Robben"] > 0.8))
# Appendix S1: r on 4 df = 6 years; the last interval (2019-20) is confounded with p(2020) in a
# time-dependent model, so the six estimable intervals 2013-14 to 2018-19 are used.
ct <- cor.test(phi[1:6, "Robben"], phi[1:6, "Stony"])
add("cor_r_RI_SP", b32, unname(ct$estimate)); add("cor_t", b32, unname(ct$statistic)); add("cor_df", b32, unname(ct$parameter)); add("cor_p", b32, ct$p.value)
c30 <- "C30 p(Time*C+St) S(Sardine*C) Psi(C*St)"
r <- pred("C30")$Psi
for (tr in c("BB", "BN", "NB", "NN", "PB", "PP")) for (cc in names(cn)) {
  x <- r[r$stratum == substr(tr, 1, 1) & r$tostratum == substr(tr, 2, 2) & r$colony == cc & r$occ == 7, ]
  stopifnot(nrow(x) == 1); add(paste0("psi_", tr, "_", cn[[cc]]), c30, x$estimate, x$se) }
c36 <- "C36 p(Time*C+St) S(Sardine*C) Psi(Time*C*St)"
r <- pred("C36")$p; x <- r[r$colony == "Stony" & r$stratum == "B" & r$occ %in% 3:8, ]; x <- x[!duplicated(x$occ), ]
add("n_pB_gt_0.9_StonyPoint", c36, sum(x$estimate > 0.9)); add("n_pB_estimable_StonyPoint", c36, nrow(x))

# ---- raw summaries: Tables S1 and S2, sample sizes ----
fs <- substr(df$ch, fo, fo); fy <- 2012L + fo
for (cc in names(cn)) { lab <- paste("Table S1", c(Robben = "Robben Island", Stony = "Stony Point")[[cc]])
  for (y in 2013:2019) { add(paste0("marked_breeder_", y), lab, sum(df$colony == cc & fy == y & fs == "B"))
                         add(paste0("marked_nonbreeder_", y), lab, sum(df$colony == cc & fy == y & fs != "B")) }
  add("marked_breeder_Total", lab, sum(df$colony == cc & fs == "B")); add("marked_nonbreeder_Total", lab, sum(df$colony == cc & fs != "B"))
  lab2 <- sub("S1", "S2", lab)
  nbm <- colSums(matrix(H[df$colony == cc, ] %in% c("N", "P"), ncol = 8))
  for (j in 1:8) add(paste0("encountered_nonbreeder_", 2012 + j), lab2, nbm[j])
  add("encountered_nonbreeder_Total", lab2, sum(nbm)) }
add("n_birds", "data", nrow(df)); add("n_birds_RobbenIsland", "data", sum(df$colony == "Robben")); add("n_birds_StonyPoint", "data", sum(df$colony == "Stony"))

# ---- Table S3: R2ucare tests for the JMV model, both colonies pooled, states B = 1, N = 2, P = 3 ----
Hn <- matrix(c(`0` = 0, B = 1, N = 2, P = 3)[H], nrow(H)); fr <- rep(1, nrow(Hn))
g <- list("GOF 3G.SR" = test3Gsr(Hn, fr, verbose = FALSE, rounding = 8)[[1]], "GOF 3G.SM" = test3Gsm(Hn, fr, verbose = FALSE, rounding = 8)[[1]],
          "GOF 3G.WBWA" = test3Gwbwa(Hn, fr, verbose = FALSE, rounding = 8)[[1]], "GOF M.LTEC" = testMltec(Hn, fr, verbose = FALSE, rounding = 8)[[1]],
          "GOF M.ITEC" = testMitec(Hn, fr, verbose = FALSE, rounding = 8)[[1]])
for (t in names(g)) { add("chi2", t, g[[t]][["stat"]]); add("df", t, g[[t]][["df"]]); if (t != "GOF M.ITEC") add("p", t, g[[t]][["p_val"]]) }
ov <- overall_JMV(Hn, fr, rounding = 8)
add("chi2", "GOF Overall JMV", ov[1, 1]); add("df", "GOF Overall JMV", ov[1, 2])
add("chi2", "GOF Overall JMV (text)", ov[1, 1]); add("c_hat", "GOF Overall JMV (text)", ov[1, 1] / ov[1, 2])

ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
pubk <- paste(pub$param, pub$model); ours <- ours[paste(ours$param, ours$model) %in% pubk, ]

# ---- evidence for gaps.json ----
pq <- function(l, p) as.numeric(pub$published[pub$model == l & pub$param == p])
tabS4$pub_qdev <- sapply(tabS4$lab, pq, p = "qdev"); tabS4$pub_qaicc <- sapply(tabS4$lab, pq, p = "qaicc")
tabS4$pub_k <- sapply(tabS4$lab, pq, p = "k")
# what MARK's -2lnL must have been, from the printed QDeviance, minus ours (possible histories only)
tabS4$off_dev <- tabS4$pub_qdev * CHAT - (tabS4$m2 - sat)
tabS4$off_qaicc <- tabS4$pub_qaicc - tabS4$qaicc
saveRDS(tabS4, file.path(here, "tabS4.rds"))
print(summary(tabS4$off_dev)); print(summary(tabS4$off_qaicc))
cat(sprintf("n_eff %d, sat %.2f\n", n_eff, sat))
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
fill <- list(
  OFFSET = sprintf("%.1f", median(tabS4$off_dev)), OFFSET_IQR = sprintf("%.2f-%.2f", quantile(tabS4$off_dev, .25), quantile(tabS4$off_dev, .75)),
  OFFQ = sprintf("%.2f", median(tabS4$off_qaicc)),
  NEFF = n_eff, SAT = sprintf("%.1f", sat))
for (i in seq_along(gaps)) for (nm in names(fill)) gaps[[i]]$note <- gsub(paste0("{", nm, "}"), fill[[nm]], gaps[[i]]$note, fixed = TRUE)

write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Leith, F. W., Grigg, J. L., Barham, B. J., Barham, P. J., Ludynia, K., McGeorge, C., Mdluli, A., Parsons, N. J., Waller, L. J. & Sherley, R. B. (2022). Intercolony variation in reproductive skipping in the African penguin. Ecology and Evolution 12, e9255.",
  paper_doi = "10.1002/ece3.9255", tier = "hard", family = "Multistate CJS", eco_version = ECO_VERSION,
  engine = paste0("marked ", packageVersion("marked"), " crm(model = 'hmmMSCJS'), best of BFGS and nlminb; R2ucare ", packageVersion("R2ucare"), " (Program MARK not obtainable: phidot.org unreachable)"),
  models = c("Table S4A: 21 recapture models", "Table S4B: 40 survival models", "Table S4C: 40 transition models", "R2ucare JMV goodness-of-fit tests"),
  authors_fit = "RMark / Program MARK multistrata models (states breeder, nonbreeder, prebreeder; colony groups), fixed parameters for impossible transitions and unmarked states, stepwise selection by QAICc with c-hat = 1.78: recapture first (survival and transition time x colony x state), then survival, then transition. Sardine, anchovy and combined spawner biomass as year covariates on survival and transition. GOF in R2ucare.",
  we_fit = "The same 101 model structures and the authors' fixes in marked (hmmMSCJS), on histories built from eco (y_raw keeps the prebreeder state), with c-hat = 1.78 and MARK's QAICc formula; biomass covariates from eco's __periods (rescaled to millions, which leaves the likelihood unchanged); tsm from eco's obs_ground_readers. The 42 histories that the authors' fixes make impossible are left out of the likelihood (gaps.json).",
  data_check = "The eco table rebuilds the deposited MARK input exactly (the build script asserts 899 histories, 387 + 512 by colony, and the state letters); the marking and encounter counts of Tables S1 and S2 are scored rows recomputed from eco."))
