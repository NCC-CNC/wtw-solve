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

# Read and check input data ---------------------------------------------------
inputs <- read_data_dir(opt$data_dir)
check_layer_names(opt, inputs$layers)
