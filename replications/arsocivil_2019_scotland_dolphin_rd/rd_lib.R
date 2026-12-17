# Robust-design likelihood helpers for replicate.R (sourced). The likelihood itself is rdfull.cpp (TMB):
# Kendall, Nichols & Hines (1997) robust design as Program MARK writes it for the "Robust Design with full
# closed-captures likelihood" data type: an open part (CJS conditional on first release, survival S,
# Markovian or random temporary emigration gamma'' / gamma', detection p* = P(seen at least once in the
# primary)) times, for every primary k, the full closed-captures likelihood
#   N_k! / (N_k - M_k)! * prod_i P(omega_ik) * (1 - p*_k)^(f0_k),   N_k = M_k + f0_k,
# with Pledger's two-point mixture inside each primary (pi_k, and p of class 2 = p of class 1 shifted on the
# logit scale). Links as MARK: logit for S, gamma, p, pi; log for f0. c = p (no behavioural response).
suppressPackageStartupMessages(library(TMB))
rd_compile <- function(src) {
  dir <- file.path(tempdir(), "rdtmb"); dir.create(dir, showWarnings = FALSE)
  file.copy(src, dir, overwrite = TRUE); cpp <- file.path(dir, basename(src))
  owd <- setwd(dir); on.exit(setwd(owd))
  invisible(capture.output(TMB::compile(basename(src), flags = "-O2")))
  dyn.load(TMB::dynlib(sub("\\.cpp$", "", basename(src))))
}
rd_data <- function(Y, prim) {
  K <- max(prim) + 1L
  seenk <- t(apply(Y, 1, function(r) tapply(r, factor(prim, 0:(K - 1)), max)))
  first <- apply(seenk, 1, function(r) which(r == 1)[1]) - 1L
  stopifnot(!anyNA(first))
  list(Y = Y, prim = as.integer(prim), K = K, J = ncol(Y), first = as.integer(first), M = colSums(seenk))
}
# design for a time-varying gamma over the K-1 intervals; tie = list(c(a, b)): interval a takes b's value
tdes <- function(n, tie = NULL) { X <- diag(n); if (is.null(tie)) return(X)
  for (tt in tie) X[, tt[2]] <- X[, tt[2]] + X[, tt[1]]; X[, -sapply(tie, `[`, 1), drop = FALSE] }
spec <- function(S = ".", move = "none", gpp = ".", gp = ".", mix = FALSE, pi = "t", full = 1L)
  list(S = S, move = move, gpp = gpp, gp = gp, mix = mix, pi = pi, full = full)
