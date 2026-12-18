# folders for the path arguments
root <- tempfile("args")
dir.create(file.path(root, "data"), recursive = TRUE)
root <- normalizePath(root, "/")
data_dir <- file.path(root, "data")
out_dir <- file.path(root, "out")

# parse_args() with the required arguments plus `...`, and a config file
args <- function(..., config = NULL) {
  parse_args(c(
    paste0("--data_dir=", data_dir), paste0("--out_dir=", out_dir), ...
  ), config)
}

test_that("defaults", {
  cfg <- suppressWarnings(yaml::read_yaml(
    system.file("golem-config.yml", package = "wheretowork")
  ))$default
  x <- args()
  expect_equal(x$data_dir, data_dir)
  expect_equal(x$out_dir, out_dir)
  expect_identical(x$themes, "default")
  expect_identical(x$goals, "default")
  expect_equal(x$goal_overrides, numeric(0))
  expect_equal(x$boundary_gap, 0)
  expect_equal(x$weights, character(0))
  expect_equal(x$factors, numeric(0))
  expect_identical(x$includes, "default")
  expect_identical(x$excludes, "default")
  expect_identical(x$solver, "gurobi")
  expect_identical(x$threads, 1L)
  expect_equal(x$gurobi_2, list())
  expect_equal(x$gap_1, cfg$solver_gap_1)
  expect_null(x$gap_2)
  for (name in c("budget", "time_limit_1", "time_limit_2", "cache_dir",
                 "logfile")) {
    expect_null(x[[name]], label = name)
  }
  expect_false(x$quiet)
})

test_that("values are converted", {
  x <- args(
    "--goals=0.3", "--threads=4", "--time_limit_1=60",
    "--gap_1=0", "--boundary_gap=0.1",
    "--gurobi_2=Method=2,NoRelHeurTime=3600"
  )
  expect_equal(x$goals, 0.3)
  expect_identical(x$threads, 4L)
  expect_identical(x$time_limit_1, 60L)
  expect_equal(x$gap_1, 0)
  expect_equal(x$gurobi_2, list(Method = 2, NoRelHeurTime = 3600))
})

test_that("short forms", {
  x <- parse_args(c(
    "-d", data_dir, "-o", out_dir, "-g", "0.3", "-v", "A=0.4",
    "-c", "0.1", "-w", "a=-50,b", "-b", "0.5",
    "-t", "2"
  ))
  expect_equal(x$data_dir, data_dir)
  expect_equal(x$out_dir, out_dir)
  expect_equal(x$goals, 0.3)
  expect_equal(x$goal_overrides, c(A = 0.4))
  expect_equal(x$boundary_gap, 0.1)
  expect_equal(x$weights, c("a", "b"))
  expect_equal(x$factors, c(-50, 100))
  expect_equal(x$budget, 0.5)
  expect_identical(x$threads, 2L)
})

test_that("goal overrides", {
  x <- args("--goal_overrides=A=0.3,B=0.5")
  expect_identical(x$goals, "default")
  expect_equal(x$goal_overrides, c(A = 0.3, B = 0.5))
  expect_equal(
    args("--goal_overrides=A=0.3,A=0.5")$goal_overrides, c(A = 0.5)
  )
  x <- args("--goals=0.2", "--goal_overrides=A=0.3")
  expect_equal(x$goals, 0.2)
  expect_equal(x$goal_overrides, c(A = 0.3))
  for (val in c("A", "A=x", "A=0", "A=1.1", "=0.3", "A=0.3,0.2")) {
    expect_error(args(paste0("--goal_overrides=", val)),
                 "bad --goal_overrides entry",
                 label = val)
  }
})

