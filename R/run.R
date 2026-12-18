# One run of the script: check the gurobi R package loads (--solver=gurobi
# only), read and check the input data, load it, build the settings, solve
# and write the outputs, logging each step. The log is started by the caller
# (start_log()).
#
# opt: parse_args()'s result
#
# Returns NULL invisibly.
run_wtw <- function(opt) {
  log_msg(
    opt, "start: host ", Sys.info()[["nodename"]], " | pid ", Sys.getpid()
  )
  log_settings(opt)
  if (opt$solver == "gurobi") check_gurobi()

  # Read and check input data
  t0 <- Sys.time()
  inputs <- read_data_dir(opt$data_dir)
  check_layer_names(opt, inputs$layers)
  log_msg(
    opt, "data_dir checked: ", inputs$format, " project, ",
    nrow(inputs$layers), " layers | ",
    round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
  )

  # Load data
  t0 <- Sys.time()
  data <- load_data(opt, inputs)
  log_msg(
    opt, "data loaded: ", nrow(data$theme), " themes, ", nrow(data$weight),
    " weights, ", nrow(data$include), " includes, ", nrow(data$exclude),
    " excludes, ", length(data$pu_cells), " planning units | ",
    round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
  )

  # Build settings
  t0 <- Sys.time()
  settings <- build_settings(opt, inputs$layers, data)
  log_msg(
    opt, "settings built: ", describe_settings(settings), " | ",
    round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
  )
  if (length(opt$goal_overrides)) {
    log_msg(
      opt, "goal overrides: ",
      describe_overrides(inputs$layers, settings, opt$goal_overrides)
    )
  }

  # Solve
  log_msg(opt, "solve started")
  t0 <- Sys.time()
  result <- solve_wtw(opt, data, settings)
  log_msg(
    opt, "solved: ", sum(result$values), " of ", length(result$values),
    " planning units selected | ",
    round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
  )

  # Outputs
  t0 <- Sys.time()
  write_outputs(opt, data, result)
  log_msg(
    opt, "outputs written: ", opt$out_dir, " | ",
    round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
  )
  invisible(NULL)
}
