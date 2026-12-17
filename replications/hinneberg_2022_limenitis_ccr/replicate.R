#!/usr/bin/env Rscript
# Replication: Hinneberg, Döring, Hermann, Markl, Theobald, Aust, Bamann, Bertscheit, Budach,
# Niedermayer, Rissi & Gottschalk (2022), Ecology and Evolution 12:e9140. Multi-surveyor
# capture-recapture of hibernating Limenitis larvae (75 hibernacula, 3 plots, 13 surveyors as
# occasions), refit from the eco table.
# Targets (published.csv): Table 1 (minimum larva numbers; full-effort CMR N-hat with 95% CI), the
# counts in sections 2.2 and 3, the detection probabilities in section 3 (16% novices, 35% experts,
# best expert 51%), the L. reducta density range (0.95-3.03 per 100 m2), the reduced-effort summary
# (136 of 140 models valid; mean relative error and CI width with three and four experts), and the
# share of empty hibernacula (Discussion 4.4). The removal-method estimates of Table 1 are medians
# and quantiles over 10,000 random surveyor orders: unscored.csv.
# Models, as in the authors' RMark script (read as text from Zenodo doi:10.5281/zenodo.6805804):
#   full effort p(time)        Huggins closed model, p = c shared, one p per surveyor (13), plot as
#                              group (N-hat per plot), surveyors who did not search a plot missing
#   full effort p(experience)  the same with logit p = b0 + b1 * expert
#   reduced effort             per plot, every subset of 2-6 expert surveyors (A, B: 6 experts; C: 5),
#                              Huggins p = c; p(.) for two surveyors, p(time) for three or more;
#                              histories with no detection by the subset dropped. 57 + 57 + 26 = 140.
# Engine: Program MARK is not available here, so RMark cannot run. The Huggins conditional likelihood
# is written out below and maximised with optim/nlminb on the logit scale, as MARK does; N-hat per
# group is MARK's derived estimate sum(1/p*), its variance Huggins' (1989) formula (sum (1-p*)/p*^2
# plus the delta-method term), and its 95% CI MARK's log-normal interval on f0 = N - M(t+1).
# Run from the repo root: Rscript replications/hinneberg_2022_limenitis_ccr/replicate.R
suppressPackageStartupMessages({library(eco); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "hinneberg_2022_limenitis_ccr"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d <- eco_fetch(TABLE)
stopifnot(nrow(d) == 733, length(unique(d$unit)) == 75, all(d$taxon == "LIMENI"), setequal(d$occasion, 1:13))
u <- sort(unique(d$unit)); K <- 13
Y <- matrix(NA_real_, length(u), K); Y[cbind(match(d$unit, u), d$occasion)] <- d$y   # NA = surveyor did not search the plot
unit <- d[!duplicated(d$unit), ]; unit <- unit[match(u, unit$unit), ]
g <- unit$cluster_id
expert <- tapply(d$obs_experience == "expert", d$occasion, unique)
stopifnot(is.logical(expert), length(expert) == K)

# ---- Data check: the eco table against the authors' deposited workbook (Dryad doi:10.5061/dryad.s7h44j195,
# sheet RMark_Input), read as data only; and our reduced-effort fits against the authors' MARK output
# (resultsfile). Nothing from either enters a fit or a scored row. ----
dep <- "replications/papers/hinneberg_2022/dryad"
check <- list()
if (file.exists(file.path(dep, "datafiles.xlsx"))) {
  suppressMessages(library(readxl))
  x <- as.data.frame(read_excel(file.path(dep, "datafiles.xlsx"), "RMark_Input", col_types = "text"))
  o <- match(u, x$ID); stopifnot(!anyNA(o))
  Z <- unname(as.matrix(x[o, paste0("S", 1:13)])); Z[Z == "."] <- NA
  stopifnot(identical(is.na(Z), is.na(Y)), all(as.numeric(Z) == Y, na.rm = TRUE), identical(x$plot[o], g),
            identical(x$species[o], unit$unit_contents))
  check$data <- "eco table = the deposited RMark_Input sheet: every detection, every unsearched surveyor-plot ('.'), plot and contents (75 hibernacula x 13 surveyors)."
  message(check$data)
} else message("deposited workbook not cached: data check skipped")

# ---- Huggins conditional likelihood, p = c, missing occasions ----
nll_h <- function(b, X, Y) {
  p <- plogis(drop(X %*% b)); P <- matrix(p, nrow(Y), ncol(Y), byrow = TRUE); s <- !is.na(Y)
  Yz <- ifelse(s, Y, 0)
  lp <- rowSums(ifelse(s, Yz * log(pmax(P, 1e-300)) + (1 - Yz) * log(pmax(1 - P, 1e-300)), 0))
  pstar <- 1 - apply(ifelse(s, 1 - P, 1), 1, prod)
  -sum(lp - log(pstar)) }
fit_h <- function(X, Y, grp = rep("all", nrow(Y))) {
  o1 <- optim(rep(0, ncol(X)), nll_h, X = X, Y = Y, method = "BFGS", control = list(maxit = 5000, reltol = 1e-14))
  o2 <- nlminb(o1$par, nll_h, X = X, Y = Y)
  b <- o2$par; V <- tryCatch(solve(optimHess(b, nll_h, X = X, Y = Y)), error = function(e) matrix(NA, ncol(X), ncol(X)))
  p <- plogis(drop(X %*% b))
  der <- do.call(rbind, lapply(sort(unique(grp)), function(gg) {
    rows <- which(grp == gg); s <- !is.na(Y[rows[1], ]); stopifnot(all(!is.na(Y[rows, s])), all(is.na(Y[rows, !s])))
    n <- length(rows); q <- prod(1 - p[s]); ps <- 1 - q; N <- n / ps
    dps <- numeric(length(p)); dps[s] <- q / (1 - p[s]) * p[s] * (1 - p[s])   # d p* / d logit p_j
    dN <- -n / ps^2 * (dps %*% X)
    v <- n * (1 - ps) / ps^2 + drop(dN %*% V %*% t(dN)); f0 <- N - n; C <- exp(1.96 * sqrt(log(1 + v / f0^2)))
    data.frame(group = gg, n = n, N = N, se = sqrt(v), lcl = n + f0 / C, ucl = n + f0 * C) }))
  list(b = b, p = p, V = V, nll = o2$objective, der = der) }

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- Raw counts (sections 2.2 and 3) ----
for (pl in c("A", "B", "C")) {
  add("n_hibernacula", pl, sum(g == pl)); add("n_surveyors", pl, length(unique(d$occasion[d$cluster_id == pl]))) }
nplots <- tapply(d$cluster_id, d$observer, function(v) length(unique(v)))
add("n_surveyors", "all", length(unique(d$observer)))
add("n_experts", "all", sum(expert)); add("n_novices", "all", sum(!expert))
add("n_surveyors_3plots", "all", sum(nplots == 3)); add("n_surveyors_2plots", "all", sum(nplots == 2)); add("n_surveyors_1plot", "all", sum(nplots == 1))
cont <- table(factor(unit$unit_contents, c("reducta", "camilla", "empty")))
add("n_hibernacula", "all", length(u)); add("n_reducta", "all", cont[["reducta"]]); add("n_camilla", "all", cont[["camilla"]]); add("n_empty", "all", cont[["empty"]])
add("pct_empty", "all", 100 * cont[["empty"]] / length(u))   # 'empty hibernacula of Limenitis': all 75

# ---- Full-effort models (Table 1, section 3) ----
ft <- fit_h(diag(K), Y, g)
for (i in seq_len(nrow(ft$der))) { r <- ft$der[i, ]; lab <- paste0("full effort p(time), plot ", r$group)
  add("N", lab, r$N, r$se); add("N_lcl", lab, r$lcl); add("N_ucl", lab, r$ucl) }
add("p_max_pct", "full effort p(time)", 100 * max(ft$p[expert]))
Xe <- cbind(1, as.numeric(expert))
fe <- fit_h(Xe, Y, g)
pe <- plogis(cumsum(fe$b))
add("p_novice_pct", "full effort p(experience)", 100 * pe[1]); add("p_expert_pct", "full effort p(experience)", 100 * pe[2])
cat(sprintf("p(time): -2lnL %.4f, %d parameters, AICc %.3f; p(experience): -2lnL %.4f, AICc %.3f\n",
  2 * ft$nll, K, 2 * ft$nll + 2 * K + 2 * K * (K + 1) / (sum(!is.na(Y)) - K - 1),
  2 * fe$nll, 2 * fe$nll + 4 + 12 / (sum(!is.na(Y)) - 3)))
print(ft$der, digits = 6); print(fe$der, digits = 6)

# ---- L. reducta density (section 3): N-hat per plot x share of L. reducta among occupied
# hibernacula (empty ones counted at the species ratio of the full ones) / plot area x 100 ----
dens <- sapply(c("A", "B", "C"), function(pl) { k <- unit$cluster_id == pl
  r <- sum(unit$unit_contents[k] == "reducta"); cm <- sum(unit$unit_contents[k] == "camilla")
  ft$der$N[ft$der$group == pl] * r / (r + cm) / unique(unit$unit_plot_area_m2[k]) * 100 })
print(round(dens, 3))
add("density_min", "L. reducta larvae per 100 m2", min(dens)); add("density_max", "L. reducta larvae per 100 m2", max(dens))

# ---- Reduced effort: all subsets of 2-6 experts per plot ----
Nf <- setNames(ft$der$N, ft$der$group)
red <- list()
for (pl in c("A", "B", "C")) {
  ex <- which(expert & !is.na(Y[which(g == pl)[1], ]))
  W <- Y[g == pl, ex, drop = FALSE]
  for (k in 2:length(ex)) for (cm in combn(seq_along(ex), k, simplify = FALSE)) {
    Yk <- W[, cm, drop = FALSE]; Yk <- Yk[rowSums(Yk) > 0, , drop = FALSE]
    f <- fit_h(if (k == 2) matrix(1, k, 1) else diag(k), Yk)$der
    red[[length(red) + 1]] <- data.frame(plot = pl, k = k, code = paste(cm, collapse = "-"),
                                         surveyors = paste0("S", ex[cm], collapse = "+"), f[, -1]) } }
red <- do.call(rbind, red)
# Validity: the paper excludes 'invalid estimates (as indicated by extremely large standard errors)'.
# Rule here: SE(N-hat) > N-hat (no recaptures, N-hat unbounded) or SE(N-hat) < 0.01 (p-hat on the
# boundary, N-hat = M(t+1) with a zero-width interval).
red$valid <- red$se <= red$N & red$se >= 0.01
red$rel_error <- abs(red$N - Nf[red$plot]) / Nf[red$plot]
red$rel_ciwidth <- (red$ucl - red$lcl) / red$N
print(red[!red$valid, c("plot", "surveyors", "n", "N", "se")])
agg <- aggregate(cbind(rel_error, rel_ciwidth) ~ k, red[red$valid, ], mean); print(agg)
add("n_models", "reduced effort, 2-6 experts", nrow(red)); add("n_valid", "reduced effort, 2-6 experts", sum(red$valid))
add("mean_rel_error_pct", "reduced effort, 3 experts", 100 * agg$rel_error[agg$k == 3])
add("mean_rel_ciwidth_pct", "reduced effort, 3 experts", 100 * agg$rel_ciwidth[agg$k == 3])
add("mean_rel_ciwidth_pct", "reduced effort, 4 experts", 100 * agg$rel_ciwidth[agg$k == 4])
cat(sprintf("mean relative error with 4 experts (paper: 'less than 12%%'): %.2f%%\n", 100 * agg$rel_error[agg$k == 4]))

if (file.exists(file.path(dep, "resultsfile.xlsx"))) {
  rf <- as.data.frame(read_excel(file.path(dep, "resultsfile.xlsx"), 1)); rf <- rf[grepl("^CMR", rf$method), ]
  m <- merge(red, rf, by.x = c("plot", "code"), by.y = c("plot", "Code"))
  ok <- m$validEST == "yes"
  stopifnot(nrow(m) == 140, identical(sort(paste(m$plot, m$code)[!m$valid]), sort(paste(m$plot, m$code)[m$validEST == "no"])))
  dmax <- max(abs(m$N - m$estimate)[ok]); cmax <- max(abs(c(m$lcl.x - as.numeric(m$lcl.y), m$ucl.x - as.numeric(m$ucl.y))[c(ok, ok)]))
  fmax <- max(abs(Nf[rf$plot] - rf$full_effort_estimate))
  check$engine <- sprintf("Our 140 reduced-effort fits against the authors' MARK output (deposited resultsfile.xlsx): the same 4 models fail our validity rule as the authors flagged validEST = 'no'; for the 136 valid ones N-hat agrees within %.1e and the CI limits within %.1e. Our full-effort N-hat agree with the authors' full_effort_estimate column within %.1e.", dmax, cmax, fmax)
  message(check$engine)
}

# ---- Removal method (Table 1; unscored: permutation-based). The authors' procedure as their script
# describes it: set.seed(123); per plot (A, B, C in turn) 10,000 random orders of the plot's surveyors;
# new finds of the nth surveyor regressed on finds before it; N-hat = x-intercept; median and 2.5/97.5% quantiles. ----
set.seed(123)
rem <- lapply(c("A", "B", "C"), function(pl) {
  W <- Y[g == pl, !is.na(Y[which(g == pl)[1], ]), drop = FALSE]; k <- ncol(W)
  nh <- vapply(1:10000, function(i) {
    o <- sample(3:(k + 2)) - 2; Wi <- W[, o, drop = FALSE]
    first <- apply(Wi, 1, function(r) which(r == 1)[1])
    newn <- tabulate(first, nbins = k); known <- c(0, cumsum(newn)[-k])
    b <- cov(known, newn) / var(known); a <- mean(newn) - b * mean(known); -a / b }, numeric(1))
  quantile(nh, c(0.5, 0.025, 0.975)) })
names(rem) <- c("A", "B", "C")
uns <- read.csv(file.path(here, "unscored.csv"), stringsAsFactors = FALSE, colClasses = "character")
for (pl in names(rem)) { lab <- paste0("removal, plot ", pl)
  uns$ours[uns$model == lab & uns$param == "N_median"] <- sprintf("%.2f", rem[[pl]][1])
  uns$ours[uns$model == lab & uns$param == "N_q025"] <- sprintf("%.2f", rem[[pl]][2])
  uns$ours[uns$model == lab & uns$param == "N_q975"] <- sprintf("%.2f", rem[[pl]][3]) }
write.csv(uns, file.path(here, "unscored.csv"), row.names = FALSE)
print(uns[, c("model", "param", "published", "ours")])

ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
# ---- Gap notes, with the evidence computed here ----
f2 <- function(x) sprintf("%.2f", x); f3 <- function(x) sprintf("%.3f", x)
dA_print <- 32 * 13 / 15 / 916 * 100; dC_print <- 28 * 16 / 16 / 2952 * 100
bad <- red[!red$valid, ]
pr9 <- c("A median" = 32, "A 2.5%" = 28, "A 97.5%" = 47, "B median" = 18, "B 2.5%" = 14, "B 97.5%" = 38, "C median" = 28, "C 2.5%" = 24, "C 97.5%" = 36)
rr <- round(unlist(rem, use.names = FALSE))
gaps <- list(
  list(rows = "pct_empty | all", cause = "unstated_choice",
    note = sprintf("The paper says '47%% empty hibernacula of Limenitis'. Of all 75 Limenitis hibernacula, %d are empty: %s%%. Leaving out the %d L. camilla hibernacula, %d of %d (L. reducta plus empty) is %s%%, the printed 47%%. The denominator the authors used is not stated.",
      cont[["empty"]], f2(100 * cont[["empty"]] / length(u)), cont[["camilla"]], cont[["empty"]], cont[["empty"]] + cont[["reducta"]],
      f2(100 * cont[["empty"]] / (cont[["empty"]] + cont[["reducta"]])))),
  list(rows = "density_max | L. reducta larvae per 100 m2", cause = "other",
    note = sprintf("Rounded inputs: the density is N-hat x reducta/(reducta + camilla) / area x 100 (empty hibernacula assigned at the species ratio of the full ones; this reading reproduces both printed ends from the printed N-hat). From the printed N-hat of plot A (32) it is 32 x 13/15 / 916 x 100 = %s, the printed 3.03; from our unrounded N-hat %s (which equals the authors' own full_effort_estimate) it is %s. Plot C gives 0.95 either way (%s from 28, %s unrounded); plot B, not printed, is %s.",
      f3(dA_print), f3(Nf[["A"]]), f3(dens[["A"]]), f3(dC_print), f3(dens[["C"]]), f2(dens[["B"]]))),
  list(rows = "context (rows match): n_valid and the reduced-effort means", cause = "unstated_choice",
    note = sprintf("The paper excludes reduced-effort estimates 'as indicated by extremely large standard errors' without a threshold. Our rule: invalid if SE(N-hat) > N-hat or SE(N-hat) < 0.01. It flags %d models: %s. Three have no recapture between the two surveyors (N-hat unbounded); the fourth (%s, plot %s) sits on the boundary with N-hat = M(t+1) = %d and SE %s, so it is degenerate rather than 'extremely large'. These are the same four the authors flagged validEST = 'no' in their deposited results file. With N-hat_f unrounded, the means of |N-hat_i - N-hat_f|/N-hat_f and of (ucl - lcl)/N-hat_i over the valid models reproduce all printed values.",
      nrow(bad), paste(sprintf("plot %s %s (N-hat %s, SE %s)", bad$plot, bad$surveyors, sapply(signif(bad$N, 3), format), sapply(signif(bad$se, 2), format)), collapse = "; "),
      bad$surveyors[bad$N < 1e3], bad$plot[bad$N < 1e3], bad$n[bad$N < 1e3], format(signif(bad$se[bad$N < 1e3], 2)))),
  list(rows = "context: engine", cause = "other",
    note = paste("Program MARK could not be installed (phidot.org unreachable), so RMark, the authors' engine, was not run. The Huggins likelihood, MARK's derived N-hat, its variance and its log-normal CI are written out in replicate.R.",
      if (!is.null(check$engine)) check$engine else "", "The paper prints no AICc or parameter counts, so MARK's AICc conventions do not enter any scored row.")),
  list(rows = "context (unscored): removal method", cause = "other",
    note = sprintf("The removal-method estimates are medians and 2.5/97.5%% quantiles over 10,000 random surveyor orders. With the seed in the authors' script (set.seed(123), plots A, B, C in turn, one sample() of the surveyor columns per iteration) we get A %s (%s-%s), B %s (%s-%s), C %s (%s-%s) against the printed 32 (28-47), 18 (14-38), 28 (24-36): %d of 9 round to the printed integer%s. Monte Carlo quantiles; the authors' run may not have drawn the plots in one sequence.",
      f2(rem$A[1]), f2(rem$A[2]), f2(rem$A[3]), f2(rem$B[1]), f2(rem$B[2]), f2(rem$B[3]), f2(rem$C[1]), f2(rem$C[2]), f2(rem$C[3]), sum(rr == pr9),
      if (any(rr != pr9)) paste0(" (off: ", paste(names(pr9)[rr != pr9], collapse = ", "), ")") else "")))
write_json(gaps, file.path(here, "gaps.json"), auto_unbox = TRUE, pretty = TRUE)
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Hinneberg, H., Döring, J., Hermann, G., Markl, G., Theobald, J., Aust, I., Bamann, T., Bertscheit, R., Budach, D., Niedermayer, J., Rissi, A. & Gottschalk, T. K. (2022). Multi-surveyor capture-mark-recapture as a powerful tool for butterfly population monitoring in the pre-imaginal stage. Ecology and Evolution 12, e9140.",
  paper_doi = "10.1002/ece3.9140", tier = "hard", family = "Closed capture-recapture (Huggins)", eco_version = ECO_VERSION,
  engine = "Huggins conditional likelihood written in R, maximised with optim (BFGS) then nlminb on the logit scale; MARK's derived N-hat, Huggins (1989) variance and log-normal CI on f0. Program MARK/RMark (the authors' engine) is not available here.",
  models = c("full effort p(time), plot as group", "full effort p(experience), plot as group", "reduced effort: 140 Huggins models on subsets of 2-6 experts per plot", "removal method (permutation; unscored)"),
  authors_fit = "RMark/MARK Huggins closed models on all 75 hibernacula with p = c shared: surveyor-specific p (13 surveyors as occasions, '.' where a surveyor did not search a plot) and experience-specific p, plot as group for N per plot. Reduced effort: the same model (p(.) for two surveyors, p(time) otherwise) on every subset of 2-6 experts per plot; estimates with extremely large SEs excluded. Removal method: Leslie-Davis regressions over 10,000 random surveyor orders.",
  we_fit = "The same likelihood written out and maximised directly, on histories built from the eco table (occasion = surveyor, obs_experience for the experience model, cluster_id = plot, unit_contents for species); N-hat, SE and CI computed as MARK derives them.",
  data_check = paste(unlist(check), collapse = " ")))
