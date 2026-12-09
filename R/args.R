# Parse and validate the script's command-line arguments (optparse).
#
# args: character vector of arguments (commandArgs(TRUE))
#
# gap_1 and gap_2 default to solver_gap_1 and solver_gap_2 in the installed
# wheretowork's golem-config.yml.
#
# Returns a named list of typed values. Unset optional values are NULL
# (budget, time_limit_1, time_limit_2, cache_dir, start). goal is a number,
# or "default". Paths are absolute.
parse_args <- function(args) {
  option <- optparse::make_option
  parser <- optparse::OptionParser(
    usage = "Rscript wtw_solve.R --data_dir=DIR --out_dir=DIR [options]",
    option_list = list(
      option("--data_dir",
        type = "character",
        help = paste(
          "Required: the sparse project's wtw/ folder (groups.csv,",
          "layers.csv, boundary.rds, planning_units.tif, group .rds files)"
        )
      ),
      option("--out_dir",
        type = "character",
        help = paste(
          "Required: output folder. Must be outside data_dir, which is",
          "never written to"
        )
      ),
      option("--formulation",
        type = "character", default = "two_stage",
        help = paste(
          "two_stage: WTW's min_set_result(), cost-only solve then",
          "clustering solve. single: one prioritizr solve, min set +",
          "boundary penalties (uniform cost only), warm-started from",
          "--start [default %default]"
        )
      ),
      option("--goal",
        type = "character", default = "0.2",
        help = paste(
          "Goal for every theme layer, as a proportion, or \"default\":",
          "WTW project defaults as set by wtw-data-prep2 step 04 (species =",
          "Goal in WTW_NAT_SPECIES_METADATA.xlsx, habitat = 0.2), from",
          "layers.csv's goal column: the goals of the standard project's",
          "config [default %default]"
        )
      ),
      option("--boundary_gap",
        type = "double", default = 0,
        help = paste(
          "two_stage: extra cost allowed for clustering, as a proportion.",
          "0 = cost-only solve only, as in the app: spatial clustering",
          "starts switched off [default %default]"
        )
      ),
      option("--penalty",
        type = "double", default = 0.25,
        help = paste(
          "single: boundary penalty per km of exposed edge, in units of one",
          "planning unit's cost (cost = 1 per unit) [default %default]"
        )
      ),
      option("--weights",
        type = "character",
        help = paste(
          "Comma-separated weight layer names to switch on, as in",
          "layers.csv (e.g. W_NAT_KBA_Percent). two_stage only",
          "[default: none = uniform cost]"
        )
      ),
      option("--factors",
        type = "character",
        help = paste(
          "Comma-separated weight factors, -100 to 100 and not 0, in the",
          "same order as --weights, or one value for all. Positive: higher",
          "values are preferred (lower cost); negative: higher values are",
          "avoided (higher cost). As in the app, only the sign and the",
          "relative sizes matter [default: 100]"
        )
      ),
      option("--budget",
        type = "double",
        help = paste(
          "two_stage only: area budget as a proportion (0-1) of the total",
          "area of all planning units. Uses WTW's min_shortfall_result()",
          "(soft goals: maximise goal coverage within the budget) instead",
          "of min_set_result(). Must exceed the locked-in share",
          "[default: none = min set]"
        )
      ),
      option("--threads",
        type = "double", default = 1,
        help = "Gurobi threads; more than 8 will not be used [default %default]"
      ),
      option("--gurobi_2",
        type = "character",
        help = paste(
          "two_stage only: extra Gurobi parameters for the clustering",
          "(second) solve, as comma-separated Name=value, e.g.",
          "--gurobi_2=Method=2,NoRelHeurTime=3600. Changes which solution a",
          "time-limited solve returns [default: none = Gurobi's defaults]"
        )
      ),
      option("--gap_1",
        type = "double",
        help = "Optimality gap, first solve [default: from golem-config.yml]"
      ),
      option("--gap_2",
        type = "double",
        help = paste(
          "Optimality gap, second solve; single uses gap_2",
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
          "Time limit in seconds, second solve; single uses time_limit_2",
          "[default: no limit]"
        )
      ),
      option("--cache_dir",
        type = "character",
        help = paste(
          "two_stage: cachem::cache_disk() folder, so runs with the same",
          "goals/weights/includes reuse one cost-only solution"
        )
      ),
      option("--start",
        type = "character",
        help = "single: .rds of a solution vector to warm-start from"
      )
    )
  )
  opt <- optparse::parse_args(parser, args)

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

  # goal: a proportion in (0, 1], or "default"
  goal <- opt$goal
  if (!identical(goal, "default")) {
    goal <- suppressWarnings(as.numeric(goal))
    if (is.na(goal) || !(goal > 0 && goal <= 1)) {
      stop("--goal must be a proportion in (0, 1], or default")
    }
  }

  boundary_gap <- at_least_0("boundary_gap", opt$boundary_gap)
  penalty <- at_least_0("penalty", opt$penalty)
  threads <- whole("threads")

  # Method=2,NoRelHeurTime=3600 -> list(Method = 2, NoRelHeurTime = 3600)
  gurobi_2 <- list()
  if (!is.null(opt$gurobi_2)) {
    if (!two_stage) stop("--gurobi_2 needs two_stage")
    for (p in strsplit(opt$gurobi_2, ",")[[1]]) {
      kv <- strsplit(trimws(p), "=", fixed = TRUE)[[1]]
      val <- suppressWarnings(as.numeric(kv[2]))
      if (length(kv) != 2 || is.na(val)) stop("bad --gurobi_2 entry: ", p)
      gurobi_2[[kv[1]]] <- val
    }
  }

  budget <- opt$budget
  if (!is.null(budget) && (!two_stage || !(budget > 0 && budget <= 1))) {
    stop("--budget must be a proportion in (0, 1], with two_stage")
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

  # weights and factors: one factor for all weights, or one per weight
  weights <- if (!is.null(opt$weights)) {
    strsplit(opt$weights, ",")[[1]]
  } else {
    character(0)
  }
  if (!is.null(opt$factors) && !length(weights)) {
    stop("--factors needs --weights")
  }
  factors <- if (!is.null(opt$factors)) {
    suppressWarnings(as.numeric(strsplit(opt$factors, ",")[[1]]))
  } else {
    100
  }
  if (length(factors) == 1) factors <- rep(factors, length(weights))
  if (length(factors) != length(weights) || anyNA(factors) ||
    any(factors == 0 | abs(factors) > 100)) {
    stop(
      "--factors must be one value, or one per weight, each -100 to 100 ",
      "and not 0"
    )
  }
  if (!two_stage && length(weights)) {
    stop("--formulation=single needs no --weights")
  }

  # paths: the input data is never written to, so out_dir and cache_dir must
  # be outside data_dir
  if (is.null(opt$data_dir)) stop("--data_dir is required")
  if (!dir.exists(opt$data_dir)) stop("data_dir not found: ", opt$data_dir)
  data_dir <- normalizePath(opt$data_dir, "/")
  if (is.null(opt$out_dir)) stop("--out_dir is required (outside data_dir)")
  inside_data <- function(p) {
    p == data_dir || startsWith(p, paste0(data_dir, "/"))
  }
  out_dir <- normalizePath(opt$out_dir, "/", mustWork = FALSE)
  if (inside_data(out_dir)) stop("--out_dir must be outside data_dir")
  cache_dir <- NULL
  if (!is.null(opt$cache_dir)) {
    cache_dir <- normalizePath(opt$cache_dir, "/", mustWork = FALSE)
    if (inside_data(cache_dir)) stop("--cache_dir must be outside data_dir")
  }
  start <- NULL
  if (!is.null(opt$start)) {
    if (!file.exists(opt$start)) stop("start not found: ", opt$start)
    start <- normalizePath(opt$start, "/")
  }

  list(
    data_dir = data_dir, out_dir = out_dir,
    formulation = opt$formulation, goal = goal,
    boundary_gap = boundary_gap, penalty = penalty,
    weights = weights, factors = factors,
    threads = threads, budget = budget, gurobi_2 = gurobi_2,
    gap_1 = gap_1, gap_2 = gap_2,
    time_limit_1 = time_limit_1, time_limit_2 = time_limit_2,
    cache_dir = cache_dir, start = start
  )
}
