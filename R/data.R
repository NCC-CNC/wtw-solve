# Read and check the sparse inputs in a wtw-data-prep2 wtw/ directory
# (output_format = "sparse"; format described in constechr's
# docs/design/02_sparse-wtw-inputs.md). The matrices are not read here.
#
# data_dir: the wtw/ directory path
#
# Checks that the files the solve reads exist; that groups.csv and
# layers.csv have the columns it uses; that group names are unique and
# every group's matrix file exists; that every layer's group is in
# groups.csv, with n_layers layers per group, whose rows are 1 to n_layers
# (each once); that layer names are unique;
# that layer types are theme, weight, include or exclude; and that every
# theme layer's goal is a proportion in (0, 1].
#
# Returns list(groups, layers): the two CSVs as data frames (blank cells
# NA).
read_data_dir <- function(data_dir) {
  required <- c(
    "groups.csv", "layers.csv", "boundary.rds", "planning_units.tif",
    "pu_cells.rds"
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
  groups <- read("groups.csv", c("group", "file", "n_layers"))
  layers <- read(
    "layers.csv", c("group", "file", "row", "name", "type", "theme", "goal")
  )
  # list the first few of many values
  some <- function(x) {
    x <- unique(x)
    paste0(
      paste(utils::head(x, 10), collapse = ", "),
      if (length(x) > 10) paste0(", ... (", length(x), " in all)")
    )
  }

  # groups
  dup <- groups$group[duplicated(groups$group)]
  if (length(dup)) stop("groups.csv has repeated groups: ", some(dup))
  missing <- groups$file[!file.exists(file.path(data_dir, groups$file))]
  if (length(missing)) {
    stop("group files missing from data_dir: ", some(missing))
  }

  # layers vs groups
  unknown <- setdiff(layers$group, groups$group)
  if (length(unknown)) {
    stop("layers.csv has groups not in groups.csv: ", some(unknown))
  }
  n <- table(factor(layers$group, levels = groups$group))
  wrong <- groups$group[as.vector(n[groups$group]) != groups$n_layers]
  if (length(wrong)) {
    stop(
      "layers.csv doesn't have n_layers layers (groups.csv) for groups: ",
      some(wrong)
    )
  }
  # row: the layer's matrix row, so 1 to n_layers in each group
  wrong <- groups$group[vapply(groups$group, function(g) {
    r <- suppressWarnings(as.numeric(layers$row[layers$group == g]))
    !identical(sort(r), as.numeric(seq_along(r)))
  }, logical(1))]
  if (length(wrong)) {
    stop(
      "layers.csv's rows aren't 1 to n_layers, each once, for groups: ",
      some(wrong)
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

  list(groups = groups, layers = layers)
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
