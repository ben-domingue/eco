# The table list every metadata stage uses (sourced by 01, 02 and 03).
#
# A table is listed by its output/<t>__dataset.json, which is always tracked in
# git, not by its core CSV: cores over GitHub's 100 MB limit and period parts
# are gitignored (.gitignore), so on a fresh clone, or any machine that has not
# rebuilt them, the core is simply absent. Listing by core made stages 02 and 03
# drop those tables' rows (#66); stage 01 reads __dataset.json, not the core,
# for the same reason. Withdrawing a
# table is now an explicit act: delete its __dataset.json (with a
# releases/withdrawals.csv row), not a side effect of a missing file.
eco_tables <- function(out_dir) {
  tabs <- sort(sub("__dataset\\.json$", "", list.files(out_dir, "__dataset\\.json$")))
  cores <- c(sub("\\.csv$", "", grep("__", list.files(out_dir, "\\.csv$"), value = TRUE, invert = TRUE)),
             sub("\\.parts$", "", list.files(out_dir, "\\.parts$")))   # period parts (standard E4)
  orphan <- setdiff(cores, tabs)
  if (length(orphan)) stop("core table(s) without a __dataset.json: ", paste(orphan, collapse = ", "), call. = FALSE)
  tabs
}

# Read one of the tracked metadata CSVs (dictionary, tags, biblio) as character.
# read.csv, not fread: data.table's fread does not unescape a doubled quote
# inside a quoted field, so a `"` in a reference came back as `""` and was
# written out as `""""` (#25 for the writer, #262 for the stages). Nothing is
# treated as missing: an empty field is "", and "NA" stays the text it is.
read_chr_csv <- function(f) {
  data.table::as.data.table(utils::read.csv(f, colClasses = "character", check.names = FALSE,
                                            na.strings = character(), encoding = "UTF-8"))
}