test_that("weights and factors", {
  x <- args("--weights=a,b")
  expect_equal(x$weights, c("a", "b"))
  expect_equal(x$factors, c(100, 100))
  x <- args("--weights=a=20,b=-30,c")
  expect_equal(x$weights, c("a", "b", "c"))
  expect_equal(x$factors, c(20, -30, 100))
  x <- args("--weights=a=20,a=-30")
  expect_equal(x$weights, "a")
  expect_equal(x$factors, -30)
  for (val in c("a=0", "a=101", "a=-101", "a=x", "a=,b", "=50", "a=1=2",
                "a,,b")) {
    expect_error(args(paste0("--weights=", val)), "bad --weights entry",
                 label = val)
  }
  # (optparse strips a trailing "=" from --weights=a=, so only the spaced
  # form reaches the parser with it)
  expect_error(args("-w", "a="), "bad --weights entry")
})

test_that("themes", {
  arg <- function(val) args(paste0("--themes=", val))$themes
  expect_identical(arg("default"), "default")
  expect_identical(arg("NCC SDM, T_A,T_A"), c("NCC SDM", "T_A"))
  # trailing spaces are kept
  expect_identical(arg("NSC SAR , T_A"), c("NSC SAR ", "T_A"))
  for (val in c("none", "a,,b", ",a", "a,none", "default,a")) {
    expect_error(arg(val), "--themes must be", label = val)
  }
})

test_that("includes and excludes", {
  for (name in c("includes", "excludes")) {
    arg <- function(val) args(paste0("--", name, "=", val))[[name]]
    expect_identical(arg("default"), "default", label = name)
    expect_identical(arg("none"), character(0), label = name)
    expect_identical(arg("a"), "a", label = name)
    expect_identical(arg("a, b,a"), c("a", "b"), label = name)
    for (val in c("a,,b", ",a", "a,none", "default,a")) {
      expect_error(arg(val), paste0("--", name, " must be"),
                   label = paste(name, val))
    }
  }
  x <- parse_args(c("-d", data_dir, "-o", out_dir, "-i", "a", "-e", "none"))
  expect_identical(x$includes, "a")
  expect_identical(x$excludes, character(0))
  x <- args("--includes=a", "--excludes=b")
  expect_identical(x$includes, "a")
  expect_identical(x$excludes, "b")
})

test_that("override includes", {
  expect_false(args()$override_includes)
  expect_true(args("--override_includes")$override_includes)
  x <- args("--includes=a", "--excludes=b", "--override_includes")
  expect_true(x$override_includes)
  expect_error(args("--includes=none", "--override_includes"),
               "needs includes and excludes")
  expect_error(args("--excludes=none", "--override_includes"),
               "needs includes and excludes")
})

test_that("logfile and quiet", {
  log <- file.path(root, "logs", "run.log")
  x <- args(paste0("--logfile=", log), "--quiet")
  expect_equal(x$logfile, log)
  expect_true(x$quiet)
  x <- args("-l", log, "-q")
  expect_equal(x$logfile, log)
  expect_true(x$quiet)
  # made absolute
  old_wd <- setwd(root)
  on.exit(setwd(old_wd))
  expect_equal(args("--logfile=run.log")$logfile, file.path(root, "run.log"))
})

test_that("non-numbers are refused", {
  # relies on optparse returning NA for a type = "double" value that isn't
  # a number
  for (name in c(
    "boundary_gap", "budget", "threads", "gap_1", "gap_2",
    "time_limit_1", "time_limit_2"
  )) {
    # optparse also warns "double expected"
    expect_error(suppressWarnings(args(paste0("--", name, "=x"))),
                 "must be a number",
                 label = name)
  }
  expect_error(args("--goals=x"), "--goals must be")
})

test_that("ranges", {
  expect_error(args("--goals=0"), "--goals must be")
  expect_error(args("--goals=1.1"), "--goals must be")
  expect_equal(args("--goals=1")$goals, 1)
  for (name in c("boundary_gap", "gap_1", "gap_2")) {
    expect_error(args(paste0("--", name, "=-0.1")), "at least 0",
                 label = name)
  }
  for (name in c("threads", "time_limit_1", "time_limit_2")) {
    expect_error(args(paste0("--", name, "=0")), "whole number",
                 label = name)
    expect_error(args(paste0("--", name, "=1.5")), "whole number",
                 label = name)
  }
  expect_error(args("--budget=0"), "--budget must be")
  expect_error(args("--budget=1.1"), "--budget must be")
  expect_equal(args("--budget=1")$budget, 1)
  expect_error(args("--gurobi_2=Method"), "bad --gurobi_2 entry")
  expect_error(args("--gurobi_2=Method=x"), "bad --gurobi_2 entry")
})

