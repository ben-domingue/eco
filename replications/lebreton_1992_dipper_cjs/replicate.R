#!/usr/bin/env Rscript
# Replication: Lebreton et al. (1992) European dipper CJS, refit from the eco table.
# Models: phi(.)p(.) and phi(flood)p(.), flood = the 1982-83 and 1983-84 survival intervals.
suppressPackageStartupMessages({library(eco); library(marked); library(jsonlite)})
options(eco.cite_reminder = FALSE)
TABLE <- "lebreton_1992_dipper_cjs"
here <- file.path("replications", TABLE)
eco_set_version(27)
d <- eco_fetch(TABLE)
ch <- eco_to_ch(d, collapse_freq = FALSE)
stopifnot(nrow(ch) == 294, all(nchar(ch$ch) == 7))
names(ch)[names(ch) == "unit_sex"] <- "sex"
ch$sex <- factor(ch$sex)
# cross-check against the package data the table was built from
data(dipper, package = "marked")
stopifnot(identical(sort(ch$ch), sort(as.character(dipper$ch))))

proc <- process.data(ch, model = "CJS", groups = "sex")
ddl  <- make.design.data(proc)
ddl$Phi$flood <- as.integer(ddl$Phi$time %in% c("2", "3"))
m0 <- crm(proc, ddl, model.parameters = list(Phi = list(formula = ~1), p = list(formula = ~1)),
          hessian = TRUE, accumulate = FALSE)
m1 <- crm(proc, ddl, model.parameters = list(Phi = list(formula = ~flood), p = list(formula = ~1)),
          hessian = TRUE, accumulate = FALSE)
r0 <- predict(m0); r1 <- predict(m1)
one <- function(tab, par, sel = 1) { x <- tab[[par]][sel, ]; c(est = x$estimate, se = x$se) }
fl  <- r1$Phi[!duplicated(r1$Phi$flood), ]
out <- list(
  phi_dot  = one(r0, "Phi"), p_dot = one(r0, "p"),
  neg2lnl_dot = m0$results$neg2lnl, aic_dot = m0$results$AIC,
  phi_nonflood = c(est = fl$estimate[fl$flood == 0], se = fl$se[fl$flood == 0]),
  phi_flood    = c(est = fl$estimate[fl$flood == 1], se = fl$se[fl$flood == 1]),
  p_flood_model = one(r1, "p"),
  neg2lnl_flood = m1$results$neg2lnl, aic_flood = m1$results$AIC)
print(out)
write_json(out, file.path(here, "fit.json"), auto_unbox = TRUE, digits = 8, pretty = TRUE)
