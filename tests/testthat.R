# Run the tests, from the repo root (so renv activates):
#   Rscript tests/testthat.R
library(testthat)

script_file <- sub(
  "^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)
)
tests_dir <- if (length(script_file)) {
  dirname(normalizePath(script_file))
} else {
  "tests"
}

test_dir(file.path(tests_dir, "testthat"), stop_on_failure = TRUE)
