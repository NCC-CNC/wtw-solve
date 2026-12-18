# the planning unit raster: 1 row of 5 unit squares, holding planning units
# 2, 1, NA, 4, 3 (numbered out of cell order)
outputs_raster <- function() {
  terra::rast(
    nrows = 1, ncols = 5, xmin = 0, xmax = 5, ymin = 0, ymax = 1,
    crs = "local", vals = c(2, 1, NA, 4, 3)
  )
}
# solve the 4 planning unit problem with clustering (selects units 1 and 2)
# and write its outputs
run_outputs <- function(planning_units = outputs_raster()) {
  opt <- solve_opt(
    boundary_gap = 0.1, gap_2 = 0, includes = "default",
    excludes = "default",
    out_dir = file.path(tempfile("out"), "run")
  )
  data <- solve_data()
  result <- solve_wtw(opt, data, build_settings(opt, solve_layers(), data))
  # national grid cell numbers, as in a real project: not cells of the raster
  data$pu_cells <- 1001:1004
  data$planning_units <- planning_units
  write_outputs(opt, data, result)
  list(opt = opt, result = result)
}
read_out <- function(run, file) {
  utils::read.csv(file.path(run$opt$out_dir, file))
}

test_that("write_outputs writes the solution and the Result", {
  skip_if_not_installed("gurobi")
  run <- run_outputs()
  expect_equal(run$result$values, c(1, 1, 0, 0))
  r <- terra::rast(file.path(run$opt$out_dir, "solution.tif"))
  expect_equal(names(r), "solution")
  expect_equal(terra::datatype(r), "INT1U")
  expect_equal(terra::values(r, mat = FALSE), c(1, 1, NA, 0, 0))
  expect_equal(
    readRDS(file.path(run$opt$out_dir, "solution.rds")), run$result$values
  )
  res <- readRDS(file.path(run$opt$out_dir, "result.rds"))
  expect_s3_class(res, "Result")
  expect_equal(res$area, run$result$area)
})

test_that("write_outputs: solution.shp for polygon planning units", {
  skip_if_not_installed("gurobi")
  pu <- sf::st_as_sf(terra::as.polygons(outputs_raster()))["geometry"]
  pu[["_index"]] <- c(3, 1, 4, 2)
  run <- run_outputs(planning_units = pu)
  # a second run in the folder replaces the file
  write_outputs(run$opt, c(
    solve_data(), list(planning_units = pu)
  ), run$result)
  expect_false("solution.tif" %in% list.files(run$opt$out_dir))
  x <- sf::read_sf(file.path(run$opt$out_dir, "solution.shp"))
  expect_equal(names(x), c("_index", "solution", "geometry"))
  expect_equal(x[["_index"]], c(3, 1, 4, 2))
  expect_equal(x$solution, c(1, 1, 0, 0))
  expect_equal(sf::st_bbox(x)[["xmax"]], 5)
})

test_that("write_outputs writes the coverage files", {
  skip_if_not_installed("gurobi")
  run <- run_outputs()
  themes <- read_out(run, "theme_coverage.csv")
  expect_equal(
    names(themes),
    c(
      "id", "status", "goal", "current", "total", "held", "coverage", "met",
      "attained"
    )
  )
  expect_equal(themes$id, c("T_A", "T_B", "T_C"))
  expect_equal(themes$total, c(4, 6, 5))
  expect_equal(themes$held, c(2, 3, 5))
  expect_equal(themes$coverage, c(0.5, 0.5, 1))
  expect_equal(themes$met, c(TRUE, TRUE, TRUE))
  expect_equal(themes$attained, c(1, 1, 1))
  # header only without layers of a type
  weights <- read_out(run, "weight_coverage.csv")
  expect_equal(names(weights), c("id", "factor", "held", "coverage"))
  expect_equal(nrow(weights), 0)
  excludes <- read_out(run, "exclude_coverage.csv")
  expect_equal(names(excludes), c("id", "coverage"))
  expect_equal(nrow(excludes), 0)
  includes <- read_out(run, "include_coverage.csv")
  expect_equal(includes, data.frame(id = "I_1", coverage = 1))
})

