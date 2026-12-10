# a small sparse data_dir; groups and layers are written as given, and
# every other file is an empty placeholder (the matrices aren't read)
write_data_dir <- function(groups = NULL, layers = NULL) {
  if (is.null(groups)) {
    groups <- data.frame(
      group = c("sp", "w", "i", "e"),
      file = c("species/sp.rds", "w.rds", "i.rds", "e.rds"),
      n_layers = c(2, 1, 1, 1)
    )
  }
  if (is.null(layers)) {
    layers <- data.frame(
      group = c("sp", "sp", "w", "i", "e"),
      file = c("species/sp.rds", "species/sp.rds", "w.rds", "i.rds", "e.rds"),
      row = c(1, 2, 1, 1, 1),
      name = c("T_A", "T_B", "W_C", "I_D", "E_E"),
      type = c("theme", "theme", "weight", "include", "exclude"),
      theme = c("Th 1", "Th 1", NA, NA, NA),
      goal = c(0.2, 1, NA, NA, NA)
    )
  }
  dir <- tempfile("data")
  dir.create(file.path(dir, "species"), recursive = TRUE)
  utils::write.csv(
    groups, file.path(dir, "groups.csv"),
    row.names = FALSE, na = ""
  )
  utils::write.csv(
    layers, file.path(dir, "layers.csv"),
    row.names = FALSE, na = ""
  )
  files <- c(
    "boundary.rds", "planning_units.tif", "pu_cells.rds", groups$file
  )
  file.create(file.path(dir, files))
  dir
}
groups <- function() utils::read.csv(file.path(write_data_dir(), "groups.csv"))
layers <- function() utils::read.csv(file.path(write_data_dir(), "layers.csv"))

test_that("reads groups and layers", {
  x <- read_data_dir(write_data_dir())
  expect_equal(x$groups$group, c("sp", "w", "i", "e"))
  expect_equal(x$layers$name, c("T_A", "T_B", "W_C", "I_D", "E_E"))
  expect_equal(x$layers$goal, c(0.2, 1, NA, NA, NA))
  expect_true(is.na(x$layers$theme[3]))
})

test_that("missing files", {
  dir <- write_data_dir()
  file.remove(file.path(dir, "pu_cells.rds"))
  expect_error(read_data_dir(dir), "missing from data_dir: pu_cells.rds")
  dir <- write_data_dir()
  file.remove(file.path(dir, "species/sp.rds"))
  expect_error(read_data_dir(dir), "group files missing.*species/sp.rds")
})

test_that("missing columns", {
  g <- groups()
  g$n_layers <- NULL
  expect_error(
    read_data_dir(write_data_dir(groups = g)),
    "groups.csv is missing columns: n_layers"
  )
  l <- layers()
  l$goal <- NULL
  l$theme <- NULL
  expect_error(
    read_data_dir(write_data_dir(layers = l)),
    "layers.csv is missing columns: theme, goal"
  )
})

test_that("groups vs layers", {
  g <- groups()
  g$group[2] <- "sp"
  expect_error(
    read_data_dir(write_data_dir(groups = g)), "repeated groups: sp"
  )
  l <- layers()
  l$group[3] <- "x"
  expect_error(
    read_data_dir(write_data_dir(layers = l)), "groups not in groups.csv: x"
  )
  g <- groups()
  g$n_layers[1] <- 3
  expect_error(
    read_data_dir(write_data_dir(groups = g)), "n_layers .* for groups: sp"
  )
  for (rows in list(c(1, 1), c(1, 3), c(2, NA))) {
    l <- layers()
    l$row[1:2] <- rows
    expect_error(
      read_data_dir(write_data_dir(layers = l)),
      "rows aren't 1 to n_layers.* for groups: sp$",
      label = paste(rows, collapse = ",")
    )
  }
  l <- layers()
  l$row[1:2] <- c(2, 1)
  expect_type(read_data_dir(write_data_dir(layers = l)), "list")
})

test_that("layer names, types and goals", {
  l <- layers()
  l$name[2] <- "T_A"
  expect_error(
    read_data_dir(write_data_dir(layers = l)), "repeated names: T_A"
  )
  l <- layers()
  l$type[3] <- "cost"
  expect_error(
    read_data_dir(write_data_dir(layers = l)), "types other than .*: cost"
  )
  for (goal in c(NA, 0, 1.5)) {
    l <- layers()
    l$goal[2] <- goal
    expect_error(
      read_data_dir(write_data_dir(layers = l)), "goal .*: T_B",
      label = goal
    )
  }
})

test_that("many values are cut short", {
  l <- layers()
  l$type <- paste0("t", 1:5)
  g <- groups()
  expect_error(
    read_data_dir(write_data_dir(layers = l)), "t1, t2, t3, t4, t5$"
  )
  l <- data.frame(
    group = "sp", file = "species/sp.rds", row = 1:12,
    name = paste0("T_", 1:12), type = "theme", theme = "Th", goal = NA
  )
  g$n_layers[1] <- 12
  l <- rbind(l, layers()[3:5, ])
  expect_error(
    read_data_dir(write_data_dir(groups = g, layers = l)),
    "T_10, \\.\\.\\. \\(12 in all\\)"
  )
})

# check_layer_names() on the fixture's layers, with an opt as from
# parse_args() (defaults changed by `...`)
check <- function(...) {
  opt <- utils::modifyList(
    list(
      goal_overrides = numeric(0), weights = character(0),
      includes = "default", excludes = "default", override_includes = FALSE
    ),
    list(...)
  )
  check_layer_names(opt, read_data_dir(write_data_dir())$layers)
}

test_that("known names pass", {
  expect_null(check())
  expect_null(check(
    goal_overrides = c(T_A = 0.3, "Th 1" = 0.5), weights = "W_C",
    includes = "I_D", excludes = "E_E", override_includes = TRUE
  ))
  expect_null(check(includes = character(0), excludes = character(0)))
})

test_that("unknown or wrong-type names stop, all listed", {
  expect_error(
    check(goal_overrides = c(W_C = 0.3, X = 0.5)),
    "--goal_overrides, not theme layers or themes in layers.csv: W_C, X"
  )
  expect_error(
    check(weights = c("W_C", "T_A")), "--weights, not weight layers.*: T_A$"
  )
  expect_error(
    check(includes = "E_E"), "--includes, not include layers.*: E_E$"
  )
  expect_error(
    check(excludes = c("I_D", "E_E")), "--excludes, not exclude layers.*: I_D$"
  )
  expect_error(
    check(weights = "X", includes = "Y"),
    "--weights, .*: X\n--includes, .*: Y$"
  )
})

test_that("override_includes needs the project's layers", {
  l <- layers()[layers()$type != "exclude", ]
  g <- groups()[groups()$group != "e", ]
  layers_no_e <- read_data_dir(write_data_dir(g, l))$layers
  opt <- list(
    goal_overrides = numeric(0), weights = character(0),
    includes = "default", excludes = "default", override_includes = TRUE
  )
  expect_error(
    check_layer_names(opt, layers_no_e), "project has no exclude layers"
  )
  expect_null(check_layer_names(
    utils::modifyList(opt, list(override_includes = FALSE)), layers_no_e
  ))
})
