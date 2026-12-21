# Collections (#15): offline. The two eco_meta tables are stubbed.

stub_collections <- function(env = parent.frame()) {
  local_mocked_bindings(
    .eco_collections_table = function(name) switch(name,
      collections = data.frame(collection = c("camera_trap", "spatial_capture", "neon"),
                               label = c("Camera traps", "SCR", "NEON"), kind = c("protocol", "design", "source"),
                               definition = c("cams", "traps", "neon"), rule = "x", coverage = "all-tables",
                               basis = "rule", n_tables = c(9L, 9L, 9L), stringsAsFactors = FALSE),
      collection_members = data.frame(table = c("b", "a", "b"), collection = c("camera_trap", "camera_trap", "spatial_capture"),
                                      basis = "rule:x", stringsAsFactors = FALSE)),
    .env = env)
}

test_that("eco_collections() counts released members, not the build-time number", {
  stub_collections()
  r <- eco_collections()
  expect_equal(r$n_tables, c(2L, 1L, 0L))
  expect_equal(eco_collections(kind = "design")$collection, "spatial_capture")
  expect_error(eco_collections(kind = "instrument"), "no collection of kind")
})

test_that("eco_collection() returns sorted names and suggests a near miss", {
  stub_collections()
  expect_message(x <- eco_collection("camera_trap"), "cams \\(2 tables\\)")
  expect_equal(x, c("a", "b"))
  expect_silent(eco_collection("neon", quiet = TRUE))
  expect_error(eco_collection("camera_traps"), "Did you mean .camera_trap.")
  expect_error(eco_collection(c("neon", "camera_trap")), "one collection name")
})

test_that("eco_collection_members() and eco_filter(collection =) agree", {
  stub_collections()
  expect_equal(eco_collection_members(tables = "b")$collection, c("camera_trap", "spatial_capture"))
  local_mocked_bindings(
    eco_metadata = function() data.frame(table = c("a", "b", "c"), n_units = 50, n_taxa = 1, stringsAsFactors = FALSE),
    eco_tags = function() data.frame(table = c("a", "b", "c"), model_family = "x", stringsAsFactors = FALSE),
    eco_biblio = function() data.frame(table = c("a", "b", "c"), spdx = "CC0-1.0", stringsAsFactors = FALSE))
  expect_equal(eco_filter(collection = "camera_trap")$table, c("a", "b"))
  expect_equal(eco_filter(collection = c("spatial_capture", "neon"))$table, "b")   # any of them
  expect_error(eco_filter(collection = "nope"), "no collection named")
})
