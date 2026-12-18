# Write the run's outputs to --out_dir (created if missing; files already
# there are replaced):
#
# - solution.tif: the planning unit raster's grid, 1 for selected planning
#   units, 0 for the others, NA outside the planning units (one layer,
#   solution, INT1U). Each planning unit cell takes the solution value of the
#   planning unit its value names.
# - solution.shp (and its .dbf, .prj and .shx), instead of solution.tif, for a
#   standard project with a shapefile: the planning units' polygons, with the
#   columns _index (as in the attribute file) and solution (1 selected, 0 not)
# - solution.rds: result$values
# - result.rds: the wheretowork Result (area and perimeter in m2 and m)
# - theme_coverage.csv, weight_coverage.csv, include_coverage.csv,
#   exclude_coverage.csv: see the *_coverage() functions (header only when
#   no layers of that type are in use)
# - result.csv: see summarise_result()
#
# (gurobi.log, Gurobi's log, is written there by solve_wtw().)
#
# opt: parse_args()'s result
# data: load_data()'s result
# result: solve_wtw()'s result
#
# Returns NULL invisibly.
write_outputs <- function(opt, data, result) {
  dir.create(opt$out_dir, recursive = TRUE, showWarnings = FALSE)

  pu <- data$planning_units
  if (inherits(pu, "sf")) {
    pu$solution <- as.integer(result$values)
    sf::write_sf(pu, file.path(opt$out_dir, "solution.shp"))
  } else {
    sol <- terra::rast(pu, nlyrs = 1, names = "solution")
    cells <- terra::cells(pu)
    sol[cells] <- result$values[terra::values(pu, mat = FALSE)[cells]]
    terra::writeRaster(
      sol, file.path(opt$out_dir, "solution.tif"),
      datatype = "INT1U", overwrite = TRUE
    )
  }
  saveRDS(result$values, file.path(opt$out_dir, "solution.rds"))
  saveRDS(result, file.path(opt$out_dir, "result.rds"))

  themes <- theme_coverage(data, result)
  write_csv(themes, opt$out_dir, "theme_coverage.csv")
  write_csv(weight_coverage(data, result), opt$out_dir, "weight_coverage.csv")
  write_csv(
    lock_coverage(result$include_settings, result$include_coverage),
    opt$out_dir, "include_coverage.csv"
  )
  write_csv(
    lock_coverage(result$exclude_settings, result$exclude_coverage),
    opt$out_dir, "exclude_coverage.csv"
  )
  write_csv(summarise_result(opt, result, themes), opt$out_dir, "result.csv")
  invisible(NULL)
}

# Theme coverage of the solution, one row per theme layer.
#
# data: load_data()'s result
# result: solve_wtw()'s result
#
# Returns a data frame: id, status (FALSE when switched off), goal,
# current and total (from the Result's theme settings), held (the amount in the
# selected planning units), coverage (held / total, as wheretowork calculates
# it), met (coverage >= goal) and attained (coverage / goal, capped at 1).
# goal, met and attained are NA for theme layers switched off.
theme_coverage <- function(data, result) {
  s <- result$theme_settings
  out <- data.frame(
    id = s$id, status = s$status, goal = ifelse(s$status, s$goal, NA_real_),
    current = s$current, total = s$total,
    held = as.numeric(data$theme %*% result$values),
    coverage = unname(result$theme_coverage[s$id])
  )
  out$met <- out$coverage >= out$goal
  out$attained <- pmin(out$coverage / out$goal, 1)
  out
}

# Weight coverage of the solution, one row per weight layer in use.
#
# data: load_data()'s result
# result: solve_wtw()'s result
#
# Returns a data frame: id, factor, held (the amount in the selected
# planning units) and coverage (held / the layer's total, as wheretowork
# calculates it).
weight_coverage <- function(data, result) {
  s <- result$weight_settings
  data.frame(
    id = s$id, factor = s$factor,
    held = as.numeric(data$weight %*% result$values),
    coverage = unname(result$weight_coverage[s$id])
  )
}

# Include or exclude coverage of the solution, one row per layer in use.
#
# settings: the Result's include or exclude settings
# coverage: the Result's include or exclude coverage
#
# Returns a data frame: id and coverage (as wheretowork calculates it).
lock_coverage <- function(settings, coverage) {
  data.frame(id = settings$id, coverage = unname(coverage[settings$id]))
}

# The run in one row: its settings, then the solution's size and goals.
#
# opt: parse_args()'s result
# result: solve_wtw()'s result
# themes: theme_coverage()'s result
#
# Returns a one-row data frame. Settings: themes, goals, goal_overrides,
# boundary_gap, weights, includes, excludes, override_includes, budget,
# solver, threads, gurobi_2, gap_1, gap_2, time_limit_1, time_limit_2 (as
# format_value() gives them; NA when unset). Then n_pu, n_themes (switched
# on), selected (planning units), area_km2, perimeter_km, goals_met and
# mean_goal_attained (the mean of themes$attained), the last two of the themes
# switched on.
summarise_result <- function(opt, result, themes) {
  weights <- stats::setNames(opt$factors, opt$weights)
  settings <- list(
    themes = opt$themes, goals = opt$goals,
    goal_overrides = opt$goal_overrides,
    boundary_gap = opt$boundary_gap, weights = weights,
    includes = opt$includes, excludes = opt$excludes,
    override_includes = opt$override_includes, budget = opt$budget,
    solver = opt$solver, threads = opt$threads, gurobi_2 = opt$gurobi_2,
    gap_1 = opt$gap_1, gap_2 = opt$gap_2, time_limit_1 = opt$time_limit_1,
    time_limit_2 = opt$time_limit_2
  )
  settings <- lapply(settings, setting_value)
  data.frame(c(settings, list(
    n_pu = length(result$values), n_themes = sum(themes$status),
    selected = sum(result$values), area_km2 = result$area / 1e6,
    perimeter_km = result$perimeter / 1e3,
    goals_met = sum(themes$met, na.rm = TRUE),
    mean_goal_attained = mean(themes$attained, na.rm = TRUE)
  )))
}

# A setting as one value for result.csv: NA when unset (NULL), a single
# unnamed value as it is, otherwise format_value()'s text.
#
# x: the setting's value
#
# Returns a single value, or NA.
setting_value <- function(x) {
  if (is.null(x)) {
    return(NA)
  }
  if (is.atomic(x) && length(x) == 1 && is.null(names(x))) {
    return(x)
  }
  format_value(x)
}

# Write a data frame to a CSV file in a folder, without row names.
#
# x: the data frame
# dir: the folder
# file: the file name
#
# Returns NULL invisibly.
write_csv <- function(x, dir, file) {
  utils::write.csv(x, file.path(dir, file), row.names = FALSE)
  invisible(NULL)
}
