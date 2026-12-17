# Read and check the project in a data directory, in either wtw-data-prep2
# format:
#
# - sparse (output_format = "sparse"), when the folder has a layers.csv: read
#   with constechr::read_wtw_sparse_project(), which checks the files and
#   layers.csv (see its help).
# - standard (output_format = "standard", the web app's format) otherwise:
#   read from its YAML configuration file, with read_standard_layers().
#
# The layers' data are not read here.
#
# data_dir: the wtw/ directory path
#
# Also checks, as constechr leaves goals to the solving tool, that every
# theme layer's goal is a proportion in [0, 1] (0: the layer is switched off
# unless --goals or --goal_overrides gives it a goal, see build_settings()).
#
# Returns list(format, layers): format is "sparse" or "standard"; layers has
# one row per layer, with the columns name, type, theme, goal and status
# (whether the layer is enabled in a standard project; always TRUE for
# sparse, which has no such setting),
# plus the rest of layers.csv's for sparse.
read_data_dir <- function(data_dir) {
  if (file.exists(file.path(data_dir, "layers.csv"))) {
    format <- "sparse"
    layers <- constechr::read_wtw_sparse_project(data_dir)
    layers$status <- rep(TRUE, nrow(layers))
  } else {
    format <- "standard"
    layers <- read_standard_layers(standard_config_file(data_dir))
  }

  themes <- layers$type == "theme"
  goal <- layers$goal[themes]
  invalid_goals <- layers$name[themes][is.na(goal) | goal < 0 | goal > 1]
  if (length(invalid_goals)) {
    stop(
      "the project has theme layers whose goal isn't a proportion in ",
      "[0, 1]: ", subset_values(invalid_goals)
    )
  }

  list(format = format, layers = layers)
}

# The YAML configuration file of a standard project.
#
# data_dir: the project's directory path
#
# Returns its path. Stops unless the directory has exactly one .yaml file.
standard_config_file <- function(data_dir) {
  path <- list.files(data_dir, "\\.yaml$", full.names = TRUE)
  if (length(path) != 1) {
    stop(
      "--data_dir needs a layers.csv (sparse project) or one .yaml file ",
      "(standard project); it has no layers.csv and ", length(path),
      " .yaml files: ", data_dir
    )
  }
  path
}

# The layers of a standard project, from its YAML configuration file.
#
# path: the file path
#
# Returns a data frame in the file's order (themes, weights, includes, then
# excludes), one row per layer: name (its variable's index, the attribute
# file's column, which is the sparse format's layer name; not the display
# name, which can repeat), type (theme, weight, include or exclude), theme
# and goal (NA for the other types) and status.
read_standard_layers <- function(path) {
  config <- yaml::read_yaml(path)
  themes <- lapply(config$themes, function(x) {
    standard_layers(x$feature, "theme", x$name)
  })
  do.call(rbind, c(themes, list(
    standard_layers(config$weights, "weight"),
    standard_layers(config$includes, "include"),
    standard_layers(config$excludes, "exclude")
  )))
}

# Some of a standard project's layers, of one type (and theme).
#
# x: their entries in the configuration file, a list (NULL for none)
# type: theme, weight, include or exclude
# theme: the theme's name, for theme layers
#
# Returns read_standard_layers()'s data frame for them, or NULL for none.
standard_layers <- function(x, type, theme = NA_character_) {
  if (!length(x)) {
    return(NULL)
  }
  goal <- if (type == "theme") {
    vapply(x, function(l) as.numeric(l$goal), numeric(1))
  } else {
    NA_real_
  }
  data.frame(
    name = vapply(x, function(l) l$variable$index, character(1)),
    type = type, theme = theme, goal = goal,
    status = vapply(x, function(l) l$status, logical(1))
  )
}

# Check the layer and theme names given to --themes, --goal_overrides,
# --weights, --includes and --excludes against the project's layers, by type:
# themes and goal_overrides name theme layers (name column) or themes (theme
# column); weights, includes and excludes name layers of type weight, include
# and exclude. Also refuses goal_overrides with no theme layer switched on.
# Also refuses --override_includes when includes or excludes are default
# and the project has no layers of that type enabled.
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
        "--", ch[[1]], ", ", ch[[4]], " in the project: ",
        paste(unknown, collapse = ", ")
      ))
    }
  }
  if (length(errors)) stop(paste(errors, collapse = "\n"))

  on <- layers[themes & chosen_themes(layers, opt$themes), ]
  ignored <- setdiff(names(opt$goal_overrides), c(on$name, on$theme))
  if (length(ignored)) {
    stop(
      "--goal_overrides, themes not switched on: ",
      paste(ignored, collapse = ", ")
    )
  }

  # (parse_args() refuses includes or excludes none)
  if (opt$override_includes) {
    for (type in c("include", "exclude")) {
      value <- opt[[paste0(type, "s")]]
      none <- !any(chosen_layers(layers, "default", type))
      if (identical(value, "default") && none) {
        stop(
          "--override_includes needs includes and excludes, and the ",
          "project has no ", type, " layers enabled"
        )
      }
    }
  }
  invisible(NULL)
}

