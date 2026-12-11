skip_if_not_installed("gurobi")

# a 4 planning unit problem in a row (unit squares), as load_data() and
# build_settings() give it: 3 theme layers, 1 include (planning unit 1), no
# weights or excludes. The include meets T_A and T_C; T_B needs planning
# unit 2 or 3.
solve_matrix <- function(x, names) {
  if (!length(names)) {
    return(Matrix::sparseMatrix(
      i = integer(0), j = integer(0), x = numeric(0), dims = c(0, 4)
    ))
  }
  m <- Matrix::Matrix(
    matrix(x, nrow = length(names), byrow = TRUE),
    sparse = TRUE
  )
  m <- methods::as(m, "generalMatrix")
  rownames(m) <- names
  m
}
solve_data <- function() {
  boundary <- Matrix::sparseMatrix(
    i = c(1, 1, 2, 2, 3, 3, 4), j = c(1, 2, 2, 3, 3, 4, 4),
    x = c(4, 1, 4, 1, 4, 1, 4), symmetric = TRUE
  )
  list(
    theme = solve_matrix(
      c(1, 1, 0, 2, 0, 3, 3, 0, 5, 0, 0, 0), c("T_A", "T_B", "T_C")
    ),
    weight = solve_matrix(numeric(0), character(0)),
    include = solve_matrix(c(1, 0, 0, 0), "I_1"),
    exclude = solve_matrix(numeric(0), character(0)),
    boundary = boundary, pu_cells = 1:4, area = rep(1, 4)
  )
}
solve_layers <- function() {
  data.frame(
    name = c("T_A", "T_B", "T_C", "I_1"),
    type = c("theme", "theme", "theme", "include"),
    theme = c("Th 1", "Th 1", "Th 2", NA),
    goal = c(0.2, 0.5, 1, NA)
  )
}
# parse_args()'s two_stage result, with only what the solve uses (defaults
# changed by `...`)
solve_opt <- function(...) {
  utils::modifyList(
    list(
      formulation = "two_stage", goals = "default",
      goal_overrides = numeric(0), boundary_gap = 0,
      weights = character(0), factors = numeric(0),
      override_includes = FALSE, threads = 1L, gurobi_2 = list(),
      gap_1 = 0, quiet = TRUE
    ),
    list(...)
  )
}
run_solve <- function(opt) {
  data <- solve_data()
  solve_wtw(opt, data, build_settings(opt, solve_layers(), data))
}

test_that("min set solve", {
  r <- run_solve(solve_opt())
  expect_s3_class(r, "Result")
  expect_equal(r$values[1], 1)
  expect_equal(sum(r$values), 2)
  expect_equal(r$values[4], 0)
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
