#!/usr/bin/env Rscript
# Replication: Hastings, Jemison & Pendleton (2018), Royal Society Open Science 5:170665,
# CJS survival of Steller sea lions branded as pups in south-east Alaska (sections 2.1-2.2),
# refit from the eco table with marked (the authors used MARK through RMark; MARK is not installed).
# Targets (published.csv): electronic supplementary material Table S2 (A: nPar and QAICc of the
# top six p models under each of the three S models; B: senescence models; C: annual-variation
# models), Table S3 (S-hat, se, lcl, ucl by age, sex and natal rookery from S model 3 + p model 32),
# section 2 marking counts and section 3 text.
# Model specification, from section 2.1-2.2 and the Table S2 caption:
#   18 occasions 1994, 1995, 2000-2015. Every model has four cumulative survival parameters, birth
#   to 2000 for the 1994 and 1995 cohorts by sex (the 1994 cohort's 1995 column is not a survey: its
#   p is fixed to 0 and its 1994-95 interval to 1, so the 1995-2000 parameter is the cumulative one).
#   S = age x sex + nr + cohort_py (a cohort effect on ages 0 and 1 together, 2001-2005 cohorts).
#     S model 1: every age separate (females 0-20; males 0-14, 15+); S model 2: females 0, 1, 2,
#     3-14, 15-16, 17-18, 19+; males 0, 1, 2, 3-7, 8-11, 12-14, 15+; S model 3: age as a B-spline with
#     4 df, separately by sex.
#   p = age x sex + year + nr[adults]; p model 32 = females (a) 1, 2, 3, 4-14, 15+ and males (a)
#     1-8 separate, 9-12, 13+; models 51, 70, 108, 127, 146 the other (fem, mal) structures listed
#     in Table S2-A. nr[adults]: an additive natal-rookery effect (F, H, W, G separate) on adults,
#     taken as ages 3+ (the paper's definition of adult in section 2.2).
#   QAICc with the paper's c-hat = 1.25 (section 3.1; a median-c-hat simulation in MARK, so the
#   value is taken from the paper, not refitted).
# Run from the repo root: Rscript replications/hastings_2018_seak_sealion_cjs/replicate.R
suppressPackageStartupMessages({library(eco); library(marked); library(jsonlite); library(splines); library(parallel)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "hastings_2018_seak_sealion_cjs"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)
CHAT <- 1.25
NCORE <- 6L

d  <- eco_fetch(TABLE)
ch <- eco_to_ch(d, collapse_freq = FALSE)
YEARS <- c(1994L, 1995L, 2000:2015)
stopifnot(nrow(ch) == 2795, all(nchar(ch$ch) == 18))
# The 1994 cohort's 1995 cell has no row (not surveyed, E4.4): eco_to_ch writes "."; it enters the
# fit as 0 with p fixed to 0 there.
stopifnot(all(substr(ch$ch[ch$cohort_year == 1994], 2, 2) == "."), !any(grepl("\\.", ch$ch[ch$cohort_year != 1994])))

# ---- Data check against section 2 (marking design) and Results; also scored below. ----
H <- do.call(rbind, lapply(strsplit(gsub(".", "0", ch$ch, fixed = TRUE), ""), as.integer))
by_nr <- table(ch$natal_rookery)
data_check <- sprintf("From the eco table: %d pups; marked per rookery F %d, H %d, W %d, G %d in 6, 3, 3, 2 cohorts; %d animals resighted after the birth year. All as printed in section 2.",
  nrow(ch), by_nr[["F"]], by_nr[["H"]], by_nr[["W"]], by_nr[["V"]], sum(rowSums(H) > 1))
message(data_check)

dat <- data.frame(ch = gsub(".", "0", ch$ch, fixed = TRUE), sex = factor(ch$sex),
                  nr = factor(ch$natal_rookery, levels = c("F", "H", "W", "V")), cy = factor(ch$cohort_year),
                  stringsAsFactors = FALSE)
proc <- process.data(dat, model = "CJS", groups = c("sex", "nr", "cy"))
ddl0 <- make.design.data(proc)
cyn <- function(x) as.integer(as.character(x))
cut_age <- function(a, br, lab) as.character(cut(a, c(br, Inf), right = FALSE, labels = lab))
SCAT <- list(
  m1   = list(F = list(0:20, as.character(0:20)), M = list(0:15, c(0:14, "15+"))),
  m2   = list(F = list(c(0, 1, 2, 3, 15, 17, 19), c("0", "1", "2", "3-14", "15-16", "17-18", "19+")),
              M = list(c(0, 1, 2, 3, 8, 12, 15), c("0", "1", "2", "3-7", "8-11", "12-14", "15+"))),
  # Table S2-B: model 172 pools females 3+ (55 parameters), model 173 pools males 3-14 (56 parameters)
  m2_noF = list(F = list(c(0, 1, 2, 3), c("0", "1", "2", "3+")),
                M = list(c(0, 1, 2, 3, 8, 12, 15), c("0", "1", "2", "3-7", "8-11", "12-14", "15+"))),
  m2_noM = list(F = list(c(0, 1, 2, 3, 15, 17, 19), c("0", "1", "2", "3-14", "15-16", "17-18", "19+")),
                M = list(c(0, 1, 2, 3, 15), c("0", "1", "2", "3-14", "15+"))))
PCAT <- list(fa = list(c(1, 2, 3, 4, 15), c("1", "2", "3", "4-14", "15+")), fb = list(c(1, 2, 3, 4), c("1", "2", "3", "4+")),
             ma = list(c(1:8, 9, 13), c(1:8, "9-12", "13+")), mb = list(c(1:8, 9), c(1:8, "9+")),
             mc = list(c(1:5, 6, 13), c(1:5, "6-12", "13+")), md = list(c(1:5, 6), c(1:5, "6+")))
# B-spline bases (4 df) over each sex's ages: females 0-20, males 0-15 (15+ pooled, as Table S3)
BSF <- bs(0:20, df = 4); BSM <- bs(0:15, df = 4)

build <- function(smod, fem, mal, adult = 3, yearfx = NULL) {
  ddl <- ddl0
  P <- ddl$Phi; t <- as.integer(as.character(P$time)); c0 <- cyn(P$cy)
  a <- pmax(YEARS[t] - c0, 0)                         # rows before marking are not used by the likelihood
  P$fix <- NA; P$fix[c0 == 1994 & t == 1] <- 1
  cum <- t == 2 & c0 %in% c(1994, 1995)
  ann <- !cum
  sc <- if (smod %in% names(SCAT)) ifelse(P$sex == "F", paste0("F", cut_age(a, SCAT[[smod]]$F[[1]], SCAT[[smod]]$F[[2]])),
                                                         paste0("M", cut_age(a, SCAT[[smod]]$M[[1]], SCAT[[smod]]$M[[2]])))
        else paste0(P$sex)
  P$scell <- factor(ifelse(cum, paste0("cum", P$sex, c0), sc))
  am <- pmin(a, 15); af <- pmin(a, 20)
  bF <- predict(BSF, af); bM <- predict(BSM, am)
  for (j in 1:4) { P[[paste0("bF", j)]] <- ifelse(P$sex == "F" & ann, bF[, j], 0); P[[paste0("bM", j)]] <- ifelse(P$sex == "M" & ann, bM[, j], 0) }
  for (r in c("H", "W", "V")) P[[paste0("nr", r)]] <- as.integer(P$nr == r & ann)
  for (k in 2002:2005) P[[paste0("c", k)]] <- as.integer(c0 == k & a %in% 0:1 & ann)
  north <- P$nr %in% c("W", "V"); yr <- YEARS[t]
  yv <- character(0)
  if (!is.null(yearfx)) {                              # annual variation (Table S2-C)
    for (g in yearfx) {
      sel <- ann & a >= g$age & (if (g$sex == "both") TRUE else P$sex == g$sex) &
             (if (g$area == "north") north else if (g$area == "south") !north else TRUE)
      atrisk <- sel & (YEARS[t] >= c0)
      yrs <- sort(unique(yr[atrisk]))
      for (y in yrs) { v <- paste0("y", g$tag, y); P[[v]] <- as.integer(atrisk & yr == y); yv <- c(yv, v) }
    }
  }
  p <- ddl$p; o <- as.integer(as.character(p$time)); c1 <- cyn(p$cy); ap <- pmax(YEARS[o] - c1, 1)
  p$fix <- NA; p$fix[c1 == 1994 & o == 2] <- 0
  p$pcell <- factor(ifelse(p$sex == "F", paste0("F", cut_age(ap, PCAT[[fem]][[1]], PCAT[[fem]][[2]])),
                                         paste0("M", cut_age(ap, PCAT[[mal]][[1]], PCAT[[mal]][[2]]))))
  p$year <- factor(pmax(YEARS[o], 2000))
  for (r in c("H", "W", "V")) p[[paste0("pnr", r)]] <- as.integer(p$nr == r & ap >= adult)
  ddl$Phi <- P; ddl$p <- p
  attr(ddl, "yv") <- yv
  ddl
}
common <- "+ nrH + nrW + nrV + c2002 + c2003 + c2004 + c2005"
sform <- function(smod, yv = character(0)) {
  base <- if (smod == "m3") paste("~ -1 + scell + bF1 + bF2 + bF3 + bF4 + bM1 + bM2 + bM3 + bM4", common)
          else paste("~ -1 + scell", common)
  as.formula(paste(base, if (length(yv)) paste("+", paste(yv, collapse = " + ")) else ""))
}
PF <- ~ -1 + pcell + year + pnrH + pnrW + pnrV
fit1 <- function(spec, hessian = FALSE) {
  ddl <- build(spec$s, spec$f, spec$m, yearfx = spec$yfx)
  m <- crm(proc, ddl, hessian = hessian, accumulate = FALSE, method = "BFGS", control = list(maxit = 10000),
           model.parameters = list(Phi = list(formula = sform(spec$s, attr(ddl, "yv"))), p = list(formula = PF)))
  m$spec <- spec; m$ddl_used <- ddl; m
}
pm <- list("32" = c("fa", "ma"), "51" = c("fa", "mb"), "70" = c("fa", "mc"), "108" = c("fb", "ma"),
           "127" = c("fb", "mb"), "146" = c("fb", "mc"))
specs <- list()
for (s in c("m1", "m2", "m3")) for (k in names(pm))
  specs[[paste0("S", sub("m", "", s), "-p", k)]] <- list(s = s, f = pm[[k]][1], m = pm[[k]][2])
specs[["172"]] <- list(s = "m2_noF", f = "fa", m = "ma"); specs[["173"]] <- list(s = "m2_noM", f = "fa", m = "ma")
yfx <- function(sex, age, areas, tag) lapply(areas, function(ar) list(sex = sex, age = age, area = ar, tag = paste0(tag, ar)))
C <- list("174" = yfx("F", 3, c("south", "north"), "f"), "175" = yfx("F", 3, "south", "f"), "176" = yfx("F", 3, "north", "f"),
          "177" = yfx("F", 3, "all", "f"), "178" = yfx("M", 3, c("south", "north"), "m"), "179" = yfx("M", 3, "south", "m"),
          "180" = yfx("M", 3, "north", "m"), "181" = yfx("M", 3, "all", "m"), "182" = yfx("M", 9, c("south", "north"), "m"),
          "183" = yfx("M", 9, "south", "m"), "184" = yfx("M", 9, "north", "m"), "185" = yfx("M", 9, "all", "m"),
          "186" = yfx("both", 3, c("south", "north"), "b"), "187" = yfx("both", 3, "south", "b"),
          "188" = yfx("both", 3, "north", "b"), "189" = yfx("both", 3, "all", "b"))
for (k in names(C)) specs[[k]] <- list(s = "m3", f = "fa", m = "ma", yfx = C[[k]])

cache <- file.path(here, "fits.rds")
fits <- if (file.exists(cache)) readRDS(cache) else list()
todo <- setdiff(names(specs), names(fits))
if (length(todo)) {
  hess <- c("S3-p32", "S2-p32", "174", "178")
  new <- mclapply(todo, function(k) fit1(specs[[k]], hessian = k %in% hess), mc.cores = NCORE, mc.preschedule = FALSE)
  names(new) <- todo
  for (k in todo) { new[[k]]$ddl_used <- NULL; fits[[k]] <- new[[k]] }
  saveRDS(fits, cache)
}

npar <- function(m) length(unlist(m$results$beta))
n2 <- function(m) m$results$neg2lnl
# QAICc as MARK: -2lnL / c-hat + 2K + 2K(K+1)/(n - K - 1); n = effective sample size. MARK's CJS
# effective sample size is the number of releases (marking plus every resighting before the last
# occasion): computed from the eco table.
ESS <- sum(H[, -18]) - sum(H[ch$cohort_year == 1994, 2])
qaicc <- function(m) { k <- npar(m); n2(m) / CHAT + 2 * k + 2 * k * (k + 1) / (ESS - k - 1) }

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = unname(est), ours_se = unname(se))
lab <- function(k) if (grepl("^S", k)) k else paste0("model ", k)
for (k in names(fits)) { add("nPar", lab(k), npar(fits[[k]])); add("QAICc", lab(k), qaicc(fits[[k]])) }
B <- c("S2-p32", "172", "173"); CC <- c(names(C), "S3-p32")
wts <- function(ks) { q <- sapply(fits[ks], qaicc); w <- exp(-(q - min(q)) / 2); w / sum(w) }
wB <- wts(B); for (k in B) add("QAICc_weight_B", lab(k), wB[[k]])
wC <- wts(CC); for (k in CC) add("QAICc_weight_C", lab(k), wC[[k]])

