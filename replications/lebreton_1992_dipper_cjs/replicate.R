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
suppressPackageStartupMessages({library(eco); library(marked)})
options(eco.cite_reminder = FALSE)
source("replications/compare.R")
TABLE <- "lebreton_1992_dipper_cjs"
ECO_VERSION <- 27L
here <- file.path("replications", TABLE)
eco_set_version(ECO_VERSION)

d  <- eco_fetch(TABLE)
ch <- eco_to_ch(d, collapse_freq = FALSE)
stopifnot(nrow(ch) == 294, all(nchar(ch$ch) == 7))

# The data check: the paper's Table 10 m-array (releases R_i and next-occasion recaptures
# m_i,i+1, by sex), recomputed from the eco table.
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
tab10 <- list(
  Male   = list(R = c(12, 26, 37, 39, 45, 48), diag = c(6, 11, 17, 22, 25, 28)),
  Female = list(R = c(10, 34, 41, 41, 43, 50), diag = c(5, 13, 17, 23, 26, 24)))
for (s in names(tab10)) {
  ma <- marray(ch$ch[ch$sex == s])
  stopifnot(all(ma$R == tab10[[s]]$R), all(ma$m[cbind(1:6, 2:7)] == tab10[[s]]$diag))
}
message("Table 10 m-array (R_i and m_i,i+1, both sexes) reproduced from the eco table")

proc <- process.data(data.frame(ch = ch$ch, stringsAsFactors = FALSE), model = "CJS")
ddl  <- make.design.data(proc)
ddl$Phi$flood <- as.integer(ddl$Phi$time %in% c("2", "3"))
fit <- function(phi, p) crm(proc, ddl, hessian = TRUE, accumulate = FALSE,
                            model.parameters = list(Phi = list(formula = phi), p = list(formula = p)))
m_tt <- fit(~time, ~time); m_t <- fit(~time, ~1); m_f <- fit(~flood, ~1); m_0 <- fit(~1, ~1)

rows <- list()
add <- function(param, model, est, se = NA) rows[[length(rows) + 1]] <<- data.frame(param = param, model = model, ours = est, ours_se = se)
gof <- function(m, lab) { add("dev", lab, m$results$neg2lnl); add("aic", lab, m$results$AIC) }

r <- predict(m_tt)
# predict() lists rows in descending time; select by occasion. Table 11 row i gives phi_i and
# p_i (capture at occasion i); phi_6 and p_7 are confounded and not reported.
for (i in 1:5) { x <- r$Phi[r$Phi$occ == i, ]; add(paste0("phi_", i), "phi(t)p(t)", x$estimate, x$se) }
for (j in 2:6) { x <- r$p[r$p$occ == j, ];   add(paste0("p_", j),   "phi(t)p(t)", x$estimate, x$se) }
gof(m_tt, "phi(t)p(t)")
gof(m_t, "phi(t)p")
r <- predict(m_f); fl <- r$Phi[!duplicated(r$Phi$flood), ]
add("phi_flood", "phi(f,n)p", fl$estimate[fl$flood == 1], fl$se[fl$flood == 1])
add("phi_nonflood", "phi(f,n)p", fl$estimate[fl$flood == 0], fl$se[fl$flood == 0])
add("p", "phi(f,n)p", r$p$estimate[1], r$p$se[1])
gof(m_f, "phi(f,n)p")
r <- predict(m_0)
add("phi", "phi p", r$Phi$estimate[1], r$Phi$se[1]); add("p", "phi p", r$p$estimate[1], r$p$se[1])
gof(m_0, "phi p")
ours <- do.call(rbind, rows)

gaps <- list(list(rows = "aic | phi(t)p(t)", cause = "software_default",
  note = sprintf("marked counts %d parameters in the CJS model; the paper counts 11 because phi_6 and p_7 are confounded (only their product is estimable). The deviance matches (656.95); with 11 parameters our AIC is %.2f, the paper's 678.95.",
                 length(unlist(m_tt$results$beta)), m_tt$results$neg2lnl + 22)))
write_result(here, ours = ours, gap_causes = gaps, meta = list(
  table = TABLE,
  paper = "Lebreton, J.-D., Burnham, K. P., Clobert, J. & Anderson, D. R. (1992). Modeling survival and testing biological hypotheses using marked animals: a unified approach with case studies. Ecological Monographs 62(1), 67-118.",
  paper_doi = "10.2307/2937171", tier = "easy", family = "CJS", eco_version = ECO_VERSION,
  engine = paste0("marked ", packageVersion("marked"), " crm(), CJS, pooled sexes"),
  models = c("phi(t)p(t)", "phi(t)p", "phi(f,n)p", "phi p"),
  authors_fit = "Maximum likelihood (programs RELEASE and SURGE; the flood model in SURGE with dummy-variable constraints), sexes pooled after RELEASE TEST 1. Four models compared by likelihood-ratio tests and AIC: the CJS model phi(t)p(t), phi(t)p, the flood model phi(f,n)p with one survival rate for the flood intervals 1982-83 and 1983-84 and one for the rest, and phi p.",
  we_fit = "marked::crm() on capture histories built from the eco table with eco_to_ch(), sexes pooled, the same four models; the flood model uses a 0/1 design variable on the 2nd and 3rd survival intervals.",
  data_check = "Table 10 m-array (releases and next-occasion recaptures by sex) recomputed from the eco table: identical"))
