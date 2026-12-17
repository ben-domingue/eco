#!/usr/bin/env Rscript
# Replication: Hamm (2013), Insect Conservation and Diversity 6(5):619-626, Mitchell's satyr
# hierarchical distance sampling, refit from the eco table.
# Targets (published.csv): Table 1, p. 622 (total transect length and butterflies observed by date,
# over the management units the paper surveyed), the Results total (275, p. 622), and Table 2,
# p. 624 (HDS abundance for the JCC site by date, 2011).
# The paper's analysis (pp. 621-622): one unmarked::distsamp() fit per survey day, line transects,
# five 1-m bins to 5 m; for each day the half-normal and negative exponential key with four models
# each (null; management unit on detection; unit on density; unit on both), ranked by AIC. Daily
# abundance = density from the AIC-best model x total habitat area, with a parametric bootstrap CI.
# Read from the author's deposited script (Hamm_JICD_201X.R, read as text, never run) for what the
# paper leaves loose: output = 'density', unitsOut = 'ha', method = 'BFGS'; unit enters as a factor
# with every unit walked that day, D included (the paper's Table 1 and Fig. 4 leave D out); the
# abundance is exp(density intercept) x 8.321 ha (the script's site area; the paper says
# "approximately 8 ha"), i.e. the density of the reference unit.
# Not scored: the bootstrap CIs in Table 2 (Monte Carlo), and Fig. 4 (values only in a plot).
# Data check: the eco table against the five deposited xlsx files (Dryad doi:10.5061/dryad.v977b),
# copied into replications/papers/hamm_2013_dryad/; and the bin totals against Fig. 3.
# Run from the repo root: Rscript replications/hamm_2013_satyr_ds/replicate.R
suppressPackageStartupMessages({library(eco); library(unmarked); library(data.table); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "hamm_2013_satyr_ds"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)
AREA_HA <- 8.321

d <- as.data.table(eco_fetch(TABLE))
stopifnot(nrow(d) == 625, uniqueN(d$unit) == 125, all(d$taxon == "NEOMIM"), sum(d$y) == 328,
          setequal(d$y_raw, c("0-1 m", "1-2 m", "2-3 m", "3-4 m", "4-5 m")))
breaks <- c(0, as.numeric(sub("^[0-9.]+-([0-9.]+) m$", "\\1", unique(d[order(occasion), y_raw]))))
stopifnot(identical(breaks, c(0, 1, 2, 3, 4, 5)))
lab <- c("2011-07-04" = "4 July", "2011-07-06" = "6 July", "2011-07-07" = "7 July", "2011-07-08" = "8 July", "2011-07-12" = "12 July")
stopifnot(setequal(as.character(d$date), names(lab)))

day_frame <- function(dt) {
  w <- dcast(d[as.character(date) == dt], unit + unit_habitat + unit_length_m ~ occasion, value.var = "y")
  list(w = w, umf = unmarkedFrameDS(y = as.matrix(w[, as.character(1:5), with = FALSE]),
                                    siteCovs = data.frame(Unit = factor(w$unit_habitat)), dist.breaks = breaks,
                                    tlength = w$unit_length_m, survey = "line", unitsIn = "m"))
}
fit_day <- function(umf) {
  f <- list()
  for (k in c(H = "halfnorm", E = "exp")) {
    ds <- function(fm) distsamp(fm, umf, keyfun = k, output = "density", unitsOut = "ha", method = "BFGS")
    L <- if (k == "halfnorm") "H" else "E"
    f[[paste(L, "~1 ~1")]] <- ds(~1 ~1);       f[[paste(L, "~Unit ~1")]] <- ds(~Unit ~1)
    f[[paste(L, "~1 ~Unit")]] <- ds(~1 ~Unit); f[[paste(L, "~Unit ~Unit")]] <- ds(~Unit ~Unit)
  }
  f
}
Nhat <- function(fm) exp(coef(fm, type = "state")[[1]]) * AREA_HA

# ---- A. Fits and scored rows: eco table alone. ----
rows <- list(); info <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
for (dt in names(lab)) {
  x <- day_frame(dt); w <- x$w
  surveyed <- w$unit_habitat != "D"   # Table 1 lists units A-C only; D is the Weaver site rows
  add("length_m", lab[[dt]], sum(w$unit_length_m[surveyed]))
  add("n_observed", lab[[dt]], sum(as.matrix(w[surveyed, as.character(1:5), with = FALSE])))
  f <- fit_day(x$umf)
  aic <- sapply(f, function(m) m@AIC); best <- names(which.min(aic))
  add("N_HDS", lab[[dt]], Nhat(f[[best]]))
  ma <- predict(fitList(fits = f), type = "state", newdata = data.frame(Unit = levels(siteCovs(x$umf)$Unit)))
  info[[lab[[dt]]]] <- list(best = best, aic = sort(round(aic, 2)), N_by_model = round(sapply(f, Nhat), 1),
                            bins_all_units = colSums(getY(x$umf)),
                            model_avg_density_ha = setNames(round(ma$Predicted, 1), levels(siteCovs(x$umf)$Unit)))
}
for (k in names(info)) for (j in 1:5) add(paste0("bin", j, "_count"), k, info[[k]]$bins_all_units[[j]])   # Fig. 3, all units walked
tmp <- do.call(rbind, rows); nobs <- tmp$ours[tmp$param == "n_observed"]
add("n_observed", "all days", sum(nobs)); add("n_observed_max", "all days", max(nobs)); add("n_observed_min", "all days", min(nobs))
add("length_m", "all days", sum(tmp$ours[tmp$param == "length_m"]))
temps <- d[unit_habitat != "D", unique(unit_temp_c)]
add("temp_c_min", "all days", min(temps)); add("temp_c_max", "all days", max(temps))
ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
str(info)

# ---- B. Checks. Nothing here enters a fit or a scored row. ----
# 1. eco = the deposited xlsx files, transect by transect.
dep <- "replications/papers/hamm_2013_dryad"
files <- c("2011-07-04" = "ds_Lib_4_Jul.xlsx", "2011-07-06" = "ds_Lib_6_Jul.xlsx", "2011-07-07" = "ds_Lib_7_Jul.xlsx",
           "2011-07-08" = "ds_Lib_8_Jul.xlsx", "2011-07-12" = "ds_Lib_12_Jul.xlsx")
for (dt in names(files)) {
  x <- as.data.table(readxl::read_excel(file.path(dep, files[[dt]]))); setnames(x, 1, "Transect")
  x[, unit := paste(dt, Transect, sep = "_")]; setkey(x, unit)
  w <- day_frame(dt)$w; x <- x[w$unit]
  stopifnot(nrow(x) == nrow(w), !anyNA(x$D0),
            all(as.matrix(x[, .(D0, D1, D2, D3, D4)]) == as.matrix(w[, as.character(1:5), with = FALSE])),
            all(x$Length == w$unit_length_m), all(x$Habitat == w$unit_habitat))
}
message("eco table = the five deposited xlsx files: every transect's bin counts, length and management unit")
# 2. Bin totals over all units walked (the frames the author fit) against Fig. 3 (read from the
#    histogram bars, unambiguous integers). 4 and 6 July agree; 7, 8 and 12 July do not.
fig3 <- list("4 July" = c(43, 27, 21, 15, 8), "6 July" = c(27, 22, 10, 10, 5), "7 July" = c(23, 14, 9, 9, 4),
             "8 July" = c(18, 14, 12, 10, 9), "12 July" = c(6, 4, 2, 2, 1))
fig3_agree <- sapply(names(fig3), function(k) all(info[[k]]$bins_all_units == fig3[[k]]))
stopifnot(identical(unname(fig3_agree), c(TRUE, TRUE, FALSE, FALSE, FALSE)))
message("Fig. 3 bin totals reproduced for 4 and 6 July; 7, 8 and 12 July differ from the deposit")

# 3. Parametric bootstrap of the abundance for 4 and 6 July (notes only; Monte Carlo, not scored).
#    The Table 2 CIs are simulation-based: they go to unscored.csv with ours from the same bootstrap.
set.seed(8)
pbq <- list()
for (k in names(info)) {
  dt <- names(lab)[lab == k]; m <- fit_day(day_frame(dt)$umf)[[info[[k]]$best]]
  pbq[[k]] <- quantile(parboot(m, statistic = Nhat, nsim = 1000)@t.star[, 1], c(0.025, 0.975))
}
pubci <- list("4 July" = c(944, 1798), "6 July" = c(181, 723), "7 July" = c(143, 699), "8 July" = c(296, 798), "12 July" = c(176, 1655))
uns <- do.call(rbind, lapply(names(pubci), function(k) data.frame(
  param = c("N_HDS_lcl95", "N_HDS_ucl95"), model = k, published = pubci[[k]], ours = round(unname(pbq[[k]]), 1),
  source = "Table 2, p. 624", note = sprintf("parametric bootstrap, 1000 replicates of our AIC-best model (%s), seed 8, 2.5%% and 97.5%% quantiles of exp(intercept) x 8.321 ha", info[[k]]$best))))
write.csv(uns, file.path(here, "unscored.csv"), row.names = FALSE)
bins <- function(k) paste(info[[k]]$bins_all_units, collapse = ", ")
o <- ours[ours$param == "N_HDS", ]; N <- setNames(o$ours, o$model)
gaps <- list(
  list(rows = "n_observed | 7 July, all days; bin1_count..bin5_count | 7 July, 8 July, 12 July; N_HDS | 7 July, 8 July, 12 July", cause = "other",
       note = sprintf(paste0(
    "The deposited files are not the data behind the paper for 7, 8 and 12 July. The paper's Fig. 3 histograms (all units walked that day) read 23, 14, 9, 9, 4 (7 July), ",
    "18, 14, 12, 10, 9 (8 July) and 6, 4, 2, 2, 1 (12 July); the deposit, and so eco, has %s; %s; %s. For 4 and 6 July the deposit reproduces Fig. 3 bin for bin. ",
    "The author's script reads csv files named ds_Lib_4a, 6a, 7b, 8b and 12b, not the deposited xlsx: the 'b' days are the ones that differ. ",
    "On 7 July the deposit has 3 more butterflies (62 vs 59 in Fig. 3; 48 vs the paper's 45 in units A and B); lengths agree on every day. ",
    "The AIC-best model differs too: ours is %s (7 July), %s (8 July), %s (12 July); the author's script comments name E ~1 ~Unit, E ~Unit ~1 and H ~Unit ~Unit (detection formula first). ",
    "Under those models eco gives %.0f, %.0f and %.0f against the published 439, 531 and 523."),
    bins("7 July"), bins("8 July"), bins("12 July"), info[["7 July"]]$best, info[["8 July"]]$best, info[["12 July"]]$best,
    info[["7 July"]]$N_by_model[["E ~1 ~Unit"]], info[["8 July"]]$N_by_model[["E ~Unit ~1"]], info[["12 July"]]$N_by_model[["H ~Unit ~Unit"]])),
  list(rows = "N_HDS | 6 July", cause = "other",
       note = sprintf(paste0(
    "Unexplained. For 6 July the deposit reproduces Fig. 3b bin for bin and Table 1's length and count, and our AIC-best model is the one the author's script names (E ~1 ~Unit), ",
    "yet exp(intercept) x 8.321 ha gives %.0f, not 469 (%.1f vs %.1f butterflies/ha in unit A). Two things suggest the eco fit is otherwise the author's: its parametric-bootstrap 95%% interval ",
    "(1000 replicates, seed 8, notes only) is %.0f-%.0f against the published 181-723 (4 July: %.0f-%.0f against 944-1798), and its model-averaged unit A density is %.1f/ha where Fig. 4 plots about 57. ",
    "A slip in the reported point estimate is one reading; a 6a csv that splits the same bin totals differently among transects is another. The paper gives no way to tell."),
    N[["6 July"]], N[["6 July"]] / AREA_HA, 469 / AREA_HA, pbq[["6 July"]][1], pbq[["6 July"]][2], pbq[["4 July"]][1], pbq[["4 July"]][2],
    info[["6 July"]]$model_avg_density_ha[["A"]])))
gaps <- c(gaps, list(list(rows = "temp_c_min, temp_c_max | all days", cause = "other",
  note = sprintf("The deposit records one temperature per survey day (%s C over the five days); the paper says temperatures ranged between 24 and 29 C during the 1000-1300 h surveys, presumably from readings eco does not have. The day values do not reproduce that range.",
                 paste(sort(temps), collapse = ", ")))))
write_json(gaps, file.path(here, "gaps.json"), auto_unbox = TRUE, pretty = TRUE)

write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Hamm, C. A. (2013). Estimating abundance of the federally endangered Mitchell's satyr butterfly using hierarchical distance sampling. Insect Conservation and Diversity 6(5), 619-626.",
  paper_doi = "10.1111/icad.12017", tier = "easy", family = "Distance sampling", eco_version = ECO_VERSION,
  engine = paste0("unmarked ", packageVersion("unmarked"), " distsamp(), line transects, BFGS"),
  models = I("H/E x {~1 ~1, ~Unit ~1, ~1 ~Unit, ~Unit ~Unit}, per day, AIC-best"),
  authors_fit = "unmarked::distsamp() in R 2.14, one fit per survey day (4, 6, 7, 8, 12 July 2011), line transects with five 1-m distance bins to 5 m; half-normal and negative exponential keys, each with four models (null, management unit on detection, on density, on both), ranked by AIC; daily abundance = AIC-best density x total habitat area (about 8 ha), CIs from 1000 parametric bootstrap replicates; chi-squared goodness-of-fit by parametric bootstrap.",
  we_fit = "The same eight distsamp() models per day on the eco table alone (one unmarkedFrameDS per date, every transect walked that day, unit D included as the author's script does), the AIC-best model chosen per day, abundance = exp(density intercept) x 8.321 ha. Table 1 sums over units A-C (D left out, as the paper's Table 1 lists only A-C). Bootstrap CIs and goodness-of-fit not rerun.",
  data_check = "The eco table equals the five deposited xlsx files in every transect's bin counts, length and management unit. Against the paper: Table 1 lengths agree on all five days and counts on four (7 July: 48 vs 45); Fig. 3 bin totals agree for 4 and 6 July and differ for 7, 8 and 12 July, the days the author's script reads from revised ('b') csv files."))
