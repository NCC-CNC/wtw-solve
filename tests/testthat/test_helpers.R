test_that("subset_values lists few values in full", {
  expect_equal(subset_values(c("a", "b", "a")), "a, b")
  expect_equal(subset_values(1:10), paste(1:10, collapse = ", "))
})

test_that("subset_values cuts many values short", {
  expect_equal(
    subset_values(1:12),
    paste0(paste(1:10, collapse = ", "), ", ... (12 in all)")
  )
})

test_that("format_value", {
  expect_equal(format_value(character(0)), "none")
  expect_equal(format_value(list()), "none")
  expect_equal(format_value(c("a", "b")), "a,b")
  expect_equal(format_value(c(A = 0.3, B = 0.5)), "A=0.3,B=0.5")
  expect_equal(format_value(TRUE), "TRUE")
})

test_that("parse_row_names", {
  x <- matrix(1:4, 2, dimnames = list(c("a", "b"), NULL))
  expect_equal(parse_row_names(x), c("a", "b"))
  expect_identical(parse_row_names(matrix(0, 0, 2)), character(0))
  expect_identical(parse_row_names(matrix(1:4, 2)), character(0))
})

test_that("absolute_path", {
  dir <- normalizePath(tempfile("abs"), "/", mustWork = FALSE)
  dir.create(dir)
  old_wd <- setwd(dir)
  on.exit(setwd(old_wd))
  # relative paths that don't exist yet are made absolute too
  expect_equal(absolute_path("new/run.log"), file.path(dir, "new/run.log"))
  expect_equal(absolute_path(file.path(dir, "x")), file.path(dir, "x"))
})
