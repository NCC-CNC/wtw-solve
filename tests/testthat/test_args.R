# folders for the path arguments
root <- tempfile("args")
dir.create(file.path(root, "data"), recursive = TRUE)
root <- normalizePath(root, "/")
data_dir <- file.path(root, "data")
out_dir <- file.path(root, "out")

# parse_args() with the required arguments plus `...`
args <- function(...) {
  parse_args(c(
    paste0("--data_dir=", data_dir), paste0("--out_dir=", out_dir), ...
  ))
}

test_that("defaults", {
  cfg <- suppressWarnings(yaml::read_yaml(
    system.file("golem-config.yml", package = "wheretowork")
  ))$default
  x <- args()
  expect_equal(x$data_dir, data_dir)
  expect_equal(x$out_dir, out_dir)
  expect_equal(x$formulation, "two_stage")
  expect_equal(x$goal, 0.2)
  expect_equal(x$boundary_gap, 0)
  expect_equal(x$penalty, 0.25)
  expect_equal(x$weights, character(0))
  expect_equal(x$factors, numeric(0))
  expect_identical(x$threads, 1L)
  expect_equal(x$gurobi_2, list())
  expect_equal(x$gap_1, cfg$solver_gap_1)
  expect_equal(x$gap_2, cfg$solver_gap_2)
  for (name in c("budget", "time_limit_1", "time_limit_2", "cache_dir",
                 "start")) {
    expect_null(x[[name]], label = name)
  }
})

test_that("values are converted", {
  x <- args(
    "--goal=default", "--threads=4", "--time_limit_1=60",
    "--gap_1=0", "--gurobi_2=Method=2,NoRelHeurTime=3600"
  )
  expect_identical(x$goal, "default")
  expect_identical(x$threads, 4L)
  expect_identical(x$time_limit_1, 60L)
  expect_equal(x$gap_1, 0)
  expect_equal(x$gurobi_2, list(Method = 2, NoRelHeurTime = 3600))
  expect_equal(args("--goal=0.3")$goal, 0.3)
})

test_that("weights and factors", {
  x <- args("--weights=a,b")
  expect_equal(x$weights, c("a", "b"))
  expect_equal(x$factors, c(100, 100))
  expect_equal(args("--weights=a,b", "--factors=-50")$factors, c(-50, -50))
  expect_equal(args("--weights=a,b", "--factors=20,-30")$factors, c(20, -30))
  expect_error(args("--factors=50"), "needs --weights")
  expect_error(args("--weights=a,b", "--factors=1,2,3"), "one per weight")
  expect_error(args("--weights=a", "--factors=0"), "not 0")
  expect_error(args("--weights=a", "--factors=101"), "-100 to 100")
  expect_error(args("--weights=a", "--factors=x"), "-100 to 100")
})

test_that("non-numbers are refused", {
  # relies on optparse returning NA for a type = "double" value that isn't
  # a number
  for (name in c(
    "boundary_gap", "penalty", "budget", "threads", "gap_1", "gap_2",
    "time_limit_1", "time_limit_2"
  )) {
    # optparse also warns "double expected"
    expect_error(suppressWarnings(args(paste0("--", name, "=x"))),
                 "must be a number",
                 label = name)
  }
  expect_error(args("--goal=x"), "--goal must be")
})

test_that("ranges", {
  expect_error(args("--goal=0"), "--goal must be")
  expect_error(args("--goal=1.1"), "--goal must be")
  expect_equal(args("--goal=1")$goal, 1)
  for (name in c("boundary_gap", "penalty", "gap_1", "gap_2")) {
    expect_error(args(paste0("--", name, "=-0.1")), "at least 0",
                 label = name)
  }
  for (name in c("threads", "time_limit_1", "time_limit_2")) {
    expect_error(args(paste0("--", name, "=0")), "whole number",
                 label = name)
    expect_error(args(paste0("--", name, "=1.5")), "whole number",
                 label = name)
  }
  expect_error(args("--budget=0"), "--budget must be")
  expect_error(args("--budget=1.1"), "--budget must be")
  expect_equal(args("--budget=1")$budget, 1)
  expect_error(args("--formulation=x"), "two_stage or single")
  expect_error(args("--gurobi_2=Method"), "bad --gurobi_2 entry")
  expect_error(args("--gurobi_2=Method=x"), "bad --gurobi_2 entry")
})

test_that("single formulation", {
  expect_equal(args("--formulation=single")$formulation, "single")
  expect_error(args("--formulation=single", "--weights=a"), "no --weights")
  expect_error(args("--formulation=single", "--gurobi_2=Method=2"),
               "needs two_stage")
  expect_error(args("--formulation=single", "--budget=0.5"), "two_stage")
})

test_that("required paths", {
  expect_error(parse_args(paste0("--out_dir=", out_dir)), "data_dir is required")
  expect_error(parse_args(paste0("--data_dir=", data_dir)), "out_dir is required")
  expect_error(
    parse_args(c(
      paste0("--data_dir=", file.path(root, "missing")),
      paste0("--out_dir=", out_dir)
    )),
    "data_dir not found"
  )
  expect_error(args(paste0("--start=", file.path(root, "missing.rds"))),
               "start not found")
  start <- file.path(root, "start.rds")
  saveRDS(1, start)
  expect_equal(args(paste0("--start=", start))$start, start)
})

test_that("outputs can't be inside data_dir", {
  # out_dir, or cache_dir (with out_dir outside), set to `path`
  inside <- function(name, path) {
    if (name == "out_dir") {
      parse_args(c(paste0("--data_dir=", data_dir), paste0("--out_dir=", path)))
    } else {
      args(paste0("--", name, "=", path))
    }
  }
  for (name in c("out_dir", "cache_dir")) {
    expect_error(inside(name, data_dir), "outside data_dir", label = name)
    expect_error(inside(name, paste0(data_dir, "/")), "outside data_dir",
                 label = name)
    expect_error(inside(name, file.path(data_dir, "run")), "outside data_dir",
                 label = name)
    expect_error(inside(name, file.path(data_dir, "..", "data", "run")),
                 "outside data_dir", label = name)
    # a sibling folder whose name starts with data_dir's is outside it
    expect_no_error(inside(name, paste0(data_dir, "_2")))
  }
  # relative paths
  old <- setwd(data_dir)
  on.exit(setwd(old))
  expect_error(inside("out_dir", "run"), "outside data_dir")
})
