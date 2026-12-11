# Solve the prioritization with the data and settings built so far.
#
# opt: parse_args()'s result
# data: load_data()'s result
# settings: build_settings()'s result
#
# Only two_stage is solved (see solve_two_stage()): parse_args() stops on
# --formulation=single, which is not implemented.
#
# Returns the wheretowork Result object.
solve_wtw <- function(opt, data, settings) {
  solve_two_stage(opt, data, settings)
}

# Solve as WTW does: wheretowork::min_set_result(), or
# wheretowork::min_shortfall_result() with --budget (weight_importance and
# min_budget_proportion left at their defaults, which golem-config.yml
# matches). Each runs a solve without clustering, then, with --boundary_gap
# above 0, a clustering solve. Gurobi is used, with --threads; --gurobi_2
# goes to the clustering solve. Unset time limits are no limit; gap_2 is 0
# without clustering (unused). With --cache_dir, the first solve is cached
# there (cachem::cache_disk()), otherwise in memory for this run only.
#
# Gurobi's log goes to the console unless --quiet. With --logfile, it is
# also written to gurobi.log in a temporary folder (through a gurobi.env
# there, the solve's working directory: wheretowork passes no Gurobi
# parameters to the first solve, and gurobi.env can't take a path with
# spaces), which is appended to --logfile after the solve, even if it fails
# (see end_gurobi_log()).
#
# opt: parse_args()'s result
# data: load_data()'s result
# settings: build_settings()'s result
#
# Returns the wheretowork Result object.
solve_two_stage <- function(opt, data, settings) {
  if (!is.null(opt$logfile)) {
    grb_dir <- tempfile("gurobi_")
    dir.create(grb_dir)
    writeLines("LogFile gurobi.log", file.path(grb_dir, "gurobi.env"))
    old_wd <- setwd(grb_dir)
    on.exit(end_gurobi_log(opt$logfile, grb_dir, old_wd), add = TRUE)
  }

  cache <- if (is.null(opt$cache_dir)) {
    cachem::cache_mem()
  } else {
    cachem::cache_disk(opt$cache_dir)
  }
  args <- list(
    area_data = data$area, boundary_data = data$boundary,
    theme_data = data$theme, weight_data = data$weight,
    include_data = data$include, exclude_data = data$exclude,
    theme_settings = settings$theme, weight_settings = settings$weight,
    include_settings = settings$include,
    exclude_settings = settings$exclude,
    parameters = settings$parameters, overlap = opt$override_includes,
    gap_1 = opt$gap_1, gap_2 = opt$gap_2 %||% 0,
    boundary_gap = opt$boundary_gap, cache = cache,
    time_limit_1 = opt$time_limit_1 %||% .Machine$integer.max,
    time_limit_2 = opt$time_limit_2 %||% .Machine$integer.max,
    verbose = !opt$quiet, try_gurobi = TRUE, threads = opt$threads,
    gurobi_control_2 = opt$gurobi_2
  )
  if (is.null(opt$budget)) {
    do.call(wheretowork::min_set_result, args)
  } else {
    do.call(
      wheretowork::min_shortfall_result,
      c(list(area_budget_proportion = opt$budget), args)
    )
  }
}

# End the Gurobi log of a solve: go back to the working directory, append
# the folder's gurobi.log (if Gurobi wrote one) to the log file, and delete
# the folder.
#
# logfile: --logfile's path
# dir: the temporary folder holding gurobi.env and gurobi.log
# old_wd: the working directory before the solve
#
# Returns NULL invisibly.
end_gurobi_log <- function(logfile, dir, old_wd) {
  setwd(old_wd)
  grb_log <- file.path(dir, "gurobi.log")
  if (file.exists(grb_log)) file.append(logfile, grb_log)
  unlink(dir, recursive = TRUE)
  invisible(NULL)
}
