#!/usr/bin/env Rscript
# Replication: Lebreton, Burnham, Clobert & Anderson (1992), Ecological Monographs 62:67-118,
# Example 1 (European dipper, pooled sexes), refit from the eco table.
# Targets (published.csv): Table 11 (CJS phi(t)p(t) estimates), Table 12 (deviance and AIC of four
# models), and the text on p. 87-88 (phi(.)p(.) and the flood model).
# Models, in the paper's notation:
#   phi(t)p(t)   the CJS model
#   phi(t)p      time-specific survival, constant capture
#   phi(f,n)p    survival differs in flood intervals (1982-83, 1983-84) and other intervals
#   phi p        constant survival and capture
# Run from the repo root: Rscript replications/lebreton_1992_dipper_cjs/replicate.R
suppressPackageStartupMessages({library(eco); library(marked); library(R2ucare)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "lebreton_1992_dipper_cjs"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d  <- eco_fetch(TABLE)
ch <- eco_to_ch(d, collapse_freq = FALSE)
stopifnot(nrow(ch) == 294, all(nchar(ch$ch) == 7))

# Data gate (data_gate.R): eco against the deposit (marked::dipper, the source of the eco table) and
# against the paper (p. 85: "A total of 294 birds"; k = 7 annual occasions, 1981-1987).
source("replications/data_gate.R")
data("dipper", package = "marked", envir = environment()); dep <- dipper
sx <- unique(d[, c("unit", "unit_sex")])
gate <- data_gate(here, rbind(
  gate_check("birds", "count", eco = nrow(ch), deposit = nrow(dep), paper = 294, source = "p. 85"),
  gate_check("occasions", "design", eco = nchar(ch$ch[1]), deposit = nchar(dep$ch[1]), paper = 7, source = "p. 85 (k = 7)"),
  gate_check("females", "count", eco = sum(sx$unit_sex == "Female"), deposit = sum(dep$sex == "Female"), source = "deposit"),
  gate_check("capture histories identical to the deposit (0 = yes)", "design",
             eco = sum(sort(ch$ch) != sort(as.character(dep$ch))), deposit = 0, source = "deposit")))
if (gate$stop) quit(save = "no")

# m-array from capture histories: releases R_i, first recaptures m_ij, never recaptured.
marray <- function(h) {
  H <- do.call(rbind, lapply(strsplit(h, ""), as.integer)); k <- ncol(H)
  R <- integer(k - 1); m <- matrix(0L, k - 1, k)
  for (r in seq_len(nrow(H))) {
    caps <- which(H[r, ] == 1)
    for (j in seq_along(caps)) {
      i <- caps[j]; if (i == k) next
      R[i] <- R[i] + 1L
      if (j < length(caps)) m[i, caps[j + 1]] <- m[i, caps[j + 1]] + 1L
    }
  }
  list(R = R, m = m)
}

proc <- process.data(data.frame(ch = ch$ch, stringsAsFactors = FALSE), model = "CJS")
ddl  <- make.design.data(proc)
ddl$Phi$flood <- as.integer(ddl$Phi$time %in% c("2", "3"))
fit <- function(phi, p) crm(proc, ddl, hessian = TRUE, accumulate = FALSE,
                            model.parameters = list(Phi = list(formula = phi), p = list(formula = p)))
m_tt <- fit(~time, ~time); m_t <- fit(~time, ~1); m_f <- fit(~flood, ~1); m_0 <- fit(~1, ~1)

rows <- list()
# Every estimate with an SE also gets a scored "<param>_se" row: the paper prints its SEs.
add <- function(param, model, est, se = NA) {
  rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
  if (!is.na(se)) rows[[length(rows) + 1]] <<- data.frame(param = paste0(param, "_se"), model = model, ours = se, ours_se = NA) }
gof <- function(m, lab) { add("dev", lab, m$results$neg2lnl); add("aic", lab, m$results$AIC) }

r <- predict(m_tt)
# predict() lists rows in descending time; select by occasion. Table 11 row i gives phi_i and
# p_i (capture at occasion i); phi_6 and p_7 are confounded and not reported.
for (i in 1:5) { x <- r$Phi[r$Phi$occ == i, ]; add(paste0("phi_", i), "phi(t)p(t)", x$estimate, x$se) }
for (j in 2:6) { x <- r$p[r$p$occ == j, ];   add(paste0("p_", j),   "phi(t)p(t)", x$estimate, x$se) }
gof(m_tt, "phi(t)p(t)")
gof(m_t, "phi(t)p")
r <- r_f <- predict(m_f); fl <- r$Phi[!duplicated(r$Phi$flood), ]
add("phi_flood", "phi(f,n)p", fl$estimate[fl$flood == 1], fl$se[fl$flood == 1])
add("phi_nonflood", "phi(f,n)p", fl$estimate[fl$flood == 0], fl$se[fl$flood == 0])
add("p", "phi(f,n)p", r$p$estimate[1], r$p$se[1])
gof(m_f, "phi(f,n)p")
r <- predict(m_0)
add("phi", "phi p", r$Phi$estimate[1], r$Phi$se[1]); add("p", "phi p", r$p$estimate[1], r$p$se[1])
gof(m_0, "phi p")

# ---- Table 12: parameter counts, likelihood-ratio tests, goodness of fit ----
np <- c("phi(t)p(t)" = 11, "phi(t)p" = 7, "phi(f,n)p" = 3, "phi p" = 2)   # identifiable parameters
for (k in names(np)) add("np", k, c("phi(t)p(t)" = length(unlist(m_tt$results$beta)) - 1,
  "phi(t)p" = length(unlist(m_t$results$beta)), "phi(f,n)p" = length(unlist(m_f$results$beta)),
  "phi p" = length(unlist(m_0$results$beta)))[[k]])
dev <- c("phi(t)p(t)" = m_tt$results$neg2lnl, "phi(t)p" = m_t$results$neg2lnl,
         "phi(f,n)p" = m_f$results$neg2lnl, "phi p" = m_0$results$neg2lnl)
lrt <- function(lab, big, small) {
  x2 <- dev[[small]] - dev[[big]]; df <- np[[big]] - np[[small]]
  add("lrt_chi2", lab, x2); add("lrt_df", lab, df); add("lrt_p", lab, pchisq(x2, df, lower.tail = FALSE)) }
lrt("phi(t)p(t) vs phi(t)p", "phi(t)p(t)", "phi(t)p")
lrt("phi(t)p vs phi(f,n)p", "phi(t)p", "phi(f,n)p")
lrt("phi(f,n)p vs phi p", "phi(f,n)p", "phi p")
lrt("phi(t)p vs phi p", "phi(t)p", "phi p")
# Goodness of fit: RELEASE TEST 3.SR by sex (the informative component here, p. 86-87), then, as the
# paper does, each reduced model's GOF = CJS GOF + the deviance difference (footnote to Table 12).
H <- do.call(rbind, lapply(strsplit(ch$ch, ""), as.integer))
t3 <- lapply(c(Male = "Male", Female = "Female"), function(s) test3sr(H[ch$sex == s, ], rep(1, sum(ch$sex == s)))$test3sr)
for (s in names(t3)) { add("test3sr_chi2", s, t3[[s]][["stat"]]); add("test3sr_df", s, t3[[s]][["df"]]); add("test3sr_p", s, t3[[s]][["p_val"]]) }
g0 <- t3$Male[["stat"]] + t3$Female[["stat"]]; d0 <- t3$Male[["df"]] + t3$Female[["df"]]
gofr <- function(k) { x2 <- g0 + dev[[k]] - dev[["phi(t)p(t)"]]; df <- d0 + np[["phi(t)p(t)"]] - np[[k]]
  add("gof_chi2", k, x2); add("gof_df", k, df); add("gof_p", k, pchisq(x2, df, lower.tail = FALSE)) }
for (k in names(np)) gofr(k)

# ---- Confidence intervals for the flood model (p. 88) ----
# Log-normal interval of Burnham et al. (1987:212): theta / C to theta * C, C = exp(1.96 sqrt(ln(1 + cv^2))).
# (The paper's formula is an image; this is the standard form of that reference.)
ci <- function(nm, est, se) { C <- exp(1.96 * sqrt(log(1 + (se / est)^2)))
  add(paste0(nm, "_ln_lcl"), "phi(f,n)p", est / C); add(paste0(nm, "_ln_ucl"), "phi(f,n)p", est * C)
  add(paste0(nm, "_sym_lcl"), "phi(f,n)p", est - 1.96 * se); add(paste0(nm, "_sym_ucl"), "phi(f,n)p", est + 1.96 * se) }
ci("phi_flood", fl$estimate[fl$flood == 1], fl$se[fl$flood == 1])
ci("phi_nonflood", fl$estimate[fl$flood == 0], fl$se[fl$flood == 0])
ci("p", r_f$p$estimate[1], r_f$p$se[1])

# ---- Sex retest on the final model (p. 88): phi(f,n) and p by sex vs phi(f,n)p, chi2 on 3 df ----
procS <- process.data(data.frame(ch = ch$ch, sex = factor(ch$sex), stringsAsFactors = FALSE), model = "CJS", groups = "sex")
ddlS  <- make.design.data(procS); ddlS$Phi$flood <- as.integer(ddlS$Phi$time %in% c("2", "3"))
m_fs <- crm(procS, ddlS, hessian = FALSE, accumulate = FALSE,
            model.parameters = list(Phi = list(formula = ~flood * sex), p = list(formula = ~sex)))
x2 <- dev[["phi(f,n)p"]] - m_fs$results$neg2lnl
add("lrt_chi2", "sex in phi(f,n)p", x2); add("lrt_df", "sex in phi(f,n)p", 3); add("lrt_p", "sex in phi(f,n)p", pchisq(x2, 3, lower.tail = FALSE))

# ---- Table 10: the full m-array by sex, recomputed from the eco table ----
for (s in c("Male", "Female")) {
  ma <- marray(ch$ch[ch$sex == s]); lab <- paste("Table 10", s)
  for (i in 1:6) {
    add(paste0("R_", i), lab, ma$R[i])
    for (j in (i + 1):7) add(paste0("m_", i, "_", j), lab, ma$m[i, j])
    add(paste0("never_", i), lab, ma$R[i] - sum(ma$m[i, ]))
  } }

# ---- Tables 2 and 4: the first three occasions (birds released in 1981 and 1982) ----
h3 <- substr(ch$ch, 1, 3); h3 <- h3[substr(h3, 1, 2) != "00"]
cnt <- table(factor(h3, levels = c("111", "110", "101", "100", "011", "010")))
for (k in names(cnt)) add(paste0("X_", k), "Tables 2, 4", cnt[[k]])
add("R_1", "Tables 2, 4", sum(cnt[c("111", "110", "101", "100")])); add("U_2", "Tables 2, 4", sum(cnt[c("011", "010")]))
add("R_2", "Table 2b", sum(cnt[c("111", "110")])); add("m_1_2", "Table 2b", sum(cnt[c("111", "110")]))
add("m_1_3", "Table 2b", cnt[["101"]]); add("never_1", "Table 2b", cnt[["100"]])
add("m_2_3", "Table 2b", cnt[["111"]]); add("never_2", "Table 2b", cnt[["110"]]); add("R_3", "Table 2b", cnt[["111"]] + cnt[["101"]])
# Robson-Pollock (cohort- and time-dependent) and CJS models on these three occasions, by maximum
# likelihood on the multinomial of the histories (p. 74-75). beta3 = phi2 * p3, not separable.
X <- as.numeric(cnt); names(X) <- names(cnt)
nll_rp <- function(q) { q <- plogis(q); f1 <- q[1]; p2 <- q[2]; b3 <- q[3]; b3c <- q[4]
  pr1 <- c(f1 * p2 * b3, f1 * p2 * (1 - b3), f1 * (1 - p2) * b3); pr1 <- c(pr1, 1 - sum(pr1))
  -(sum(X[c("111", "110", "101", "100")] * log(pr1)) + X[["011"]] * log(b3c) + X[["010"]] * log(1 - b3c)) }
nll_cjs <- function(q) nll_rp(c(q, q[3]))
o_rp <- optim(rep(0, 4), nll_rp, method = "BFGS", control = list(reltol = 1e-12))
o_cj <- optim(rep(0, 3), nll_cjs, method = "BFGS", control = list(reltol = 1e-12))
for (i in 1:4) add(c("phi_1", "p_2", "beta_3", "beta_3_cohort2")[i], "Robson-Pollock, 3 occasions", plogis(o_rp$par[i]))
for (i in 1:3) add(c("phi_1", "p_2", "beta_3")[i], "CJS, 3 occasions", plogis(o_cj$par[i]))

ours <- do.call(rbind, rows)

# Checks for the gap notes: recompute derived numbers from the paper's own printed (rounded) inputs.
pr <- function(x) sprintf("%.4f", x)
lnci <- function(est, se) { C <- exp(1.96 * sqrt(log(1 + (se / est)^2))); c(est / C, est * C) }
chk <- list(
  lrt_fn = pchisq(666.84 - 660.10, 1, lower.tail = FALSE), lrt_tf = pchisq(660.10 - 659.73, 4, lower.tail = FALSE),
  lrt_t0 = pchisq(666.84 - 659.73, 5, lower.tail = FALSE), gof_t = pchisq(11.76, 10, lower.tail = FALSE),
  gof_t2 = pchisq(14.54, 14, lower.tail = FALSE), gof_f = 11.76 + 660.10 - 656.95, gof_fp = pchisq(14.91, 18, lower.tail = FALSE),
  sym_f = 0.469 + c(-1, 1) * 1.96 * 0.043, sym_n = 0.607 + c(-1, 1) * 1.96 * 0.031, sym_p = 0.900 + c(-1, 1) * 1.96 * 0.029,
  ln_f = lnci(0.469, 0.043), ln_n = lnci(0.607, 0.031), ln_p = lnci(0.900, 0.029),
  t3m = pchisq(6.78, 5, lower.tail = FALSE), t3f = pchisq(4.98, 5, lower.tail = FALSE))
gaps <- list(list(rows = "aic | phi(t)p(t)", cause = "software_default",
  note = sprintf("marked counts %d parameters in the CJS model; the paper counts 11 because phi_6 and p_7 are confounded (only their product is estimable). The deviance matches (656.95); with 11 parameters our AIC is %.2f, the paper's 678.95.",
                 length(unlist(m_tt$results$beta)), m_tt$results$neg2lnl + 22)),
  list(rows = "lrt_chi2, lrt_p, gof_chi2, gof_p (Table 12, sex retest); flood and p symmetric CIs, p_ln_lcl (p. 88)", cause = "other",
    note = paste0("Rounded inputs: the paper computed these from its own printed, rounded numbers, we from exact ones. ",
      "From the paper's printed deviances, the LRT p-values are ", pr(chk$lrt_fn), ", ", pr(chk$lrt_tf), " and ", pr(chk$lrt_t0),
      " (printed .0094, .9849, .2126; chi2 666.84 - 660.10 = 6.74 exactly as printed); the GOF of phi(f,n)p is 11.76 + 660.10 - 656.95 = ",
      sprintf("%.2f", chk$gof_f), " with P ", pr(chk$gof_fp), " (printed 14.91, .6681), and the CJS and phi(t)p GOF P are ", pr(chk$gof_t), " and ", pr(chk$gof_t2),
      " (printed .3014, .4103). Symmetric CIs from the printed estimates and SEs: flood [", pr(chk$sym_f[1]), ", ", pr(chk$sym_f[2]), "] and p [", pr(chk$sym_p[1]), ", ", pr(chk$sym_p[2]), "] (printed [0.385, 0.553], [0.843, 0.957]); ",
      "the log-normal lower limit for p from printed inputs is ", pr(chk$ln_p[1]), " (printed 0.845). The sex retest uses deviances the paper does not print.")),
  list(rows = "phi_nonflood_sym_lcl | phi(f,n)p", cause = "paper_error",
    note = sprintf("Not explained by rounding: from the printed estimate and SE the symmetric lower limit is 0.607 - 1.96 x 0.031 = %s, and ours is %s; the paper prints 0.548. The upper limit (0.668) agrees. Likely a misprint of 0.546.", pr(chk$sym_n[1]), pr(fl$estimate[fl$flood == 0] - 1.96 * fl$se[fl$flood == 0]))),
  list(rows = "test3sr_p | Male, Female", cause = "software_default",
    note = sprintf("R2ucare::test3sr() returns p-values rounded to 3 decimals (0.238, 0.418); from the chi-square statistics it reproduces exactly (6.78, 4.98 on 5 df) the p-values are %s and %s, the printed .2375 and .4183.", pr(chk$t3m), pr(chk$t3f))),
  list(rows = "phi_flood_ln_lcl, phi_flood_ln_ucl | phi(f,n)p", cause = "paper_error",
    note = sprintf("The printed log-normal interval for flood-year survival, [0.385, 0.553], is identical to the printed symmetric one. The log-normal formula of Burnham et al. (1987:212) reproduces the paper's log-normal intervals for non-flood survival [%s, %s] (printed [0.549, 0.671]) and for p [%s, %s] (printed [0.845, 0.959]) from the printed estimates, and gives [%s, %s] for flood-year survival: the symmetric interval appears to have been printed in its place.",
      pr(chk$ln_n[1]), pr(chk$ln_n[2]), pr(chk$ln_p[1]), pr(chk$ln_p[2]), pr(chk$ln_f[1]), pr(chk$ln_f[2]))),
  list(rows = "phi_1_se | phi(t)p(t)", cause = "other",
    note = "0.15555 rounds to 0.156; the paper prints 0.155. Within 0.0006, a last-digit difference that different optimisers and Hessian approximations produce."))
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Lebreton, J.-D., Burnham, K. P., Clobert, J. & Anderson, D. R. (1992). Modeling survival and testing biological hypotheses using marked animals: a unified approach with case studies. Ecological Monographs 62(1), 67-118.",
  paper_doi = "10.2307/2937171", tier = "easy", family = "CJS", eco_version = ECO_VERSION,
  engine = paste0("marked ", packageVersion("marked"), " crm(), CJS, pooled sexes"),
  models = c("phi(t)p(t)", "phi(t)p", "phi(f,n)p", "phi p", "phi(f,n)*sex p(sex)", "Robson-Pollock and CJS on 3 occasions"),
  authors_fit = "Maximum likelihood (programs RELEASE and SURGE; the flood model in SURGE with dummy-variable constraints), sexes pooled after RELEASE TEST 1. Four models compared by likelihood-ratio tests and AIC: the CJS model phi(t)p(t), phi(t)p, the flood model phi(f,n)p with one survival rate for the flood intervals 1982-83 and 1983-84 and one for the rest, and phi p.",
  we_fit = "marked::crm() on capture histories built from the eco table with eco_to_ch(), sexes pooled, the same four models; the flood model uses a 0/1 design variable on the 2nd and 3rd survival intervals.",
  data_check = "The data summaries the paper prints (the Table 10 m-array by sex and the three-occasion histories of Tables 2 and 4) are scored rows, recomputed from the eco table."))
