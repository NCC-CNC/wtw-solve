# Build the solve's settings from the script's options and the data loaded:
# what wheretowork's SolutionSettings$get_*_settings() and its parameters
# give in the app, for min_set_result() and min_shortfall_result().
#
# opt: parse_args()'s result
# layers: read_data_dir()'s layers
# data: load_data()'s result
#
# Theme statuses are --themes' (see chosen_themes()), and FALSE for a goal of
# 0, as in the app: a theme layer switched off has a target of its limit, 0.
# The other layers loaded are all in use (status TRUE). Theme goals
# are --goals (the project's for default), then --goal_overrides,
# a layer's beating its theme's (see theme_goals()). current is the share
# of each theme in the planning units the includes cover, as the app
# calculates it (wheretowork::calculate_coverage(), excludes ignored);
# total is the theme's row sum. Weight factors are --weights'. The include
# and exclude overlap columns (shown in the app only) are NA.
#
# Returns list(theme, weight, include, exclude, parameters): tibbles
# with one row per layer, in the matrices' row order (theme: id, name,
# status, goal, current, limit, total; weight: id, name, status, factor;
# include and exclude: id, name, status, overlap), and parameters, the
# app's spatial clustering parameter (value boundary_gap x 100, on when
# boundary_gap is above 0) and overlap parameter (on with
# --override_includes).
build_settings <- function(opt, layers, data) {
  ids <- rownames(data$theme)
  theme_layers <- layers[match(ids, layers$name), ]
  goal <- theme_goals(theme_layers, opt$goals, opt$goal_overrides)
  covered <- as.numeric(Matrix::colSums(data$include > 0.5) > 0.5)
  theme <- tibble::tibble(
    id = ids, name = ids,
    status = chosen_themes(theme_layers, opt$themes) & goal > 0,
    goal = goal,
    current = unname(wheretowork::calculate_coverage(covered, data$theme)),
    limit = 0, total = unname(Matrix::rowSums(data$theme))
  )

  weight_ids <- parse_row_names(data$weight)
  weight <- tibble::tibble(
    id = weight_ids, name = weight_ids, status = rep(TRUE, length(weight_ids)),
    factor = opt$factors[match(weight_ids, opt$weights)]
  )

  parameters <- list(
    wheretowork::new_parameter(
      "Spatial clustering",
      status = opt$boundary_gap > 0, value = opt$boundary_gap * 100,
      id = "spatial_parameter"
    ),
    wheretowork::new_parameter(
      "Overlap",
      status = opt$override_includes, id = "overlap_parameter"
    )
  )

  list(
    theme = theme, weight = weight,
    include = lock_settings(data$include),
    exclude = lock_settings(data$exclude),
    parameters = parameters
  )
}

# Each theme layer's goal: --goals, then --goal_overrides, a layer named
# taking priority over its theme.
#
# theme_layers: the theme layers' rows of read_data_dir()'s layers
# goals: parse_args()'s goals: "default" (the layers' goal column) or a
#   number
# goal_overrides: parse_args()'s goal_overrides, a named numeric vector of
#   theme and layer goals
#
# Returns a numeric vector, one goal per theme layer.
theme_goals <- function(theme_layers, goals, goal_overrides) {
  out <- if (identical(goals, "default")) {
    theme_layers$goal
  } else {
    rep(goals, nrow(theme_layers))
  }
  source <- override_sources(theme_layers, goal_overrides)
  out[!is.na(source)] <- goal_overrides[source[!is.na(source)]]
  unname(out)
}

# Which --goal_overrides entry sets each theme layer's goal: the layer's
# name if given, otherwise its theme's.
#
# theme_layers: the theme layers' rows of read_data_dir()'s layers
# goal_overrides: parse_args()'s goal_overrides
#
# Returns a character vector, one override name per theme layer (NA for
# none).
override_sources <- function(theme_layers, goal_overrides) {
  given <- names(goal_overrides)
  ifelse(
    theme_layers$name %in% given, theme_layers$name,
    ifelse(theme_layers$theme %in% given, theme_layers$theme, NA_character_)
  )
}

# A one-line summary of build_settings()'s result, for the log: count and goal
# range (3 significant figures) of the themes switched on ("2 of 3 themes" when
# some are off), weight, include and exclude counts, and the parameters.
#
# settings: build_settings()'s result
#
# Returns a single string, e.g. "1559 themes (goals 0.2 to 1, median 0.4),
# 0 weights, 1 includes, 0 excludes | spatial clustering on (10),
# overlap off".
describe_settings <- function(settings) {
  on <- settings$theme$status
  goal <- signif(settings$theme$goal[on], 3)
  spatial <- settings$parameters[[1]]
  overlap <- settings$parameters[[2]]
  paste0(
    sum(on), if (!all(on)) paste(" of", length(on)), " themes (goals ",
    min(goal), " to ", max(goal), ", median ", stats::median(goal), "), ",
    nrow(settings$weight), " weights, ", nrow(settings$include), " includes, ",
    nrow(settings$exclude), " excludes | spatial clustering ",
    if (spatial$status) "on" else "off", " (", spatial$value, "), overlap ",
    if (overlap$status) "on" else "off"
  )
}

# The goal overrides applied, for the log: each --goal_overrides entry with
# the number of theme layers it set (a layer named beats its theme, so a
# theme's count leaves those out, as it does layers switched off).
#
# layers: read_data_dir()'s layers
# settings: build_settings()'s result
# goal_overrides: parse_args()'s goal_overrides
#
# Returns a single string, e.g. "NCC SDM=0.3 (25 layers), T_A=0.5
# (1 layers)".
describe_overrides <- function(layers, settings, goal_overrides) {
  theme_layers <- layers[match(settings$theme$id, layers$name), ]
  source <- override_sources(theme_layers, goal_overrides)
  source <- source[settings$theme$status]
  n <- tabulate(
    match(source, names(goal_overrides)), length(goal_overrides)
  )
  paste0(
    names(goal_overrides), "=", goal_overrides, " (", n, " layers)",
    collapse = ", "
  )
}

# Include or exclude settings: one row per layer loaded, all on.
#
# x: load_data()'s include or exclude matrix
#
# Returns a tibble: id, name, status, overlap (NA).
lock_settings <- function(x) {
  ids <- parse_row_names(x)
  tibble::tibble(
    id = ids, name = ids, status = rep(TRUE, length(ids)),
    overlap = rep(NA_character_, length(ids))
  )
}