test_that("write_outputs writes result.csv", {
  skip_if_not_installed("gurobi")
  run <- run_outputs()
  x <- read_out(run, "result.csv")
  expect_equal(
    names(x),
    c(
      "themes", "goals", "goal_overrides", "boundary_gap", "weights",
      "includes", "excludes", "override_includes", "budget", "solver",
      "threads", "gurobi_2", "gap_1", "gap_2", "time_limit_1",
      "time_limit_2", "n_pu", "n_themes", "selected", "area_km2",
      "perimeter_km", "goals_met", "mean_goal_attained"
    )
  )
  expect_equal(nrow(x), 1)
  expect_equal(x$themes, "default")
  expect_equal(x$goal_overrides, "none")
  expect_equal(x$boundary_gap, 0.1)
  expect_equal(x$includes, "default")
  expect_true(is.na(x$budget))
  expect_equal(x$solver, "gurobi")
  expect_equal(x$n_pu, 4)
  expect_equal(x$n_themes, 3)
  expect_equal(x$selected, 2)
  expect_equal(x$area_km2, 2 / 1e6)
  expect_equal(x$perimeter_km, run$result$perimeter / 1e3)
  expect_equal(x$goals_met, 3)
  expect_equal(x$mean_goal_attained, 1)
})

test_that("theme_coverage: met and attained against the goal", {
  data <- list(theme = solve_matrix(c(1, 1, 0, 0, 0, 0, 2, 2), c("A", "B")))
  result <- list(
    values = c(1, 0, 0, 0),
    theme_settings = data.frame(
      id = c("A", "B"), status = TRUE, goal = c(0.5, 0.25), current = 0,
      total = c(2, 4)
    ),
    theme_coverage = c(B = 0, A = 0.5)
  )
  x <- theme_coverage(data, result)
  expect_equal(x$held, c(1, 0))
  expect_equal(x$coverage, c(0.5, 0))
  expect_equal(x$met, c(TRUE, FALSE))
  expect_equal(x$attained, c(1, 0))

  # a theme switched off: coverage only, and not counted in result.csv
  result$theme_settings$status <- c(TRUE, FALSE)
  x <- theme_coverage(data, result)
  expect_equal(x$status, c(TRUE, FALSE))
  expect_equal(x$coverage, c(0.5, 0))
  expect_equal(x$goal, c(0.5, NA))
  expect_equal(x$met, c(TRUE, NA))
  expect_equal(x$attained, c(1, NA))
  result$area <- 1
  result$perimeter <- 4
  x <- summarise_result(solve_opt(themes = "A"), result, x)
  expect_equal(x$themes, "A")
  expect_equal(x$n_themes, 1)
  expect_equal(x$goals_met, 1)
  expect_equal(x$mean_goal_attained, 1)
})

test_that("weight_coverage: factor, held and coverage", {
  data <- list(weight = solve_matrix(c(1, 2, 3, 4), "W"))
  result <- list(
    values = c(0, 1, 1, 0),
    weight_settings = data.frame(id = "W", factor = -50),
    weight_coverage = c(W = 0.5)
  )
  expect_equal(
    weight_coverage(data, result),
    data.frame(id = "W", factor = -50, held = 5, coverage = 0.5)
  )
})

test_that("setting_value", {
  expect_true(is.na(setting_value(NULL)))
  expect_equal(setting_value(0.1), 0.1)
  expect_equal(setting_value(character(0)), "none")
  expect_equal(setting_value(c("a", "b")), "a,b")
  expect_equal(setting_value(c(A = 50)), "A=50")
  expect_equal(setting_value(list(Method = 2)), "Method=2")
})
