skip_if_not_installed("rcbc")

# parse_args()'s result for --solver=cbc (no threads)
cbc_opt <- function(...) {
  opt <- solve_opt(solver = "cbc", ...)
  opt$threads <- NULL
  opt
}

test_that("cbc: min set solve", {
  r <- run_solve(cbc_opt())
  expect_s3_class(r, "Result")
  expect_equal(r$values[1], 1)
  expect_equal(sum(r$values), 2)
  expect_equal(r$values[4], 0)
})

test_that("cbc: clustering solve", {
  r <- run_solve(cbc_opt(boundary_gap = 0.1, gap_2 = 0))
  expect_equal(r$values[1], 1)
  expect_equal(sum(r$values), 2)
  expect_equal(r$values[2], 1)
})

test_that("cbc: budget: min shortfall solve", {
  r <- run_solve(cbc_opt(budget = 0.5))
  expect_s3_class(r, "Result")
  expect_lte(sum(r$values), 2)
  expect_equal(r$values[1], 1)
})

test_that("cbc: no gurobi.log", {
  opt <- cbc_opt()
  tmp <- list.files(tempdir(), "^gurobi_")
  run_solve(opt)
  expect_false(file.exists(file.path(opt$out_dir, "gurobi.log")))
  expect_equal(list.files(tempdir(), "^gurobi_"), tmp)
})
