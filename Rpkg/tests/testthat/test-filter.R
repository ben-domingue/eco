# eco_filter(licence =): offline. The three eco_meta tables are stubbed.

test_that("licence shortcuts classify the corpus's SPDX ids", {
  x <- c("CC0-1.0", "CC-BY-4.0", "CC-BY-3.0-US", "OGL-UK-3.0", "ODC-By-1.0", "GPL-3.0-or-later",
         "CC-BY-NC-4.0", "CC-BY-NC-SA-4.0", "CC-BY-SA-4.0", "ODbL-1.0", "LicenseRef-x", NA, "")
  expect_equal(.eco_licence_ok(x, "permissive"), rep(c(TRUE, FALSE), c(5, 8)))
  expect_equal(.eco_licence_ok(x, "public-domain"), c(TRUE, rep(FALSE, 12)))
  expect_equal(which(.eco_licence_ok(x, c("cc-by-nc-4.0", "ODbL-1.0"))), c(7L, 10L))
})

test_that("eco_filter() keeps tables by licence and reports it", {
  local_mocked_bindings(
    eco_metadata = function() data.frame(table = c("a", "b", "c", "d"), n_units = 50, n_taxa = 1, stringsAsFactors = FALSE),
    eco_tags = function() data.frame(table = c("a", "b", "c", "d"), model_family = "occupancy", stringsAsFactors = FALSE),
    eco_biblio = function() data.frame(table = c("a", "b", "c", "d"),
                                       spdx = c("CC0-1.0", "CC-BY-4.0", "CC-BY-NC-4.0", NA), stringsAsFactors = FALSE))
  expect_equal(eco_filter(licence = "permissive")$table, c("a", "b"))
  expect_equal(eco_filter(licence = "public-domain")$table, "a")
  expect_equal(eco_filter(licence = "CC-BY-NC-4.0")$table, "c")
  all <- eco_filter()
  expect_equal(nrow(all), 4)
  expect_equal(all$licence, c("CC0-1.0", "CC-BY-4.0", "CC-BY-NC-4.0", NA))
})

test_that("eco_filter() matches design attributes exactly (#234)", {
  local_mocked_bindings(
    eco_metadata = function() data.frame(
      table = c("a", "b", "c", "d"), n_units = 50, n_taxa = c(1, 3, 1, 1),
      unit_kind = c("site", "site", "individual", "individual"),
      temporal_structure = c("occasions", "periods_and_occasions", "periods", "periods_and_occasions"),
      occasion_kind = c("time", "method+spatial", "none", "time"),
      multinomial_type = c("", "", "", "removal"),
      coordinates = c("none", "coarsened", "not_declared", "as_published"),
      taxon_inclusion = c("single", "recorded", "single", "single"),
      has_trap = c(FALSE, FALSE, FALSE, TRUE), has_distance_bins = FALSE,
      is_edna = c(FALSE, TRUE, FALSE, FALSE), has_obs_covariates = c(TRUE, FALSE, TRUE, FALSE),
      detection_certainty = FALSE, effort_column = c("", "obs_trials", NA, ""),
      period_kind = c("", "session", "year_or_season", "visit"),
      state_kind = c("", "", "biological_state+location", ""),
      stringsAsFactors = FALSE),
    eco_tags = function() data.frame(table = c("a", "b", "c", "d"), model_family = "x", stringsAsFactors = FALSE),
    eco_biblio = function() data.frame(table = c("a", "b", "c", "d"), spdx = "CC0-1.0", stringsAsFactors = FALSE))
  expect_equal(eco_filter(temporal_structure = "periods_and_occasions")$table, c("b", "d"))
  expect_equal(eco_filter(temporal_structure = "periods")$table, "c")          # exact, not substring
  expect_equal(eco_filter(occasion_kind = "spatial")$table, "b")              # a crossing matches its parts
  expect_equal(eco_filter(occasion_kind = c("time", "none"))$table, c("a", "c", "d"))
  expect_equal(eco_filter(has_trap = TRUE)$table, "d")
  expect_equal(eco_filter(has_trap = FALSE, is_edna = FALSE)$table, c("a", "c"))
  expect_equal(eco_filter(coordinates = "not_declared")$table, "c")
  expect_equal(eco_filter(multinomial_type = "removal")$table, "d")
  expect_equal(eco_filter(effort_declared = TRUE)$table, "b")
  expect_equal(eco_filter(effort_declared = FALSE)$table, c("a", "c", "d"))  # NA is not declared
  expect_equal(eco_filter(has_obs_covariates = TRUE, unit_kind = "individual")$table, "c")
  expect_equal(eco_filter(period_kind = "session")$table, "b")
  expect_equal(eco_filter(period_kind = c("visit", "year_or_season"))$table, c("c", "d"))
  expect_equal(eco_filter(state_kind = "location")$table, "c")               # a crossing matches its parts
})

test_that("eco_filter() says so when eco_meta predates the design attributes", {
  local_mocked_bindings(
    eco_metadata = function() data.frame(table = "a", n_units = 50, n_taxa = 1, stringsAsFactors = FALSE),
    eco_tags = function() data.frame(table = "a", model_family = "x", stringsAsFactors = FALSE),
    eco_biblio = function() data.frame(table = "a", spdx = "CC0-1.0", stringsAsFactors = FALSE))
  expect_error(eco_filter(has_trap = TRUE), "no `has_trap` column")
  expect_equal(eco_filter()$table, "a")   # the old arguments still work
})
