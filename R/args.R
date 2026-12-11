# Parse and validate the script's command-line arguments (optparse).
#
# args: character vector of arguments (commandArgs(TRUE))
#
# Settings can also come from a --config YAML file (see read_config()).
# Options given on the command line override the file's settings, which
# override the defaults.
#
# gap_1 and gap_2 default to solver_gap_1 and solver_gap_2 in the installed
# wheretowork's golem-config.yml.
#
# --formulation=single is not implemented: its arguments are checked, then
# parse_args() stops.
#
# Arguments the chosen formulation would ignore are refused: with two_stage,
# penalty and start_solution, and without clustering (boundary_gap 0) gurobi_2,
# gap_2 and time_limit_2; with single, boundary_gap, weights, budget,
# gurobi_2, gap_1, time_limit_1 and cache_dir.
#
# Returns a named list of typed values. Unset optional values are NULL
# (budget, time_limit_1, time_limit_2, cache_dir, start_solution, logfile),
# as are values the formulation doesn't use (two_stage: penalty, and gap_2
# without clustering; single: boundary_gap, gap_1). goals is
# "default" or a number; goal_overrides is a named numeric vector of
# layer or theme goals (empty when none). includes and excludes are "default"
# (all of the project's) or a character vector of layer names (empty for
# none); override_includes and quiet are TRUE or FALSE. Paths are absolute.
parse_args <- function(args) {
  option <- optparse::make_option
  parser <- optparse::OptionParser(
    usage = paste(
      "Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]\n",
      "      Rscript wtw_solve.R --config=FILE [options]"
    ),
    option_list = list(
      option("--config",
        type = "character",
        help = paste(
          "A YAML file of settings for this run, with these options' long",
          "names as keys (e.g. boundary_gap: 0.1). goal_overrides, weights",
          "and gurobi_2 can be mappings (NAME: value), and weights, includes",
          "and excludes lists of names. Relative paths in it are relative to",
          "its folder. Options given here override its settings"
        )
      ),
      option(c("-d", "--data_dir"),
        type = "character",
        help = paste(
          "Required, here or in --config: the sparse project's wtw/ directory",
          "path (containing layers.csv, boundary.rds, planning_units.tif,",
          "pu_cells.rds, .rds sparse matrix files)"
        )
      ),
      option(c("-o", "--out_dir"),
        type = "character",
        help = "Required, here or in --config: output directory path"
      ),
      option("--formulation",
        type = "character",
        help = paste(
          "two_stage: as in WTW, a solve without clustering, then a",
          "clustering solve. single: one prioritizr solve, min set +",
          "boundary penalties (uniform cost only), warm-started from",
          "--start_solution [default: two_stage]"
        )
      ),
      option(c("-g", "--goals"),
        type = "character",
        help = paste(
          "Theme layer goals, as proportions. \"default\": WTW project",
          "defaults as set by wtw-data-prep2 step 04 (species = Goal in",
          "WTW_NAT_SPECIES_METADATA.xlsx, habitat = 0.2), from layers.csv's",
          "goal column: the goals of the standard project's config. Or a",
          "single value: that goal for every theme layer [default: default]"
        )
      ),
      option(c("-v", "--goal_overrides"),
        type = "character",
        help = paste(
          "Comma-separated NAME=value goals, as proportions, for theme",
          "layers or whole themes, with names as in layers.csv's name or",
          "theme column (e.g. \"NCC SDM=0.3,NAME_1=0.5\"). Quote the value",
          "when a theme or layer name has spaces, as the NCC SDM layers do",
          "(e.g. \"T_NAT_NCC_SDM_Accipiter cooperii=0.5\"). They replace the",
          "--goals goals of those layers. A layer named takes priority over",
          "its theme [default: none]"
        )
      ),
      option(c("-c", "--boundary_gap"),
        type = "double",
        help = paste(
          "two_stage only: extra cost allowed for clustering, as a",
          "proportion. 0 = cost-only solve only, as in the app: spatial",
          "clustering starts switched off [default: 0]"
        )
      ),
      option(c("-p", "--penalty"),
        type = "double",
        help = paste(
          "single only: boundary penalty per km of exposed edge, in units of",
          "one planning unit's cost (cost = 1 per unit) [default: 0.25]"
        )
      ),
      option(c("-w", "--weights"),
        type = "character",
        help = paste(
          "Comma-separated weight layers to switch on, as NAME or",
          "NAME=factor, with layer names as in layers.csv (e.g.",
          "W_NAT_KBA_Percent=100,W_NAT_HFI=-50). Factors are -100 to 100",
          "and not 0; a name without one gets 100. Positive: higher values",
          "are preferred (lower cost); negative: higher values are avoided",
          "(higher cost). As in the app, only the sign and the relative",
          "sizes matter. two_stage only [default: none = uniform cost]"
        )
      ),
      option(c("-i", "--includes"),
        type = "character",
        help = paste(
          "Include layers to switch on (locked in). \"default\": all of the",
          "project's includes, as in the standard project's config.",
          "\"none\": no includes. Or comma-separated layer names, as in",
          "layers.csv: only those [default: default]"
        )
      ),
      option(c("-e", "--excludes"),
        type = "character",
        help = paste(
          "Exclude layers to switch on (locked out). \"default\": all of the",
          "project's excludes, as in the standard project's config.",
          "\"none\": no excludes. Or comma-separated layer names, as in",
          "layers.csv: only those [default: default]"
        )
      ),
      option("--override_includes",
        action = "store_true",
        help = paste(
          "Where includes and excludes overlap, excludes win (WTW's",
          "\"Override includes\"). Without it, includes win, as in the app",
          "by default"
        )
      ),
      option(c("-b", "--budget"),
        type = "double",
        help = paste(
          "two_stage only: area budget as a proportion (0-1) of the total",
          "area of all planning units. Uses WTW's min_shortfall_result()",
          "(soft goals: maximise goal coverage within the budget) instead",
          "of min_set_result(). Must exceed the locked-in share",
          "[default: none = min set]"
        )
      ),
      option(c("-t", "--threads"),
        type = "double",
        help = "Gurobi threads; more than 8 will not be used [default: 1]"
      ),
      option("--gurobi_2",
        type = "character",
        help = paste(
          "two_stage with --boundary_gap above 0 only: extra Gurobi",
          "parameters for the clustering (second) solve, as comma-separated",
          "Name=value, e.g.",
          "--gurobi_2=Method=2,NoRelHeurTime=3600. Changes which solution a",
          "time-limited solve returns [default: none = Gurobi's defaults]"
        )
      ),
      option("--gap_1",
        type = "double",
        help = paste(
          "two_stage only: optimality gap, first solve",
          "[default: from golem-config.yml]"
        )
      ),
      option("--gap_2",
        type = "double",
        help = paste(
          "Optimality gap, second solve (two_stage with --boundary_gap above",
          "0), or the single solve [default: from golem-config.yml]"
        )
      ),
      option("--time_limit_1",
        type = "double",
        help = paste(
          "two_stage only: time limit in seconds, first solve",
          "[default: no limit]"
        )
      ),
      option("--time_limit_2",
        type = "double",
        help = paste(
          "Time limit in seconds, second solve (two_stage with",
          "--boundary_gap above 0), or the single solve [default: no limit]"
        )
      ),
      option("--cache_dir",
        type = "character",
        help = paste(
          "two_stage only: cachem::cache_disk() folder, so runs with the",
          "same goals/weights/includes reuse one cost-only solution"
        )
      ),
      option("--start_solution",
        type = "character",
        help = paste(
          "single only: Path to a .rds of a solution vector to",
          "warm-start from"
        )
      ),
      option(c("-l", "--logfile"),
        type = "character",
        help = paste(
          "Path of a log file for this run: the script's messages and",
          "Gurobi's log, written whether or not --quiet is given. Replaced",
          "if it exists; its folder is created if missing [default: none]"
        )
      ),
      option(c("-q", "--quiet"),
        action = "store_true",
        help = paste(
          "Print nothing but errors to the console (no script messages or",
          "Gurobi log). --logfile is still written"
        )
      )
    )
  )
  # settings: the defaults, then --config's, then the command line's (an
  # option left out is missing from optparse's list)
  cli <- optparse::parse_args(parser, args)
  cli$help <- NULL
  keys <- setdiff(
    vapply(parser@options, function(o) o@dest, character(1)),
    c("help", "config")
  )
  from_file <- if (is.null(cli$config)) {
    list()
  } else {
    read_config(cli$config, keys)
  }
  cli$config <- NULL
  defaults <- list(
    formulation = "two_stage", goals = "default", includes = "default",
    excludes = "default", threads = 1, override_includes = FALSE,
    quiet = FALSE
  )
  opt <- utils::modifyList(utils::modifyList(defaults, from_file), cli)

  # numbers: optparse returns NA for a value that isn't a number
  for (name in c(
    "boundary_gap", "penalty", "budget", "threads", "gap_1", "gap_2",
    "time_limit_1", "time_limit_2"
  )) {
    if (!is.null(opt[[name]]) && is.na(opt[[name]])) {
      stop("--", name, " must be a number")
    }
  }
  # a whole number of at least 1, or NULL when unset
  whole <- function(name) {
    val <- opt[[name]]
    if (is.null(val)) {
      return(NULL)
    }
    if (val != round(val) || val < 1 || val > .Machine$integer.max) {
      stop("--", name, " must be a whole number of at least 1")
    }
    as.integer(val)
  }
  at_least_0 <- function(name, val) {
    if (!is.null(val) && val < 0) stop("--", name, " must be at least 0")
    val
  }

  # choices
  if (!opt$formulation %in% c("two_stage", "single")) {
    stop("--formulation must be two_stage or single")
  }
  two_stage <- opt$formulation == "two_stage"

  # goals: a proportion in (0, 1], or "default"
  is_prop <- function(x) !is.na(x) && x > 0 && x <= 1
  goals <- opt$goals
  if (!identical(goals, "default")) {
    goals <- suppressWarnings(as.numeric(goals))
    if (!is_prop(goals)) {
      stop("--goals must be a proportion in (0, 1], or default")
    }
  }

  # goal_overrides: A=0.3,B=0.5 -> c(A = 0.3, B = 0.5); a repeated name:
  # the last wins
  goal_overrides <- numeric(0)
  if (!is.null(opt$goal_overrides)) {
    for (p in strsplit(opt$goal_overrides, ",")[[1]]) {
      kv <- strsplit(trimws(p), "=", fixed = TRUE)[[1]]
      val <- suppressWarnings(as.numeric(kv[2]))
      if (length(kv) != 2 || !nzchar(kv[1]) || !is_prop(val)) {
        stop(
          "bad --goal_overrides entry: ", p,
          " (NAME=value, the value a proportion in (0, 1])"
        )
      }
      goal_overrides[kv[1]] <- val
    }
  }

  boundary_gap <- at_least_0("boundary_gap", opt$boundary_gap)
  penalty <- at_least_0("penalty", opt$penalty)
  threads <- whole("threads")

  # Method=2,NoRelHeurTime=3600 -> list(Method = 2, NoRelHeurTime = 3600)
  gurobi_2 <- list()
  if (!is.null(opt$gurobi_2)) {
    for (p in strsplit(opt$gurobi_2, ",")[[1]]) {
      kv <- strsplit(trimws(p), "=", fixed = TRUE)[[1]]
      val <- suppressWarnings(as.numeric(kv[2]))
      if (length(kv) != 2 || is.na(val)) stop("bad --gurobi_2 entry: ", p)
      gurobi_2[[kv[1]]] <- val
    }
  }

  budget <- opt$budget
  if (!is.null(budget) && !(budget > 0 && budget <= 1)) {
    stop("--budget must be a proportion in (0, 1]")
  }

  cfg <- suppressWarnings(
    yaml::read_yaml(
      system.file("golem-config.yml", package = "wheretowork", mustWork = TRUE)
    )$default
  )
  gap_1 <- at_least_0("gap_1", if (is.null(opt$gap_1)) {
    cfg$solver_gap_1
  } else {
    opt$gap_1
  })
  gap_2 <- at_least_0("gap_2", if (is.null(opt$gap_2)) {
    cfg$solver_gap_2
  } else {
    opt$gap_2
  })
  time_limit_1 <- whole("time_limit_1")
  time_limit_2 <- whole("time_limit_2")

  # weights: A=50,B -> weights c("A", "B"), factors c(50, 100); a name
  # without a factor: 100; a repeated name: the last wins
  w <- numeric(0)
  if (!is.null(opt$weights)) {
    for (p in strsplit(opt$weights, ",")[[1]]) {
      # (strsplit drops a trailing empty field: "A=" gives "A")
      has_factor <- grepl("=", p, fixed = TRUE)
      kv <- strsplit(trimws(p), "=", fixed = TRUE)[[1]]
      val <- if (has_factor) suppressWarnings(as.numeric(kv[2])) else 100
      invalid_entry <- length(kv) != 1 + has_factor || !nzchar(kv[1]) ||
        is.na(val) || val == 0 || abs(val) > 100
      if (invalid_entry) {
        stop(
          "bad --weights entry: ", p,
          " (NAME or NAME=factor, the factor -100 to 100 and not 0)"
        )
      }
      w[kv[1]] <- val
    }
  }
  weights <- names(w)
  if (is.null(weights)) weights <- character(0)
  factors <- unname(w)

  # includes and excludes: "default", "none" -> character(0), or layer names
  # (a repeated name is kept once)
  layer_names <- function(name) {
    val <- opt[[name]]
    if (val %in% c("default", "none")) {
      return(if (val == "none") character(0) else val)
    }
    out <- trimws(strsplit(val, ",")[[1]])
    invalid_names <- !length(out) || any(!nzchar(out)) ||
      any(out %in% c("default", "none"))
    if (invalid_names) {
      stop(
        "--", name, " must be default, none, or comma-separated layer names"
      )
    }
    unique(out)
  }
  includes <- layer_names("includes")
  excludes <- layer_names("excludes")
  # (no overlap without includes or excludes)
  missing_layers <- !length(includes) || !length(excludes)
  if (opt$override_includes && missing_layers) {
    stop("--override_includes needs includes and excludes (not none)")
  }

  # combinations: refuse arguments that would be ignored
  given <- function(names) {
    names[!vapply(names, function(n) is.null(opt[[n]]), logical(1))]
  }
  refuse <- function(names, why) {
    if (length(names)) stop(paste0("--", names, collapse = ", "), " ", why)
  }
  if (two_stage) {
    refuse(
      given(c("penalty", "start_solution")), "can't be used with two_stage"
    )
    # (wheretowork skips the clustering solve below 1e-5)
    clustering <- !is.null(boundary_gap) && boundary_gap >= 1e-5
    if (!clustering) {
      refuse(
        given(c("gurobi_2", "gap_2", "time_limit_2")),
        "need --boundary_gap above 0 (no clustering solve without it)"
      )
    }
  } else {
    refuse(
      given(c(
        "boundary_gap", "weights", "budget", "gurobi_2", "gap_1",
        "time_limit_1", "cache_dir"
      )),
      "can't be used with --formulation=single"
    )
  }
  # defaults, and NULL for values the formulation doesn't use
  if (two_stage) {
    if (is.null(boundary_gap)) boundary_gap <- 0
    if (!clustering) gap_2 <- NULL
  } else {
    if (is.null(penalty)) penalty <- 0.25
    gap_1 <- NULL
  }

  # paths
  if (is.null(opt$data_dir)) stop("--data_dir is required")
  if (!dir.exists(opt$data_dir)) stop("data_dir not found: ", opt$data_dir)
  data_dir <- normalizePath(opt$data_dir, "/")
  if (is.null(opt$out_dir)) stop("--out_dir is required")
  out_dir <- normalizePath(opt$out_dir, "/", mustWork = FALSE)
  cache_dir <- NULL
  if (!is.null(opt$cache_dir)) {
    cache_dir <- normalizePath(opt$cache_dir, "/", mustWork = FALSE)
  }
  start_solution <- NULL
  if (!is.null(opt$start_solution)) {
    if (!file.exists(opt$start_solution)) {
      stop("start_solution not found: ", opt$start_solution)
    }
    start_solution <- normalizePath(opt$start_solution, "/")
  }
  logfile <- NULL
  if (!is.null(opt$logfile)) {
    logfile <- normalizePath(opt$logfile, "/", mustWork = FALSE)
  }

  # single is being tested outside this script, and may be dropped
  if (!two_stage) stop("--formulation=single: Not implemented")

  list(
    data_dir = data_dir, out_dir = out_dir,
    formulation = opt$formulation,
    goals = goals, goal_overrides = goal_overrides,
    boundary_gap = boundary_gap, penalty = penalty,
    weights = weights, factors = factors,
    includes = includes, excludes = excludes,
    override_includes = opt$override_includes,
    threads = threads, budget = budget, gurobi_2 = gurobi_2,
    gap_1 = gap_1, gap_2 = gap_2,
    time_limit_1 = time_limit_1, time_limit_2 = time_limit_2,
    cache_dir = cache_dir, start_solution = start_solution,
    logfile = logfile, quiet = opt$quiet
  )
}