test_that("combinations", {
  # without clustering there is no second solve
  for (a in c("--gurobi_2=Method=2", "--gap_2=0.1", "--time_limit_2=60")) {
    expect_error(args(a), "need --boundary_gap above 0", label = a)
    expect_error(args("--boundary_gap=0", a), "need --boundary_gap above 0",
                 label = a)
  }
  x <- args("--boundary_gap=0.1", "--gap_2=0.1", "--time_limit_2=60")
  expect_equal(x$gap_2, 0.1)
  expect_identical(x$time_limit_2, 60L)
  cfg <- suppressWarnings(yaml::read_yaml(
    system.file("golem-config.yml", package = "wheretowork")
  ))$default
  expect_equal(args("--boundary_gap=0.1")$gap_2, cfg$solver_gap_2)
})

test_that("required paths", {
  expect_error(
    parse_args(paste0("--out_dir=", out_dir)), "data_dir is required"
  )
  expect_error(
    parse_args(paste0("--data_dir=", data_dir)), "out_dir is required"
  )
  expect_error(
    parse_args(c(
      paste0("--data_dir=", file.path(root, "missing")),
      paste0("--out_dir=", out_dir)
    )),
    "data_dir not found"
  )
})

# write a --config file (YAML text) in its own folder and return its path
config <- function(text, dir = tempfile("config", root)) {
  dir.create(dir, showWarnings = FALSE)
  path <- file.path(dir, "run.yaml")
  writeLines(text, path)
  normalizePath(path, "/")
}

test_that("config settings", {
  path <- config(c(
    paste0("data_dir: ", data_dir),
    "out_dir: out",
    "goals: 0.3",
    "goal_overrides:",
    "  NCC SDM: 0.4",
    "  T_NAT_X y: 0.5",
    "weights:",
    "  a: 50",
    "  b: -50",
    "includes: [i1, i2]",
    "excludes: none",
    "override_includes: false",
    "boundary_gap: 0.1",
    "gurobi_2:",
    "  Method: 2",
    "threads: 4",
    "logfile: run.log",
    "quiet: true"
  ))
  x <- parse_args(character(0), path)
  expect_equal(x$data_dir, data_dir)
  # relative to the config's folder
  expect_equal(x$out_dir, file.path(dirname(path), "out"))
  expect_equal(x$goals, 0.3)
  expect_equal(x$goal_overrides, c("NCC SDM" = 0.4, "T_NAT_X y" = 0.5))
  expect_equal(x$weights, c("a", "b"))
  expect_equal(x$factors, c(50, -50))
  expect_identical(x$includes, c("i1", "i2"))
  expect_identical(x$excludes, character(0))
  expect_false(x$override_includes)
  expect_equal(x$boundary_gap, 0.1)
  expect_equal(x$gurobi_2, list(Method = 2))
  expect_identical(x$threads, 4L)
  expect_equal(x$logfile, file.path(dirname(path), "run.log"))
  expect_true(x$quiet)
  # the command line overrides the file
  x <- parse_args(c(
    "--goals=0.5", "-w", "c", "-t", "2",
    paste0("--out_dir=", out_dir)
  ), path)
  expect_equal(x$goals, 0.5)
  expect_equal(x$weights, "c")
  expect_identical(x$threads, 2L)
  expect_equal(x$out_dir, out_dir)
  expect_equal(x$goal_overrides, c("NCC SDM" = 0.4, "T_NAT_X y" = 0.5))
  # other forms: a list of weight names, comma strings as on the command line
  x <- parse_args(character(0), config(c(
    paste0("data_dir: ", data_dir), paste0("out_dir: ", out_dir),
    "weights: [a, b]", "goal_overrides: A=0.3,B=0.5", "includes: i1"
  )))
  expect_equal(x$factors, c(100, 100))
  expect_equal(x$goal_overrides, c(A = 0.3, B = 0.5))
  expect_identical(x$includes, "i1")
  x <- args(config = config(c("themes:", "  - NCC SDM", "  - T_A")))
  expect_identical(x$themes, c("NCC SDM", "T_A"))
  x <- args(config = config(c("themes:", "  - \"NSC SAR \"", "  - T_A")))
  expect_identical(x$themes, c("NSC SAR ", "T_A"))
  x <- args(config = config("themes: NCC SDM"))
  expect_identical(x$themes, "NCC SDM")
  # an empty file sets nothing
  x <- args(config = config(""))
  expect_identical(x$goals, "default")
})

