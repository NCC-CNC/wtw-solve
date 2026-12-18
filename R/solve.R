# Solve the prioritization with the data and settings built so far, as WTW
# does: wheretowork::min_set_result(), or
# wheretowork::min_shortfall_result() with --budget (weight_importance and
# min_budget_proportion left at their defaults, which golem-config.yml
# matches). Each runs a solve without clustering, then, with --boundary_gap
# above 0, a clustering solve. --solver picks Gurobi (with --threads;
# --gurobi_2 goes to the clustering solve) or CBC (wheretowork's
# try_gurobi = FALSE). Unset time limits are no limit; gap_2 is 0 without
# clustering (unused). With --cache_dir, the first solve is cached there
# (cachem::cache_disk()), otherwise in memory for this run only.
#
# The solver's log goes to the console unless --quiet. Gurobi's is also
# written to gurobi.log in a temporary folder (through a gurobi.env there,
# the solve's working directory: wheretowork passes no Gurobi parameters to
# the first solve, and gurobi.env can't take a path with spaces), which is
# copied to --out_dir after the solve, even if it fails (see
# end_gurobi_log()). CBC's goes to the console only.
#
# opt: parse_args()'s result
# data: load_data()'s result
# settings: build_settings()'s result
#
# Returns the wheretowork Result object.
solve_wtw <- function(opt, data, settings) {
  gurobi <- opt$solver == "gurobi"
  if (gurobi) {
    grb_dir <- tempfile("gurobi_")
    dir.create(grb_dir)
    writeLines("LogFile gurobi.log", file.path(grb_dir, "gurobi.env"))
    old_wd <- setwd(grb_dir)
    on.exit(end_gurobi_log(opt$out_dir, grb_dir, old_wd), add = TRUE)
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
    verbose = !opt$quiet, try_gurobi = gurobi,
    threads = opt$threads %||% 1L, gurobi_control_2 = opt$gurobi_2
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

# End the Gurobi log of a solve: go back to the working directory, copy the
# folder's gurobi.log (if Gurobi wrote one) to out_dir (created if missing;
# an existing gurobi.log there is replaced), and delete the folder.
#
# out_dir: --out_dir's path
# dir: the temporary folder holding gurobi.env and gurobi.log
# old_wd: the working directory before the solve
#
# Returns NULL invisibly.
end_gurobi_log <- function(out_dir, dir, old_wd) {
  setwd(old_wd)
  grb_log <- file.path(dir, "gurobi.log")
  if (file.exists(grb_log)) {
    dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
    file.copy(grb_log, file.path(out_dir, "gurobi.log"), overwrite = TRUE)
  }
  unlink(dir, recursive = TRUE)
  invisible(NULL)
}

# Stop with an error if the gurobi R package can't be loaded (it ships with
# Gurobi, not CRAN).
#
# Returns NULL invisibly.
check_gurobi <- function() {
  tryCatch(
    loadNamespace("gurobi"),
    error = function(e) {
      stop(
        "the gurobi R package could not be loaded; install it from the ",
        "Gurobi installation (<GUROBI_HOME>/R): ", conditionMessage(e),
        call. = FALSE
      )
    }
  )
  invisible(NULL)
}