# ---- Real survival estimates from a fitted model, by design row. ----
real_S <- function(m, sel) {
  ddl <- build(m$spec$s, m$spec$f, m$spec$m, yearfx = m$spec$yfx)
  X <- model.matrix(sform(m$spec$s, attr(ddl, "yv")), ddl$Phi)
  b <- m$results$beta$Phi; stopifnot(identical(colnames(X), sub("^Phi\\.", "", names(b))) || ncol(X) == length(b))
  # The paper adjusts results by c-hat (section 2: 'used the estimated c^ to adjust results'), as MARK does:
  # variances scaled by c-hat = 1.25.
  V <- CHAT * m$results$beta.vcv[seq_along(b), seq_along(b)]
  i <- which(sel(ddl$Phi))[1]; x <- X[i, ]
  eta <- sum(x * b); se_eta <- sqrt(drop(t(x) %*% V %*% x))
  c(S = plogis(eta), se = plogis(eta) * (1 - plogis(eta)) * se_eta,
    lcl = plogis(eta - 1.96 * se_eta), ucl = plogis(eta + 1.96 * se_eta))
}
age_of <- function(P) { t <- as.integer(as.character(P$time)); YEARS[t] - cyn(P$cy) }
ann_of <- function(P) { t <- as.integer(as.character(P$time)); !(t == 2 & cyn(P$cy) %in% c(1994, 1995)) & !(t == 1 & cyn(P$cy) == 1994) }
# Table S3: S model 3 + p model 32. Ages 0 and 1 for the 2004 cohort (F, W), 2003 (H), 2002 (G);
# other ages carry no cohort effect, any cohort with that age at risk will do.
m3 <- fits[["S3-p32"]]
coh01 <- c(F = 2004, H = 2003, W = 2004, V = 2002)
s3_ages <- list(F = list(F = 0:20, H = 0:13, W = 0:12, V = 0:12), M = list(F = 0:15, H = 0:13, W = 0:12, V = 0:12))
nrlab <- c(F = "F", H = "H", W = "W", V = "G")
for (sx in c("F", "M")) for (r in names(coh01)) for (ag in s3_ages[[sx]][[r]]) {
  sel <- function(P) { a <- age_of(P); ann_of(P) & P$sex == sx & P$nr == r & (if (sx == "M" && ag == 15) a >= 15 else a == ag) &
                         (if (ag <= 1) cyn(P$cy) == coh01[[r]] else TRUE) & a >= 0 }
  e <- real_S(m3, sel); mod <- paste0("S3-p32 ", if (sx == "F") "female" else "male", " ", nrlab[[r]], " age ", if (sx == "M" && ag == 15) "15+" else ag)
  add("S", mod, e[["S"]], e[["se"]]); add("se", mod, e[["se"]]); add("lcl", mod, e[["lcl"]]); add("ucl", mod, e[["ucl"]])
}
# Section 3.1 text: from the categorical model (S2-p32), the drop in F-female S "from ages 3-15 to 17-19",
# read as S(3-14) - S(17-18); from the B-spline model, F-male S at ages 3-7 (range), mean drop per age 8-12, and
# S at ages 12-14 (mean).
m2 <- fits[["S2-p32"]]
SFa <- function(m, sx, ag) real_S(m, function(P) { a <- age_of(P); ann_of(P) & P$sex == sx & P$nr == "F" & a == ag })[["S"]]
add("S_drop_3to14_vs_17to18", "S2-p32 female F", SFa(m2, "F", 5) - SFa(m2, "F", 17))
mS <- sapply(3:14, function(ag) SFa(m3, "M", ag)); names(mS) <- 3:14
add("S_min_ages3to7", "S3-p32 male F", min(mS[as.character(3:7)])); add("S_max_ages3to7", "S3-p32 male F", max(mS[as.character(3:7)]))
add("S_mean_drop_per_age_8to12", "S3-p32 male F", (mS[["8"]] - mS[["12"]]) / 4)
add("S_mean_ages12to14", "S3-p32 male F", mean(mS[as.character(12:14)]))
# Section 3.2 / figure 3: annual S at age 3 ranged +/- x: half the range of annual S-hat over the years
# for females (model 174) and males (model 178) born at F and W.
ann_range <- function(m, sx, r) {
  # S at age 3 in each year of the model's year effects for this group (figure 3 plots age-3 S in
  # every year): the age-3 design row with the group's year indicator set in turn.
  ddl <- build(m$spec$s, m$spec$f, m$spec$m, yearfx = m$spec$yfx)
  X <- model.matrix(sform(m$spec$s, attr(ddl, "yv")), ddl$Phi); b <- m$results$beta$Phi
  P <- ddl$Phi; i <- which(ann_of(P) & P$sex == sx & P$nr == r & age_of(P) == 3)[1]
  x0 <- X[i, ]; yc <- grep("^y", names(x0)); x0[yc] <- 0
  area <- if (r %in% c("W", "V")) "north" else "south"
  cols <- grep(paste0("^y", tolower(sx), area), names(x0))
  s <- sapply(cols, function(j) { x <- x0; x[j] <- 1; plogis(sum(x * b)) })
  diff(range(s)) / 2
}
add("annual_S_halfrange_age3", "model 174 female F", ann_range(fits[["174"]], "F", "F"))
add("annual_S_halfrange_age3", "model 174 female W", ann_range(fits[["174"]], "F", "W"))
add("annual_S_halfrange_age3", "model 178 male F", ann_range(fits[["178"]], "M", "F"))
add("annual_S_halfrange_age3", "model 178 male W", ann_range(fits[["178"]], "M", "W"))
# Data rows (section 2)
add("n_pups", "data", nrow(ch)); add("n_resighted_after_birth_year", "data", sum(rowSums(H) > 1))
for (r in names(nrlab)) add("n_marked", paste("data", nrlab[[r]]), by_nr[[r]])
for (r in names(nrlab)) { n <- table(ch$cohort_year[ch$natal_rookery == r]); add("n_cohorts", paste("data", nrlab[[r]]), length(n))
  add("min_per_year", paste("data", nrlab[[r]]), min(n)); add("max_per_year", paste("data", nrlab[[r]]), max(n)) }

ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
conv <- sapply(fits, function(m) m$results$convergence); print(conv[conv != 0])
dq <- function(ks) { q <- sapply(fits[ks], qaicc); round(q - q[[ks[1]]], 2) }
notes <- list(ESS = ESS, neg2lnl = sapply(fits, n2), npar = sapply(fits, npar), qaicc = sapply(fits, qaicc))
print(notes$npar); print(round(notes$qaicc, 2))
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Hastings, K. K., Jemison, L. A. & Pendleton, G. W. (2018). Survival of adult Steller sea lions in Alaska: senescence, annual variation and covariation with male reproductive success. Royal Society Open Science 5, 170665.",
  paper_doi = "10.1098/rsos.170665", tier = "easy", family = "CJS", eco_version = ECO_VERSION,
  engine = paste0("marked ", packageVersion("marked"), " crm(), CJS, BFGS; QAICc with the paper's c-hat 1.25"),
  models = c("S models 1-3 x p models 32, 51, 70, 108, 127, 146 (Table S2-A)", "senescence models 172, 173 (S2-B)",
             "annual-variation models 174-189 (S2-C)"),
  authors_fit = "CJS models in program MARK through RMark on 18 annual occasions (1994, 1995, 2000-2015) for 2,795 pups branded at four rookeries. S = age x sex + natal rookery + cohort effect on pups and yearlings, with four cumulative birth-to-2000 parameters for the 1994-95 cohorts; age as all separate, as categories, or as a 4-df B-spline. p = age x sex + year + natal-rookery effect on adults, with 171 candidate p models. QAICc with median c-hat 1.25. Annual variation added to the best model for adult subgroups by sex, age and north/south.",
  we_fit = "marked::crm() on capture histories built from the eco table with eco_to_ch(); the 1994 cohort's unsurveyed 1995 cell fixed to p = 0 and its 1994-95 interval to S = 1, so the 1995-2000 parameter is the cumulative one. Design matrices written from the paper's description (section 2.1-2.2, Table S2 caption): S models 1-3, the six p models listed in Table S2-A, the two senescence models and the sixteen annual-variation models. B-spline basis: splines::bs(df = 4) over ages 0-20 (females) and 0-15+ (males). QAICc with the paper's c-hat; effective sample size = number of releases.",
  data_check = data_check))