# gamma'(t): its first interval (outside at primary 2 given outside at primary 1) carries no information
# (every animal is released inside), so it is tied to the second; no other constraint (S is constant or a trend).
rd_build <- function(sp, D) {
  K <- D$K; J <- D$J
  XS <- if (sp$S == ".") matrix(1, K - 1, 1) else cbind(1, 0:(K - 2))
  Xgpp <- if (sp$gpp == ".") matrix(1, K - 1, 1) else tdes(K - 1)
  Xgp <- if (sp$move == "markov" && sp$gp == "t") tdes(K - 1, list(c(1, 2))) else matrix(1, K - 1, 1)
  mv <- c(none = 0L, random = 1L, markov = 2L)[[sp$move]]
  Xp1 <- diag(J); Xp2 <- Xp1; Xpi <- matrix(1, K, 1)
  if (sp$mix) { Xp2 <- cbind(Xp1, 1); Xp1 <- cbind(Xp1, 0); Xpi <- if (sp$pi == ".") matrix(1, K, 1) else diag(K) }
  dat <- list(Y = D$Y, prim = D$prim, first = D$first, K = K, XS = XS, Xgpp = Xgpp, Xgp = Xgp, move = mv,
              Xp1 = Xp1, Xp2 = Xp2, Xpi = Xpi, nmix = if (sp$mix) 2L else 1L, full = sp$full, lnfact = 1L)
  par <- list(bS = c(2.5, rep(0, ncol(XS) - 1)), bgpp = rep(-2, ncol(Xgpp)), bgp = rep(0, ncol(Xgp)),
              bp = c(rep(if (sp$mix) -0.5 else -1.5, J), if (sp$mix) 3 else NULL), bpi = rep(1, ncol(Xpi)), lf0 = rep(log(5), K))
  map <- list()
  if (mv == 0) { map$bgpp <- factor(rep(NA, ncol(Xgpp))); map$bgp <- factor(rep(NA, ncol(Xgp))) }
  if (mv == 1) map$bgp <- factor(rep(NA, ncol(Xgp)))
  if (!sp$mix) map$bpi <- factor(rep(NA, ncol(Xpi)))
  if (!sp$full) map$lf0 <- factor(rep(NA, K))
  list(dat = dat, par = par, map = map)
}
rd_fit1 <- function(sp, D, start = NULL) {
  b <- rd_build(sp, D); if (!is.null(start)) b$par[names(start)] <- start
  obj <- MakeADFun(b$dat, b$par, map = b$map, DLL = "rdfull", silent = TRUE)
  opt <- nlminb(obj$par, obj$fn, obj$gr, control = list(iter.max = 5000, eval.max = 10000))
  for (r in 1:2) { o2 <- optim(opt$par, obj$fn, obj$gr, method = "BFGS", control = list(maxit = 5000, reltol = 1e-14))
    opt <- nlminb(o2$par, obj$fn, obj$gr, control = list(iter.max = 5000, eval.max = 10000)) }
  list(obj = obj, opt = opt, nll = opt$objective, pl = obj$env$parList(opt$par), sp = sp)
}
# Pledger models with pi per primary have many local optima: each primary's pi can sit near 0, near 1 or
# inside. Search: a fixed set of random starts, then primary by primary restart pi_k at five values and keep
# any improvement, until a full sweep improves nothing by more than 0.01 in -2lnL.
rd_fit <- function(sp, D, start = NULL, nstart = 12, seed = 1, cores = 6, verbose = TRUE) {
  if (!sp$mix) return(rd_fit1(sp, D, start))
  b <- rd_build(sp, D); set.seed(seed)
  starts <- lapply(seq_len(nstart), function(r) { st <- b$par; if (!is.null(start)) st[names(start)] <- start
    if (r > 1) { st$bp[1:D$J] <- st$bp[1:D$J] + rnorm(D$J, 0, 0.5); st$bpi <- rnorm(length(st$bpi), 0, 1.5); st$bp[D$J + 1] <- runif(1, 1, 4) }; st })
  fits <- parallel::mclapply(starts, function(st) tryCatch(rd_fit1(sp, D, st), error = function(e) NULL), mc.cores = cores)
  fits <- Filter(Negate(is.null), fits); best <- fits[[which.min(sapply(fits, `[[`, "nll"))]]
  # every random start's optimum: -2lnL, S (first and last interval), gamma'', gamma'
  starts_tab <- do.call(rbind, lapply(fits, function(f) { S <- plogis(drop(rd_build(sp, D)$dat$XS %*% f$pl$bS))
    data.frame(m2ll = 2 * f$nll, S_first = S[1], S_last = S[length(S)], gpp = plogis(f$pl$bgpp[1]), gp = plogis(f$pl$bgp[1])) }))
  if (verbose) message(sprintf("  %d starts: -2lnL %s", length(fits), paste(sprintf("%.2f", sort(2 * sapply(fits, `[[`, "nll"))[1:min(5, length(fits))]), collapse = " ")))
  best$starts <- starts_tab
  if (sp$pi != "t") return(best)
  best <- rd_sweep(best, sp, D, cores, verbose); best$starts <- starts_tab
  best
}
rd_sweep <- function(best, sp, D, cores = 6, verbose = TRUE) {
  repeat {
    old <- best$nll
    for (k in seq_len(D$K)) {
      cand <- lapply(qlogis(c(0.02, 0.25, 0.5, 0.75, 0.98)), function(v) { st <- best$pl; st$bpi[k] <- v; st })
      fs <- parallel::mclapply(cand, function(st) tryCatch(rd_fit1(sp, D, st), error = function(e) NULL), mc.cores = cores)
      fs <- Filter(Negate(is.null), fs); nl <- sapply(fs, `[[`, "nll")
      if (min(nl) < best$nll - 1e-6) best <- fs[[which.min(nl)]]
    }
    if (verbose) message(sprintf("  sweep: -2lnL %.3f", 2 * best$nll))
    if (old - best$nll < 0.005) break
  }
  best
}
# Start a model at the optimum of a model it nests (so its maximum is at least as high), then sweep.
# small: parList of the nested model's optimum; sps / spb: the two specs.
rd_embed <- function(small, sps, spb, D) {
  st <- rd_build(spb, D)$par; K1 <- D$K - 1
  st$bp <- small$bp; st$bpi <- small$bpi; st$lf0 <- small$lf0
  st$bS[1] <- small$bS[1]; if (length(small$bS) == 2 && length(st$bS) == 2) st$bS[2] <- small$bS[2]
  gvec <- function(b, spec_g, mv) if (mv == "none") rep(-10, K1) else if (spec_g == ".") rep(b[1], K1) else b   # per interval, logit
  gpp_s <- gvec(small$bgpp, sps$gpp, sps$move)
  gp_s <- if (sps$move == "markov") { if (sps$gp == ".") rep(small$bgp[1], K1) else c(small$bgp[1], small$bgp) } else if (sps$move == "random") gpp_s else rep(0, K1)
  if (spb$move != "none") st$bgpp <- if (spb$gpp == ".") mean(gpp_s) else gpp_s
  if (spb$move == "markov") st$bgp <- if (spb$gp == ".") mean(gp_s) else gp_s[-1]
  st
}
# Hessian, its numerical rank, and the covariance of the working parameters inflated by c-hat (as MARK does)
rd_finish <- function(f, c_hat = 1) {
  H <- optimHess(f$opt$par, f$obj$fn, f$obj$gr)
  ev <- eigen(H, symmetric = TRUE, only.values = TRUE)$values
  f$rank <- sum(ev > max(ev) * 1e-7); f$npar <- length(f$opt$par)
  f$V <- tryCatch(solve(H), error = function(e) MASS::ginv(H)) * c_hat
  f
}
