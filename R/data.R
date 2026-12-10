# Read and check the sparse inputs in a wtw-data-prep2 wtw/ directory
# (output_format = "sparse"; format described in constechr's
# docs/design/02_sparse-wtw-inputs.md). The matrices are not read here.
#
# data_dir: the wtw/ directory path
#
# Checks that the files the solve reads exist; that layers.csv has the
# columns it uses; that every sparse matrix file in its file column exists;
# that each sparse matrix file's rows are 1 to its number of layers (each
# once); that layer names are unique; that layer types are theme, weight,
# include or exclude; and that every theme layer's goal is a proportion in
# (0, 1].
#
# Returns list(layers): layers.csv as a data frame (blank cells NA).
read_data_dir <- function(data_dir) {
  required <- c(
    "layers.csv", "boundary.rds", "planning_units.tif", "pu_cells.rds"
  )
  missing <- required[!file.exists(file.path(data_dir, required))]
  if (length(missing)) {
    stop("missing from data_dir: ", paste(missing, collapse = ", "))
  }
  read <- function(file, columns) {
    x <- utils::read.csv(
      file.path(data_dir, file),
      na.strings = "", stringsAsFactors = FALSE
    )
    missing <- setdiff(columns, names(x))
    if (length(missing)) {
      stop(file, " is missing columns: ", paste(missing, collapse = ", "))
    }
    x
  }
  layers <- read(
    "layers.csv", c("file", "row", "name", "type", "theme", "goal")
  )
  # list the first few of many values
  some <- function(x) {
    x <- unique(x)
    paste0(
      paste(utils::head(x, 10), collapse = ", "),
      if (length(x) > 10) paste0(", ... (", length(x), " in all)")
    )
  }

  # sparse matrix files
  files <- unique(layers$file)
  missing <- files[!file.exists(file.path(data_dir, files))]
  if (length(missing)) {
    stop("sparse matrix files missing from data_dir: ", some(missing))
  }
  # row: the layer's matrix row, so 1 to n in a file of n layers
  wrong <- files[vapply(files, function(f) {
    r <- suppressWarnings(as.numeric(layers$row[layers$file == f]))
    !identical(sort(r), as.numeric(seq_along(r)))
  }, logical(1))]
  if (length(wrong)) {
    stop(
      "layers.csv's rows aren't 1 to the sparse matrix file's number of ",
      "layers, each once, for sparse matrix files: ", some(wrong)
    )
  }

  # layers
  dup <- layers$name[duplicated(layers$name)]
  if (length(dup)) stop("layers.csv has repeated names: ", some(dup))
  bad <- setdiff(layers$type, c("theme", "weight", "include", "exclude"))
  if (length(bad)) {
    stop(
      "layers.csv has types other than theme, weight, include, exclude: ",
      some(bad)
    )
  }
  themes <- layers$type == "theme"
  goal <- suppressWarnings(as.numeric(layers$goal[themes]))
  bad <- layers$name[themes][is.na(goal) | goal <= 0 | goal > 1]
  if (length(bad)) {
    stop(
      "layers.csv has theme layers whose goal isn't a proportion in ",
      "(0, 1]: ", some(bad)
    )
  }

  list(layers = layers)
}

# Check the layer and theme names given to --goal_overrides, --weights,
# --includes and --excludes against layers.csv, by type: goal_overrides
# names a theme layer (name column) or a theme (theme column); weights,
# includes and excludes name layers of type weight, include and exclude.
# Also refuses --override_includes when includes or excludes are default
# and the project has no layers of that type.
#
# opt: parse_args()'s result
# layers: read_data_dir()'s layers
#
# Stops listing every name not found; returns NULL invisibly otherwise.
check_layer_names <- function(opt, layers) {
  of_type <- function(type) layers$name[layers$type == type]
  themes <- layers$type == "theme"
  # names given ("default" is not a name) and the names allowed
  given <- function(x) if (!identical(x, "default")) x
  checks <- list(
    list(
      "goal_overrides", names(opt$goal_overrides),
      c(layers$name[themes], layers$theme[themes]),
      "not theme layers or themes"
    ),
    list("weights", opt$weights, of_type("weight"), "not weight layers"),
    list(
      "includes", given(opt$includes), of_type("include"),
      "not include layers"
    ),
    list(
      "excludes", given(opt$excludes), of_type("exclude"),
      "not exclude layers"
    )
  )
  bad <- character(0)
  for (ch in checks) {
    unknown <- setdiff(ch[[2]], ch[[3]])
    if (length(unknown)) {
      bad <- c(bad, paste0(
        "--", ch[[1]], ", ", ch[[4]], " in layers.csv: ",
        paste(unknown, collapse = ", ")
      ))
    }
  }
  if (length(bad)) stop(paste(bad, collapse = "\n"))

  # (parse_args() refuses includes or excludes none)
  if (opt$override_includes) {
    for (type in c("include", "exclude")) {
      if (identical(opt[[paste0(type, "s")]], "default") &&
        !length(of_type(type))) {
        stop(
          "--override_includes needs includes and excludes, and the ",
          "project has no ", type, " layers"
        )
      }
    }
  }
  invisible(NULL)
}
