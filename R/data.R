# Read and check the sparse inputs in a wtw-data-prep2 wtw/ directory
# (output_format = "sparse"), with constechr::read_wtw_sparse_project(),
# which checks the files and layers.csv (see its help). The matrices are not
# read here.
#
# data_dir: the wtw/ directory path
#
# Also checks, as constechr leaves goals to the solving tool, that every
# theme layer's goal is a proportion in (0, 1].
#
# Returns list(layers): layers.csv as constechr::read_wtw_sparse_project()
# returns it.
read_data_dir <- function(data_dir) {
  layers <- constechr::read_wtw_sparse_project(data_dir)
  themes <- layers$type == "theme"
  goal <- layers$goal[themes]
  invalid_goals <- layers$name[themes][is.na(goal) | goal <= 0 | goal > 1]
  if (length(invalid_goals)) {
    stop(
      "layers.csv has theme layers whose goal isn't a proportion in ",
      "(0, 1]: ", subset_values(invalid_goals)
    )
  }

  list(layers = layers)
}

# Check the layer and theme names given to --themes, --goal_overrides,
# --weights, --includes and --excludes against layers.csv, by type: themes and
# goal_overrides name theme layers (name column) or themes (theme column);
# weights, includes and excludes name layers of type weight, include and
# exclude. Also refuses goal_overrides with no theme layer switched on.
# Also refuses --override_includes when includes or excludes are default
# and the project has no layers of that type.
#
# opt: parse_args()'s result
# layers: read_data_dir()'s layers
#
# Stops listing every name not found; returns NULL invisibly otherwise.
check_layer_names <- function(opt, layers) {
  themes <- layers$type == "theme"
  # names given and the names allowed
  checks <- list(
    list(
      "themes", given_names(opt$themes),
      c(layers$name[themes], layers$theme[themes]),
      "not theme layers or themes"
    ),
    list(
      "goal_overrides", names(opt$goal_overrides),
      c(layers$name[themes], layers$theme[themes]),
      "not theme layers or themes"
    ),
    list(
      "weights", opt$weights, layers_of_type(layers, "weight"),
      "not weight layers"
    ),
    list(
      "includes", given_names(opt$includes), layers_of_type(layers, "include"),
      "not include layers"
    ),
    list(
      "excludes", given_names(opt$excludes), layers_of_type(layers, "exclude"),
      "not exclude layers"
    )
  )
  errors <- character(0)
  for (ch in checks) {
    unknown <- setdiff(ch[[2]], ch[[3]])
    if (length(unknown)) {
      errors <- c(errors, paste0(
        "--", ch[[1]], ", ", ch[[4]], " in layers.csv: ",
        paste(unknown, collapse = ", ")
      ))
    }
  }
  if (length(errors)) stop(paste(errors, collapse = "\n"))

  on <- layers[themes & chosen_themes(layers, opt$themes), ]
  ignored <- setdiff(names(opt$goal_overrides), c(on$name, on$theme))
  if (length(ignored)) {
    stop(
      "--goal_overrides, switched off by --themes: ",
      paste(ignored, collapse = ", ")
    )
  }

  # (parse_args() refuses includes or excludes none)
  if (opt$override_includes) {
    for (type in c("include", "exclude")) {
      value <- opt[[paste0(type, "s")]]
      none <- !length(layers_of_type(layers, type))
      if (identical(value, "default") && none) {
        stop(
          "--override_includes needs includes and excludes, and the ",
          "project has no ", type, " layers"
        )
      }
    }
  }
  invisible(NULL)
}

# Load the matrices and planning unit data for the solve, keeping only the
# layers in use: every theme layer (those --themes switches off included, as
# in the app), the weights in --weights, and the includes and excludes chosen
# (all of the project's for default).
#
# opt: parse_args()'s result
# layers: read_data_dir()'s layers
#
# The matrices are loaded, and checked as they are read, by
# constechr::load_wtw_sparse_matrices() (see its help); sparse matrix files
# with no layer in use are not read.
#
# Returns list(theme, weight, include, exclude, boundary, pu_cells, area):
# constechr::load_wtw_sparse_matrices()'s result (theme to exclude are
# layers x planning units dgCMatrix, 0 rows when none are in use, in
# layers.csv's file and row order; boundary is boundary.rds; pu_cells is
# pu_cells.rds), plus area, each planning unit's area, from
# planning_units.tif's cell size.
load_data <- function(opt, layers) {
  # the layers in use
  used <- layers$type == "theme" |
    chosen_layers(layers, opt$weights, "weight") |
    chosen_layers(layers, opt$includes, "include") |
    chosen_layers(layers, opt$excludes, "exclude")

  out <- constechr::load_wtw_sparse_matrices(
    opt$data_dir, layers,
    names = layers$name[used]
  )
  pu <- terra::rast(file.path(opt$data_dir, "planning_units.tif"))
  c(out, list(area = rep(prod(terra::res(pu)), length(out$pu_cells))))
}

# The names of the layers of one type.
#
# layers: read_data_dir()'s layers
# type: theme, weight, include or exclude
#
# Returns a character vector.
layers_of_type <- function(layers, type) layers$name[layers$type == type]

# The layer names given to an option that also takes "default" ("default"
# is not a name).
#
# x: the option's value
#
# Returns x, or NULL for "default".
given_names <- function(x) if (!identical(x, "default")) x

# Which layers of one type are chosen by an option.
#
# layers: read_data_dir()'s layers
# x: the option's value: layer names, or "default" for all of that type
# type: weight, include or exclude
#
# Returns a logical vector, one element per layer.
chosen_layers <- function(layers, x, type) {
  layers$type == type & (identical(x, "default") | layers$name %in% x)
}

# Which theme layers are switched on by --themes: those named, or whose theme
# is.
#
# theme_layers: the theme layers' rows of read_data_dir()'s layers
# themes: parse_args()'s themes: theme layer and theme names, or "default"
#   for all
#
# Returns a logical vector, one element per row.
chosen_themes <- function(theme_layers, themes) {
  identical(themes, "default") | theme_layers$name %in% themes |
    theme_layers$theme %in% themes
}
