# The 4 planning unit problem used by test_solve.R and test_outputs.R.

# a 4 planning unit problem in a row (unit squares), as load_data() and
# build_settings() give it: 3 theme layers, 1 include (planning unit 1), no
# weights or excludes. The include meets T_A and T_C; T_B needs planning
# unit 2 or 3.
solve_matrix <- function(x, names) {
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
solve_data <- function() {
  boundary <- Matrix::sparseMatrix(
    i = c(1, 1, 2, 2, 3, 3, 4), j = c(1, 2, 2, 3, 3, 4, 4),
    x = c(4, 1, 4, 1, 4, 1, 4), symmetric = TRUE
  )
  list(
    theme = solve_matrix(
      c(1, 1, 0, 2, 0, 3, 3, 0, 5, 0, 0, 0), c("T_A", "T_B", "T_C")
    ),
    weight = solve_matrix(numeric(0), character(0)),
    include = solve_matrix(c(1, 0, 0, 0), "I_1"),
    exclude = solve_matrix(numeric(0), character(0)),
    boundary = boundary, pu_cells = 1:4, area = rep(1, 4)
  )
}
solve_layers <- function() {
  data.frame(
    name = c("T_A", "T_B", "T_C", "I_1"),
    type = c("theme", "theme", "theme", "include"),
    theme = c("Th 1", "Th 1", "Th 2", NA),
    goal = c(0.2, 0.5, 1, NA),
    status = TRUE
  )
}
# parse_args()'s result, with only what the solve uses (defaults changed by
# `...`)
solve_opt <- function(...) {
  utils::modifyList(
    list(
      themes = "default", goals = "default",
      goal_overrides = numeric(0), boundary_gap = 0,
      weights = character(0), factors = numeric(0),
      override_includes = FALSE, solver = "gurobi", threads = 1L,
      gurobi_2 = list(), gap_1 = 0, out_dir = tempfile("out"), quiet = TRUE
    ),
    list(...)
  )
}
run_solve <- function(opt) {
  data <- solve_data()
  solve_wtw(opt, data, build_settings(opt, solve_layers(), data))
}
