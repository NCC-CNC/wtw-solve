# a small sparse data_dir; layers is written as given, and every other
# file is an empty placeholder (the matrices aren't read)
write_data_dir <- function(layers = NULL) {
  if (is.null(layers)) {
    layers <- data.frame(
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
    layers, file.path(dir, "layers.csv"),
    row.names = FALSE, na = ""
  )
  files <- c(
    "boundary.rds", "planning_units.tif", "pu_cells.rds", unique(layers$file)
  )
  file.create(file.path(dir, files))
  dir
}
layers <- function() utils::read.csv(file.path(write_data_dir(), "layers.csv"))

test_that("reads layers", {
  x <- read_data_dir(write_data_dir())
  expect_named(x, "layers")
  expect_equal(x$layers$name, c("T_A", "T_B", "W_C", "I_D", "E_E"))
  expect_equal(x$layers$goal, c(0.2, 1, NA, NA, NA))
  expect_true(is.na(x$layers$theme[3]))
})

test_that("theme goals", {
  for (goal in c(NA, 0, 1.5)) {
    l <- layers()
    l$goal[2] <- goal
    expect_error(
      read_data_dir(write_data_dir(layers = l)), "goal .*: T_B",
      label = goal
    )
  }
  l <- data.frame(
    file = "species/sp.rds", row = 1:12,
    name = paste0("T_", 1:12), type = "theme", theme = "Th", goal = NA
  )
  l <- rbind(l, layers()[3:5, ])
  expect_error(
    read_data_dir(write_data_dir(layers = l)),
    "T_10, \\.\\.\\. \\(12 in all\\)"
  )
})

# check_layer_names() on the fixture's layers, with an opt as from
# parse_args() (defaults changed by `...`)
check <- function(...) {
  opt <- utils::modifyList(
    list(
      themes = "default", goal_overrides = numeric(0),
      weights = character(0), includes = "default", excludes = "default",
      override_includes = FALSE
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
  expect_null(check(themes = c("T_A", "Th 1")))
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

test_that("themes: unknown names, and overrides of themes switched off", {
  expect_error(
    check(themes = c("Th 1", "W_C", "X")),
    "--themes, not theme layers or themes in layers.csv: W_C, X$"
  )
  expect_null(check(themes = "T_A", goal_overrides = c("Th 1" = 0.5)))
  expect_error(
    check(themes = "T_A", goal_overrides = c(T_A = 0.5, T_B = 0.5)),
    "--goal_overrides, switched off by --themes: T_B$"
  )
})

test_that("chosen_themes: by layer, theme or both", {
  l <- data.frame(
    name = c("T_A", "T_B", "T_C", "T_D"),
    theme = c("Th 1", "Th 1", "Th 2", "Th 3")
  )
  expect_equal(chosen_themes(l, "default"), rep(TRUE, 4))
  expect_equal(chosen_themes(l, "Th 1"), c(TRUE, TRUE, FALSE, FALSE))
  expect_equal(chosen_themes(l, "T_B"), c(FALSE, TRUE, FALSE, FALSE))
  expect_equal(chosen_themes(l, c("Th 1", "T_C")), c(TRUE, TRUE, TRUE, FALSE))
})

test_that("themes: a trailing space in layers.csv's theme is needed", {
  l <- layers()
  l$theme[2] <- "Th 2 "
  x <- read_data_dir(write_data_dir(l))$layers
  opt <- list(
    themes = "Th 2 ", goal_overrides = numeric(0), weights = character(0),
    includes = "default", excludes = "default", override_includes = FALSE
  )
  expect_null(check_layer_names(opt, x))
  expect_equal(chosen_themes(x[1:2, ], "Th 2 "), c(FALSE, TRUE))
  opt$themes <- "Th 2"
  expect_error(check_layer_names(opt, x), "--themes, .*: Th 2$")
})

test_that("override_includes needs the project's layers", {
  l <- layers()[layers()$type != "exclude", ]
  layers_no_e <- read_data_dir(write_data_dir(l))$layers
  opt <- list(
    themes = "default", goal_overrides = numeric(0), weights = character(0),
    includes = "default", excludes = "default", override_includes = TRUE
  )
  expect_error(
    check_layer_names(opt, layers_no_e), "project has no exclude layers"
  )
  expect_null(check_layer_names(
    utils::modifyList(opt, list(override_includes = FALSE)), layers_no_e
  ))
})

# write_data_dir() with real files for load_data(): 4 planning units, each
# sparse matrix file's rows named as in layers.csv
write_load_dir <- function(layers = NULL) {
  dir <- write_data_dir(layers)
  l <- utils::read.csv(file.path(dir, "layers.csv"))
  for (f in unique(l$file)) {
    r <- l[l$file == f, ]
    r <- r[order(r$row), ]
    m <- Matrix::Matrix(
      seq_len(nrow(r) * 4), nrow(r), 4,
      sparse = TRUE, dimnames = list(r$name, NULL)
    )
    saveRDS(methods::as(m, "generalMatrix"), file.path(dir, f))
  }
  saveRDS(1:4, file.path(dir, "pu_cells.rds"))
  saveRDS(Matrix::Diagonal(4, 1), file.path(dir, "boundary.rds"))
  pu <- terra::rast(
    nrows = 2, ncols = 2, xmin = 0, xmax = 2000, ymin = 0,
    ymax = 2000, crs = "EPSG:3857", vals = 1
  )
  terra::writeRaster(pu, file.path(dir, "planning_units.tif"), overwrite = TRUE)
  dir
}
load_opt <- function(dir, ...) {
  utils::modifyList(
    list(
      data_dir = dir, weights = character(0), includes = "default",
      excludes = "default"
    ),
    list(...)
  )
}
load <- function(dir, ...) {
  load_data(
    load_opt(dir, ...), utils::read.csv(file.path(dir, "layers.csv"))
  )
}

test_that("loads data", {
  x <- load(write_load_dir())
  expect_named(x, c(
    "theme", "weight", "include", "exclude", "boundary", "pu_cells", "area"
  ))
  for (type in c("theme", "weight", "include", "exclude")) {
    expect_s4_class(x[[type]], "dgCMatrix")
    expect_equal(ncol(x[[type]]), 4)
  }
  expect_equal(rownames(x$theme), c("T_A", "T_B"))
  expect_equal(as.numeric(x$theme[2, ]), c(2, 4, 6, 8))
  expect_equal(nrow(x$weight), 0)
  expect_equal(rownames(x$include), "I_D")
  expect_equal(rownames(x$exclude), "E_E")
  expect_equal(x$pu_cells, 1:4)
  expect_equal(dim(x$boundary), c(4, 4))
  expect_equal(x$area, rep(1e6, 4))
})

test_that("keeps only the layers in use", {
  l <- layers()
  l <- rbind(l, l[3:5, ])
  l$name[6:8] <- c("W_F", "I_G", "E_H")
  l$row[6:8] <- 2
  dir <- write_load_dir(l)
  x <- load(dir)
  expect_equal(nrow(x$weight), 0)
  expect_equal(rownames(x$include), c("I_D", "I_G"))
  expect_equal(rownames(x$exclude), c("E_E", "E_H"))
  x <- load(dir, weights = "W_F", includes = "I_G", excludes = character(0))
  expect_equal(rownames(x$weight), "W_F")
  expect_equal(as.numeric(x$weight), c(2, 4, 6, 8))
  expect_equal(rownames(x$include), "I_G")
  expect_equal(nrow(x$exclude), 0)
  expect_equal(ncol(x$exclude), 4)
  x <- load(dir, weights = c("W_F", "W_C"))
  expect_equal(rownames(x$weight), c("W_C", "W_F"))
})

test_that("rows follow layers.csv's row", {
  l <- layers()
  l$row[1:2] <- c(2, 1)
  x <- load(write_load_dir(l))
  expect_equal(rownames(x$theme), c("T_B", "T_A"))
})
