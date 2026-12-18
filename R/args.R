# The script's command-line parser (optparse).
#
# Returns an optparse OptionParser.
wtw_parser <- function() {
  option <- optparse::make_option
  optparse::OptionParser(
    usage = paste(
      "Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]\n",
      "      Rscript wtw_solve.R --config=FILE[,FILE...] [options]"
    ),
    option_list = list(
      option("--config",
        type = "character",
        help = paste(
          "A YAML file of settings for this run, with these options' long",
          "names as keys (e.g. boundary_gap: 0.1). goal_overrides, weights",
          "and gurobi_2 can be mappings (NAME: value), and themes, weights,",
          "includes and excludes lists of names. Relative paths in it are",
          "relative to its folder. Options given here override its settings.",
          "Several comma-separated files make a batch: one run per file, in",
          "order, as if the script were called once per file. A run that fails",
          "is logged and the next one runs"
        )
      ),
      option(c("-d", "--data_dir"),
        type = "character",
        help = paste(
          "Required, here or in --config: the project's wtw/ directory path.",
          "Sparse project: containing layers.csv, boundary.rds,",
          "planning_units.tif, pu_cells.rds, .rds sparse matrix files.",
          "Standard project: containing one .yaml configuration file and the",
          "spatial, attribute and boundary files it names. In a standard",
          "project, layer names are the .yaml file's variable index, not its",
          "display names, wherever layers.csv names are mentioned below"
        )
      ),
      option(c("-o", "--out_dir"),
        type = "character",
        help = "Required, here or in --config: output directory path"
      ),
      option("--themes",
        type = "character",
        help = paste(
          "Themes to switch on. \"default\": all, or those enabled in",
          "a standard project's .yaml file. Or",
          "comma-separated names of theme layers, whole themes or both, as in",
          "layers.csv's name or theme column (e.g.",
          "\"NCC SDM,T_NAT_ECCC_CH_END_COSEWIC_1022\"): only those. Quote the",
          "value when a name has spaces. The others are switched off, as in",
          "the app: they have no goal, but their coverage is still reported",
          "and they still influence clustering [default: default]"
        )
      ),
      option(c("-g", "--goals"),
        type = "character",
        help = paste(
          "Theme layer goals, as proportions. \"default\": WTW project",
          "defaults as set by wtw-data-prep2 step 04 (species = Goal in",
          "WTW_NAT_SPECIES_METADATA.xlsx, habitat = 0.2), from layers.csv's",
          "goal column or a standard project's .yaml file. Or a",
          "single value: that goal for every theme layer. Layers whose goal",
          "is 0 are switched off [default: default]"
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
          "Extra cost allowed for clustering, as a proportion. 0 =",
          "cost-only solve only, as in the app: spatial clustering starts",
          "switched off [default: 0]"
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
          "sizes matter [default: none = uniform cost]"
        )
      ),
      option(c("-i", "--includes"),
        type = "character",
        help = paste(
          "Include layers to switch on (locked in). \"default\": all,",
          "or those enabled in a standard project's .yaml file.",
          "\"none\": no includes. Or comma-separated layer names, as in",
          "layers.csv: only those [default: default]"
        )
      ),
      option(c("-e", "--excludes"),
        type = "character",
        help = paste(
          "Exclude layers to switch on (locked out). \"default\": all,",
          "or those enabled in a standard project's .yaml file.",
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
          "Area budget as a proportion (0-1) of the total",
          "area of all planning units. Uses WTW's min_shortfall_result()",
          "(soft goals: maximise goal coverage within the budget) instead",
          "of min_set_result(). Must exceed the locked-in share",
          "[default: none = min set]"
        )
      ),
      option("--solver",
        type = "character",
        help = paste(
          "The solver: gurobi or cbc. gurobi needs the gurobi R package",
          "(from the Gurobi installation); cbc takes no --threads or",
          "--gurobi_2 [default: gurobi]"
        )
      ),
      option(c("-t", "--threads"),
        type = "double",
        help = paste(
          "--solver=gurobi only: Gurobi threads; more than 8 will not be",
          "used [default: 1]"
        )
      ),
      option("--gurobi_2",
        type = "character",
        help = paste(
          "--solver=gurobi and --boundary_gap above 0 only: extra Gurobi",
          "parameters for the clustering (second) solve, as comma-separated",
          "Name=value, e.g.",
          "--gurobi_2=Method=2,NoRelHeurTime=3600. Changes which solution a",
          "time-limited solve returns [default: none = Gurobi's defaults]"
        )
      ),
      option("--gap_1",
        type = "double",
        help = paste(
          "Optimality gap, first solve [default: from golem-config.yml]"
        )
      ),
      option("--gap_2",
        type = "double",
        help = paste(
          "Optimality gap, second solve (--boundary_gap above 0 only)",
          "[default: from golem-config.yml]"
        )
      ),
      option("--time_limit_1",
        type = "double",
        help = "Time limit in seconds, first solve [default: no limit]"
      ),
      option("--time_limit_2",
        type = "double",
        help = paste(
          "Time limit in seconds, second solve (--boundary_gap above 0",
          "only) [default: no limit]"
        )
      ),
      option("--cache_dir",
        type = "character",
        help = paste(
          "cachem::cache_disk() folder, so runs with the same",
          "goals/weights/includes reuse one cost-only solution"
        )
      ),
      option(c("-l", "--logfile"),
        type = "character",
        help = paste(
          "Path of a log file for this run: the script's messages (Gurobi's",
          "log goes to gurobi.log in --out_dir), written whether or not",
          "--quiet is given. Replaced",
          "if it exists; its folder is created if missing. Given here with",
          "a batch: replaced when the script starts, and every run appends",
          "to it. Set in config files instead: each run replaces its own",
          "[default: none]"
        )
      ),
      option(c("-q", "--quiet"),
        action = "store_true",
        help = paste(
          "Print nothing but errors to the console (no script messages or",
          "solver log). --logfile and gurobi.log are still written"
        )
      )
    )
  )
}

