# layers as read_data_dir() returns them, and load_data()-like data:
# 3 theme layers (2 in theme "Th 1"), 4 planning units
settings_layers <- function() {
  data.frame(
    name = c("T_A", "T_B", "T_C", "W_1", "W_2", "I_1", "E_1"),
    type = c(
      "theme", "theme", "theme", "weight", "weight", "include", "exclude"
    ),
    theme = c("Th 1", "Th 1", "Th 2", NA, NA, NA, NA),
    goal = c(0.2, 0.5, 1, NA, NA, NA, NA),
    status = TRUE
  )
}
settings_matrix <- function(x, names) {
  if (!length(names)) {
    return(Matrix::sparseMatrix(
      i = integer(0), j = integer(0), x = numeric(0), dims = c(0, 4)
    ))
  }
  m <- Matrix::Matrix(
    matrix(x, nrow = length(names), byrow = TRUE),
    sparse = TRUE
  )
  m <- methods::as(m, "generalMatrix")
  rownames(m) <- names
  m
}
settings_data <- function(weights = c("W_1", "W_2"), includes = "I_1",
                          excludes = character(0)) {
  list(
    theme = settings_matrix(
      c(1, 1, 0, 2, 0, 3, 3, 0, 5, 0, 0, 0), c("T_A", "T_B", "T_C")
    ),
    weight = settings_matrix(
      rep(c(1, 2, 3, 4), length(weights)), weights
    ),
    include = settings_matrix(rep(c(1, 0, 0, 0), length(includes)), includes),
    exclude = settings_matrix(rep(c(0, 0, 0, 1), length(excludes)), excludes)
  )
}
settings_opt <- function(...) {
  utils::modifyList(
    list(
      themes = "default", goals = "default", goal_overrides = numeric(0),
      boundary_gap = 0,
      weights = c("W_2", "W_1"), factors = c(-50, 100),
      override_includes = FALSE
    ),
    list(...)
  )
}

test_that("theme settings", {
  x <- build_settings(settings_opt(), settings_layers(), settings_data())
  expect_named(x, c("theme", "weight", "include", "exclude", "parameters"))
  expect_named(
    x$theme, c("id", "name", "status", "goal", "current", "limit", "total")
  )
  expect_equal(x$theme$id, c("T_A", "T_B", "T_C"))
  expect_equal(x$theme$name, x$theme$id)
  expect_true(all(x$theme$status))
  expect_equal(x$theme$goal, c(0.2, 0.5, 1))
  expect_equal(x$theme$limit, c(0, 0, 0))
  expect_equal(x$theme$total, c(4, 6, 5))
  # the include covers planning unit 1 only
  expect_equal(x$theme$current, c(1 / 4, 0, 1))
})

test_that("theme status: themes switched off", {
  x <- build_settings(
    settings_opt(themes = c("T_B", "Th 2"), goal_overrides = c("Th 1" = 0.4)),
    settings_layers(), settings_data()
  )
  expect_equal(x$theme$status, c(FALSE, TRUE, TRUE))
  expect_match(
    describe_settings(x), "^2 of 3 themes \\(goals 0.4 to 1, median 0.7\\)"
  )
  expect_equal(
    describe_overrides(settings_layers(), x, c("Th 1" = 0.4)),
    "Th 1=0.4 (1 layers)"
  )
})

test_that("theme status: goal 0 is off unless given a goal", {
  l <- settings_layers()
  l$goal[1:2] <- 0
  status <- function(...) {
    build_settings(settings_opt(...), l, settings_data())$theme$status
  }
  expect_equal(status(), c(FALSE, FALSE, TRUE))
  expect_equal(status(themes = c("T_A", "T_C")), c(FALSE, FALSE, TRUE))
  expect_equal(status(goals = 0.3), c(TRUE, TRUE, TRUE))
  expect_equal(status(goal_overrides = c(T_A = 0.3)), c(TRUE, FALSE, TRUE))
})

test_that("theme status: the project's by default", {
  l <- settings_layers()
  l$status[1] <- FALSE
  x <- build_settings(settings_opt(), l, settings_data())
  expect_equal(x$theme$status, c(FALSE, TRUE, TRUE))
  x <- build_settings(settings_opt(themes = "Th 1"), l, settings_data())
  expect_equal(x$theme$status, c(TRUE, TRUE, FALSE))
})

test_that("current without includes", {
  x <- build_settings(
    settings_opt(), settings_layers(), settings_data(includes = character(0))
  )
  expect_equal(x$theme$current, c(0, 0, 0))
})

