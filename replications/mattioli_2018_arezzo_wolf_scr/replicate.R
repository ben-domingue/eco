#!/usr/bin/env Rscript
# Replication: Mattioli, Canu, Passilongo, Scandura & Apollonio (2018), Frontiers in Zoology 15:38,
# camera-trap spatial capture-recapture of wolf packs in Arezzo province, Italy (sessions 2014 and
# 2015), refit from the eco table.
# Targets (published.csv): Table 4b (the likelihood estimates: sigma, g0 and pack density with SE and
# 95% limits, for the best model of each session), the Results text ranges of secr pack density over
# the four models of each session, the design and outcome columns of Table 1 that the eco table
# supports (MCP trap array, camera stations, sampling occasions, mean and SD of occasions per trap,
# trap days, capture events of focal animals), Table 2 (captures and distinct traps per focal animal,
# compared as ranked vectors: the deposit's animal ids are not linked to the paper's names) and the
# capture-rate paragraph (capture success, animals at more than one trap, mean traps per animal, mean
# maximum distance moved).
# Models (the authors' deposited script, read as text only): secr.fit(model = list(D~1, g0~1, sigma~1))
# and g0~bk, each with a half-normal (detectfn 0) and a negative exponential (detectfn 2) detection
# function, proximity detectors with the per-day usage matrix, one occasion per day, the two sessions
# fitted separately. NE_NULL = exponential, no trap response; HN_TP = half-normal, g0~bk.
# Mask: the deposit's 666 m habitat grid (state_space.csv, HABITAT == 1), as the paper describes
# (15 km buffer, unsuitable habitat removed). eco does not ship masks (notShipped: state_space); it is
# model configuration, not data, and it is the only input here that does not come from eco_fetch().
# Run from the repo root: Rscript replications/mattioli_2018_arezzo_wolf_scr/replicate.R
suppressPackageStartupMessages({library(eco); library(data.table); library(secr); library(jsonlite)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "mattioli_2018_arezzo_wolf_scr"
ECO_VERSION <- 27L
NCORES <- 2L
here <- file.path("replications", TABLE)
fitdir <- file.path(here, "fits"); dir.create(fitdir, showWarnings = FALSE)
eco_set_version(ECO_VERSION)

d  <- as.data.table(eco_fetch(TABLE))
tr <- as.data.table(eco_fetch(paste0(TABLE, "__traps")))
pe <- as.data.table(eco_fetch(paste0(TABLE, "__periods")))[order(period)]
stopifnot(nrow(d) == 46170L, sum(d$y) == 226L, nrow(pe) == 2L,
          identical(pe$year, c(2014L, 2015L)), uniqueN(d$unit) == 22L)

SS <- "replications/papers/mattioli_2018_figshare/files/SECR/state_space.csv"
stopifnot(file.exists(SS))
ss <- fread(SS)
setnames(ss, 1:3, c("x", "y", "hab"))
mask <- read.mask(data = as.data.frame(ss[hab == 1L, .(x, y)]))
stopifnot(nrow(ss) == 6433L, nrow(mask) == sum(ss$hab == 1L))

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)

# ---- capture histories and usage, from eco only ----
mk <- function(p) {
  dd <- d[period == p]
  tt <- tr[period == p][order(trap)]
  nd <- pe$n_days[pe$period == p]
  tro <- read.traps(data = as.data.frame(tt[, .(x, y)]), detector = "proximity")
  rownames(tro) <- tt$trap
  us <- matrix(0L, nrow(tt), nd, dimnames = list(tt$trap, NULL))
  op <- unique(dd[, .(trap, occasion)])
  us[cbind(match(op$trap, tt$trap), op$occasion)] <- 1L
  stopifnot(sum(us) == pe$trap_days[pe$period == p],
            all(rowSums(us) == tt$days_operating[match(rownames(us), tt$trap)]))
  usage(tro) <- us
  cp <- dd[y == 1, .(Session = 1L, ID = unit, Occasion = occasion, trapID = trap)]
  ch <- make.capthist(as.data.frame(cp), tro, fmt = "trapID", noccasions = nd)
  list(ch = ch, traps = tro, tt = tt, nd = nd, dd = dd)
}
S <- list(`2014` = mk(1L), `2015` = mk(2L))
stopifnot(sum(abs(S[["2014"]]$ch)) == 98L, sum(abs(S[["2015"]]$ch)) == 128L)

# ---- Data check: the eco table against the authors' deposit (figshare 10.6084/m9.figshare.7164929.v1),
# read as data only; nothing from it enters a fit or a scored row (the mask excepted, see the header). ----
dep <- "replications/papers/mattioli_2018_figshare/files/SECR"
if (file.exists(file.path(dep, "Animal_capture_2014_s.csv"))) {
  ok <- TRUE
  for (i in 1:2) { yr <- c(2014, 2015)[i]
    a <- fread(file.path(dep, sprintf("Animal_capture_%d_s.csv", yr)))
    t <- fread(file.path(dep, sprintf("Trap_deployment_%d_s.csv", yr)))
    setnames(t, 1:3, c("LOC_ID", "X", "Y"))
    um <- as.matrix(t[, -(1:3)])
    k1 <- data.table(unit = sprintf("%d_%02d", yr, a$ANIMAL_ID), trap = sprintf("%d_%02d", yr, a$LOC_ID),
                     occasion = a$SO)[order(unit, trap, occasion)]
    k2 <- d[period == i & y == 1, .(unit, trap, occasion)][order(unit, trap, occasion)]
    tt <- tr[period == i][order(trap)]
    j <- match(tt$loc_id, t$LOC_ID)
    ok <- ok && isTRUE(all.equal(as.data.frame(k1), as.data.frame(k2), check.attributes = FALSE)) &&
      all(abs(tt$x - t$X[j]) < 1e-6) && all(abs(tt$y - t$Y[j]) < 1e-6) &&
      identical(as.integer(rowSums(um)[j]), as.integer(tt$days_operating)) &&
      identical(as.integer(usage(S[[i]]$traps)), as.integer(um[j, ]))
  }
  stopifnot(ok)
  DATA_CHECK <- paste("Every detection in the eco table (226 wolf x trap x day rows) equals the deposited",
    "Animal_capture_*.csv, every trap coordinate equals Trap_deployment_*.csv, and the usage matrix",
    "rebuilt from the eco rows (a row exists only where the trap operated) equals the deposited",
    "deployment matrix day for day (1533 and 2570 trap-days).")
  message("data check passed")
} else { DATA_CHECK <- "deposit not cached: data check skipped"; message(DATA_CHECK) }

# ---- Table 1 and the capture-rate paragraph ----
for (i in 1:2) { yr <- c("2014", "2015")[i]; s <- S[[yr]]; lab <- paste("session", yr)
  tt <- s$tt; dd <- s$dd
  hull <- chull(tt$x, tt$y)
  xh <- tt$x[hull]; yh <- tt$y[hull]
  area <- abs(sum(xh * c(yh[-1], yh[1]) - c(xh[-1], xh[1]) * yh)) / 2 / 1e6   # km2
  add("mcp_km2", lab, area)
  add("camera_stations", lab, nrow(tt))
  add("occasions", lab, s$nd)
  add("mean_occasions_per_trap", lab, mean(tt$days_operating))
  add("sd_occasions_per_trap", lab, sd(tt$days_operating))
  add("trap_days", lab, sum(tt$days_operating))
  nce <- dd[y == 1, .N]
  add("ce_focal", lab, nce)
  add("ce_per_100_trapdays_focal", lab, 100 * nce / sum(tt$days_operating))
  per <- dd[y == 1, .(cap = .N, ntrap = uniqueN(trap)), by = unit][order(cap)]
  for (k in seq_len(nrow(per))) add(sprintf("captures_rank%02d", k), lab, per$cap[k])
  nt <- sort(per$ntrap)
  for (k in seq_along(nt)) add(sprintf("distinct_traps_rank%02d", k), lab, nt[k])
  add("captures_total", lab, sum(per$cap)); add("focal_animals", lab, nrow(per))
  add("animals_at_more_than_one_trap", lab, sum(per$ntrap > 1))
  add("mean_traps_per_animal", lab, mean(per$ntrap))
  # maximum distance moved, per animal captured at more than one trap
  xy <- unique(dd[y == 1, .(unit, trap)])[tt[, .(trap, x, y)], on = "trap", nomatch = NULL]
  md <- xy[, .(mdm = if (.N > 1) max(dist(cbind(x, y))) else NA_real_), by = unit][!is.na(mdm)]
  add("mmdm_km", lab, mean(md$mdm) / 1000); add("mmdm_sd_km", lab, sd(md$mdm) / 1000)
  add("mmdm_n", lab, nrow(md))
}

# ---- the eight secr models (fits cached one file each) ----
MOD <- list(HN_NULL = list(detectfn = 0, model = list(D~1, g0~1, sigma~1)),
            NE_NULL = list(detectfn = 2, model = list(D~1, g0~1, sigma~1)),
            HN_TP   = list(detectfn = 0, model = list(D~1, g0~bk, sigma~1)),
            NE_TP   = list(detectfn = 2, model = list(D~1, g0~bk, sigma~1)))
fits <- list()
for (yr in c("2014", "2015")) for (nm in names(MOD)) {
  key <- paste0(yr, "_", nm); f <- file.path(fitdir, paste0(key, ".rds"))
  if (!file.exists(f)) { message("fitting ", key, " ", format(Sys.time()))
    saveRDS(secr.fit(S[[yr]]$ch, model = MOD[[nm]]$model, detectfn = MOD[[nm]]$detectfn, mask = mask,
                     trace = FALSE, ncores = NCORES), f) }
  fits[[key]] <- readRDS(f)
}

est <- function(fit, par) {
  p <- predict(fit)
  if (is.list(p) && !is.data.frame(p)) p <- p[[1]]
  p[par, c("estimate", "SE.estimate", "lcl", "ucl")]
}
for (key in c("2014_NE_NULL", "2015_HN_NULL")) {
  lab <- sub("_", " ", key)
  fit <- fits[[key]]
  for (par in c("sigma", "g0", "D")) {
    v <- unlist(est(fit, par)); k <- if (par == "D") 1e4 else 1   # D: per hectare -> per 100 km2
    nm <- if (par == "D") "density" else par
    add(nm, lab, v[1] * k, v[2] * k)
    add(paste0(nm, "_se"), lab, v[2] * k)
    add(paste0(nm, "_lcl"), lab, v[3] * k); add(paste0(nm, "_ucl"), lab, v[4] * k)
  }
}
for (yr in c("2014", "2015")) {
  Dv <- t(sapply(names(MOD), function(nm) unlist(est(fits[[paste0(yr, "_", nm)]], "D"))[1:2] * 1e4))
  lab <- sprintf("secr %s (4 models)", yr)
  i <- which.min(Dv[, 1]); j <- which.max(Dv[, 1])
  add("density_min", lab, Dv[i, 1], Dv[i, 2]); add("density_min_se", lab, Dv[i, 2])
  add("density_max", lab, Dv[j, 1], Dv[j, 2]); add("density_max_se", lab, Dv[j, 2])
  cat(sprintf("%s density by model: %s\n", yr, paste(sprintf("%s %.3f (%.3f)", rownames(Dv), Dv[, 1], Dv[, 2]), collapse = "; ")))
}

ours <- do.call(rbind, rows)
stopifnot(!anyNA(ours$ours))
gaps <- fromJSON(file.path(here, "gaps.json"), simplifyVector = FALSE)
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = paste("Mattioli, L., Canu, A., Passilongo, D., Scandura, M. & Apollonio, M. (2018). Estimation of pack",
                "density in grey wolf (Canis lupus) by applying spatially explicit capture-recapture models to",
                "camera trap data supported by genetic monitoring. Frontiers in Zoology 15, 38."),
  paper_doi = "10.1186/s12983-018-0281-x", tier = "hard", family = "Spatial capture-recapture",
  eco_version = ECO_VERSION,
  engine = paste0("secr ", packageVersion("secr"), " secr.fit(), proximity detectors with per-day usage, deposited 666 m habitat mask"),
  models = I(c("2014: HN_NULL, NE_NULL, HN_TP (g0~bk), NE_TP (g0~bk)",
             "2015: HN_NULL, NE_NULL, HN_TP (g0~bk), NE_TP (g0~bk)")),
  authors_fit = paste("secr: one session per year, proximity detectors with the per-day deployment matrix as usage,",
                      "one occasion per day (71 and 153), half-normal (detectfn 0) or negative exponential (detectfn 2)",
                      "detection, with and without a trap-specific behavioural response (g0~bk), on a 666 m habitat",
                      "mask buffering the array by 15 km with unsuitable habitat removed; densities also estimated in",
                      "SPACECAP (Bayesian, out of scope here)."),
  we_fit = paste("The same four models per session on the eco table alone: detections, trap coordinates, the usage",
                 "matrix (a row exists only where the trap operated) and the number of days all come from eco_fetch().",
                 "The mask is the deposit's state_space.csv, which eco does not ship."),
  data_check = DATA_CHECK))