# The --config files to run, one run each.
#
# args: character vector of arguments (commandArgs(TRUE))
#
# --help prints the help and quits here.
#
# Returns a list: the paths given to --config (comma-separated), in order,
# or list(NULL) without --config (one run from the command line alone).
config_files <- function(args) {
  cli <- optparse::parse_args(wtw_parser(), args)
  if (is.null(cli$config)) {
    return(list(NULL))
  }
  paths <- trimws(strsplit(cli$config, ",")[[1]])
  if (!length(paths)) stop("--config needs a file path")
  as.list(paths)
}

# The --logfile given on the command line: the script's log, started once
# for every run (a logfile set only in a config file is started by its run).
#
# args: character vector of arguments (commandArgs(TRUE))
#
# Returns the absolute path, or NULL without --logfile.
script_logfile <- function(args) {
  cli <- optparse::parse_args(wtw_parser(), args)
  if (is.null(cli$logfile)) {
    return(NULL)
  }
  absolute_path(cli$logfile)
}

# Parse and validate the script's command-line arguments for one run.
#
# args: character vector of arguments (commandArgs(TRUE))
# config: one YAML file of settings for the run (see read_config()), from
#   config_files(), or NULL for none. --config in args is not read here.
#
# Options given on the command line override the file's settings, which
# override the defaults.
#
# gap_1 and gap_2 default to solver_gap_1 and solver_gap_2 in the installed
# wheretowork's golem-config.yml.
#
# Arguments that would be ignored are refused: without clustering
# (boundary_gap 0), gurobi_2, gap_2 and time_limit_2; with solver cbc,
# threads and gurobi_2.
#
# Returns a named list of typed values. Unset optional values are NULL
# (budget, time_limit_1, time_limit_2, cache_dir, logfile), as is gap_2
# without clustering and threads with solver cbc. solver is "gurobi" or
# "cbc". themes is "default" (those enabled) or a
# character vector of theme layer and theme names. goals is "default" or a
# number; goal_overrides is a named numeric vector of layer or theme goals
# (empty when none). includes and excludes are "default" (those
# enabled) or a character vector of layer names (empty for none);
# override_includes and quiet are TRUE or FALSE. Paths are absolute.
parse_args <- function(args, config = NULL) {
  parser <- wtw_parser()
  # settings: the defaults, then the config file's, then the command line's
  # (an option left out is missing from optparse's list)
  cli <- optparse::parse_args(parser, args)
  cli$help <- NULL
  keys <- setdiff(
    vapply(parser@options, function(o) o@dest, character(1)),
    c("help", "config")
  )
  from_file <- if (is.null(config)) list() else read_config(config, keys)
  cli$config <- NULL
  defaults <- list(
    themes = "default", goals = "default", includes = "default",
    excludes = "default", boundary_gap = 0, solver = "gurobi",
    override_includes = FALSE, quiet = FALSE
  )
  opt <- utils::modifyList(utils::modifyList(defaults, from_file), cli)

  # numbers: optparse returns NA for a value that isn't a number
  for (name in c(
    "boundary_gap", "budget", "threads", "gap_1", "gap_2",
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
  if (!opt$solver %in% c("gurobi", "cbc")) {
    stop("--solver must be gurobi or cbc")
  }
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
  # (a repeated name is kept once). trim: the side(s) to trim spaces from
  layer_names <- function(name, trim = "both") {
    val <- opt[[name]]
    if (val %in% c("default", "none")) {
      return(if (val == "none") character(0) else val)
    }
    out <- trimws(strsplit(val, ",")[[1]], trim)
    invalid_names <- !length(out) || any(!nzchar(out)) ||
      any(out %in% c("default", "none"))
    if (invalid_names) {
      stop(
        "--", name, " must be default, none, or comma-separated layer names"
      )
    }
    unique(out)
  }
  if (identical(opt$themes, "none")) {
    stop("--themes must be default or comma-separated layer or theme names")
  }
  # (a theme name can end in a space, kept as in --goal_overrides)
  themes <- layer_names("themes", trim = "left")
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
  # (wheretowork skips the clustering solve below 1e-5)
  if (boundary_gap < 1e-5) {
    refuse(
      given(c("gurobi_2", "gap_2", "time_limit_2")),
      "need --boundary_gap above 0 (no clustering solve without it)"
    )
    gap_2 <- NULL
  }
  if (opt$solver == "cbc") {
    refuse(given(c("threads", "gurobi_2")), "need --solver=gurobi")
  } else {
    threads <- threads %||% 1L
  }

  # paths
  if (is.null(opt$data_dir)) stop("--data_dir is required")
  if (!dir.exists(opt$data_dir)) stop("data_dir not found: ", opt$data_dir)
  data_dir <- normalizePath(opt$data_dir, "/")
  if (is.null(opt$out_dir)) stop("--out_dir is required")
  out_dir <- absolute_path(opt$out_dir)
  cache_dir <- NULL
  if (!is.null(opt$cache_dir)) {
    cache_dir <- absolute_path(opt$cache_dir)
  }
  logfile <- NULL
  if (!is.null(opt$logfile)) {
    logfile <- absolute_path(opt$logfile)
  }

  list(
    data_dir = data_dir, out_dir = out_dir,
    themes = themes, goals = goals, goal_overrides = goal_overrides,
    boundary_gap = boundary_gap,
    weights = weights, factors = factors,
    includes = includes, excludes = excludes,
    override_includes = opt$override_includes,
    solver = opt$solver, threads = threads, budget = budget,
    gurobi_2 = gurobi_2,
    gap_1 = gap_1, gap_2 = gap_2,
    time_limit_1 = time_limit_1, time_limit_2 = time_limit_2,
    cache_dir = cache_dir,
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
    "boundary_gap", "budget", "threads", "gap_1", "gap_2",
    "time_limit_1", "time_limit_2"
  )
  paths <- c("data_dir", "out_dir", "cache_dir", "logfile")
  pairs <- c("goal_overrides", "weights", "gurobi_2")
  lists <- c("themes", "weights", "includes", "excludes")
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