test_that("theme goals: a number for every layer", {
  x <- build_settings(
    settings_opt(goals = 0.3), settings_layers(), settings_data()
  )
  expect_equal(x$theme$goal, c(0.3, 0.3, 0.3))
})

test_that("theme goals: overrides, a layer beating its theme", {
  overrides <- c(T_B = 0.9, "Th 1" = 0.4)
  x <- build_settings(
    settings_opt(goal_overrides = overrides), settings_layers(),
    settings_data()
  )
  expect_equal(x$theme$goal, c(0.4, 0.9, 1))
  x <- build_settings(
    settings_opt(goals = 0.3, goal_overrides = c("Th 2" = 0.6)),
    settings_layers(), settings_data()
  )
  expect_equal(x$theme$goal, c(0.3, 0.3, 0.6))
})

test_that("weight settings, in the matrix's order", {
  x <- build_settings(settings_opt(), settings_layers(), settings_data())
  expect_equal(
    x$weight,
    tibble::tibble(
      id = c("W_1", "W_2"), name = c("W_1", "W_2"), status = TRUE,
      factor = c(100, -50)
    )
  )
})

test_that("include and exclude settings", {
  x <- build_settings(
    settings_opt(), settings_layers(), settings_data(excludes = "E_1")
  )
  expected <- function(id) {
    tibble::tibble(
      id = id, name = id, status = TRUE, overlap = NA_character_
    )
  }
  expect_equal(x$include, expected("I_1"))
  expect_equal(x$exclude, expected("E_1"))
})

test_that("no weights, includes or excludes: empty settings", {
  x <- build_settings(
    settings_opt(weights = character(0), factors = numeric(0)),
    settings_layers(),
    settings_data(weights = character(0), includes = character(0))
  )
  for (type in c("weight", "include", "exclude")) {
    expect_equal(nrow(x[[type]]), 0)
  }
  expect_named(x$weight, c("id", "name", "status", "factor"))
  expect_named(x$include, c("id", "name", "status", "overlap"))
  expect_type(x$weight$id, "character")
})

test_that("parameters", {
  x <- build_settings(
    settings_opt(boundary_gap = 0.1, override_includes = TRUE),
    settings_layers(), settings_data(excludes = "E_1")
  )
  expect_length(x$parameters, 2)
  spatial <- x$parameters[[1]]
  expect_equal(spatial$id, "spatial_parameter")
  expect_equal(spatial$value, 10)
  expect_true(spatial$status)
  overlap <- x$parameters[[2]]
  expect_equal(overlap$id, "overlap_parameter")
  expect_true(overlap$status)

  # no clustering
  x <- build_settings(settings_opt(), settings_layers(), settings_data())
  expect_false(x$parameters[[1]]$status)
  expect_equal(x$parameters[[1]]$value, 0)
  expect_false(x$parameters[[2]]$status)
})

test_that("override_sources: a layer beats its theme", {
  l <- settings_layers()[1:3, ]
  expect_equal(
    override_sources(l, c("Th 1" = 0.4, T_B = 0.9)),
    c("Th 1", "T_B", NA)
  )
  expect_equal(override_sources(l, numeric(0)), rep(NA_character_, 3))
})

test_that("describe_settings", {
  x <- build_settings(
    settings_opt(boundary_gap = 0.1), settings_layers(), settings_data()
  )
  expect_equal(
    describe_settings(x),
    paste(
      "3 themes (goals 0.2 to 1, median 0.5), 2 weights, 1 includes,",
      "0 excludes | spatial clustering on (10), overlap off"
    )
  )
})

test_that("describe_overrides: layers each override set", {
  overrides <- c("Th 1" = 0.4, T_B = 0.9, "Th 2" = 0.6)
  x <- build_settings(
    settings_opt(goal_overrides = overrides), settings_layers(),
    settings_data()
  )
  expect_equal(
    describe_overrides(settings_layers(), x, overrides),
    "Th 1=0.4 (1 layers), T_B=0.9 (1 layers), Th 2=0.6 (1 layers)"
  )
})

test_that("describe_settings: goals to 3 significant figures", {
  x <- build_settings(settings_opt(), settings_layers(), settings_data())
  x$theme$goal <- c(0.0126016, 0.123456, 0.99999)
  expect_match(
    describe_settings(x), "(goals 0.0126 to 1, median 0.123)",
    fixed = TRUE
  )
})
