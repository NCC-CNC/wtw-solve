skip_if_not_installed("gurobi")

test_that("min set solve", {
  r <- run_solve(solve_opt())
  expect_s3_class(r, "Result")
  expect_equal(r$values[1], 1)
  expect_equal(sum(r$values), 2)
  expect_equal(r$values[4], 0)
})

test_that("themes: those switched off have no goal", {
  # T_B is the only theme needing more than the include
  for (budget in list(NULL, 0.5)) {
    r <- run_solve(solve_opt(themes = c("T_A", "T_C"), budget = budget))
    expect_equal(r$theme_settings$status, c(TRUE, FALSE, TRUE))
    expect_equal(r$values[1], 1)
    if (is.null(budget)) expect_equal(sum(r$values), 1)
  }
})

test_that("clustering solve", {
  r <- run_solve(solve_opt(boundary_gap = 0.1, gap_2 = 0))
  expect_equal(r$values[1], 1)
  expect_equal(sum(r$values), 2)
  # clustering picks the unit next to the include
  expect_equal(r$values[2], 1)
})

test_that("budget: min shortfall solve", {
  r <- run_solve(solve_opt(budget = 0.5))
  expect_s3_class(r, "Result")
  expect_lte(sum(r$values), 2)
  expect_equal(r$values[1], 1)
})

test_that("cache_dir: the first solve is cached there", {
  cache_dir <- tempfile("cache")
  run_solve(solve_opt(cache_dir = cache_dir))
  expect_gt(length(cachem::cache_disk(cache_dir)$keys()), 0)
})

test_that("logfile: Gurobi's log is appended after the solve", {
  dir <- tempfile("log dir")
  dir.create(dir)
  logfile <- file.path(dir, "run log.txt")
  cat("before\n", file = logfile)
  wd <- getwd()
  tmp <- list.files(tempdir(), "^gurobi_")
  run_solve(solve_opt(logfile = logfile))
  x <- readLines(logfile)
  expect_equal(x[1], "before")
  expect_true(any(grepl("Gurobi .* logging started", x)))
  expect_true(any(grepl("Optimal solution found", x)))
  # back in the working directory, and the temporary folder is gone
  expect_equal(getwd(), wd)
  expect_equal(list.files(tempdir(), "^gurobi_"), tmp)
})

test_that("logfile: the working directory is restored when the solve fails", {
  logfile <- tempfile("log", fileext = ".txt")
  cat("before\n", file = logfile)
  wd <- getwd()
  opt <- solve_opt(logfile = logfile)
  data <- solve_data()
  settings <- build_settings(opt, solve_layers(), data)
  data$area <- data$area[-1]
  expect_error(solve_wtw(opt, data, settings))
  expect_equal(getwd(), wd)
  expect_equal(readLines(logfile)[1], "before")
})