# Read a --config YAML file into the values parse_args() would get from the
# command line: scalars as they are, lists of names joined with ",", and
# mappings as NAME=value joined with ",". Relative paths are made relative
# to the file's folder.
#
# path: the YAML file
# keys: the options' names (the keys allowed)
#
# Returns a named list of option values.
read_config <- function(path, keys) {
  if (!file.exists(path)) stop("config not found: ", path)
  x <- yaml::read_yaml(path)
  if (is.null(x)) {
    return(list())
  }
  if (!is.list(x) || is.null(names(x)) || any(!nzchar(names(x)))) {
    stop("config must be a mapping of option names to values: ", path)
  }
  unknown <- setdiff(names(x), keys)
  if (length(unknown)) {
    stop("unknown settings in config: ", paste(unknown, collapse = ", "))
  }
  base <- dirname(normalizePath(path, "/"))
  numbers <- c(
    "boundary_gap", "penalty", "budget", "threads", "gap_1", "gap_2",
    "time_limit_1", "time_limit_2"
  )
  paths <- c("data_dir", "out_dir", "cache_dir", "start_solution", "logfile")
  pairs <- c("goal_overrides", "weights", "gurobi_2")
  lists <- c("weights", "includes", "excludes")
  out <- list()
  for (name in names(x)) {
    val <- x[[name]]
    scalar <- !is.list(val) && length(val) == 1 && is.null(names(val))
    if (is.null(val)) config_error(name, "has no value")
    if (name %in% c("override_includes", "quiet")) {
      if (!scalar || !is.logical(val) || is.na(val)) {
        config_error(name, "must be true or false")
      }
    } else if (name %in% numbers) {
      if (!scalar || !is.numeric(val)) config_error(name, "must be a number")
    } else if (scalar) {
      val <- as.character(val)
      if (name %in% paths) {
        val <- path.expand(val)
        if (!grepl("^([A-Za-z]:)?[/\\\\]", val)) val <- file.path(base, val)
      }
    } else if (name %in% pairs && is.list(val) && !is.null(names(val))) {
      ok <- vapply(
        val, function(v) !is.list(v) && length(v) == 1, logical(1)
      )
      if (!all(ok) || any(!nzchar(names(val)))) {
        config_error(name, "must map names to single values")
      }
      val <- paste0(names(val), "=", unlist(val), collapse = ",")
    } else if (name %in% lists && !is.list(val) && is.character(val)) {
      val <- paste(val, collapse = ",")
    } else {
      config_error(name, if (name %in% pairs && name %in% lists) {
        "must be a value, a list of names or a mapping"
      } else if (name %in% pairs) {
        "must be a value or a mapping"
      } else if (name %in% lists) {
        "must be a value or a list of names"
      } else {
        "must be a single value"
      })
    }
    out[[name]] <- val
  }
  out
}

# Stop with an error about a --config setting.
#
# name: the setting's name
# what: what is wrong with it
config_error <- function(name, what) stop("config ", name, ": ", what)
