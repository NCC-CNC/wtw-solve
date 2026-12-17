# Solve a WTW min set prioritization straight from a project written by
# wtw-data-prep2 (setup.toml output_format = "sparse" or "standard"), using
# wheretowork's solver code (sparse-matrix-data branch).
#
#   Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]
#   Rscript wtw_solve.R --config=FILE[,FILE...] [options]
#                   (see examples/config.yaml; several files: a batch)
#   Rscript wtw_solve.R --help      lists the arguments (see R/args.R)
# -----------------------------------------------------------------------------

# Test for Gurobi -------------------------------------------------------------
# required: the gurobi R package ships with Gurobi, not CRAN
invisible(tryCatch(
  loadNamespace("gurobi"),
  error = function(e) {
    stop(
      "the gurobi R package could not be loaded; install it from the ",
      "Gurobi installation (<GUROBI_HOME>/R): ", conditionMessage(e),
      call. = FALSE
    )
  }
))

# Source functions ------------------------------------------------------------
script_file <- sub(
  "^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE)
)
script_dir <- dirname(normalizePath(script_file))
for (f in list.files(file.path(script_dir, "R"), "\\.R$", full.names = TRUE)) {
  source(f)
}

# Runs ------------------------------------------------------------------------
# one run per --config file (or one from the command line alone), in order,
# as if the script were called once per file. A failed run is logged and the
# next one runs. --logfile on the command line is started here, once, and
# every run appends to it; a logfile set only in a config file is started by
# its run, as in a run on its own.
args <- commandArgs(TRUE)
configs <- config_files(args)
logfile <- script_logfile(args)
start_log(list(logfile = logfile))
failed <- character(0)
for (i in seq_along(configs)) {
  config <- configs[[i]]
  label <- if (is.null(config)) "command line" else config

  # Parse script arguments (a failure is printed, and logged to --logfile)
  opt <- tryCatch(parse_args(args, config), error = identity)
  if (inherits(opt, "error")) {
    log_msg(
      list(quiet = FALSE, logfile = logfile),
      label, " failed: ", conditionMessage(opt)
    )
    failed <- c(failed, label)
    next
  }

  # Start the run's log, when set in its config file
  if (is.null(logfile)) start_log(opt)
  if (length(configs) > 1) {
    log_msg(opt, "run ", i, " of ", length(configs), ": ", label)
  }

  # Run
  err <- tryCatch(run_wtw(opt), error = conditionMessage)
  if (!is.null(err)) {
    line <- log_msg(opt, "failed: ", err)
    if (opt$quiet) message(line)
    failed <- c(failed, label)
  }
}
if (length(failed)) {
  stop(
    length(failed), " of ", length(configs), " runs failed: ",
    paste(failed, collapse = ", "),
    call. = FALSE
  )
}