# Load the matrices and planning unit data for the solve, keeping only the
# layers in use: every theme layer (those --themes switches off included, as
# in the app), the weights in --weights, and the includes and excludes chosen
# (those enabled in the project for default).
#
# opt: parse_args()'s result
# inputs: read_data_dir()'s result
#
# A sparse project's matrices are loaded, and checked as they are read, by
# constechr::load_wtw_sparse_matrices() (see its help); sparse matrix files
# with no layer in use are not read. A standard project's are loaded by
# load_standard_data().
#
# Returns list(theme, weight, include, exclude, boundary, pu_cells, area,
# planning_units):
# theme to exclude are layers x planning units dgCMatrix, 0 rows when none are
# in use, in layers.csv's file and row order (sparse) or the configuration
# file's (standard); boundary is the planning units' boundary matrix; pu_cells
# is pu_cells.rds (sparse) or each planning unit's cell, or row of a
# shapefile, in the spatial file (standard); area is each planning unit's
# area, from planning_units.tif's cell size (sparse) or as the app calculates
# it (standard); planning_units is a raster of each planning unit's number, its
# place in the matrices' columns:
# planning_units.tif (sparse) or made on the spatial file's grid (standard), or
# the planning units' polygons when that is a shapefile (see
# planning_unit_polygons()).
load_data <- function(opt, inputs) {
  layers <- inputs$layers
  # the layers in use
  used <- layers$type == "theme" |
    chosen_layers(layers, opt$weights, "weight") |
    chosen_layers(layers, opt$includes, "include") |
    chosen_layers(layers, opt$excludes, "exclude")

  if (inputs$format == "standard") {
    return(load_standard_data(opt$data_dir, layers[used, ]))
  }
  out <- constechr::load_wtw_sparse_matrices(
    opt$data_dir, layers,
    names = layers$name[used]
  )
  pu <- terra::rast(file.path(opt$data_dir, "planning_units.tif"))
  c(out, list(
    area = rep(prod(terra::res(pu)), length(out$pu_cells)),
    planning_units = pu
  ))
}

# Load a standard project's data, with wheretowork's Dataset, which reads the
# spatial, attribute and boundary files its configuration file names (looked
# for in the project's directory, as the app does).
#
# data_dir: the project's directory path
# layers: the rows of read_data_dir()'s layers to load
#
# Returns load_data()'s list.
load_standard_data <- function(data_dir, layers) {
  config <- yaml::read_yaml(standard_config_file(data_dir))
  dataset <- wheretowork::new_dataset(
    spatial_path = file.path(data_dir, basename(config$spatial_path)),
    attribute_path = file.path(data_dir, basename(config$attribute_path)),
    boundary_path = file.path(data_dir, basename(config$boundary_path))
  )
  attributes <- dataset$get_attribute_data()
  cells <- dataset$get_planning_unit_indices()
  spatial <- dataset$get_spatial_data()
  planning_units <- if (inherits(spatial, "sf")) {
    planning_unit_polygons(spatial, cells)
  } else {
    planning_unit_raster(spatial, cells)
  }
  list(
    theme = attribute_matrix(attributes, layers_of_type(layers, "theme")),
    weight = attribute_matrix(attributes, layers_of_type(layers, "weight")),
    include = attribute_matrix(attributes, layers_of_type(layers, "include")),
    exclude = attribute_matrix(attributes, layers_of_type(layers, "exclude")),
    boundary = dataset$get_boundary_data(),
    pu_cells = cells,
    area = dataset$get_planning_unit_areas(),
    planning_units = planning_units
  )
}

# A standard project's planning units as a raster, like a sparse project's
# planning_units.tif.
#
# spatial: the spatial data, a SpatRaster
# cells: each planning unit's cell in it
#
# Returns a one-layer SpatRaster on the same grid, each planning unit's cell
# holding its number (its place in cells) and the others NA.
planning_unit_raster <- function(spatial, cells) {
  out <- terra::rast(spatial, nlyrs = 1, names = "pu")
  out[cells] <- seq_along(cells)
  out
}

# A standard project's planning units as polygons, when its spatial file is a
# shapefile.
#
# spatial: the spatial data, sf
# index: each planning unit's row in it (the attribute file's _index)
#
# Returns an sf object with one row per planning unit, in the order of index,
# and one column, _index, besides the geometry.
planning_unit_polygons <- function(spatial, index) {
  out <- spatial[index, character(0)]
  out[["_index"]] <- index
  out
}

# Some of a standard project's attribute columns as a sparse matrix.
#
# attributes: the attribute data, a data frame with one row per planning unit
# names: the columns' names
#
# Returns a layers x planning units dgCMatrix, its rows named and in the order
# of names.
attribute_matrix <- function(attributes, names) {
  x <- t(as.matrix(attributes[, names, drop = FALSE]))
  storage.mode(x) <- "double"
  methods::as(methods::as(x, "CsparseMatrix"), "generalMatrix")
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
# x: the option's value: layer names, or "default" for those enabled (status)
# type: weight, include or exclude
#
# Returns a logical vector, one element per layer.
chosen_layers <- function(layers, x, type) {
  on <- if (identical(x, "default")) layers$status else layers$name %in% x
  layers$type == type & on
}

# Which theme layers are chosen by --themes: those named, or whose theme is. A
# layer chosen is still switched off when its goal is 0 (see
# build_settings()).
#
# theme_layers: the theme layers' rows of read_data_dir()'s layers
# themes: parse_args()'s themes: theme layer and theme names, or "default"
#   for those enabled (status)
#
# Returns a logical vector, one element per row.
chosen_themes <- function(theme_layers, themes) {
  if (identical(themes, "default")) {
    return(theme_layers$status)
  }
  theme_layers$name %in% themes | theme_layers$theme %in% themes
}
