# Solve a WTW min set prioritization straight from the sparse inputs written by
# wtw-data-prep2 (setup.toml output_format = "sparse"), using wheretowork's
# solver code (sparse-matrix-data branch).
#
#   Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]
#   Rscript wtw_solve.R --config=FILE [options]   (see examples/config.yaml)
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

# Parse script arguments ------------------------------------------------------
opt <- parse_args(commandArgs(TRUE))

# Start the log ---------------------------------------------------------------
start_log(opt)
log_msg(
  opt, "start: host ", Sys.info()[["nodename"]], " | pid ", Sys.getpid()
)
log_settings(opt)

# Read and check input data ---------------------------------------------------
t0 <- Sys.time()
inputs <- read_data_dir(opt$data_dir)
check_layer_names(opt, inputs$layers)
log_msg(
  opt, "data_dir checked: ", length(unique(inputs$layers$file)),
  " sparse matrix files, ", nrow(inputs$layers), " layers | ",
  round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
)

# Load data -------------------------------------------------------------------
t0 <- Sys.time()
data <- load_data(opt, inputs$layers)
log_msg(
  opt, "data loaded: ", nrow(data$theme), " themes, ", nrow(data$weight),
  " weights, ", nrow(data$include), " includes, ", nrow(data$exclude),
  " excludes, ", length(data$pu_cells), " planning units | ",
  round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
)

# Build settings --------------------------------------------------------------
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

# Solve -----------------------------------------------------------------------
log_msg(opt, "solve started")
t0 <- Sys.time()
result <- solve_wtw(opt, data, settings)
log_msg(
  opt, "solved: ", sum(result$values), " of ", length(result$values),
  " planning units selected | ",
  round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
)

# Outputs ---------------------------------------------------------------------
t0 <- Sys.time()
write_outputs(opt, data, result)
log_msg(
  opt, "outputs written: ", opt$out_dir, " | ",
  round(as.numeric(Sys.time() - t0, units = "secs"), 1), " s"
)