test_that("config errors", {
  run <- function(...) args(config = config(c(...)))
  expect_error(args(config = file.path(root, "missing.yaml")),
               "config not found")
  expect_error(run("- a", "- b"), "must be a mapping")
  expect_error(run("goal: 0.3"), "unknown settings in config: goal")
  expect_error(run("config: other.yaml"), "unknown settings in config")
  expect_error(run("goals:"), "goals: has no value")
  expect_error(run("threads: two"), "threads: must be a number")
  expect_error(run("threads: [1, 2]"), "threads: must be a number")
  expect_error(run("override_includes: 1"), "must be true or false")
  expect_error(run("quiet: yes please"), "must be true or false")
  expect_error(run("includes:", "  a: 1"), "includes: must be a value or")
  expect_error(run("goal_overrides: [a, b]"), "must be a value or a mapping")
  expect_error(run("goal_overrides:", "  a: [1, 2]"),
               "must map names to single values")
  expect_error(run("goals: [a, b]"), "must be a single value")
  # the file's values go through the same checks as the command line's
  expect_error(run("goals: 2"), "--goals must be")
  expect_error(run("gap_2: 0.1"), "need --boundary_gap above 0")
})

test_that("config files", {
  # none: one run from the command line
  expect_identical(config_files(c("-d", data_dir)), list(NULL))
  expect_identical(config_files("--config=a.yaml"), list("a.yaml"))
  # several: comma-separated, in order, spaces trimmed
  expect_identical(
    config_files(c("--config", "b.yaml, a.yaml", "-t", "2")),
    list("b.yaml", "a.yaml")
  )
  expect_error(config_files("--config="), "--config needs a file path")
  # parse_args() reads only the config it's given, not --config
  path <- config(c(
    paste0("data_dir: ", data_dir), "out_dir: out", "goals: 0.3"
  ))
  x <- args(paste0("--config=", path))
  expect_identical(x$goals, "default")
  x <- args(paste0("--config=", path, ",other.yaml"), config = path)
  expect_equal(x$goals, 0.3)
})

test_that("script logfile", {
  expect_null(script_logfile(c("--config=a.yaml,b.yaml")))
  expect_equal(
    script_logfile(c("--config=a.yaml", "-l", file.path(root, "b.log"))),
    file.path(root, "b.log")
  )
})

test_that("solver", {
  expect_identical(args("--solver=gurobi")$solver, "gurobi")
  x <- args("--solver=cbc")
  expect_identical(x$solver, "cbc")
  expect_null(x$threads)
  expect_equal(x$gurobi_2, list())
  expect_error(args("--solver=CBC"), "--solver must be gurobi or cbc")
  # cbc takes no Gurobi arguments
  for (a in c("--threads=1", "--gurobi_2=Method=2")) {
    expect_error(args("--solver=cbc", "--boundary_gap=0.1", a),
                 "need --solver=gurobi", label = a)
  }
  path <- config(c("solver: cbc", "threads: 2"))
  expect_error(args(config = path), "--threads need --solver=gurobi")
  expect_identical(args("--solver=gurobi", config = path)$threads, 2L)
})
