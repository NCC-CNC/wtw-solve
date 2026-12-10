root <- normalizePath(tempfile("log"), "/", mustWork = FALSE)
log <- file.path(root, "sub", "run.log")
stamp <- "^\\d{4}-\\d\\d-\\d\\d \\d\\d:\\d\\d:\\d\\d  "

test_that("start_log creates the folder and replaces the file", {
  start_log(list(logfile = log))
  expect_true(file.exists(log))
  expect_equal(readLines(log), character(0))
  writeLines("old", log)
  start_log(list(logfile = log))
  expect_equal(readLines(log), character(0))
  # nothing without a logfile
  expect_null(start_log(list(logfile = NULL)))
})

test_that("log_msg prints unless quiet and appends to the logfile", {
  opt <- list(quiet = FALSE, logfile = log)
  start_log(opt)
  expect_message(line <- log_msg(opt, "a ", 1), paste0(stamp, "a 1"))
  expect_match(line, paste0(stamp, "a 1$"))
  opt$quiet <- TRUE
  expect_silent(log_msg(opt, "b"))
  x <- readLines(log)
  expect_length(x, 2)
  expect_match(x[1], paste0(stamp, "a 1$"))
  expect_match(x[2], paste0(stamp, "b$"))
  # no logfile: console only
  expect_message(log_msg(list(quiet = FALSE, logfile = NULL), "c"), "  c")
})

test_that("log_settings", {
  opt <- list(
    formulation = "two_stage", goal_overrides = c(A = 0.3, B = 0.5),
    weights = character(0), includes = c("i1", "i2"), gurobi_2 = list(),
    budget = NULL, override_includes = FALSE, quiet = TRUE, logfile = NULL
  )
  expect_match(
    log_settings(opt),
    paste0(
      stamp, "settings: formulation two_stage \\| goal_overrides A=0.3,B=0.5",
      " \\| weights none \\| includes i1,i2 \\| gurobi_2 none",
      " \\| override_includes FALSE \\| quiet TRUE$"
    )
  )
  opt$gurobi_2 <- list(Method = 2, NoRelHeurTime = 3600)
  expect_match(log_settings(opt), "gurobi_2 Method=2,NoRelHeurTime=3600 ")
})
